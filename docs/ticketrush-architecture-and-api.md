# TicketRush — Architecture & API Specification (v0.1, 6 Nov 2026)

Own microservice application used as the **second target system** in the thesis. Rerunning the key experiments on it shows the results are not specific to Bookinfo.

## 1. Why this app

Event ticket sales have a natural **legit flash crowd** (fans at sale opening) and natural **attacks** (bot floods, login floods, search floods) on the same site. That allows a question Bookinfo cannot: _can the detector tell a real rush from an attack, and does the autoscaler react to the right one?_

## 2. Design principles

| Principle                                  | How                                                                                            |
| ------------------------------------------ | ---------------------------------------------------------------------------------------------- |
| Microservices, one responsibility each     | 3 backend services + gateway + frontend                                                        |
| Database per service                       | one MySQL server, **separate schema + DB user per service**; no service reads another's tables |
| Stateless services                         | all state in MySQL; JWT for sessions → any pod can serve any request (needed for HPA)          |
| Synchronous REST over Kubernetes DNS       | e.g. `http://event-service:8080`                                                               |
| Detection at the edge, scaling on services | detector proxy in the gateway pod; HPA on each backend                                         |
| Observable by default                      | `/metrics` (Prometheus), liveness + readiness, structured JSON logs                            |
| Config via environment variables           | DB URL, credentials (Kubernetes Secret), JWT secret, service URLs                              |
| Reproducible                               | fixed seed data; pinned image versions                                                         |

## 3. Architecture

```
 Legit users (k6) / Attacker (k6) / Browser
                    │
                    ▼  :80
 ┌──────────── gateway pod (ns ticketrush) ────────────┐
 │ detector proxy (Go, :8080)  ──►  Nginx (:8081)      │  edge: detect / block / count (sees real client IP)
 │   sets X-Forwarded-For         • routes /api/*       │  Nginx limit_req = Exp 6 variant
 │                                • serves React (/)    │
 └──────────────────────────────────────────────────────┘
        │ /api/events*        │ /api/bookings*      │ /api/auth*, /api/users*
        ▼                     ▼                     ▼
 ┌──────────────┐     ┌────────────────┐     ┌──────────────┐
 │ event-service│◄────│ booking-service│     │ user-service │   ← each has its own HPA
 │ Spring Boot  │ REST│ Spring Boot    │     │ Node.js      │
 │ :8080 (+9090 │     │ :8080 (+9090   │     │ :8080        │
 │  management) │     │  management)   │     │              │
 └──────┬───────┘     └───────┬────────┘     └──────┬───────┘
        │ schema events       │ schema bookings     │ schema users
        └─────────────────────┴─────────┬───────────┘
                                   MySQL 8.4 (StatefulSet + PVC)
```

Placement: all app pods on node `testbed/role=app`; k6 on legit-load / attack-load nodes (as today).

### 3.1 Components

| Component           | Tech                                                  | Responsibility                                                                           | Scaling          |
| ------------------- | ----------------------------------------------------- | ---------------------------------------------------------------------------------------- | ---------------- |
| **gateway**         | Nginx (stable) + detector proxy sidecar               | single entry point, routing, static React files, real-IP forwarding, (Exp 6) `limit_req` | fixed 2 replicas |
| **frontend**        | React + Vite (built to static files, served by Nginx) | browse events, search, login, book                                                       | – (static)       |
| **event-service**   | Java 21, Spring Boot, Spring Data JPA, MySQL          | events, venues, search, seat availability, seat reservation (internal)                   | **HPA 1–10**     |
| **booking-service** | Java 21, Spring Boot, Spring Data JPA, MySQL          | create / list / cancel bookings; calls event-service to reserve seats                    | **HPA 1–10**     |
| **user-service**    | Node.js 24 LTS, Express, mysql2, bcrypt, jsonwebtoken | register, login (bcrypt = CPU-heavy), profile                                            | **HPA 1–10**     |
| **mysql**           | MySQL 8.4 LTS                                         | 3 schemas: `events`, `bookings`, `users`                                                 | 1 (StatefulSet)  |

Exact framework versions are pinned when each service is scaffolded.

### 3.2 Communication

