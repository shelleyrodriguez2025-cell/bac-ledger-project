-- 1. Append-only raw event log (idempotency enforced via UNIQUE event_id)
CREATE TABLE dbo.raw_payment_events (
    raw_event_id         BIGINT IDENTITY(1,1) NOT NULL,
    event_id             NVARCHAR(100)        NOT NULL,
    filing_id            NVARCHAR(100)        NOT NULL,
    customer_id          NVARCHAR(100)        NOT NULL,
    amount_cents         BIGINT               NOT NULL,
    currency             CHAR(3)              NOT NULL,
    filing_submitted_at  DATETIMEOFFSET(3)    NOT NULL,
    service_completed_at DATETIMEOFFSET(3)    NULL,
    ingested_at          DATETIMEOFFSET(3)    NOT NULL CONSTRAINT DF_raw_payment_events_ingested_at DEFAULT SYSDATETIMEOFFSET(),
    payload_json         NVARCHAR(MAX)        NOT NULL,

    CONSTRAINT PK_raw_payment_events PRIMARY KEY CLUSTERED (raw_event_id),
    CONSTRAINT UQ_raw_payment_events_event_id UNIQUE (event_id),
    CONSTRAINT CK_raw_payment_events_currency_len CHECK (LEN(LTRIM(RTRIM(currency))) = 3)
    CONSTRAINT CK_raw_payment_events_amount_nonzero CHECK (amount_cents <> 0),
    CONSTRAINT CK_raw_payment_events_currency_upper CHECK (
        currency COLLATE Latin1_General_CS_AS LIKE '[A-Z][A-Z][A-Z]'
    )
);
GO

-- 2. Ledger journal entries for revenue recognition & auditability
CREATE TABLE dbo.journal_entries (
    journal_entry_id     BIGINT IDENTITY(1,1) NOT NULL,
    event_id             NVARCHAR(100)        NOT NULL,
    filing_id            NVARCHAR(100)        NOT NULL,
    account_code         NVARCHAR(50)         NOT NULL,
    entry_side           VARCHAR(6)           NOT NULL,
    amount_cents         BIGINT               NOT NULL,
    revenue_status       VARCHAR(20)          NOT NULL, -- 'DEFERRED' | 'RECOGNIZED' | 'REFUND_ADJUSTMENT'
    posted_at            DATETIMEOFFSET(3)    NOT NULL CONSTRAINT DF_journal_entries_posted_at DEFAULT SYSDATETIMEOFFSET(),

    CONSTRAINT PK_journal_entries PRIMARY KEY CLUSTERED (journal_entry_id),
    CONSTRAINT FK_journal_entries_event_id FOREIGN KEY (event_id)
        REFERENCES dbo.raw_payment_events (event_id),
    CONSTRAINT CK_journal_entries_side CHECK (entry_side IN ('DEBIT', 'CREDIT')),
    CONSTRAINT CK_journal_entries_amount_positive CHECK (amount_cents > 0)
);
GO

CREATE INDEX IX_journal_entries_event_id ON dbo.journal_entries (event_id);
CREATE INDEX IX_journal_entries_filing_id ON dbo.journal_entries (filing_id);
GO

-- 3. Batch reconciliation tracking table
CREATE TABLE dbo.reconciliation_runs (
    reconciliation_run_id BIGINT IDENTITY(1,1) NOT NULL,
    run_started_at        DATETIMEOFFSET(3)    NOT NULL CONSTRAINT DF_reconciliation_runs_started DEFAULT SYSDATETIMEOFFSET(),
    run_completed_at      DATETIMEOFFSET(3)    NULL,
    window_start_at       DATETIMEOFFSET(3)    NOT NULL,
    window_end_at         DATETIMEOFFSET(3)    NOT NULL,
    raw_total_cents       BIGINT               NOT NULL,
    ledger_total_cents    BIGINT               NOT NULL,
    variance_cents        AS (raw_total_cents - ledger_total_cents) PERSISTED,
    status                VARCHAR(20)          NOT NULL, -- 'BALANCED' | 'DISCREPANCY' | 'FAILED'
    notes                 NVARCHAR(1000)       NULL,

    CONSTRAINT PK_reconciliation_runs PRIMARY KEY CLUSTERED (reconciliation_run_id),
    CONSTRAINT CK_reconciliation_runs_status CHECK (status IN ('BALANCED', 'DISCREPANCY', 'FAILED'))
);
GO
