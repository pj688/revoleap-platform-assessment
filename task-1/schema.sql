-- Task 1 — Placement Portal PostgreSQL Schema & Queries

CREATE TABLE applications (
    application_id  BIGSERIAL PRIMARY KEY,
    student_id      VARCHAR(64) NOT NULL,
    job_id          VARCHAR(64) NOT NULL,
    status          VARCHAR(24) NOT NULL DEFAULT 'SUBMITTED'
                    CHECK (status IN ('SUBMITTED', 'SHORTLISTED', 'REJECTED', 'WITHDRAWN')),
    submitted_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    -- Prevents duplicate submissions on concurrent student retries
    CONSTRAINT uq_student_job UNIQUE (student_id, job_id)
);

-- Index justification:
-- Supports fetching the latest 20 applications for a single job efficiently
-- (exact match on job_id + reverse order scan on submitted_at without sorting in memory).
CREATE INDEX idx_applications_job_submitted
    ON applications (job_id, submitted_at DESC);

-- Idempotent insert (safe for concurrent retries):
INSERT INTO applications (student_id, job_id, status)
VALUES ('STU-1042', 'JOB-2027-01', 'SUBMITTED')
ON CONFLICT (student_id, job_id) DO NOTHING
RETURNING application_id, student_id, job_id, status, submitted_at;

-- Query: Latest 20 applications for one job:
SELECT application_id, student_id, job_id, status, submitted_at
FROM applications
WHERE job_id = 'JOB-2027-01'
ORDER BY submitted_at DESC
LIMIT 20;

-- Backup Restore Test Plan (documented):
-- 1. Restore latest RDS automated snapshot (or PITR) into an isolated staging DB instance.
-- 2. Verify row counts match production snapshot timestamp and check table constraints exist.
-- 3. Run the latest-20 query and a test idempotent INSERT inside a rolled-back transaction.
-- 4. Record RTO (time to restore) and RPO (data gap), then delete the temporary test instance.
