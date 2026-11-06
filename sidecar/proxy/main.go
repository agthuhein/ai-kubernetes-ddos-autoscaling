package main

import (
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
	"sync/atomic"
)

func env(k, def string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return def
}

var (
	legitCount  atomic.Int64
	attackCount atomic.Int64
	attackNets  []*net.IPNet
	blockAttack bool
	trustXFF bool
	noiseFP float64
	noiseFN float64
)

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

// applyNoise flips the true oracle verdict with the configured error rates.
func applyNoise(v string) string {
	if v == "legit" && noiseFP > 0 && rand.Float64() < noiseFP {
		return "attack" // false positive
	}
	if v == "attack" && noiseFN > 0 && rand.Float64() < noiseFN {
		return "legit" // false negative
	}
	return v
}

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

func main() {
	listen := env("LISTEN_ADDR", ":8080")
	metricsAddr := env("METRICS_ADDR", ":9000")
	upstream := env("UPSTREAM", "http://127.0.0.1:9080")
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
	log.Printf("ddos-proxy: listen=%s metrics=%s upstream=%s attack_cidrs=%v block=%v noiseFP=%.3f noiseFN=%.3f",
		listen, metricsAddr, upstream, attackNets, blockAttack, noiseFP, noiseFN)

	target, err := url.Parse(upstream)
	if err != nil {
		log.Fatalf("bad UPSTREAM %q: %v", upstream, err)
	}
	rp := httputil.NewSingleHostReverseProxy(target)

	// Metrics server (scraped by Prometheus) on its own port.
	go func() {
		mux := http.NewServeMux()
		mux.HandleFunc("/metrics", func(w http.ResponseWriter, _ *http.Request) {
			w.Header().Set("Content-Type", "text/plain; version=0.0.4")
			fmt.Fprintln(w, "# HELP proxy_requests_total Requests seen by the proxy, by detector verdict.")
			fmt.Fprintln(w, "# TYPE proxy_requests_total counter")
			fmt.Fprintf(w, "proxy_requests_total{verdict=\"legit\"} %d\n", legitCount.Load())
			fmt.Fprintf(w, "proxy_requests_total{verdict=\"attack\"} %d\n", attackCount.Load())
		})
		mux.HandleFunc("/healthz", func(w http.ResponseWriter, _ *http.Request) {
			fmt.Fprintln(w, "ok")
		})
		log.Fatal(http.ListenAndServe(metricsAddr, mux))
	}()

	// Application traffic: classify, count, forward.
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		v := applyNoise(verdict(clientIP(r)))
		if v == "attack" {
			attackCount.Add(1)
			if blockAttack {
				http.Error(w, "forbidden", http.StatusForbidden)
				return
			}
		} else {
			legitCount.Add(1)
		}
		if !trustXFF {
			r.Header.Del("X-Forwarded-For")
		}
		rp.ServeHTTP(w, r)
	})
	log.Fatal(http.ListenAndServe(listen, handler))
}
