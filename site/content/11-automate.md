# Automate & scale

*Phase 7 · planned for January 2027*

The platform is built, tested and documented. The last phase makes it run on its own and
keeps it efficient as the data grows.

## 11 Incremental models, snapshots, macros

- **Incremental models:** the large web events table is processed incrementally instead of
  being rebuilt every day.
- **Snapshots:** history of changing records (product prices, customer data) as SCD type 2.
- **Macros:** reusable Jinja logic, for example for parsing Hungarian number formats.
- **Performance tuning:** query plans and the choice of materialization, measured before and after.

## 12 Orchestration and CI

- **Airflow:** a daily schedule with retries and alerting, running each layer in order and
  stopping on failed tests.
- **CI with GitHub Actions:** `dbt build` on every pull request. A first version already
  rebuilds and tests the whole project on every push and publishes the dbt docs.