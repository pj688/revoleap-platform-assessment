# Architecture Flow Diagram: Delivery Queue Incident vs. Proposed Fix

> Note: Dashed links, boxes, and `(Assumption)` labels mark unverified paths (e.g., exact alerting channel, idempotency store, and DLQ redrive policy).

```mermaid
flowchart LR
    %% Current Broken Path
    subgraph CURRENT["Current Flow (Broken Retry Loop)"]
        direction LR
        P1["Producers\n(35-80 msg/s)"] --> Q1["SQS Main Queue"]
        Q1 --> L1["Lambda Worker\n(Concurrency: 100)"]
        L1 -->|"1s/call"| API1["Partner API\n(Limit: 50 req/s)"]
        API1 -->|"HTTP 429"| L1
        L1 -->|"Bug: Immediately re-enqueues\n& returns Success (0 errors)"| Q1
        Q1 -.->|"maxReceiveCount\n(Assumption)"| DLQ1["DLQ\n(61 uninspected)"]
    end

    %% Proposed Safe Path
    subgraph PROPOSED["Proposed Flow (Safe Retry & DLQ)"]
        direction LR
        P2["Producers"] --> Q2["SQS Main Queue"]
        Q2 -->|"Partial Batch Failure"| L2["Lambda Worker\n(Reserved Concurrency: 40-45)"]
        L2 --> IDEM["Idempotency Store\n(Assumption: DynamoDB/DB)"]
        IDEM -->|"New key only"| API2["Partner API\n(Limit: 50 req/s)"]
        API2 -->|"429 / Retry-After"| BACKOFF["SQS Visibility Timeout\n(Exp. Backoff + Jitter)"]
        BACKOFF --> Q2
        Q2 -->|"After max retries"| DLQ2["DLQ\n(Inspect & Dedupe\nbefore Replay)"]
        CW["CloudWatch Metrics\n(Age > 90s | 429 > 5%)"] -->|"SNS / PagerDuty\n(Assumption)"| ONCALL["On-Call Engineer"]
        Q2 -.-> CW
        L2 -.-> CW
        DLQ2 -.-> CW
    end
