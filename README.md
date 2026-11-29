Core Goals of the Project
Practice enterprise engineering skills: Build out relational SQL schemas (raw_payment_events, journal_entries, reconciliation_runs), JSON event contracts (FilingPaymentReceived), and C# xUnit tests (LedgerIngestion.Tests) to model real-world payment ingestion and accounting rules (such as revenue recognition and refunds).

Mirror cloud data and backend architectures: Reinforce full-stack and data engineering concepts—including .NET/C# and cloud event/data pipelines—through an incremental, verifiable project you can run and showcase.

Bridge local work with automated testing: Work through project setup, local builds, and external test execution (such as running dotnet test via GitHub Actions when a managed PC blocks running test assemblies locally).
# bac-ledger-project

Financial ledger ingestion and revenue recognition simulation project with SQL schemas, JSON event contracts, and C# xUnit tests.

## Project Notes
- **Files:** `Contracts.txt`, `sql.sql`, `sql.txt`, `test-data.txt`, `LedgerIngestion.Tests.csproj`, `LedgerIngestion.Tests.slnx`, `UnitTest1.cs`
- **Automated Testing:** `.github/workflows/dotnet-test.yml` runs `dotnet test` on Linux (`ubuntu-latest`) via GitHub Actions.
