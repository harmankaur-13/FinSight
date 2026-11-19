# FinSight Documentation Index

Welcome to the **FinSight** documentation hub. This directory contains detailed architectural, functional, design, and execution specifications for the platform:

| Document | Purpose & Contents |
| :--- | :--- |
| **[summary.md](file:///Users/harman/Documents/FinSight/docs/summary.md)** | **Executive & Feature Summary:** Complete platform mission, multi-persona workflows (Student, Business, Tech), feature walkthroughs (Holdings CRUD, Rebalancing, Compounding, Live News, Stock Ratings, Settings), standalone relational database architecture, and verified quality metrics (258 Vitest tests, 72 MySQL tests). |
| **[decision.md](file:///Users/harman/Documents/FinSight/docs/decision.md)** | **Architectural Decision Records (ADR) & Change Log:** Chronological milestone logs from genesis through Phase 3.1, technical justifications ("Why We Did That"), library trade-off analyses, and schema hardening decisions. |
| **[flow.md](file:///Users/harman/Documents/FinSight/docs/flow.md)** | **Execution & Data Flow Architecture:** Application bootstrapping lifecycles, route guards, state mutation pipelines in `useFinanceData`, external API integration flows, and database migration lifecycle pipelines. |
| **[system.md](file:///Users/harman/Documents/FinSight/docs/system.md)** | **System Design & Technical Architecture:** Layered architectural diagrams, component trees, TypeScript data models, pure mathematical formulas, database entity-relationship models, security/privacy analysis, and test harness breakdown. |
| **[database/README.md](file:///Users/harman/Documents/FinSight/database/README.md)** | **Database Architecture & Operational Runbook:** Standalone MySQL 9.7.1 schema specification (`finsight_db`), composite cross-user ownership matrix, append-only immutable ledger triggers, mathematical reversal validation, migration version ledger, and automated test suite. |
