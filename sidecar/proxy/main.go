// ddos-proxy: a tiny reverse proxy that sits in front of the application in the
// same pod, labels every request by a detector verdict, counts requests per
// backend service and verdict, and exposes those counts as Prometheus metrics.
//
// The detector is the ORACLE: a request is "attack" if its client IP is inside
// ATTACK_CIDR, otherwise "legit". Experiment 4 adds noise (NOISE_FP/NOISE_FN);
// later steps (LUCID, rate limiting) keep this proxy and only change how the
// verdict is produced.
//
// It forwards ALL traffic unless BLOCK_ATTACK=true. The HPA scales on req/s
// derived from proxy_requests_total (total = naive, verdict="legit" = filtered).
//
// Metric (one counter per backend and verdict):
//
//	proxy_requests_total{backend="event",verdict="legit"} 1234
//
// backend is taken from the URL path (see backendOf). Unknown paths -> "other".
//
// Dependencies: Go standard library only.
//
// Env:
//
//	LISTEN_ADDR   where app traffic comes in        (default :8080)
//	METRICS_ADDR  where Prometheus scrapes          (default :9000)
//	UPSTREAM      Nginx in this pod                 (default http://127.0.0.1:8081)
//	ATTACK_CIDR   comma-separated attacker ranges   (e.g. 10.244.1.0/24)
//	BLOCK_ATTACK  "true" to drop attack traffic     (default false)
//	NOISE_FP      chance a legit request is labelled attack (default 0)
//	NOISE_FN      chance an attack request is labelled legit (default 0)
//	TRUST_XFF     "true" to trust a client-sent X-Forwarded-For (default false)
//	GOMEMLIMIT    (Go runtime) soft memory limit, set below the container limit
//	RATE_LIMIT_RPS    per-client-IP rate limit in requests/s (0 = off, default)  [Exp 6]
//	RATE_LIMIT_BURST  how many requests a client may send at once (default 2 x RPS)
//
// Rate limiting (Exp 6) is the classic defence (Nginx limit_req, Cloudflare /
// AWS WAF rate rules): it does NOT know who is an attacker - it only counts
// requests per client IP and answers HTTP 429 above the limit. The detector
// verdict is still recorded, only to measure who was limited:
//
//	proxy_ratelimited_total{backend="event",verdict="legit"|"attack"}
package main

import (
	"context"
	"errors"
	"fmt"
	"log"
	"math/rand/v2"
	"net"
	"net/http"
	"net/http/httputil"
	"net/url"
	"os"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"time"
)

// --- backends: which service a request is for (from the URL path) -----------

var backends = []string{"event", "user", "booking", "other"}

// backendOf maps a path to a backend name. Keep in sync with app/gateway/default.conf.
func backendOf(path string) int {
	switch {
	case strings.HasPrefix(path, "/api/events"), strings.HasPrefix(path, "/api/venues"):
		return 0 // event-service
	case strings.HasPrefix(path, "/api/auth"), strings.HasPrefix(path, "/api/users"):
		return 1 // user-service
	case strings.HasPrefix(path, "/api/bookings"):
		return 2 // booking-service
	default:
		return 3 // other
	}
}

// counters[backend][0] = legit, counters[backend][1] = attack
var counters [4][2]atomic.Int64

// --- settings ----------------------------------------------------------------

var (
	attackNets  []*net.IPNet
	blockAttack bool
	trustXFF    bool
	noiseFP     float64 // legit wrongly labelled attack (false positive)
	noiseFN     float64 // attack wrongly labelled legit (false negative)
)

func env(k, def string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return def
}

func envFloat(k string) float64 {
	v := os.Getenv(k)
	if v == "" {
		return 0
	}
	f, err := strconv.ParseFloat(v, 64)
	if err != nil {
		log.Fatalf("bad %s=%q: %v", k, v, err)
	}
	return f
}

// --- detector ------------------------------------------------------------------

// clientIP returns the real client IP. By default it uses the TCP connection
// (cannot be faked); a client-sent X-Forwarded-For is only used if TRUST_XFF=true.
func clientIP(r *http.Request) net.IP {
	if trustXFF {
		if xff := r.Header.Get("X-Forwarded-For"); xff != "" {
			first := strings.TrimSpace(strings.Split(xff, ",")[0])
			if ip := net.ParseIP(first); ip != nil {
				return ip
			}
		}
	}
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil {
		host = r.RemoteAddr
	}
	return net.ParseIP(host)
}

