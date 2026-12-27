# WebShop Pro analytics platform

> [!WARNING]
> **Work in progress!**
> This is a personal learning and pet project that I build step by step, as my time and energy allow. <br>
> I also have a dog, so this is a pet project in more than one sense, and the other pet has priority. <br>

> **Build log site:** https://mankadata.github.io/webshop-analytics-platform/
> **dbt docs (lineage and data dictionary):** https://mankadata.github.io/webshop-analytics-platform/dbt-docs/

> [!NOTE]
> At work we moved from an on-premises Oracle database to a modern cloud data warehouse, Amazon Redshift.
> Redshift's SQL is based on PostgreSQL, so this project uses PostgreSQL as a free, local stand-in. <br>
> Almost everything I know I learned on the job, so some of my solutions may not be perfect and could be improved.
> If you find a mistake or have a suggestion, feel free to contact me on [LinkedIn](https://www.linkedin.com/in/mmariann/). I am always happy to learn.<br>
> What I bring is an enthusiastic attitude, I always try to learn something new and keep developing.
> That is the point of this project too, to learn and to grow my knowledge.

## Technologies and why

| Technology | Role | Why |
|---|---|---|
| **PostgreSQL 16** | data warehouse | a free, local stand-in for Amazon Redshift, whose SQL is based on PostgreSQL; supports warehouse-style SQL (window functions, JSON, grants) |
| **Docker Compose** | runs the database (and later Airflow) | the same environment on every machine and in CI, nothing installed by hand |
| **dbt Core** | transformations, tests, documentation | the industry standard for analytics engineering: SQL models, dependency graph, built-in tests and lineage |
| **Python** | source simulator, raw loader and ECB API ingestion | the usual language for ingestion; reads CSV, JSON and Hungarian-encoded files, and loads real exchange rates from the ECB Data Portal API |
| **Apache Airflow** | daily orchestration | the most widely used scheduler; runs each layer in order and stops on failed tests |
| **GitHub Actions** | CI and publishing | runs checks on every change and publishes the build log site |
| **GitHub Codespaces + VS Code** | development environment | everything runs in the cloud and no installs or disk space on my own computer |
| **Git + GitHub Pages** | version control and project site | every step is a reviewed commit, and the build log is public |

## Business context

> WebShop Pro is a fictional online retailer founded in 2025. The company, its processes and all of its data are simulated. 
> It sells about 230 products in six categories to seven Central-European countries, in HUF and EUR. Its data lives in six systems: the shop database, a payment provider, an ERP, ad platforms, web analytics and ECB exchange rates.
> Every team used its own spreadsheet, so "orders last month" had three different answers.

This project builds the company's warehouse: one place where metrics are defined once and
reconcile across systems. The marts layer answers four groups of questions:
- **Management & finance:** net revenue, gross margin, payment reconciliation
- **Marketing:** customer acquisition cost, ROAS, conversion by channel
- **Operations:** stock on hand, stockouts, supplier lead times
- **CRM:** customer segments, retention, repeat purchases

## How it is built

> First the raw exports of the six source systems are loaded into a PostgreSQL warehouse and profiled, because a model can only be designed well once the real data and its defects are known. 
> The staging layer then gives every raw table clean names and correct types without dropping anything, so it stays a stable, one-to-one base for everything above it.
> The intermediate (silver) layer does the real cleaning: deduplication, standardisation, currency conversion and quarantining of bad rows, because these steps need business rules and reference data.
> The marts (gold) layer turns the result into a dimensional model - dimensions, facts and team marts - that the business can trust, without personal data.
> Finally, tests, documentation, orchestration and CI make the whole pipeline run every day and stop bad data before it reaches a report.

```mermaid
flowchart LR
    SRC[6 source systems] --> RAW[(raw)] --> STG[(staging)] --> INT[(intermediate)] --> MRT[(marts)] --> BI[Reports]
```

## What this project shows

| Phase | Skill | Where to find it | Status |
|---|---|---|---|
| Analyse | Report inventory | [`models/exposures.yml`](dbt/webshop_analytics/models/exposures.yml) - 4 consumer groups | done |
| Analyse | Standardized KPI definitions | [`models/docs/kpi_definitions.md`](dbt/webshop_analytics/models/docs/kpi_definitions.md) | done |
| Analyse | Data profiling | site tab "3 Profiling" | done |
| Analyse | Source-to-target mapping | [`models/docs/source_to_target_mapping.md`](dbt/webshop_analytics/models/docs/source_to_target_mapping.md) | done |
| Build | API ingestion with Python | [`api_ingestion/ecb_rates.py`](api_ingestion/ecb_rates.py) | done |
| Build | Silver and gold layers with dbt | [`models/intermediate`](dbt/webshop_analytics/models/intermediate), [`models/marts`](dbt/webshop_analytics/models/marts) | done |
| Build | Dimensional model (Kimball, conformed dimensions, bus matrix) | `models/marts`, site tab "7 Marts" | done |
| Quality | Data quality with dbt data tests | `*.yml` files, [`tests/`](dbt/webshop_analytics/tests) (86 tests) | done |
| Document | Business logic documentation | [`models/docs/business_rules.md`](dbt/webshop_analytics/models/docs/business_rules.md), shown in the dbt docs | done |
| Document | Data dictionary | column descriptions for all 538 columns, also as database comments | done |
| Document | Data lineage | [dbt docs site](https://mankadata.github.io/webshop-analytics-platform/dbt-docs/) | done |
| Govern | Governance: owners, layers, PII | `meta` and `tags`, test `assert_no_pii_in_marts` | done |
| Automate | CI with GitHub Actions | [`.github/workflows/pages.yml`](.github/workflows/pages.yml) - builds, tests and publishes on every push | first version |

## Progress

| Step | Topic | Status |
|---|---|---|
| 1 | Setup: warehouse and dbt project | done |
| 2 | Data sources: raw data and source declarations | done |
| 3 | Data profiling: what the raw data looks like | done |
| 4 | Staging models | done |
| 5 | Intermediate: cleaning, deduplication, reconciliation | done |
| 6 | Own Python ingestion from the ECB API | done |
| 7 | Marts: dimensions, facts, business marts | done |
| 8 | Data quality tests: schema and custom tests | done |
| 9 | Incremental models, snapshots, macros | planned |
| 10 | Documentation, tags and data governance | done |
| 11 | Orchestration (Airflow) and CI (GitHub Actions) | planned |
| 12 | Dashboards and reports | absolutely not! I love dashboards, but this project is big enough without them. Sorry, not sorry. |

> [!NOTE]
> **To be continued... in January** 
> My free GitHub Codespaces hours ran out in December, so the cloud computer that runs the
> database is on a break until the new month.<br>
> **Next up:** step 9 (incremental models, snapshots, macros and performance tuning),
> then step 11 (Airflow and a bigger CI pipeline).

## Acknowledgements

- **Data:** all data is synthetic. It is generated by a deterministic Python simulator
  (`ingestion/`), so there are no real customers or transactions. The simulator plays the
  role of the data engineering team.
- **AI-assisted development:** this project is built with Claude as a pair
  programmer. This is the way I also work at my work. Claude helps me, reviews my SQL, dbt
  models, YAML and documentation, and suggests what I could improve, always with a source,
  so I can check the recommendation myself.
  It speeds up my learning and brings in perspectives I would not have thought of.
  **The control stays in my hands:** I set the scope and the business rules, carry out every
  step myself, check every result against the data and commit each step. This is how I make
  sure the work is really accurate, because in the end I am the one responsible for all of
  it. 

## License

You are welcome to read this code. Please do not copy, redistribute or reuse substantial parts of it without permission. The code is provided
"as is", without warranty of any kind, and I accept no liability for its use.

© mankadata <br>
**Mariann M.** · [LinkedIn](https://www.linkedin.com/in/mmariann/) <br>
Budapest, Hungary
