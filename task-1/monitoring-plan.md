# Task 1 — Monitoring & Observability Plan

## Targets Mapped to Metrics, Thresholds & Actions
| Target | CloudWatch / OTel Metric | Threshold | Window | First Action |
|--------|--------------------------|-----------|--------|--------------|
| **p95 latency < 800 ms** | `TargetResponseTime` (p95) | `> 800 ms` | 3 consecutive 1-min periods | Check ALB/ECS CPU & memory, RDS connections/slow queries, scale tasks if saturated. |
| **5xx errors < 1%** | `HTTPCode_Target_5XX_Count / RequestCount` | `> 1%` | 2 consecutive 1-min periods | Inspect ECS container logs, health checks, and recent deployment; roll back if linked to release. |

## End-to-End Request Tracing Without Exposing Student Data
* **Correlation / Trace ID:** Generate or propagate a W3C `traceparent` / `X-Request-Id` header at the ALB and forward it through ECS API logs and PostgreSQL query comments using **OpenTelemetry / AWS X-Ray**.
* **Zero PII in Logs:** Log only `trace_id`, `job_id`, HTTP status, latency (ms), and an **irreversible hash** (`sha256(student_id + salt)`)—never raw student names, emails, roll numbers, or request bodies.
