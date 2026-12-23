# Incident Runbook: Delayed Delivery Notification Queue (SQS -> Lambda -> Partner API)

**Incident window:** 14:00–14:20 UTC | **Target:** Oldest message age < 120s | **Partner limit:** 50 req/s  
**Triggering change (assumption: rollout at 14:00 UTC):** Worker concurrency increased from **20 to 100**.

---

## 1. Impact, Backlog Trend & Root-Cause Analysis

### Quantified Impact & Backlog Trend
| UTC | In/s | Sent/s | Net Rate (In - Sent) | Oldest Msg (s) | Partner 429/s | DLQ Total |
|-----|------|--------|----------------------|----------------|---------------|-----------|
| 13:55 | 30 | 30 | 0 | 8 | 0 | 0 |
| 14:05 | 80 | 48 | +32/s | 146 (breach) | 31 | 4 |
| 14:15 | 35 | 22 | +13/s | 410 | 65 | 39 |
| 14:20 | 35 | 21 | +14/s | 530 (4.4× SLA) | 68 | 61 |

* **Customer impact:** Notification lag jumped from **8s to 530s** (+65×), throughput fell from **48/s to 21/s** even after inbound traffic cooled to 35/s, and **61 messages** are uninspected in the DLQ.
* **Key insight:** At 14:15–14:20 UTC, `In/s` is **35** (below the 50 req/s partner limit), yet `Partner 429/s` rose to **68/s**—confirming self-inflicted retry amplification.

### Observations vs. Hypotheses
* **Observations (confirmed):**
  * Concurrency increased from 20 -> 100 at 14:00 UTC.
  * Lambda errors are near zero because the handler catches HTTP 429, immediately re-enqueues a duplicate copy to SQS, and returns success.
  * Logs show repeated attempts for the same message within seconds.
  * DLQ grew from 0 to 61 uninspected messages.
* **Hypotheses (to verify):**
  * *Leading hypothesis:* Immediate re-enqueue on HTTP 429 created a self-amplifying retry storm that consumes partner quota (50 req/s), starving fresh messages and causing duplicates.
  * *Secondary hypothesis:* Some messages may be exhausting `maxReceiveCount` or failing on non-429 errors (assumption: DLQ is fed by redrive policy).

### Two Checks That Could Disprove the Leading Explanation
1. **Partner-side rate-limit check:** Check if the partner API's 50 req/s quota is shared with another internal service or was temporarily lowered around 14:00 UTC. If partner traffic from *other* callers spiked, reducing our concurrency alone won't stop 429s.
2. **CloudWatch Logs Insights query** (checks whether retries are actually caused by 429 re-enqueues vs. timeouts/5xx/duplicate upstream events):
```sql
fields @timestamp, messageId, statusCode, attemptAction
| filter @timestamp >= 1766498400000
| stats count() as attempts, count_distinct(statusCode) as statuses by messageId, statusCode
| filter attempts > 1
| sort attempts desc
| limit 20
