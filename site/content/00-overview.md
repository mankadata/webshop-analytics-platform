# Overview

## The company

WebShop Pro is an online retailer founded in 2025, selling ~230 products in six categories
to seven Central-European countries, in HUF and EUR. Its data lives in six systems: the shop
database, a payment provider, an ERP, ad platforms, web analytics and ECB exchange rates.
Every team used its own spreadsheet, so "orders last month" had three different answers.

## The goal

Build the company's data warehouse: one place where every metric is defined once, tested,
and reconciles across systems. The marts layer answers four groups of questions:

| Team | Questions |
|---|---|
| Management & finance | net revenue, gross and contribution margin, do shop, payments and invoices agree? |
| Marketing | customer acquisition cost, return on ad spend, conversion funnel by channel |
| Operations | stock on hand, stockouts, supplier lead times |
| CRM | customer segments, retention, repeat purchases |

## Architecture

```mermaid
flowchart TB
    subgraph SRC[Six source systems]
        direction LR
        S1[Shop DB] ~~~ S2[Payments] ~~~ S3[ERP] ~~~ S4[Ad platforms] ~~~ S5[Web analytics] ~~~ S6[ECB rates]
    end
    SRC --> L[(Landing files)]
    L --> WH
    subgraph WH[PostgreSQL warehouse]
        direction LR
        R[("raw_*")] --> ST[(staging)] --> IN[(intermediate)] --> MA[(marts)]
    end
    WH --> BI[Reports and this site]
```

Data flows from top to bottom. Data engineering lands the source exports in the `raw_*`
schemas; **this project's focus is everything after that** - the dbt layers that turn raw
data into trusted business tables.

## Layers

dbt naming is used, with the medallion (lakehouse) equivalent in brackets:

| Layer | Schema | Responsibility | Materialization |
|---|---|---|---|
| Raw | `raw_<source>` | files loaded as-is, every column text, with lineage columns | tables, loaded by Python |
| Staging (bronze) | `staging` | one model per source table: rename, cast, flatten JSON - nothing dropped | view |
| Intermediate (silver) | `intermediate` | clean, deduplicate, join, convert currencies, apply business rules | view (table where needed) |
| Marts (gold) | `marts` | dimensions, facts and reports for the business | table |

## Tech stack

PostgreSQL 16 in Docker · dbt Core 1.12 · Python 3 · Apache Airflow · GitHub Actions ·
GitHub Codespaces with VS Code

## Build log

Each tab of this site documents one step: the goal, what was built, the decisions behind it
and how it was verified.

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