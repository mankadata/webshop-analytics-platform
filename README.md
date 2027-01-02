# WebShop Pro analytics platform

> [!WARNING]
> **Work in progress!**
> This is a personal learning and pet project that I build step by step, as my time and energy allow. <br>
> I also have a dog, so this is a pet project in more than one sense, and the other pet has priority. <br>

**Build log site:** https://mankadata.github.io/webshop-analytics-platform/ <br>
**dbt docs (lineage and data dictionary):** https://mankadata.github.io/webshop-analytics-platform/dbt-docs/

> [!NOTE]
> At work we moved from an on-premises Oracle database to a modern cloud data warehouse, Amazon Redshift.<br>
> Redshift's SQL is based on PostgreSQL, so this project uses PostgreSQL as a free, local stand-in. <br>
> Almost everything I know I learned on the job, so some of my solutions may not be perfect and could be improved.
> If you find a mistake or have a suggestion, feel free to contact me on [LinkedIn](https://www.linkedin.com/in/mmariann/). I am always happy to learn.<br>
> What I bring is an enthusiastic attitude. I always try to learn something new and keep developing,
> and that is the point of this project too: to learn, and to grow my knowledge.

## Context

WebShop Pro is a fictional online retailer founded in 2025. The company, its processes and
all of its data are simulated, so please don't try to order anything. It sells about 230
products in six categories to seven Central European countries, in HUF and EUR.

Its data lives in six systems: the shop database, a payment provider, an ERP (the system for
purchasing, stock and invoicing), the ad platforms, web analytics and the ECB exchange rates.
Every team built its own spreadsheet on top of the system it knew best. So when someone asked
how many orders came in last month, they got three different answers.

This project builds the company's data warehouse: one place where every metric is defined
once, and gives the same answer in every system. The last layer, the marts, answers four
groups of questions:

- **Management & finance:** net revenue, gross margin, and whether shop, payments and
  invoices agree
- **Marketing:** customer acquisition cost, return on ad spend, conversion by channel
- **Operations:** stock on hand, stockouts, supplier lead times
- **CRM:** customer segments, retention, repeat purchases

## Approach

The data goes through the warehouse in layers, and each layer has one job.

```mermaid
flowchart LR
    SRC[6 source systems] --> RAW[(raw)] --> STG[(staging)] --> INT[(intermediate)] --> MRT[(marts)] --> BI[Reports]
```

**Raw and profiling.** First the exports of the six systems are loaded into the warehouse as
they are, and profiled with SQL. A model can only be designed well once the real data, and
its defects, are known.

**Staging.** This layer gives every raw table clean names and real data types, and it drops
nothing. So it stays a stable, one-to-one base for everything built on top of it.

**Intermediate (silver).** This is where the real cleaning happens: deduplication,
standardisation, currency conversion and the flagging of bad rows. These steps need business
rules and reference data, so they get their own layer.

**Marts (gold).** The result becomes a dimensional model (Kimball's dimensions and facts)
that the business can trust. It contains no personal data.

**Quality and automation.** Tests, documentation and CI check every change, and stop bad data
before it reaches a report. The daily schedule with Airflow comes next.

## Findings

What do the marts say about the business?

| Team | Finding |
|---|---|
| Finance | Net revenue 2.10 M EUR in 2025 and 2.17 M EUR in 2026 (to 8 Nov). Gross margin a stable ~23 %. |
| Marketing | Paid search: ROAS 7.4, CAC 133 EUR. Paid social: ROAS 4.7, CAC 226 EUR, the most expensive new customer. |
| Operations | Stockout on 0.7 % of product-days. |
| CRM | 75 % of buyers come back and bring 93 % of revenue. Retention is ~20 % after 1, 3 and 6 months. |

The full story, including a margin drop that turned out to be a data error, is on the
[build log site](https://mankadata.github.io/webshop-analytics-platform/) (step 8).

## Technologies

| Technology | Role | Why |
|---|---|---|
| **PostgreSQL 16** | data warehouse | a free, local stand-in for Amazon Redshift, whose SQL is based on PostgreSQL; it supports warehouse-style SQL (window functions, JSON, grants) |
| **Docker Compose** | runs the database (and later Airflow) | the same environment on every machine and in CI, nothing installed by hand |
| **dbt Core** | transformations, tests, documentation | the industry standard for analytics engineering: SQL models, a dependency graph, built-in tests and lineage |
| **Python** | source simulator, raw loader and ECB API ingestion | the usual language for ingestion; it reads CSV, JSON and Hungarian-encoded files, and loads real exchange rates from the ECB Data Portal API |
| **Apache Airflow** (planned) | daily orchestration | the most widely used scheduler; it will run each step in order, and stop when a test fails |
| **GitHub Actions** | CI and publishing | runs the build and all tests on every change, and publishes the build log site |
| **GitHub Codespaces + VS Code** | development environment | everything runs in the cloud, with no installs or disk space needed on my own computer |
| **Git + GitHub Pages** | version control and project site | every step is a commit, and the build log is public |

## Skills

| Phase | Skill | Where to find it | Status |
|---|---|---|---|
| Plan | Report inventory | [`models/exposures.yml`](dbt/webshop_analytics/models/exposures.yml), 4 consumer groups | done |
| Plan | Standardized KPI definitions | [`models/docs/kpi_definitions.md`](dbt/webshop_analytics/models/docs/kpi_definitions.md) | done |
| Analyse | Data profiling | [`analyses/profiling/`](dbt/webshop_analytics/analyses/profiling), site tab "4 Data profiling" | done |
| Analyse | Source-to-target mapping | [`models/docs/source_to_target_mapping.md`](dbt/webshop_analytics/models/docs/source_to_target_mapping.md) | done |
| Build | API ingestion with Python | [`api_ingestion/ecb_rates.py`](api_ingestion/ecb_rates.py) | done |
| Build | Silver and gold layers with dbt | [`models/intermediate`](dbt/webshop_analytics/models/intermediate), [`models/marts`](dbt/webshop_analytics/models/marts) | done |
| Build | Dimensional model (Kimball galaxy schema, conformed dimensions, bus matrix) | `models/marts`, site tab "8 Marts" | done |
| Quality | Data quality with dbt data tests | `*.yml` files, [`tests/`](dbt/webshop_analytics/tests) (99 tests) | done |
| Quality | Model contracts | the 8 core marts, columns and data types checked before every build | done |
| Document & govern | Business logic documentation | [`models/docs/business_rules.md`](dbt/webshop_analytics/models/docs/business_rules.md), shown in the dbt docs | done |
| Document & govern | Data dictionary | descriptions for all 547 model columns and 136 raw columns, also as database comments | done |
| Document & govern | Data lineage | [dbt docs site](https://mankadata.github.io/webshop-analytics-platform/dbt-docs/) | done |
| Document & govern | Governance: owners, groups, access, PII | `meta`, [`models/_groups.yml`](dbt/webshop_analytics/models/_groups.yml), `tags`, test `assert_no_pii_in_marts` | done |
| Document & govern | Runbook | [`models/docs/runbook.md`](dbt/webshop_analytics/models/docs/runbook.md): what to do when a load or a test fails | done |
| Automate & scale | CI with GitHub Actions | [`.github/workflows/pages.yml`](.github/workflows/pages.yml): builds, tests and publishes on every push | first version |

## Progress

| Phase | Step | Topic | Status |
|---|---|---|---|
| Plan | 1 | Requirements: report inventory and KPI definitions | done |
| Foundation | 2 | Setup: warehouse and dbt project | done |
| Analyse | 3 | Data sources: raw data and source declarations | done |
| Analyse | 4 | Data profiling: what the raw data looks like | done |
| Build | 5 | Staging models | done |
| Build | 6 | Intermediate: cleaning, deduplication, reconciliation | done |
| Build | 7 | Own Python ingestion from the ECB API | done |
| Build | 8 | Marts: dimensions, facts, business marts | done |
| Quality | 9 | Data quality tests: schema and custom tests | done |
| Document & govern | 10 | Data dictionary, lineage and data governance | done |
| Automate & scale | 11 | Incremental models, snapshots, macros | planned |
| Automate & scale | 12 | Orchestration (Airflow) and CI (GitHub Actions) | planned |
| - | 13 | Dashboards and reports | absolutely not! I love dashboards, but this project is big enough without them. Sorry, not sorry. |

## Acknowledgements

- **Data:** all data is synthetic. It is generated by a deterministic Python simulator
  (`ingestion/`), so there are no real customers or transactions. The simulator plays the
  role of the data engineering team.
- **AI-assisted development:** this project is built with Claude as a pair
  programmer. This is also how I work at my job. Claude helps me, reviews my SQL, dbt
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
