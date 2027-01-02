# Automate & scale

*Phase: Automate & scale · Steps 11 and 12 of 12 · planned for January 2027*

## Not built yet

This phase is not built yet. The platform is built, tested and documented, but I have not
had time for the last phase so far. I plan to start it in January
2027, and this page will be rewritten as the work gets done.

Today two things are still done by hand. The data is loaded when I start the load, and every
model is rebuilt from scratch on every run. This phase makes the platform run on its own, and
keeps it efficient as the data grows.

## Step 11

**Incremental models.** Today every table is rebuilt completely on every run. For most
tables this is fast enough, but the web events (about 750,000 rows) are rebuilt every day
just to add one new day. An
[incremental model](https://docs.getdbt.com/docs/build/incremental-models) only processes
the new rows. I will only switch the web events, and only after measuring the build time
before and after, because incremental models add complexity.

**Snapshots.** When a product price changes, the shop overwrites the old one. A
[snapshot](https://docs.getdbt.com/docs/build/snapshots) keeps the history, so an old order
can be compared with the price that was valid on its order day.

**Macros.** The same Hungarian number parsing is written out in several models today. One
[macro](https://docs.getdbt.com/docs/build/jinja-macros) would hold it in one place, like a
function.

**Documentation tools.** dbt-codegen, dbt-osmosis and dbt_project_evaluator, which step 10
describes, would automate the mechanical part of the documentation and check its coverage.

**Smaller items.** A date for every milestone in `fct_orders` (paid, shipped, delivered), so
lead times can be measured per order. And a performance write-up: `fct_orders` took about 22
seconds to build in a first measurement, and I want to document what helps.

## Step 12

**Airflow.** A daily schedule with three tasks: simulate the new day, load the files, then
`dbt build`. Each task starts only when the previous one succeeded, and failed tasks are
retried. Then the `assert_recent_orders` test (step 9) can become an error instead of a
warning. The anonymisation job from the retention rule of step 10 belongs here too.

**CI in two parts.** A check on every pull request, which builds and tests only what changed,
and a deploy on `main`, which publishes the site and the docs, as today.

## Later

Moving the project to dbt v2, for column-level lineage and the new dbt Docs (see step 10).

## Learn more

- [dbt docs: Configure incremental models](https://docs.getdbt.com/docs/build/incremental-models)
- [dbt docs: Add snapshots to your DAG](https://docs.getdbt.com/docs/build/snapshots)
- [dbt docs: Jinja and macros](https://docs.getdbt.com/docs/build/jinja-macros)
- [Apache Airflow documentation](https://airflow.apache.org/docs/apache-airflow/stable/index.html)
- [dbt Learn course: Incremental models](https://learn.getdbt.com/courses/incremental-models)
- [dbt Learn course: Snapshots](https://learn.getdbt.com/courses/snapshots)