// verdict applies the oracle: attack if the client IP is in any ATTACK_CIDR.
func verdict(ip net.IP) string {
	if ip != nil {
		for _, n := range attackNets {
			if n.Contains(ip) {
				return "attack"
			}
		}
	}
	return "legit"
}

// applyNoise flips the oracle verdict with the configured error rates (Exp 4).
func applyNoise(v string) string {
	if v == "legit" && noiseFP > 0 && rand.Float64() < noiseFP {
		return "attack"
	}
	if v == "attack" && noiseFN > 0 && rand.Float64() < noiseFN {
		return "legit"
	}
	return v
}

// --- memory: reuse copy buffers ----------------------------------------------
// The reverse proxy copies every response through a 32 KB buffer. Under a flood
// thousands of requests are in flight at once; allocating a new buffer for each
// one made the proxy run out of memory (OOMKilled at 128 Mi in Exp 2). A pool
// reuses the buffers instead.
type bufferPool struct{ pool sync.Pool }

func newBufferPool() *bufferPool {
	return &bufferPool{pool: sync.Pool{New: func() any { b := make([]byte, 32*1024); return &b }}}
}
func (p *bufferPool) Get() []byte  { return *(p.pool.Get().(*[]byte)) }
func (p *bufferPool) Put(b []byte) { p.pool.Put(&b) }

// proxyErrors counts failed forwards; logging each one (thousands per second
// under attack, mostly "client gave up") would itself cost CPU and memory.
var proxyErrors atomic.Int64

// --- per-client-IP rate limiter (token bucket, Exp 6) --------------------------
// Each client IP has a bucket that refills at `rate` tokens per second up to
// `burst`. A request takes one token; with no token left it gets HTTP 429.
type bucket struct {
	tokens float64
	last   time.Time
}

type rateLimiter struct {
	mu      sync.Mutex
	rate    float64
	burst   float64
	buckets map[string]*bucket
}

func newRateLimiter(rate, burst float64) *rateLimiter {
	rl := &rateLimiter{rate: rate, burst: burst, buckets: map[string]*bucket{}}
	go func() { // forget clients that have been quiet for 2 minutes
		for range time.Tick(time.Minute) {
			rl.mu.Lock()
			for ip, b := range rl.buckets {
				if time.Since(b.last) > 2*time.Minute {
					delete(rl.buckets, ip)
				}
			}
			rl.mu.Unlock()
		}
	}()
	return rl
}

func (rl *rateLimiter) allow(ip string) bool {
	now := time.Now()
	rl.mu.Lock()
	defer rl.mu.Unlock()
	b, ok := rl.buckets[ip]
	if !ok {
		b = &bucket{tokens: rl.burst, last: now}
		rl.buckets[ip] = b
	}
	b.tokens += now.Sub(b.last).Seconds() * rl.rate
	if b.tokens > rl.burst {
		b.tokens = rl.burst
	}
	b.last = now
	if b.tokens < 1 {
		return false
	}
	b.tokens--
	return true
}

var limiter *rateLimiter // nil = rate limiting off

// limited[backend][0] = legit, [1] = attack: requests answered with 429
var limited [4][2]atomic.Int64

// --- servers -------------------------------------------------------------------

func metricsHandler(w http.ResponseWriter, _ *http.Request) {
	w.Header().Set("Content-Type", "text/plain; version=0.0.4")
	fmt.Fprintln(w, "# HELP proxy_requests_total Requests seen by the proxy, by backend service and detector verdict.")
	fmt.Fprintln(w, "# TYPE proxy_requests_total counter")
	for b, name := range backends {
		fmt.Fprintf(w, "proxy_requests_total{backend=%q,verdict=\"legit\"} %d\n", name, counters[b][0].Load())
		fmt.Fprintf(w, "proxy_requests_total{backend=%q,verdict=\"attack\"} %d\n", name, counters[b][1].Load())
	}
	fmt.Fprintln(w, "# HELP proxy_upstream_errors_total Requests the proxy could not forward (client gave up, Nginx unreachable).")
	fmt.Fprintln(w, "# TYPE proxy_upstream_errors_total counter")
	fmt.Fprintf(w, "proxy_upstream_errors_total %d\n", proxyErrors.Load())
	fmt.Fprintln(w, "# HELP proxy_ratelimited_total Requests answered 429 by the per-IP rate limiter (Exp 6), by backend and detector verdict.")
	fmt.Fprintln(w, "# TYPE proxy_ratelimited_total counter")
	for b, name := range backends {
		fmt.Fprintf(w, "proxy_ratelimited_total{backend=%q,verdict=\"legit\"} %d\n", name, limited[b][0].Load())
		fmt.Fprintf(w, "proxy_ratelimited_total{backend=%q,verdict=\"attack\"} %d\n", name, limited[b][1].Load())
	}
}

