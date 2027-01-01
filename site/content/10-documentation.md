# Step 10 - Data dictionary, lineage and data governance

*Phase: Document & govern · Step 10 of 12*

## Goal

Make the warehouse understandable without reading the SQL. This means that every column is described, 
every business rule is written once, every mart column can be traced back to its source, 
and personal data is visibly kept out of the marts. 
The consumers, the KPI definitions and the report inventory were agreed in step 1. 
This step documents what was built on top of them.

## Why document a warehouse
A warehouse without documentation still works, but only the person who built it understands how. 
I don't want to generalise, but in my work so far I have more often seen the documentation missing than done. 
Everybody else has to guess what a column means or ask, and the answers live in Teams meetings and in people's heads. 
When that person is on holiday or leaves the company, the knowledge leaves too. The people who stay keep guessing, and keep asking the same question: where is the documentation? 
For dbt Labs, the purpose of documentation is to help the people
downstream
[find and understand the data](https://docs.getdbt.com/docs/build/documentation) that is
built for them.

I belive, good documentation pays off in two ways. It makes the data self-service: people can answer
their own questions about a table without asking the person who built it. And it makes
onboarding faster: a new colleague can read how the warehouse works instead of learning it
from a dozen conversations.

In dbt, this is done as **documentation as code**. The descriptions are written in the same
YAML files as the sources, models and tests, so they are stored and versioned in git with
the code. When a column changes, its description changes in the same commit, and a reviewer
sees both together in the same pull request. A separate wiki page or spreadsheet gets out of
date the day after it is written; a description that sits next to the column it describes
stays accurate.

## Result

**[Browse the dbt docs](dbt-docs/)**: lineage graph, searchable data dictionary and the
business rules, rebuilt by GitHub Actions (GitHub's built-in automation) on every change.

The website itself is a ready-made template from dbt. The command `dbt docs generate` fills it with my models, 
descriptions and lineage and saves it as one HTML file, which GitHub Actions publishes here on GitHub Pages. 
Nothing runs on dbt's own servers.

The project runs on dbt Core (v1), so this site is the classic dbt Docs, which dbt now
marks as legacy. The newer dbt Docs v2 and the paid dbt Catalog read the same YAML
descriptions and add more features on top, so the documentation written here would carry
over to them unchanged. What matters is the documentation itself, and I hope it shows what I learned as clearly as a newer tool would.


| What | Where you read it | Where it lives on GitHub |
|---|---|---|
| Data dictionary | [dbt docs](dbt-docs/), and as comments in the database | the `description` lines in the YAML file next to each layer, e.g. [`_core__models.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/marts/core/_core__models.yml) for the marts and [`_sources.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/staging/_sources.yml) for the raw tables; shared texts in [`_columns.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/_columns.md) | 
| Business rules | dbt docs, in the model descriptions | [`business_rules.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/business_rules.md) |
| Source-to-target mapping | GitHub | [`source_to_target_mapping.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/source_to_target_mapping.md) | 
| Data lineage | dbt docs lineage graph, and the picture below | no file: dbt calculates it from every `ref()` and `source()` in the [models](https://github.com/mankadata/webshop-analytics-platform/tree/main/dbt/webshop_analytics/models); the consumers are in [`exposures.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/exposures.yml) |
| Governance | dbt docs, in the `meta` and `tags` of every model | owners and layers in [`dbt_project.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/dbt_project.yml), PII (personally identifiable information) tags in the YAML files, the rule in [`assert_no_pii_in_marts.sql`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/assert_no_pii_in_marts.sql) |

The report inventory and the KPI catalogue belong to step 1: the consumer groups are in
[`exposures.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/exposures.yml), the KPIs in
[`kpi_definitions.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/kpi_definitions.md).

## Data dictionary

A data dictionary describes every table and every column: what it contains, in which unit,
and what one row means. In this project it is not a separate document. Every model and every
column has a `description` in its YAML file, and dbt turns these into a searchable website.
So the dictionary is written in one place and read in another. For example, the description
of `paid_gross_eur` is written on GitHub in
[`_core__models.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/marts/core/_core__models.yml),
under `fct_orders`, and in the [dbt docs](dbt-docs/) it appears in the column list of
`fct_orders`, where the search box finds it by name.

A description is only useful if it says more than the name. `order_id: the order id` helps
nobody. So every level answers its own questions:

- **Sources** say where the data comes from and what each raw table contains, for example
  *"Invoices and credit notes (Hungarian column names and numbers)"* for the ERP invoices,
  and the raw columns explain the Hungarian names: `netto` is the *net amount, Hungarian
  number format such as 298 818 or 42,97*.
- **Models** say what the table represents, its grain (what one row stands for), who uses it
  and the important assumptions, for example *"Calendar dimension. Grain: one row per day,
  2025-01-01 to 2026-12-31"* for `dim_date`.
- **Columns** give the business meaning, and the unit, format and valid values where they
  matter, for example *"Amount paid by the customer (VAT included), EUR"* for
  `paid_gross_eur`.

Some columns appear in many models, such as `customer_key`, `order_date` or
`marketing_channel`. Their description is written once, in a doc block, and every model
refers to it with `{{ doc() }}`:

```yaml
- name: marketing_channel
  description: '{{ doc("col_marketing_channel") }}'
```

So a shared column has exactly one definition, wherever it appears. This is the same idea as
a conformed dimension in step 8, applied to documentation. A doc block is only used when the
meaning really is the same everywhere. Two columns with the same name but a different meaning
get their own descriptions, because one shared text would hide the difference.

### The descriptions are in the database too

Most people never open the dbt docs. They connect to the warehouse from a SQL client or a BI
tool, and that is where they need the descriptions. The `persist_docs` setting writes every
description into the database as a table or column comment. It is
[switched off by default](https://docs.getdbt.com/reference/resource-configs/persist_docs),
and can be switched on for single models or for the whole project.

It is switched on once for the whole project in `dbt_project.yml`, so a new model is
documented in the database automatically:

```yaml
models:
  webshop_analytics:
    +persist_docs:
      relation: true      # table and view comments
      columns: true       # column comments
```

The comments are written every time dbt creates or rebuilds a table or view, so they always
match the latest descriptions. Not every data platform supports comments in the same way,
but PostgreSQL and Amazon Redshift, the target platform of this project, both do.

## Business rules

A data dictionary says what a column is. A business rule says why the number is calculated
the way it is. Every rule in this project follows the same pattern: the rule itself, the
reason behind it, and the models where it is applied.

```text
Rule:        accounts with the same valid, normalised e-mail belong to the same person.
             The oldest (lowest) customer_id becomes the master.
Why:         one person can register several times, which would double-count customers
             and break retention and segment metrics.
Applied in:  int_shop__customer_identity, used by dim_customers.
```

The rules are doc blocks as well, so the same text appears in the description of every model
that uses the rule. The full list is in
[business_rules.md](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/business_rules.md).

### What writing it down revealed

Writing the rules down was not only documentation work. Twice it showed something that the
code alone did not make clear:

- **Stock cannot be summed over days.** `stock_on_hand` is a daily snapshot (semi-additive,
  see step 8). The warning is now in the column description itself, where analysts see it
  before they write a `SUM`.
- **The cost rule needed a reason.** Without the fallback to the cost of the stock movements,
  23 products had zero cost and the margin looked 27.4 % instead of 23.2 %. The business rule
  now says so, next to every model that uses it.

## Source-to-target mapping

A source-to-target mapping follows one column from the raw export to the mart, and says
what happens to it at each layer. It answers the questions an auditor, a new colleague or a
business user asks: where does this number come from, and what was done to it on the way?

| Raw source | Staging | Intermediate | Mart | Transformation rule |
|---|---|---|---|---|
| `raw_shop.orders.ordered_at` | `ordered_at_local` | `ordered_at` | `fct_orders.ordered_at` | Budapest local time to UTC |
| `raw_shop.orders.customer_id` | `customer_id` | `int_shop__customer_identity.master_customer_id` | `fct_orders.customer_key` | account to person: same normalised e-mail = same person |
| `raw_erp.invoices.netto` | `net_amount_raw` | `net_amount` | `fct_orders.invoiced_net_eur` | Hungarian number text ('298 818', '42,97') to numeric, then to EUR |

The [full mapping](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/source_to_target_mapping.md)
covers five entities: orders, order items, customers, products and payments. It is written
by hand, because the dbt docs of dbt Core draw the lineage between models, not between single
columns. For the most important columns, the mapping is the column-level lineage.

## The documents in the repository

Not everything fits into a column description. The longer documents live as Markdown files
in [`models/docs/`](https://github.com/mankadata/webshop-analytics-platform/tree/main/dbt/webshop_analytics/models/docs),
next to the models, so they are reviewed and versioned together with the code:

| File | What it contains | Who it is for |
|---|---|---|
| [`kpi_definitions.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/kpi_definitions.md) | the KPI catalogue of step 1: 24 KPIs, each with its formula, grain, source and owner | business users, report developers |
| [`business_rules.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/business_rules.md) | the 11 business rules, each with the rule, the reason and where it is applied | analysts, auditors, developers |
| [`source_to_target_mapping.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/source_to_target_mapping.md) | the path of the important columns from the raw export to the mart | auditors, new colleagues |
| [`_columns.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/_columns.md) | the 16 shared column descriptions used in many models | developers |
| [`overview.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/overview.md) | the start page of the dbt docs: how to use them, layers, governance | everyone who opens the dbt docs |

The project has two README files as well. A README is the front door of a project: it
describes the project itself, not the data. The
[main README](https://github.com/mankadata/webshop-analytics-platform/blob/main/README.md) explains what the portfolio is, what it shows and
how far it has got. The [dbt project README](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/README.md) is the
technical one: the structure of the project, the naming conventions, the tests, and the
commands to run it.

The dbt docs are the searchable reference for every table and column. These files are the
explanations around them: what the numbers mean for the business, and why they are
calculated the way they are. The SQL queries of the profiling and exploration steps are kept
on GitHub as well, in the `analyses/` folder, and are hidden from the dbt docs on purpose, so
the docs show only what is actually built.

## Data lineage

Data lineage is the path of the data from its source to the place where it is used: where it
comes from, how it is transformed and where it ends up
([dbt Labs: Understanding data lineage](https://www.getdbt.com/discover/understanding-data-lineage)).

In dbt the lineage does not have to be drawn by hand. Every model reads its inputs with
`source()` or `ref()`, so dbt knows exactly which model depends on which, and the dbt docs
draw the full graph, from the raw tables to the marts.

The picture below is the lineage of one consumer group, the marketing team, taken from the
dbt docs. Green boxes are the raw sources, blue boxes are the models and seeds, and the red
box on the right is the exposure. Read it from left to right: everything the marketing
report needs, from the raw exports through staging and intermediate to the two marts it
reads, `fct_marketing_channel_monthly` and `fct_orders`.

![Lineage of the marketing exposure in the dbt docs](assets/lineage-marketing.png)

The whole project has more than 60 objects, so the complete graph is too dense to read as one
picture. In the [dbt docs](dbt-docs/) it can be explored step by step: open the lineage
graph with the blue button at the bottom right, clear the `--select` field and click
*Update Graph* to see everything, or type a selection such as `+exposure:crm_customer_analysis`
to see one consumer group, or `+fct_orders` to see everything a single mart is built from.

The graph does not stop at the marts. The four consumer groups of step 1 are declared as
**exposures**, so they appear at the end of the graph. An
[exposure](https://docs.getdbt.com/docs/build/exposures) describes a downstream use of the
project, such as a dashboard or an application.

Lineage is useful in two directions. Looking downstream, it shows what a change will affect:
before changing `int_shop__orders_cleaned`, I can see every mart and every team that depends
on it. Looking upstream, it shows where a wrong number came from, which makes the search for
the cause much shorter. Because every exposure lists the marts it reads,
`dbt build --select +exposure:marketing_performance` rebuilds and tests everything the
marketing team needs, and nothing else.

## Data governance

DAMA, the international association for data management, defines data governance like this:

> "The exercise of authority, control and shared decision making (planning, monitoring and
> enforcement) over the management of data assets."
>
> (DAMA Dictionary of Data Management, quoted in
> [Perficient: Data governance vs. data management](https://blogs.perficient.com/2012/06/12/data-governance-vs-data-management))

In simple words: somebody is responsible for each piece of data, there are agreed rules for
it, and someone checks that the rules are followed. In this project governance has three
parts, and each one is written in the code, not in a separate policy document.

**Ownership.** Every model carries its layer and its owner in `meta`. The core marts belong to
analytics engineering, the team folders to finance, marketing, operations and CRM. dbt shows
these [`meta` values](https://docs.getdbt.com/reference/resource-configs/meta) in the
generated docs.

**Personal data.** Every column with personal data (names, e-mail addresses, phone numbers,
birth dates) is tagged `pii`: 17 columns in 3 models, all in staging and intermediate. The
marts do not contain any of them.

**Policy as code.** A rule that is only written down is a promise. The test
`assert_no_pii_in_marts` turns it into enforcement: it reads the project graph and fails the
build if a column tagged `pii` ever reaches a mart. The data then never reaches a report,
because the website and the docs are only published after a successful build.

### Docs that cannot get out of date

The dbt docs on this site are generated by GitHub Actions on every push, from a freshly built
database. So the documentation can never be older than the code, and if a test fails, nothing
is published at all.

## Learn more

- [dbt docs: About documentation](https://docs.getdbt.com/docs/build/documentation)
- [dbt docs: description property](https://docs.getdbt.com/reference/resource-properties/description)
- [dbt docs: doc function](https://docs.getdbt.com/reference/dbt-jinja-functions/doc)
- [dbt docs: persist_docs](https://docs.getdbt.com/reference/resource-configs/persist_docs)
- [dbt docs: How we style our dbt projects](https://docs.getdbt.com/best-practices/how-we-style/0-how-we-style-our-dbt-projects)
- [dbt docs: Add exposures to your DAG](https://docs.getdbt.com/docs/build/exposures)
- [dbt docs: meta](https://docs.getdbt.com/reference/resource-configs/meta)
- [dbt Labs: Understanding data lineage](https://www.getdbt.com/discover/understanding-data-lineage)
- [dbt Labs: What is data lineage, and why do you need it?](https://www.getdbt.com/blog/what-is-data-lineage)
- dbt Learn course: *Document your dbt project*
- DAMA International: *DAMA-DMBOK, Data Management Body of Knowledge* (2nd edition), chapter on Data Governance

## Next

Automate & scale (planned): incremental models, snapshots and macros, then Airflow and CI.
