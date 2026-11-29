-- Sample seed rows for testing analytics & charts against dbo.raw_payment_events
-- (Excludes duplicate evt-1001, zero amount evt-1004, and lowercase currency evt-1005)
INSERT INTO dbo.raw_payment_events (
    event_id,
    filing_id,
    customer_id,
    amount_cents,
    currency,
    filing_submitted_at,
    service_completed_at,
    payload_json
)
VALUES
    ('evt-1001', 'fil-2001', 'cust-3001',  15000, 'USD', '2026-11-29T12:00:00Z', '2026-11-29T12:30:00Z', '{"eventId":"evt-1001","amountCents":15000}'),
    ('evt-1002', 'fil-2001', 'cust-3001',  -5000, 'USD', '2026-11-29T13:00:00Z', NULL,                   '{"eventId":"evt-1002","amountCents":-5000}'),
    ('evt-1003', 'fil-2002', 'cust-3002',  25000, 'USD', '2026-11-29T14:00:00Z', NULL,                   '{"eventId":"evt-1003","amountCents":25000}');
GO

-- 1. Accounting waterfall query: event deltas & running net balance ($ USD)
WITH BridgeSteps AS (
    SELECT
        r.event_id,
        r.filing_submitted_at,
        CASE
            WHEN r.amount_cents < 0 THEN 'Refund (' + r.event_id + ')'
            WHEN r.service_completed_at IS NULL THEN 'Deferred (' + r.event_id + ')'
            ELSE 'Recognized (' + r.event_id + ')'
        END AS step_label,
        CAST(r.amount_cents AS DECIMAL(18, 2)) / 100.0 AS delta_dollars
    FROM dbo.raw_payment_events AS r
)
SELECT
    step_label,
    delta_dollars,
    SUM(delta_dollars) OVER (
        ORDER BY filing_submitted_at, event_id
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_balance_dollars
FROM BridgeSteps
ORDER BY
    filing_submitted_at,
    event_id;
GO

-- 2. Cumulative revenue recognition trajectory (Recognized vs. Deferred vs. Net)
SELECT
    r.event_id,
    r.filing_id,
    r.filing_submitted_at,
    CAST(r.amount_cents AS DECIMAL(18, 2)) / 100.0 AS event_dollars,
    SUM(CAST(r.amount_cents AS DECIMAL(18, 2)) / 100.0) OVER (
        ORDER BY r.filing_submitted_at, r.event_id
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_net_dollars,
    SUM(
        CASE
            WHEN r.amount_cents > 0 AND r.service_completed_at IS NOT NULL
            THEN CAST(r.amount_cents AS DECIMAL(18, 2)) / 100.0
            ELSE 0.00
        END
    ) OVER (
        ORDER BY r.filing_submitted_at, r.event_id
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_recognized_dollars,
    SUM(
        CASE
            WHEN r.amount_cents > 0 AND r.service_completed_at IS NULL
            THEN CAST(r.amount_cents AS DECIMAL(18, 2)) / 100.0
            ELSE 0.00
        END
    ) OVER (
        ORDER BY r.filing_submitted_at, r.event_id
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_deferred_dollars
FROM dbo.raw_payment_events AS r
ORDER BY
    r.filing_submitted_at,
    r.event_id;
GO

-- 3. Double-entry journal balance by revenue_status (DEBIT vs. CREDIT)
SELECT
    j.revenue_status,
    SUM(CASE WHEN j.entry_side = 'DEBIT'  THEN CAST(j.amount_cents AS DECIMAL(18, 2)) / 100.0 ELSE 0.00 END) AS total_debits_dollars,
    SUM(CASE WHEN j.entry_side = 'CREDIT' THEN CAST(j.amount_cents AS DECIMAL(18, 2)) / 100.0 ELSE 0.00 END) AS total_credits_dollars,
    SUM(CASE WHEN j.entry_side = 'DEBIT'  THEN CAST(j.amount_cents AS DECIMAL(18, 2)) / 100.0 ELSE 0.00 END)
      - SUM(CASE WHEN j.entry_side = 'CREDIT' THEN CAST(j.amount_cents AS DECIMAL(18, 2)) / 100.0 ELSE 0.00 END) AS entry_imbalance_dollars
FROM dbo.journal_entries AS j
GROUP BY
    j.revenue_status
ORDER BY
    j.revenue_status;
GO

-- 4. Batch reconciliation totals & variance ($ USD)
SELECT
    r.reconciliation_run_id,
    r.run_started_at,
    r.status,
    CAST(r.raw_total_cents AS DECIMAL(18, 2)) / 100.0 AS raw_total_dollars,
    CAST(r.ledger_total_cents AS DECIMAL(18, 2)) / 100.0 AS ledger_total_dollars,
    CAST(r.variance_cents AS DECIMAL(18, 2)) / 100.0 AS variance_dollars,
    r.notes
FROM dbo.reconciliation_runs AS r
ORDER BY
    r.run_started_at;
GO
