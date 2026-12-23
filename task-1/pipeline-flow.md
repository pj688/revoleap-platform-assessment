# Task 1 — CI/CD Pipeline Architecture Flow Diagram

> Note: Dashed/labeled nodes mark **pseudocode** and **untested** steps (no live pipeline or production deployment).

```mermaid
flowchart LR
    C["Commit to main"] --> T["Run Tests\n(pseudocode)"]
    T --> B["Build & Push Image\n(Git SHA tag, untested)"]
    B --> S["Deploy Staging & Smoke Test\n(pseudocode, untested)"]
    S --> P["Deploy Production\n(ECS rolling update, untested)"]
    P --> HC{"Health Check\n/health == 200?"}

    HC -->|"Yes (Success Path)"| LIVE["Serve Production Traffic\n(Release Complete)"]

    HC -->|"No (Rollback Path)"| RB["Revert Service to\nLast Known-Good Digest\n(pseudocode, untested)"]
    RB --> VERIFY["Re-check /health == 200\n(untested)"]
    VERIFY --> PAGE["Alert On-Call Engineer"]