func main() {
	listen := env("LISTEN_ADDR", ":8080")
	metricsAddr := env("METRICS_ADDR", ":9000")
	upstream := env("UPSTREAM", "http://127.0.0.1:8081")
	blockAttack = strings.EqualFold(env("BLOCK_ATTACK", "false"), "true")
	trustXFF = strings.EqualFold(env("TRUST_XFF", "false"), "true")
	noiseFP = envFloat("NOISE_FP")
	noiseFN = envFloat("NOISE_FN")

	for _, c := range strings.Split(env("ATTACK_CIDR", ""), ",") {
		c = strings.TrimSpace(c)
		if c == "" {
			continue
		}
		_, n, err := net.ParseCIDR(c)
		if err != nil {
			log.Fatalf("bad ATTACK_CIDR %q: %v", c, err)
		}
		attackNets = append(attackNets, n)
	}
	if rps := envFloat("RATE_LIMIT_RPS"); rps > 0 {
		burst := envFloat("RATE_LIMIT_BURST")
		if burst <= 0 {
			burst = 2 * rps
		}
		limiter = newRateLimiter(rps, burst)
		log.Printf("ddos-proxy: per-IP rate limit %.1f req/s, burst %.0f", rps, burst)
	}
	log.Printf("ddos-proxy: listen=%s metrics=%s upstream=%s attack_cidrs=%v block=%v noiseFP=%.3f noiseFN=%.3f trustXFF=%v",
		listen, metricsAddr, upstream, attackNets, blockAttack, noiseFP, noiseFN, trustXFF)

	target, err := url.Parse(upstream)
	if err != nil {
		log.Fatalf("bad UPSTREAM %q: %v", upstream, err)
	}
	rp := httputil.NewSingleHostReverseProxy(target)
	// Keep many idle connections to Nginx. Go's default keeps only 2, so under
	// load every extra request opened and closed a new connection, and the
	// pod ran out of local ports (~470 new connections/s, 60 s TIME_WAIT).
	rp.Transport = &http.Transport{
		Proxy:               nil,
		MaxIdleConns:        1024,
		MaxIdleConnsPerHost: 1024,
		IdleConnTimeout:     90 * time.Second,
	}
	rp.BufferPool = newBufferPool()
	rp.ErrorHandler = func(w http.ResponseWriter, r *http.Request, err error) {
		proxyErrors.Add(1)
		if !errors.Is(err, context.Canceled) { // "client gave up" is normal under load
			log.Printf("proxy error: %v", err)
		}
		w.WriteHeader(http.StatusBadGateway)
	}

	// Metrics on their own port, so Prometheus can still read them under a flood.
	go func() {
		mux := http.NewServeMux()
		mux.HandleFunc("/metrics", metricsHandler)
		mux.HandleFunc("/healthz", func(w http.ResponseWriter, _ *http.Request) { fmt.Fprintln(w, "ok") })
		log.Fatal(http.ListenAndServe(metricsAddr, mux))
	}()

	// Application traffic: classify, count, (block,) forward.
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		b := backendOf(r.URL.Path)
		ip := clientIP(r)
		v := 0 // 0 = legit, 1 = attack (detector verdict)
		if applyNoise(verdict(ip)) == "attack" {
			v = 1
		}
		counters[b][v].Add(1)
		if v == 1 && blockAttack {
			http.Error(w, "forbidden", http.StatusForbidden)
			return
		}
		// Exp 6: per-IP rate limit (applies to everyone, attacker or not)
		if limiter != nil && !limiter.allow(ip.String()) {
			limited[b][v].Add(1)
			http.Error(w, "too many requests", http.StatusTooManyRequests)
			return
		}
		// Drop any client-sent X-Forwarded-For; the reverse proxy then sets it
		// to the real client IP, which Nginx uses as the client address.
		if !trustXFF {
			r.Header.Del("X-Forwarded-For")
		}
		rp.ServeHTTP(w, r)
	})
	log.Fatal(http.ListenAndServe(listen, handler))
}
