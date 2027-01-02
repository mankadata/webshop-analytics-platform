# Overview

## The company

WebShop Pro is a fictional online retailer founded in 2025, the company, its processes and
all of its data are simulated. It sells about 230 products in six categories to seven
Central-European countries, in HUF and EUR. Its data lives in six systems: the shop database,
a payment provider, an ERP, ad platforms, web analytics and ECB exchange rates.
Every team used its own spreadsheet, so "orders last month" had three different answers.

## The goal

Build the company's data warehouse: one place where every metric is defined once, tested,
and reconciles across systems. The marts layer answers four groups of questions:

| Team | Questions |
|---|---|
| Management & finance | net revenue, gross margin (contribution margin is planned), do shop, payments and invoices agree? |
| Marketing | customer acquisition cost, return on ad spend, conversion funnel by channel |
| Operations | stock on hand, stockouts, supplier lead times |
| CRM | customer segments, retention, repeat purchases |

Dashboards and reports are out of scope. Not because I don't like them: I love dashboards,
and I have built plenty of them. This project is simply big enough without them.

## Quick review

- **Short on time?** Read [1 Requirements](#requirements) for the questions and
  [8 Marts](#marts) for the answers and the dimensional model.
- **Interested in data quality?** [4 Data profiling](#profiling), [6 Intermediate](#intermediate)
  and [9 Tests](#tests).
- **Want to see the documentation?** [Browse the dbt docs](dbt-docs/): lineage graph,
  data dictionary and business rules.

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

The data flows from top to bottom. The six systems export their data as files, and these
files are loaded unchanged into the `raw_*` schemas (a schema is a folder of tables inside
the database). In a real company, data engineers usually build this loading part. **My
focus is everything after it:** the dbt layers that turn the raw data into business tables
people can trust.

## Layers

Each layer has one job, and a table only moves to the next layer when that job is done. I use
the dbt names for the layers. In brackets you find the medallion names (bronze, silver, gold),
which lakehouse platforms use for the same idea:

| Layer | Schema | Responsibility | Materialization |
|---|---|---|---|
| Raw | `raw_<source>` | files loaded as-is, every column text, with lineage columns | tables, loaded by Python |
| Staging (bronze) | `staging` | one model per source table: rename, cast, flatten JSON, nothing dropped! | view |
| Intermediate (silver) | `intermediate` | clean, deduplicate, join, convert currencies, apply business rules | view (table where needed) |
| Marts (gold) | `marts` | dimensions, facts and reports for the business | table |

Materialization means how dbt saves a model in the database. A view is a saved query that
runs every time someone reads it, and a table holds the result itself, so it is fast to
read.

## Stack

PostgreSQL 16 in Docker, as a free stand-in for Amazon Redshift · dbt Core · Python ·
GitHub Actions · GitHub Codespaces with VS Code

## Lifecycle

Analytics engineering turns raw source data into documented data that people can trust.
The work follows a lifecycle, and the order matters. The business questions come first. The
data is analysed before it is modelled. Every transformation layer has one responsibility.
Quality, documentation and automation are built in from the start, because adding them at
the end rarely happens. This build log follows the same phases: each phase is a tab at the
top, and each step is a page inside it.



<div class="lifecycle">

<div class="phase-card">
<p class="phase-no">Phase 1</p>
<h3>Plan</h3>
<p>Find out who uses the data, which decisions they make with it, and which KPIs they need, with one agreed definition for each KPI.</p>
<ul>
<li><a href="#requirements">1 Requirements</a><em class="status done">done</em><span>report inventory, standardized KPI definitions</span></li>
</ul>
</div>

<div class="phase-card">
<p class="phase-no">Phase 2</p>
<h3>Foundation</h3>
<p>Set up an environment that can be rebuilt at any time, so every developer and every automated run gets the same result.</p>
<ul>
<li><a href="#setup">2 Setup</a><em class="status done">done</em><span>PostgreSQL (Redshift stand-in), dbt Core, schema per layer</span></li>
</ul>
</div>

<div class="phase-card">
<p class="phase-no">Phase 3</p>
<h3>Analyse</h3>
<p>Get to know each source before designing anything: its structure, its grain (what one row means), its formats and its defects.</p>
<ul>
<li><a href="#data-sources">3 Data sources</a><em class="status done">done</em><span>six systems, raw layer, source freshness, DQ catalogue</span></li>
<li><a href="#profiling">4 Data profiling</a><em class="status done">done</em><span>completeness, uniqueness, validity and consistency in SQL</span></li>
</ul>
</div>

<div class="phase-card">
<p class="phase-no">Phase 4</p>
<h3>Build</h3>
<p>Transform the data in layers, each with one job: standardise it, apply the business rules,
then model it for reporting.</p>
<ul>
<li><a href="#staging">5 Staging</a><em class="status done">done</em><span>source-conformed views, no filtering</span></li>
<li><a href="#intermediate">6 Intermediate</a><em class="status done">done</em><span>deduplication, entity resolution, FX, quarantine, reconciliation</span></li>
<li><a href="#api">7 ECB API</a><em class="status done">done</em><span>REST API ingestion in Python, idempotent loads</span></li>
<li><a href="#marts">8 Marts</a><em class="status done">done</em><span>Galaxy of star schemas, conformed dimensions, bus matrix</span></li>
</ul>
</div>

<div class="phase-card">
<p class="phase-no">Phase 5</p>
<h3>Quality</h3>
<p>Turn the business rules into automatic checks that run on every build and stop bad data
before it reaches a report.</p>
<ul>
<li><a href="#tests">9 Tests</a><em class="status done">done</em><span>generic, custom and singular tests, error vs warn</span></li>
</ul>
</div>

<div class="phase-card">
<p class="phase-no">Phase 6</p>
<h3>Document &amp; govern</h3>
<p>Make the definitions, the rules and the lineage visible to everyone, and decide who owns
the data and how personal data is handled.</p>
<ul>
<li><a href="#documentation">10 Docs &amp; governance</a><em class="status done">done</em><span>data dictionary, mapping, lineage, PII as code</span></li>
</ul>
</div>

<div class="phase-card planned">
<p class="phase-no">Phase 7</p>
<h3>Automate &amp; scale</h3>
<p>Run the platform without manual steps: process only the new data, keep history, schedule the runs and check every change automatically.</p>
<ul>
<li><a href="#automate">11 Incremental, snapshots, macros</a><em class="status planned">planned</em><span>incremental models, SCD type 2, performance tuning</span></li>
<li><a href="#automate">12 Orchestration and CI</a><em class="status planned">planned</em><span>Airflow scheduling, dbt build on every pull request</span></li>
</ul>
</div>

</div>

## Steps - Build log

Each page of this site documents one step: the goal, what I built, the decisions behind it
and how I checked the result.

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
