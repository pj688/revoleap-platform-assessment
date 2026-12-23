# Task 1 — AWS Deployment Architecture (Placement Portal)

**Scenario:** 20 req/s normal → 200 req/s peak for 30 min at 09:00 | PostgreSQL | Daily releases | Survive single-AZ failure | Targets: **p95 < 800 ms**, **5xx < 1%**.

## Architecture Flow Diagram

```mermaid
flowchart TB
    USER["Students (HTTPS :443)"] --> DNS["Route 53 (DNS)"]
    DNS --> ALB["Application Load Balancer\n(Public Subnets, AZ-a & AZ-b)\nIngress: 0.0.0.0/0 -> :443"]

    subgraph VPC["VPC (10.0.0.0/16) — Multi-AZ"]
        subgraph PUB["Public Subnets (AZ-a: 10.0.1.0/24 | AZ-b: 10.0.2.0/24)"]
            ALB
            NAT["NAT Gateway (AZ-a / AZ-b)\nRoute: 0.0.0.0/0 -> IGW"]
        end

        subgraph APP["Private App Subnets (AZ-a: 10.0.11.0/24 | AZ-b: 10.0.12.0/24)"]
            ECS_A["ECS Fargate Tasks (AZ-a)\nPort :8080 | SG: ALB-SG only"]
            ECS_B["ECS Fargate Tasks (AZ-b)\nPort :8080 | SG: ALB-SG only"]
        end

        subgraph DB["Private DB Subnets (AZ-a: 10.0.21.0/24 | AZ-b: 10.0.22.0/24)"]
            RDS_P[("RDS PostgreSQL Primary (AZ-a)\nPort :5432 | SG: App-SG only")]
            RDS_S[("RDS PostgreSQL Standby (AZ-b)\nSync Multi-AZ Replication")]
        end
    end

    ALB -->|"HTTP :8080\n(SG: ALB-SG)"| ECS_A
    ALB -->|"HTTP :8080\n(SG: ALB-SG)"| ECS_B
    ECS_A -->|"TCP :5432\n(TLS, SG: App-SG)"| RDS_P
    ECS_B -->|"TCP :5432\n(TLS, SG: App-SG)"| RDS_P
    RDS_P <-->|"Sync Replication"| RDS_S
    ECS_A -.->|"Outbound image pull / AWS APIs"| NAT
    ECS_B -.->|"Outbound image pull / AWS APIs"| NAT