- External → gateway only. Services are `ClusterIP` (not reachable from outside).
- booking-service → event-service: `POST /internal/events/{id}/reserve` (REST, 2 s timeout, no retries during experiments to keep behaviour visible).
- Authentication: user-service issues a **JWT (HS256, 30 min)**; booking-service validates it with the shared secret (Kubernetes Secret). Events and search are public.

### 3.3 Edge: detector proxy + Nginx

- Proxy listens on :8080 (Service targetPort), forwards to Nginx on 127.0.0.1:8081, adds `X-Forwarded-For: <client IP>`.
- Proxy modes unchanged from Bookinfo: count / block (Perfect, Imperfect), later LUCID, ratelimit, shed.
- Nginx route table:

| Path                                           | Upstream               |
| ---------------------------------------------- | ---------------------- |
| `/` , `/assets/*`                              | static React build     |
| `/api/events`, `/api/events/*`, `/api/venues*` | `event-service:8080`   |
| `/api/bookings*`                               | `booking-service:8080` |
| `/api/auth/*`, `/api/users/*`                  | `user-service:8080`    |
| `/healthz`                                     | Nginx itself (200)     |

### 3.4 Observability (every backend)

| Endpoint            | Purpose                              |
| ------------------- | ------------------------------------ |
| `GET /health/live`  | liveness: process is up (no DB call) |
| `GET /health/ready` | readiness: DB reachable              |
| `GET /metrics`      | Prometheus text format               |

- Spring Boot: Actuator + Micrometer on a **separate management port 9090** (own thread pool → metric stays readable when the service is overloaded — lesson from Exp 2). Key series: `http_server_requests_seconds_count{uri,method,status}`.
- Node: `prom-client` → `http_requests_total{route,method,status}`, `http_request_duration_seconds` (histogram), default process metrics. Because Node is single-threaded, readiness uses TCP and the HPA metric is also counted at the edge proxy per route (fallback).
- HPA metric per service (Prometheus Adapter): `<service>_requests_per_second` = `sum(rate(...[30s])) by (pod)`; target set from calibration (as for Bookinfo).

## 4. Data model

**events schema** (event-service)

```
venue(id PK, name, city, capacity)
event(id PK, venue_id FK, title, artist, category, starts_at DATETIME,
      price_cents INT, total_seats INT, available_seats INT, description TEXT,
      INDEX(title), INDEX(artist), INDEX(category), INDEX(starts_at))
```

**bookings schema** (booking-service)

```
booking(id PK, user_id BIGINT, event_id BIGINT, quantity INT, total_cents INT,
        status ENUM('CONFIRMED','CANCELLED'), created_at DATETIME,
        INDEX(user_id), INDEX(event_id))
```

**users schema** (user-service)

```
user(id PK, email UNIQUE, password_hash VARCHAR(100), name, created_at DATETIME)
```

Seed data: ~50 venues, ~2,000 events, ~1,000 users (password known to k6), loaded by an init SQL script → every run starts identical.

## 5. API specification (public, via gateway)

All JSON. Errors: `{"error": "<code>", "message": "<text>"}`. Pagination: `?page=0&size=20` → `{"items":[...], "page":0, "size":20, "total":2000}`.

### 5.1 event-service

| Method | Path                              | Auth | Description                                                  | Cost     |
| ------ | --------------------------------- | ---- | ------------------------------------------------------------ | -------- |
| GET    | `/api/events?page&size&category`  | –    | upcoming events (home page)                                  | low      |
| GET    | `/api/events/{id}`                | –    | event details incl. venue + available seats                  | low      |
| GET    | `/api/events/search?q=&page&size` | –    | search title/artist/venue (`LIKE`, deliberately non-trivial) | **high** |
| GET    | `/api/venues`                     | –    | list venues                                                  | low      |

`GET /api/events/42` → `200`

```json
{
  "id": 42,
  "title": "Rock Night",
  "artist": "The Band",
  "category": "CONCERT",
  "startsAt": "2026-12-12T20:00:00Z",
  "priceCents": 4900,
  "availableSeats": 312,
  "venue": { "id": 3, "name": "City Arena", "city": "Prague" }
}
```

`404` unknown id.

### 5.2 user-service

