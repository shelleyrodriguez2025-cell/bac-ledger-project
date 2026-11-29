# bac-ledger-project

Financial ledger ingestion and revenue recognition simulation project with SQL schemas, JSON event contracts, and C# xUnit tests.

## Core Goals
- **Practice enterprise engineering skills:** Build out relational SQL schemas (`raw_payment_events`, `journal_entries`, `reconciliation_runs`), JSON event contracts (`FilingPaymentReceived`), and C# xUnit tests (`LedgerIngestion.Tests`) to model payment ingestion and accounting rules (such as revenue recognition and refunds).
- **Mirror cloud data and backend architectures:** Reinforce full-stack and data engineering concepts—including .NET/C# and cloud event/data pipelines—through an incremental, verifiable project.
- **Bridge local work with automated testing:** Combine local builds in Visual Studio Code with Linux test runs via GitHub Actions when a managed Windows PC blocks local test assembly execution.

## Project Notes
- **Files:** `Contracts.txt`, `sql.sql`, `sql.txt`, `test-data.txt`, `LedgerIngestion.Tests.csproj`, `LedgerIngestion.Tests.slnx`, `UnitTest1.cs`
- **Automated Testing:** `.github/workflows/dotnet-test.yml` runs `dotnet test` on Linux (`ubuntu-latest`) via GitHub Actions.
![bac-ledger-project architecture visual](bac-ledger-project.jpeg) 
1. Pipeline Mapp (Ingestion to reconciloiation)
[FilingPaymentReceived Event]
                 │
                 ▼
      (Validate & Dedupe eventId)
                 │
                 ▼
       [raw_payment_events]
                 │
       ┌─────────┴─────────┐
       ▼                   ▼
serviceCompletedAt    serviceCompletedAt
   is NOT null            is NULL
 (Recognized Rev)     (Deferred Rev)
       │                   │
       └─────────┬─────────┘
                 ▼
        [journal_entries]  ──►  [reconciliation_runs]
2. Revenue Flow Chart (Mermaid)
flowchart LR
    A[FilingPaymentReceived Event] --> B[Validate & Dedupe eventId]
    B --> C[(raw_payment_events)]
   
    C --> D{amountCents & serviceCompletedAt}

    D -->|amountCents > 0 & completed != null| E[Recognized Revenue]

    D -->|amountCents > 0 & completed == null| F[Deferred Revenue]

    D -->|amountCents < 0| G[Refund / Reversal]

    E --> H[(journal_entries)]

    F --> H

    G --> H

    H --> I[(reconciliation_runs)]
  
  3. Revenue Classification & SQL Ledger Table Map
Event Condition (FilingPaymentReceived),Revenue Bucket,SQL Ledger Flow
amountCents > 0 and serviceCompletedAt != null,Recognized Revenue,raw_payment_events → journal_entries → reconciliation_runs
amountCents > 0 and serviceCompletedAt == null,Deferred Revenue,raw_payment_events → journal_entries → reconciliation_runs
amountCents < 0,Refund / Adjustment,raw_payment_events → journal_entries → reconciliation_runs
Duplicate eventId or invalid fields,Ignored / Rejected,Deduplicated or held out of new journal_entries

Key Takeaways for Your Ledger Design
Raw staging (raw_payment_events): Captures incoming event payloads and keys on eventId so retries stay idempotent.

Accounting postings (journal_entries): Separates deferred revenue (when serviceCompletedAt is null) from recognized revenue (when serviceCompletedAt is populated) and handles negative amountCents refunds cleanly.

Audit & control (reconciliation_runs): Tracks run-level totals and exceptions across ingested events and posted journal entries.
## Revenue & SQL Ledger Pipeline
![Deferred vs Recognized Revenue](<deferred vs recognized revenue.jpeg>)


![Sample Dataset Ledger Visualization](ledger-visualization.png)

Test Conclusion Note — SQL Constraints & Automated Chart Generation
SQL Schema & Constraint Check (sql.sql): Verified dbo.raw_payment_events constraints (CK_raw_payment_events_amount_nonzero, CK_raw_payment_events_currency_len, and CK_raw_payment_events_currency_upper) along with dbo.journal_entries and dbo.reconciliation_runs.

Sample Dataset & Analytics (analytics-queries.sql): Evaluated sample events evt-1001 through evt-1005 (+$150.00 USD recognized, -$50.00 USD refund, and +$250.00 USD deferred passing; $0.00 USD and $120.00 lowercase usd blocked) and added T-SQL analytics queries.

Automated Chart & README Display: Set up .github/workflows/generate-chart.yml and scripts/generate_ledger_chart.py to generate and commit ledger-visualization.png on main, and embedded it in README.md (commit bc78595) alongside your pipeline diagram and .NET Tests workflow on GitHub. [bss, 11]
