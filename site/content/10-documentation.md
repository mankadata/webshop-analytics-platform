# Step 10 - Data dictionary, lineage and data governance

*Phase: Document & govern · Step 10 of 12*

## Goal
Make the warehouse understandable without reading the SQL. This means that every column is
described, every business rule is written once, every mart column can be traced back to its
source, and personal data is visibly kept out of the marts. The consumers, the KPI
definitions and the report inventory were agreed in step 1. This step documents what was
built on top of them.

## Why

A warehouse without documentation still works, but only the person who built it understands
how. I don't want to generalise, but in my work so far I have more often seen the
documentation missing than done. Everybody else has to guess what a column means or ask,
and the answers live in Teams meetings and in people's heads. When that person is on holiday
or leaves the company, the knowledge leaves too. The people who stay keep guessing, and keep
asking the same question: where is the documentation?

For dbt Labs, the purpose of documentation is to help the people downstream
[find and understand the data](https://docs.getdbt.com/docs/build/documentation) that is
built for them.

I believe good documentation pays off in two ways. It makes the data self-service: people can
answer their own questions about a table, without asking the person who built it. And it
makes onboarding faster: a new colleague can read how the warehouse works, instead of
learning it from a dozen conversations.

### Documentation as code

In dbt, documentation is written as code. The descriptions live in the same YAML files as the
sources, models and tests, so they are stored and versioned in git together with the code.
When a column changes, its description changes in the same commit, and a reviewer sees both
together in the same pull request.

A separate wiki page or spreadsheet gets out of date the day after it is written. A
description that sits right next to the column it describes stays accurate, because nobody
has to remember to update it somewhere else.

## Result

**[Browse the dbt docs](https://mankadata.github.io/webshop-analytics-platform/dbt-docs/)**. The dbt docs are the website that shows the
documentation, and GitHub Actions (GitHub's built-in automation) rebuilds it on every change.
Besides the data dictionary, it contains:

- the **lineage** (where the data comes from, and where it goes),
- the **code** (the SQL of every model),
- the **tests** of every model and column,
- the **business rules** (doc blocks),
- the **exposures** (which consumer group uses which mart).

Most of this documentation is not a separate document. It lives inside the code, in the files
dbt already needs, and dbt turns it into the website. This is why there is no single "data
dictionary" file on GitHub: the dictionary is the sum of the descriptions next to every
model, and the lineage is calculated from the SQL itself.

### The website

The website itself is a ready-made template from dbt, called
[dbt Docs](https://docs.getdbt.com/docs/build/view-documentation). The command
`dbt docs generate` fills it with my models, descriptions and lineage, and GitHub Actions
publishes the result here on GitHub Pages. Nothing runs on dbt's own servers. The site is
made of static files, so it needs no server of its own, and dbt's documentation lists simple
hosts for it, such as Amazon S3 or Netlify. The layout, including the three tabs in the
sidebar, comes from the template. The Group tab lists the five groups of the project: analytics engineering and the four business teams.

The project runs on dbt Core (v1), so this site is the classic dbt Docs, which dbt now
[marks as legacy](https://docs.getdbt.com/docs/build/view-documentation). I stayed on v1 for
three reasons. It is the version most teams use today, and the dbt Fundamentals course I
took was built on v1. dbt v2 is very new: it has only been officially available since
[16 September 2026](https://www.fivetran.com/press/fivetran-dbt-labs-announces-new-capabilities-to-make-enterprise-data-agent-ready-at-dbt-summit-2026).
And its support for Postgres, the database this project runs on, was not complete yet.
I plan to move the project to v2 later, when I have time for it. dbt Docs v2 and the paid
dbt Catalog read the same YAML descriptions and add more features on top, so the
documentation written here would carry over to them unchanged. What matters is the
documentation itself, and I hope it shows what I learned as clearly as a newer tool would.

### At a glance

| What | Where you read it | Where it lives on GitHub |
|---|---|---|
| Data dictionary | [dbt docs](https://mankadata.github.io/webshop-analytics-platform/dbt-docs/), and as comments in the database | the `description` lines in the YAML file next to each layer, e.g. [`_core__models.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/marts/core/_core__models.yml) for the marts and [`_sources.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/staging/_sources.yml) for the raw tables; shared texts in [`_columns.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/_columns.md) | 
| Business rules | dbt docs, in the model descriptions | [`business_rules.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/business_rules.md) |
| Source-to-target mapping | GitHub | [`source_to_target_mapping.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/source_to_target_mapping.md) | 
| Data lineage | dbt docs lineage graph, and the picture below | no file: dbt calculates it from every `ref()` and `source()` in the [models](https://github.com/mankadata/webshop-analytics-platform/tree/main/dbt/webshop_analytics/models); the consumers are in [`exposures.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/exposures.yml) |
| Governance | dbt docs, in the `meta` and `tags` of every model | owners and layers in [`dbt_project.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/dbt_project.yml), PII (personally identifiable information) tags in the YAML files, the rule in [`assert_no_pii_in_marts.sql`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/assert_no_pii_in_marts.sql) |

The report inventory and the KPI catalogue belong to step 1. The consumer groups are in
[`exposures.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/exposures.yml), and the KPIs in
[`kpi_definitions.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/kpi_definitions.md).

## Five documents

Data documentation is not one document, but five different ones, and each of them answers a
different question:

| Document | The question it answers |
|---|---|
| Data dictionary | What does this table, this column, this row mean? |
| Business rules | Why is this number calculated this way? |
| Source-to-target mapping | Which raw column does this mart column come from, and what happened to it on the way? |
| Data lineage | What is built from what, and what breaks if I change something? |
| Data governance | Who is responsible for the data, and how is personal data protected? |

The next sections go through them one by one. For each document I explain what it is, why it
is needed, how it is made (in real projects, with automation or AI, and in this project), who
reads it, and which files on GitHub hold it. The section after them shows where each one can
be found in the dbt docs.

A word about how these documents are made today. Some parts are done by machines, and some
parts still need a person. The machines are good at the mechanical work: listing columns,
copying a description from one layer to the next, checking that nothing is missing. But the
meaning of a number, and the reason behind a rule, can only come from people who know the
business.

## Dictionary

A data dictionary is the oldest and most basic kind of data documentation. It is a central
place that holds information about the data itself: what each item means, how it relates to
other data, where it comes from, how it is used, and in which format it is stored
([Wikipedia: Data dictionary](https://en.wikipedia.org/wiki/Data_dictionary)). It works like
a normal dictionary, but for a database: you look up a word, in this case a column name, and
you find its meaning.

In this project the data dictionary is the content itself: the descriptions of every table
and every column, which I wrote in the YAML files.

It is not a separate document. Every model and every column has a `description` in its YAML
file, and dbt turns these into a searchable website. So the dictionary is written in one
place and read in another. For example, the description of `paid_gross_eur` is written on
GitHub in
[`_core__models.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/marts/core/_core__models.yml),
under `fct_orders`. In the [dbt docs](https://mankadata.github.io/webshop-analytics-platform/dbt-docs/)
it appears in the column list of `fct_orders`, where the search box finds it by name.

### Why

Column names are short, and they are written by developers for developers. `paid_gross_eur`
is clear to me, but is it with or without VAT? Before or after the refund? The dictionary
answers these questions once, so that nobody has to guess, and nobody has to ask the person
who built the table.

### Making

**In real projects** the descriptions are usually written by hand, by the people who build the
models. This is also why they are so often missing: writing them is slow, and nobody sees the
benefit on the day the model is finished.

**Automation and AI** can take over a large part of the mechanical work:

- **The skeleton is automatic.** dbt-codegen, a package from dbt Labs, writes the YAML for a
  model, so it does not have to be typed by hand
  ([dbt blog: Generating dynamic docs](https://docs.getdbt.com/blog/generating-dynamic-docs-dbt)).
  It lists every column with an empty description. It does not write descriptions, it does
  not add tests, and it makes no decisions
  ([Adrienne Vermorel: dbt documentation scaffolding tools](https://adriennevermorel-astro.pages.dev/notes/dbt-documentation-scaffolding-tools/)).
- **Inheritance is automatic.** dbt-osmosis fills in column descriptions step by step through
  the layers, keeps the YAML files in order, and measures the coverage
  ([PyPI: dbt-osmosis](https://pypi.org/project/dbt-osmosis/0.3.0/)). If a column moves
  through the layers unchanged, its description does not have to be written again.
- **AI writes a first draft.** dbt's own AI assistant, dbt Copilot, uses generative AI to draft
  the documentation, which people then review and correct to their own standard
  ([dbt Labs: Introducing dbt Copilot](https://www.getdbt.com/blog/introducing-dbt-copilot)).
  A recent change: since 19 November 2026, Copilot is no longer sold or enabled for new dbt
  platform accounts, and its successor is dbt Wizard
  ([dbt docs: Copilot overview](https://docs.getdbt.com/docs/dbt-ai/copilot-overview)). All of
  these belong to the paid platform. Next to dbt Core, teams use a general AI assistant
  (such as Claude or ChatGPT): they ask it to write the `stg_orders.yml` documentation file
  from the code of `stg_orders.sql`
  ([dbt Labs: How analytics engineers can use AI](https://www.getdbt.com/blog/how-analytics-engineers-can-use-ai-in-their-everyday-workflow)).
- **A person checks.** The usual workflow is that the owner of the model approves every draft
  in a pull request, and CI fails when the coverage drops
  ([Orchestra: Automate dbt documentation with AI](https://www.getorchestra.io/blog/automate-dbt-documentation-with-ai)).

**In this project** the descriptions were drafted with AI assistance, and I reviewed,
corrected and approved every one of them, following the same workflow. I checked the
coverage myself: all 547 model columns and all 136 raw columns have a description.
dbt-codegen, dbt-osmosis and the coverage checks are not in the project yet. They are
automation tools, so they fit well into step 11.

#### Good descriptions

A description is only useful if it says more than the name. `order_id: the order id` helps
nobody. *(I have read many of these, and I have never learned anything from them.)* So every
level answers its own questions:

- **Sources** say where the data comes from and what each raw table contains. For example,
  *"Invoices and credit notes (Hungarian column names and numbers)"* for the ERP invoices.
  The raw columns explain the Hungarian names: `netto` is the *net amount, Hungarian number
  format such as 298 818 or 42,97*.
- **Models** say what the table represents, its grain (what one row stands for), who uses it
  and the important assumptions. For example, *"Calendar dimension. Grain: one row per day,
  2025-01-01 to 2026-12-31"* for `dim_date`.
- **Columns** give the business meaning, and the unit, format and valid values where they
  matter. For example, *"Amount paid by the customer (VAT included), EUR"* for
  `paid_gross_eur`.

#### Doc blocks

Some columns appear in many models, such as `customer_key`, `order_date` or
`marketing_channel`. Their description is written once, in a doc block, and every model
refers to it with `{{ doc() }}`:

```yaml
- name: marketing_channel
  description: '{{ doc("col_marketing_channel") }}'
```

So a shared column has exactly one definition, wherever it appears. This is the same idea as
a conformed dimension in step 8, applied to documentation.

A doc block is only used when the meaning really is the same everywhere. Two columns with the
same name but a different meaning get their own descriptions, because one shared text would
hide the difference.

#### In the database

Most people never open the dbt docs. They connect to the warehouse from a SQL client or a BI
tool, and that is where they need the descriptions. The `persist_docs` setting writes every
description into the database, as a table or column comment. It is
[switched off by default](https://docs.getdbt.com/reference/resource-configs/persist_docs),
and it can be switched on for single models or for the whole project.

Here it is switched on once, for the whole project, in `dbt_project.yml`. So a new model is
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

### Readers

Analysts and report developers, who need to know what a column means before they use it.
Business users, who search for a number by its name. And new colleagues, who want to learn
the warehouse without a week of meetings.

### Files

The descriptions live in the YAML file next to each layer:

- [`_sources.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/staging/_sources.yml) for the 14 raw tables,
- one `_<area>__models.yml` file in every model folder, for example
  [`_core__models.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/marts/core/_core__models.yml) for the core marts,
- [`_columns.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/_columns.md) for the 16 shared column descriptions,
- `_seeds.yml`, `_macros.yml` and `_tests.yml` for the seeds, the macros and the singular
  tests.

## Rules

A data dictionary says what a column is. A business rule says why the number is calculated
the way it is. In data management, a business rule describes how the organisation wants its
data to behave: which actions are allowed, and which limits apply to the data
([EWSolutions: Business rules](https://www.ewsolutions.com/?p=5940)). Many rules can be
written in a simple "if this, then that" form. For example: if two accounts have the same
e-mail address, then they belong to the same person.

### Why

Every number in a report hides decisions. Is a cancelled order revenue? Which exchange rate
is used, the one of the order day or the invoice day? If these decisions are not written
down, everybody makes them again, and everybody makes them a little differently. Then two
reports show two different revenues, and both are "right".

### Making

**In real projects** business rules are written by hand, and they have to be. The "why" can
only be written by the person who made the decision, or who agreed on it with the business.
**AI** can help at most with the wording. **In this project** I wrote every rule in the same
pattern: the rule itself, the reason behind it, and the models where it is applied.

```text
Rule:        accounts with the same valid, normalised e-mail belong to the same person.
             The oldest (lowest) customer_id becomes the master.
Why:         one person can register several times, which would double-count customers
             and break retention and segment metrics.
Applied in:  int_shop__customer_identity, used by dim_customers.
```

The rules are doc blocks as well, so the same text appears in the description of every model
that uses the rule.

### Readers

Analysts who want to understand a number before they present it. Auditors, who want to see
that every calculation follows an agreed rule. And developers, who must not change a rule by
accident when they change the code.

### Files

[`business_rules.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/business_rules.md)
holds all 11 rules as doc blocks, and the model descriptions in the YAML files refer to them.

### Lessons

Writing the rules down was not only documentation work. Twice it showed me something that the
code alone did not make clear:

- **Stock cannot be summed over days.** `stock_on_hand` is a daily snapshot (semi-additive,
  see step 8). The warning is now in the column description itself, where analysts see it
  before they write a `SUM`.
- **The cost rule needed a reason.** Without the fallback to the cost of the stock movements,
  23 products had zero cost, and the margin looked 27.4 % instead of 23.2 %. The business rule
  now says so, next to every model that uses it.

## Mapping

A source-to-target mapping documents how the fields of a source system correspond to the
fields of a target system, such as a data warehouse. It shows which data moves, how it is
transformed, and how it will be used
([Alteryx: What is source-to-target mapping?](https://smartling.alteryx.com/glossary/source-to-target-mapping)).
It is a bit like a travel diary of one column. It starts at the raw export, stops at every
layer, and notes what happened to the column at each stop.

Mapping and lineage sound similar, but they are different. The lineage shows which table is
built from which table. The mapping goes one level deeper: it follows a single column, and it
says which rule changed it on the way.

### Why

When someone asks "where does this number come from?", the mapping gives the answer in one
table, without reading the SQL of four models. It is also the first thing an auditor asks
for, and the first thing I would read when I join a new team.

### Making

**In real projects** the mapping is still mostly written by hand, often in a spreadsheet.
**With automation**, column-level lineage can show a large part of it: the paid dbt Catalog
and dbt v2 draw it automatically, and the mapping can be read from there. **In this
project** it is written by hand, because the dbt docs of dbt Core draw the lineage between
models, and not between single columns. So for the most important columns, the mapping is
the column-level lineage:

| Raw source | Staging | Intermediate | Mart | Transformation rule |
|---|---|---|---|---|
| `raw_shop.orders.ordered_at` | `ordered_at_local` | `ordered_at` | `fct_orders.ordered_at` | Budapest local time to UTC |
| `raw_shop.orders.customer_id` | `customer_id` | `int_shop__customer_identity.master_customer_id` | `fct_orders.customer_key` | account to person: same normalised e-mail = same person |
| `raw_erp.invoices.netto` | `net_amount_raw` | `net_amount` | `fct_orders.invoiced_net_eur` | Hungarian number text ('298 818', '42,97') to numeric, then to EUR |

The full mapping covers five entities: orders, order items, customers, products and
payments.

### Readers

Auditors, new colleagues, and business users who want to trace a number back to its source.

### Files

[`source_to_target_mapping.md`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/source_to_target_mapping.md)
in the `models/docs/` folder.

## Lineage

Data lineage is the path of the data from its source to the place where it is used: where it
comes from, how it is transformed, and where it ends up
([dbt Labs: Understanding data lineage](https://www.getdbt.com/discover/understanding-data-lineage)).
Think of it as a family tree: every table has parents, the tables it is built from, and
children, the tables that are built from it.

### Why

Lineage is useful in two directions.

**Looking downstream**, it shows what a change will affect. Before I change
`int_shop__orders_cleaned`, I can see every mart and every team that depends on it.

**Looking upstream**, it shows where a wrong number came from, and this makes the search for
the cause much shorter.

### Making

**In real projects** with dbt, the lineage is fully automatic. **Nobody draws it by hand.**
Every model reads its inputs with `source()` or `ref()`, so dbt knows exactly which model
depends on which, and it draws the full graph, from the raw tables to the marts. **In this
project** it works the same way. The only part I wrote myself are the exposures: the four
consumer groups of step 1, which appear at the end of the graph. An
[exposure](https://docs.getdbt.com/docs/build/exposures) describes a downstream use of the
project, such as a dashboard or an application.

The picture below is the lineage of one consumer group, the marketing team, taken from the
dbt docs. Green boxes are the raw sources, blue boxes are the models and seeds, and the red
box on the right is the exposure. Read it from left to right: it shows everything the
marketing report needs, from the raw exports through staging and intermediate to the two
marts it reads, `fct_marketing_channel_monthly` and `fct_orders`.

![Lineage of the marketing exposure in the dbt docs](assets/lineage-marketing.png)

Because every exposure lists the marts it reads,
`dbt build --select +exposure:marketing_performance` rebuilds and tests everything the
marketing team needs, and nothing else.

### Readers

Developers, before they change anything. And the teams themselves, who can see which of their
reports a change would affect.

### Files

There is no lineage file. dbt calculates it from every `ref()` and `source()` in the
[models](https://github.com/mankadata/webshop-analytics-platform/tree/main/dbt/webshop_analytics/models).
The consumers at the end of the graph are declared in
[`exposures.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/exposures.yml).

## Governance

DAMA, the international association for data management, defines data governance like this:

> "The exercise of authority, control and shared decision making (planning, monitoring and
> enforcement) over the management of data assets."
>
> (DAMA Dictionary of Data Management, quoted in
> [Perficient: Data governance vs. data management](https://blogs.perficient.com/2012/06/12/data-governance-vs-data-management))

In simple words: somebody is responsible for each piece of data, there are agreed rules for
it, and someone checks that the rules are followed. It is a bit like the house rules of a
shared flat. Everybody knows who is responsible for what, and the rules only work if
somebody actually checks them.

### Why

Without governance, nobody feels responsible when a number is wrong, and personal data ends up
in places where it should never be. Under GDPR, this is not only a quality problem, but also a
legal one.

### Making

In this project governance has three parts, and each one is written in the code, and not in
a separate policy document.

**Ownership.** Every model carries its layer and its owner in `meta`. The core marts belong to
analytics engineering, and the team folders belong to finance, marketing, operations and CRM.
dbt shows these [`meta` values](https://docs.getdbt.com/reference/resource-configs/meta) in
the generated docs.

**Personal data.** Every column with personal data (names, e-mail addresses, phone numbers,
birth dates) is tagged `pii`: 17 columns in 3 models, all in staging and intermediate. The
marts do not contain any of them.

**Policy as code.** A rule that is only written down is a promise. The test
`assert_no_pii_in_marts` turns it into enforcement. It reads the project graph and fails the
build if a column tagged `pii` ever reaches a mart. Then the data never reaches a report,
because the website and the docs are only published after a successful build.

**Automation** can take over a part of this in real projects too:

- **The `pii` tags can be inherited.** According to the dbt-osmosis documentation,
  inheritance can carry tags as well as descriptions, so PII, GDPR and other compliance tags
  move down the layers automatically
  ([dbt-osmosis: Inheritance](https://z3z1ma.github.io/dbt-osmosis/docs/tutorial-yaml/inheritance)).
- **A package checks the coverage.** dbt_project_evaluator raises a warning during
  `dbt build` or `dbt test` when the documentation coverage is below 100 %, and the
  threshold can be changed
  ([dbt_project_evaluator: Documentation rules](https://dbt-labs.github.io/dbt-project-evaluator/0.8/rules/documentation)).
- **The rule is enforced by a test**, which in this project is my own
  `assert_no_pii_in_marts`.

### Readers

Data owners, who need to know what they are responsible for. The data protection officer, who
needs to know where personal data lives. And developers, who must not move personal data into
the marts by mistake.

### Files

- [`dbt_project.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/dbt_project.yml): the layers and the owners in `meta`,
- the `tags: [pii]` lines in the YAML files of the staging and intermediate models,
- [`assert_no_pii_in_marts.sql`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/assert_no_pii_in_marts.sql): the test that enforces the rule.
- [`_groups.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/_groups.yml): the five groups and their owners,

### Retention

A retention rule says how long each kind of data is kept, and what happens to it
afterwards. Two laws pull in different directions here. The storage limitation principle of
GDPR says that personal data may be kept in a form that identifies people only as long as
the purpose needs it
([ICO: Storage limitation](https://ico.org.uk/for-organisations/guide-to-data-protection/guide-to-the-general-data-protection-regulation-gdpr/principles/storage-limitation/)).
The Hungarian Accounting Act says the opposite for the books: accounting records and the
documents behind them, such as invoices, must be kept for at least 8 years
([Accace: Record archiving in Hungary](https://accace.com/record-archiving-in-hungary)).
So the rule is different for each kind of data:

| Data | Kept for | Why |
|---|---|---|
| Landing files | 14 days (`prune`, default `--keep-days 14`) | the raw layer holds the same data; the files are only needed for a replay |
| Personal data (raw, staging, intermediate) | as long as the customer account is active, then anonymised | GDPR storage limitation |
| Invoices and credit notes (ERP) | at least 8 years | Accounting Act, section 169 |
| Marts | as long as they are useful | no names, contacts or birth dates; once a customer is anonymised upstream, the key no longer points to a person |

The periods are decided by the data protection officer and the finance team, and the data
team implements them. In this project the landing rule is already implemented. The
anonymisation of personal data is not yet: it would be a scheduled job, and it belongs to
step 12.

### Always current

The dbt docs on this site are generated by GitHub Actions on every push, from a freshly built
database. So the documentation can never be older than the code. And if a test fails,
nothing is published at all.

## In the dbt docs

The [dbt docs](https://mankadata.github.io/webshop-analytics-platform/dbt-docs/) show four of the five documents. The start page, **Overview**,
gives a short guide to the site. The menu on the left has three groups: **Sources** (the raw
tables), **Exposures** (the consumer groups) and **Projects** (the models, seeds and tests of
the project). This is where to find each document:

**Data dictionary.** Open a model in the menu on the left, under **Projects**, for example
`webshop_analytics > models > marts > core > fct_orders`. The **Description** part describes the table, and the
**Columns** part lists every column with its type, its description and its tests. The
description is cut at the end of the row, and the **›** arrow at the end of the row opens the
full text. The raw tables are in the menu under **Sources**. The search box at the top finds
any model or column by its name.

**Business rules.** They appear inside the **Description** of the models that use them, as
the *Rule*, *Why* and *Applied in* lines. The `fct_orders` page is a good example.

**Data lineage.** The blue round button at the bottom right opens the lineage graph of the
page you are on. The whole project has more than 60 objects, so the complete graph is too
dense to read as one picture, but it can be explored step by step:

- clear the `--select` field at the bottom and click *Update Graph* to see everything,
- or type a selection such as `+exposure:crm_customer_analysis` to see one consumer group,
  or `+fct_orders` to see everything a single mart is built from.

On every model page, **Depends On** lists the models it is built from, and **Referenced By**
lists the models and exposures that are built on it. The consumer groups themselves are in
the menu under **Exposures**.

**Governance.** The **Details** part at the top of every model page shows its **LAYER**, its
**OWNER** and its **TAGS**. A staging model with personal data shows the `pii` tag there.
*(There is a second OWNER field in the same box: that one comes from the database, and shows
the database user who created the table.)* The test that enforces the rule is in the menu
under **Projects**, in the `tests` folder, as `assert_no_pii_in_marts`.

**Source-to-target mapping.** This one is not in the dbt docs. It lives only on GitHub. In
the dbt docs, the **Code** part of each model shows the SQL, where each step of the path can
be followed model by model.

## Documents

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

### READMEs

The project has two README files as well. A README is the front door of a project: it
describes the project itself, not the data.

- The [main README](https://github.com/mankadata/webshop-analytics-platform/blob/main/README.md)
  explains what the portfolio is, what it shows, and how far it has got.
- The [dbt project README](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/README.md)
  is the technical one: the structure of the project, the naming conventions, the tests, and
  the commands to run it.

The dbt docs are the searchable reference for every table and column. These files are the
explanations around them: what the numbers mean for the business, and why they are
calculated the way they are.

The SQL queries of the profiling and exploration steps are kept on GitHub as well, in the
`analyses/` folder. They are hidden from the dbt docs on purpose, so the docs show only what
is actually built.


## Beyond the five

The five documents above are the core. A real team usually adds a few more, and each of them
becomes necessary at a different moment:

| Document | What it is | When it is needed | Who owns it |
|---|---|---|---|---|
| Business glossary | the shared meaning of business words such as "customer" or "net revenue", in plain language (in this project, the KPI catalogue plays this role) | as soon as two teams use the same word | the business teams, with the data team |  
| ERD | a diagram of the tables, their keys and how they are connected | when the model is designed, and for every new colleague | the analytics engineer | 
| Model contracts | a guarantee that a mart always has the same columns and data types | when a tool such as Power BI depends on a mart | the analytics engineer, agreed with the consumers |
| Access and groups | rules for which models other teams may build on | when several teams work in one project | the analytics engineering lead | 
| Runbook | step-by-step instructions for when a load or a test fails | once the pipeline runs on a schedule | whoever is on call |
| CHANGELOG | a list of what changed, and when | once other people rely on the data | whoever merges the change | 
| Retention rule | how long each kind of data is kept | from the first day personal data is stored | the data protection officer and finance | 

**Model contracts** are the difference between a test and a promise. A test checks the rows
after the model is built. A contract checks the shape of the model before it is built:
dbt compares the columns and data types of the query with the ones declared in the YAML,
and stops the build if they differ
([dbt docs: Model contracts](https://docs.getdbt.com/docs/mesh/govern/model-contracts)).
So a renamed column can never silently break a Power BI report.
In this project all 8 core marts have an enforced contract, with a data type for every one of their 108 columns.

**Access and groups** work like rooms with doors. A group is a named set of models with an
owner, and a model's access level says who may reference it: `private` (only its own
group), `protected` (the whole project, the default) or `public`
([dbt docs: Model access](https://docs.getdbt.com/docs/mesh/govern/model-access)).
Then a marketing model can no longer build on a finance model that was never meant to be
shared. In this project the staging models are private to the analytics engineering group, 
the intermediate models are protected, because the team marts build on them, and all marts are public.


## Learn more

- [dbt docs: About documentation](https://docs.getdbt.com/docs/build/documentation)
- [dbt docs: View documentation](https://docs.getdbt.com/docs/build/view-documentation)
- [dbt docs: description property](https://docs.getdbt.com/reference/resource-properties/description)
- [dbt docs: doc function](https://docs.getdbt.com/reference/dbt-jinja-functions/doc)
- [dbt docs: persist_docs](https://docs.getdbt.com/reference/resource-configs/persist_docs)
- [dbt docs: How we style our dbt projects](https://docs.getdbt.com/best-practices/how-we-style/0-how-we-style-our-dbt-projects)
- [dbt docs: Add exposures to your DAG](https://docs.getdbt.com/docs/build/exposures)
- [dbt docs: meta](https://docs.getdbt.com/reference/resource-configs/meta)
- [dbt Labs: Understanding data lineage](https://www.getdbt.com/discover/understanding-data-lineage)
- [dbt Labs: What is data lineage, and why do you need it?](https://www.getdbt.com/blog/what-is-data-lineage)
- [dbt Labs: How analytics engineers can use AI in their everyday workflow](https://www.getdbt.com/blog/how-analytics-engineers-can-use-ai-in-their-everyday-workflow)
- [dbt-codegen on GitHub](https://github.com/dbt-labs/dbt-codegen)
- [dbt-osmosis documentation](https://z3z1ma.github.io/dbt-osmosis)
- [dbt_project_evaluator: Documentation rules](https://dbt-labs.github.io/dbt-project-evaluator/0.8/rules/documentation)
- dbt Learn course: *Document your dbt project*
- DAMA International: *DAMA-DMBOK, Data Management Body of Knowledge* (2nd edition), chapter on Data Governance
- [dbt docs: Model contracts](https://docs.getdbt.com/docs/mesh/govern/model-contracts)
- [dbt docs: Model access](https://docs.getdbt.com/docs/mesh/govern/model-access)

## Next

Automate & scale (planned): incremental models, snapshots and macros, then Airflow and CI.
