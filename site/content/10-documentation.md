# Step 10 - Data dictionary, lineage and data governance

*Phase: Document & govern · Step 10 of 12*

## Goal

Make the warehouse understandable without reading the SQL: every column described, every
business rule written once, every mart column traceable to its source, and personal data
visibly kept out of the marts. The consumers and the KPI definitions were agreed in step 1;
this step documents what was built on top of them.

## Why document a warehouse

A warehouse without documentation still works, but only for the person who built it.
Everybody else has to guess what a column means, or ask, and the answers live in chat
messages and in people's heads. When that person is on holiday or leaves the company, the
knowledge leaves too. dbt Labs puts the purpose of documentation in one sentence:

> "Good documentation for your dbt models will help downstream consumers discover and
> understand the datasets you curate for them."
>
> ([dbt docs: About documentation](https://docs.getdbt.com/docs/build/documentation))

In dbt, documentation is written next to the code, in the same YAML files as the tests, and
it is reviewed and versioned in git like the code itself. A separate wiki page or spreadsheet
gets out of date the day after it is written. A description that sits next to the column it
describes is much more likely to be updated when the column changes.

## Result

**[Browse the dbt docs](dbt-docs/)**: lineage graph, searchable data dictionary and the
business rules, rebuilt by GitHub Actions on every change.

| What | Where | Size |
|---|---|---|
| Data dictionary | column descriptions in the `*.yml` files, stored as database comments too | 547 of 547 columns |
| Business logic documentation | doc blocks, shown in the model descriptions | 11 rules, 16 shared columns |
| Source-to-target mapping | [mapping](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/source_to_target_mapping.md) | 5 entities, raw column to mart column |
| Data lineage | dbt docs lineage graph, ending in the 4 consumer groups of step 1 | 43 models |
| Governance | layer and owner (`meta`), PII tags and a test | 3 PII models, 17 PII columns, 0 in the marts |

## Data dictionary

A data dictionary describes every table and every column: what it contains, in which unit,
and what one row means. In this project it is not a separate document. Every model and every
column has a `description` in its YAML file, and dbt turns these into a searchable website.

Some columns appear in many models, such as `customer_key`, `order_date` or
`marketing_channel`. Their description is written once, in a doc block, and every model
refers to it with `{{ doc() }}`:

```yaml
- name: marketing_channel
  description: '{{ doc("col_marketing_channel") }}'
```

So a shared column has exactly one definition, wherever it appears. This is the same idea as
a conformed dimension in step 8, applied to documentation.

### The descriptions are in the database too

Most people never open the dbt docs. They connect to the warehouse from a SQL client or a BI
tool, and that is where they need the descriptions. The `persist_docs` setting writes every
description into the database as a table or column comment:

> "Optionally persist resource descriptions as column and relation comments in the database.
> By default, documentation persistence is disabled, but it can be enabled for specific
> resources or groups of resources as needed."
>
> ([dbt docs: persist_docs](https://docs.getdbt.com/reference/resource-configs/persist_docs))

It is switched on once for the whole project in `dbt_project.yml`, so a new model is
documented in the database automatically:

```yaml
models:
  webshop_analytics:
    +persist_docs:
      relation: true      # table and view comments
      columns: true       # column comments
```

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

## Data lineage

Data lineage is the path of the data from its source to the place where it is used. dbt Labs
describes it like this:

> "Data lineage provides a comprehensive view of how data moves through an organization,
> tracking its journey from origin through transformation to final consumption."
>
> ([dbt Labs: Understanding data lineage](https://www.getdbt.com/discover/understanding-data-lineage))

In dbt the lineage does not have to be drawn by hand. Every model reads its inputs with
`source()` or `ref()`, so dbt knows exactly which model depends on which, and the dbt docs
draw the full graph, from the raw tables to the marts.

The graph does not stop at the marts. The four consumer groups of step 1 are declared as
**exposures**, so they appear at the end of the graph:

> "Exposures make it possible to define and describe a downstream use of your dbt project,
> such as in a dashboard, application, or data science pipeline."
>
> ([dbt docs: Add exposures to your DAG](https://docs.getdbt.com/docs/build/exposures))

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
these values in the docs:

> "The meta config sets metadata for a resource and accepts any key-value pairs. This
> metadata is compiled into the manifest.json file generated by dbt, and is visible in the
> auto-generated documentation."
>
> ([dbt docs: meta](https://docs.getdbt.com/reference/resource-configs/meta))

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
- [dbt docs: persist_docs](https://docs.getdbt.com/reference/resource-configs/persist_docs)
- [dbt docs: Add exposures to your DAG](https://docs.getdbt.com/docs/build/exposures)
- [dbt docs: meta](https://docs.getdbt.com/reference/resource-configs/meta)
- [dbt Labs: Understanding data lineage](https://www.getdbt.com/discover/understanding-data-lineage)
- [dbt Labs: What is data lineage, and why do you need it?](https://www.getdbt.com/blog/what-is-data-lineage)
- DAMA International: *DAMA-DMBOK, Data Management Body of Knowledge* (2nd edition), chapter on Data Governance

## Next

Automate & scale (planned): incremental models, snapshots and macros, then Airflow and CI.
