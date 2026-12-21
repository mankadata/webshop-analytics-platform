# webshop_analytics - dbt project

dbt project of the **WebShop Pro analytics platform**: it turns raw data from six source systems into tested, documented star schemas for four business teams.
Overview, findings and build log: https://mankadata.github.io/webshop-analytics-platform/

## Layers

| Layer | Medallion | Folder | Materialisation | Purpose |
|---|---|---|---|---|
| Staging | bronze | `models/staging/<source>/` | view | 1:1 with source tables: rename, cast, standardise. Nothing is dropped. |
| Intermediate | silver | `models/intermediate/<source>/` | view | Business logic: deduplication, customer identity, currency conversion, quarantine flags, payment reconciliation. |
| Marts | gold | `models/marts/<team>/` | table | Kimball star schemas (galaxy schema with conformed dimensions). No personal data. |

Sources: `shop` (customers, orders, order items, products, returns), `erp` (invoices, purchase orders, stock movements, suppliers), `payments`, `marketing` (ad campaigns), `web` (events), `ecb` (exchange rates).

Marts:

| Folder | Consumers | Models |
|---|---|---|
| `core` | everyone (conformed dimensions + central facts) | dim_date, dim_products, dim_suppliers, dim_customers, dim_channels, fct_orders, fct_order_items |
| `finance` | Management & Finance | fct_monthly_revenue |
| `marketing` | Marketing | fct_marketing_channel_monthly |
| `operations` | Operations | fct_stock_daily |
| `crm` | CRM | dim_customer_segments, fct_customer_cohorts |

## Project structure

```
models/
  staging/        one folder per source + _sources.yml
  intermediate/   one folder per source + _intermediate__models.yml
  marts/          core, finance, marketing, operations, crm (+ _<folder>__models.yml)
  docs/           doc blocks: shared columns, business rules, KPI catalogue, source-to-target mapping
seeds/            reference data: country codes, product categories, UTM channel mapping
tests/            singular tests (business rules)
tests/generic/    generic tests (non_negative)
macros/           generate_schema_name (clean schema names per layer)
analyses/         exploration and check queries, by layer and source
```

## Testing

- **Schema tests** in the yml files: unique / not_null keys, grain tests, accepted_values, relationships between facts and dimensions.
- **Generic test**: `non_negative` (amounts, costs, quantities).
- **Singular tests**: VAT rate per country, order lines add up to orders, payment reconciliation share, gross margin range, negative stock, delivery after order, data freshness.
- **Error vs warning**: data that would produce wrong numbers fails the build; known, explained data issues only warn.

Current result: 85 tests - 82 pass, 3 warnings, 0 errors.

## How to run

Requirements: the Postgres container from the repo root (`docker compose up -d --wait`) and the Python packages from `requirements.txt`.

```bash
cd dbt/webshop_analytics
dbt seed           # reference data
dbt build          # models + tests in dependency order
dbt docs generate  # documentation and lineage graph
```

Useful selections:

```bash
dbt build --select marts.core          # one folder
dbt run --select fct_orders+           # a model and everything downstream
dbt test --select test_type:singular   # business rule tests only
```

## Conventions

- Model names: `stg_<source>__<entity>`, `int_<source>__<entity>_<verb>`, `dim_<entity>`, `fct_<entity>`.
- Every mart states its grain in its description and has a grain test.
- Amounts are in EUR and end in `_eur`. Booleans start with `is_` / `has_`.
- SQL in lowercase, CTEs instead of subqueries, comments in English.

## Why Postgres?

PostgreSQL is a free, local stand-in for **Amazon Redshift**, whose SQL dialect is based on PostgreSQL. The same dbt project could run on Redshift with the `dbt-redshift` adapter.