| Method | Path                 | Auth | Description                                                                     | Cost                      |
| ------ | -------------------- | ---- | ------------------------------------------------------------------------------- | ------------------------- |
| POST   | `/api/auth/register` | –    | `{"email","password","name"}` → `201 {"id","email","name"}`; `409` email exists | high (bcrypt)             |
| POST   | `/api/auth/login`    | –    | `{"email","password"}` → `200 {"token","expiresIn":1800}`; `401`                | **high (bcrypt cost 10)** |
| GET    | `/api/users/me`      | JWT  | profile                                                                         | low                       |

### 5.3 booking-service

| Method | Path                 | Auth | Description                                                                                                                | Cost                                         |
| ------ | -------------------- | ---- | -------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------- |
| POST   | `/api/bookings`      | JWT  | `{"eventId":42,"quantity":2}` → `201 {"id","eventId","quantity","totalCents","status":"CONFIRMED"}`; `409` sold out; `401` | medium (transaction + call to event-service) |
| GET    | `/api/bookings`      | JWT  | my bookings                                                                                                                | low                                          |
| DELETE | `/api/bookings/{id}` | JWT  | cancel → `204` (releases seats)                                                                                            | medium                                       |

### 5.4 Internal (cluster only, not routed by Nginx)

| Method | Path                            | Service       | Description                                                                                                            |
| ------ | ------------------------------- | ------------- | ---------------------------------------------------------------------------------------------------------------------- |
| POST   | `/internal/events/{id}/reserve` | event-service | `{"quantity":2}` → `200 {"priceCents":4900}` / `409` not enough seats (atomic `UPDATE ... WHERE available_seats >= ?`) |
| POST   | `/internal/events/{id}/release` | event-service | `{"quantity":2}` → `204`                                                                                               |

## 6. Traffic scenarios (k6) for the thesis

| Scenario                  | Traffic                                                  | Expected autoscaler behaviour               |
| ------------------------- | -------------------------------------------------------- | ------------------------------------------- |
| **browse** (legit)        | home → event details → occasional search, think time     | baseline scaling                            |
| **flash crowd** (legit)   | ticket release: users ×10 in 1 min, many log in and book | **should scale** (event, user, booking)     |
| **HTTP flood** (attack)   | `GET /api/events` and event details at high rate         | should NOT scale with detector              |
| **search flood** (attack) | `GET /api/events/search?q=<random>`                      | targets the DB-heavy path                   |
| **login flood** (attack)  | `POST /api/auth/login` with wrong passwords              | targets CPU (bcrypt) in user-service        |
| **flash crowd + flood**   | both at once                                             | the hard case: scale for fans, not for bots |

## 7. Kubernetes layout

- Namespace `ticketrush`. Files in `k8s/app/ticketrush/`: `mysql.yaml` (StatefulSet, PVC, Secret, init/seed ConfigMap), one file per service (Deployment + Service), `gateway.yaml` (Nginx + proxy sidecar, Nginx ConfigMap), HPAs in `k8s/autoscaling/ticketrush/`.
- Every Deployment: `resources.requests/limits`, liveness + readiness probes, `nodeSelector testbed/role: app`, image `ticketrush/<service>:v1` loaded with `kind load docker-image`.
- PodMonitors for each service's `/metrics`.

## 8. Repository layout

```
app/
  frontend/                 React + Vite
  backend/
    event-service/          Spring Boot (Maven)
    booking-service/        Spring Boot (Maven)
    user-service/           Node.js
  gateway/                  nginx.conf + Dockerfile (copies frontend build)
  db/                       schema + seed SQL
k8s/app/ticketrush/         manifests
k8s/autoscaling/ticketrush/ HPAs
loadgen/k6/ticketrush/      browse, flashcrowd, http-flood, search-flood, login-flood
```

## 9. Build order (milestones)

1. **M1 event-service** + MySQL + seed → runs in kind, `/api/events` works, metrics scraped.
2. **M2 gateway** (Nginx + proxy) → end-to-end request through the edge; real client IP verified.
3. **M3 user-service** (register/login/JWT).
4. **M4 booking-service** (+ internal reserve call).
5. **M5 frontend** (minimal React: list, search, details, login, book).
6. **M6 HPAs + adapter rules + k6 scenarios** → calibrate each service (capacity per pod) → run experiments.
   Target: ~1.5–2 weeks; Exp 4 on Bookinfo can run in parallel.

## 10. Out of scope (deliberately)

Payments, email, admin UI, message queues, service mesh, MongoDB, Kubernetes Ingress controller (plain Nginx Deployment instead).
