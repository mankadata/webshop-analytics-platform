# Automate & scale

*Phase: Automate & scale · Steps 11 and 12 of 12 · planned for January 2027*

## Goal

The platform is built, tested and documented, but two things are still done by hand: the
data is loaded when I start the load, and every model is rebuilt from scratch on every run.
The last phase makes the platform run on its own, and keeps it efficient as the data grows.

These two steps are planned, not built yet. This page describes what will be done and why,
so the plan can be checked against the result later.

## Step 11: Incremental models, snapshots and macros

### Incremental models

Today every table is rebuilt completely on every run. That is simple and always correct, and
for most tables it is fast enough. The largest source, web analytics with about 750,000
events, is different: rebuilding it every day means processing a whole history to add one
new day. An incremental model only processes the new rows:

> "Incremental models are built as tables in your data warehouse. [...] On subsequent runs,
> dbt transforms only the rows in your source data that you tell dbt to filter for, inserting
> them into the target table which is the table that has already been built."
>
> ([dbt docs: Configure incremental models](https://docs.getdbt.com/docs/build/incremental-models))

This is the third step of the golden rule from step 2: start with views, switch to tables
when they are too slow to query, and to incremental models when the tables are too slow to
build. dbt Labs also warns that incremental models are more complex, and should not be the
first choice:

> "Incremental models require extra configuration and are an advanced usage of dbt. We
> recommend using them when your dbt runs are becoming too slow."
>
> ([dbt docs: About incremental models](https://docs.getdbt.com/docs/build/incremental-models-overview))

So only the web events will become incremental, and only after measuring the build time
before and after. Two details need care. The model needs a `unique_key`, so a re-run updates
rows instead of adding them twice (the same idea of idempotence as in steps 3 and 7). And
the web events arrive up to a day late (DQ12), so every run has to look back a little further
than the last loaded day, or the late events would be missed.

### Snapshots

The shop sends the current state of a product, so when a price changes, the old price is
gone. A snapshot keeps the history:

> "Snapshots implement type-2 Slowly Changing Dimensions over mutable source tables. These
> Slowly Changing Dimensions (or SCDs) identify how a row in a table changes over time."
>
> ([dbt docs: Add snapshots to your DAG](https://docs.getdbt.com/docs/build/snapshots))

Type 2 means that a change does not overwrite the old row. A new row is added, and each row
gets a `valid_from` and a `valid_to` date. With a product price history, an old order can be
compared with the price that was valid on its order day, not with today's price. The
candidates are product prices and the customer attributes (address, loyalty tier), so that
a report can show a customer as they were at the time of an order.

### Macros

The ERP sends Hungarian numbers (`298 818`, `42,97`), and today the same parsing logic is
written out in several models:

```sql
cast(replace(regexp_replace(net_amount_raw, '[^0-9,-]', '', 'g'), ',', '.') as numeric(14, 2))
```

A macro writes this logic once, gives it a name, and every model calls it:

```sql
{{ parse_hungarian_number('net_amount_raw') }}
```

dbt describes macros as reusable snippets of SQL, which "are analogous to functions in most
programming languages"
([dbt docs: Jinja and macros](https://docs.getdbt.com/docs/build/jinja-macros)). If the rule
ever changes, it changes in one place. The same page also gives a fair warning: "Favor
readability over DRY-ness". So a macro is only worth it for logic that is repeated and has a
clear name, like this one, and not for every small piece of SQL.

### Two more items from earlier steps

- **A full accumulating snapshot for orders.** `fct_orders` keeps one row per order with its
  current status (step 8). Adding the date of every milestone (paid, shipped, delivered)
  would make it a full accumulating snapshot, and lead times could be measured per order.
- **A performance write-up.** In a first measurement, `fct_orders` took about 22 seconds to
  build, because it reads several layers of views on views. The plan is to measure every
  heavy model, change the materialization where it helps, and document the before and after.

## Step 12: Orchestration and CI

### Airflow

Today the daily load runs when I start it. In a real company it has to run every day without
anyone pressing a button, in the right order, and someone has to know when it fails. This is
the job of an orchestrator:

> "Apache Airflow is an open-source platform for developing, scheduling, and monitoring
> batch-oriented workflows."
>
> ([Apache Airflow documentation](https://airflow.apache.org/docs/apache-airflow/stable/index.html))

The planned daily workflow has three tasks: run the simulator for the new day, load the
landing files into the raw layer, then `dbt build`. Each task starts only when the previous
one has succeeded, and a failed task is retried automatically. Because the loaders are
idempotent, a retry can never create duplicates. When the load runs every day, the
`assert_recent_orders` test (step 9) can change from a warning to an error.

### CI with GitHub Actions

A first version already exists: on every push, GitHub Actions builds a fresh database, runs
`dbt build` with all tests, and publishes the website and the dbt docs only if everything
passes. The next version splits this into two parts:

- **A check on every pull request**, which builds and tests only the models that changed and
  everything downstream of them, before anything reaches `main`.
- **A deploy on `main`**, which publishes the site and the docs, as today.

This is the usual way of working in a team: no change goes into the main branch without a
green build, and a reviewer can see the test results next to the code change.

## Out of scope

Dashboards and reports. Absolutely not! I love dashboards, but this project is big enough
without them. The four consumer groups are documented as exposures (step 10), so the marts
are ready for any BI tool.

## Learn more

- [dbt docs: Configure incremental models](https://docs.getdbt.com/docs/build/incremental-models)
- [dbt docs: About incremental models](https://docs.getdbt.com/docs/build/incremental-models-overview)
- [dbt docs: Add snapshots to your DAG](https://docs.getdbt.com/docs/build/snapshots)
- [dbt docs: Jinja and macros](https://docs.getdbt.com/docs/build/jinja-macros)
- [dbt docs: Best practices for materializations](https://docs.getdbt.com/best-practices/materializations/1-guide-overview)
- [dbt docs: Idempotence in dbt](https://docs.getdbt.com/best-practices/idempotence)
- [Apache Airflow documentation](https://airflow.apache.org/docs/apache-airflow/stable/index.html)
- [dbt Learn course: Incremental models](https://learn.getdbt.com/courses/incremental-models)
- [dbt Learn course: Snapshots](https://learn.getdbt.com/courses/snapshots)
