{% docs __overview__ %}
# WebShop Pro analytics platform: dbt documentation

The data warehouse of **WebShop Pro**, a (simulated) online retailer selling to seven
Central-European countries. Six source systems are turned into a tested, documented
galaxy of star schemas for four business teams.

**Build log and findings:** [mankadata.github.io/webshop-analytics-platform](https://mankadata.github.io/webshop-analytics-platform/)
· **Code:** [GitHub](https://github.com/mankadata/webshop-analytics-platform)

## How to use this site

- **Lineage graph:** the blue button at the bottom right opens the graph of the model you are
  looking at. To see the whole project, clear the `--select` field at the bottom and click
  *Update Graph*. Type `+` before or after a name (e.g. `+fct_orders`) to see everything
  upstream or downstream. The four consumer groups are the exposures at the right end.
- **Sources:** the six raw systems on the left under *Sources*, with every raw column described.
- **Data dictionary:** open any model on the left; every column has a description.
  Search (top) finds models and columns, e.g. `net_revenue_eur`.
- **Business rules** are shown in the model descriptions, e.g. how accounts become one
  person in `int_shop__customer_identity`.

## Layers

| Layer | Schema | What happens |
|---|---|---|
| Staging (bronze) | `staging` | 1:1 with the sources: rename, cast, nothing dropped |
| Intermediate (silver) | `intermediate` | cleaning, deduplication, customer identity, currency conversion, quarantine |
| Marts (gold) | `marts` | galaxy of Kimball star schemas with conformed dimensions, no personal data |

## Governance

- Every model has a **layer** and an **owner** (`meta`). Folders are the primary selectors
  (`dbt build --select marts.finance`); tags are only used for exceptions such as `pii`.
- Personal data is tagged **`pii`** (3 models, 17 columns) and never reaches the marts:
  the test `assert_no_pii_in_marts` enforces it.
- Descriptions are also stored as **database comments** (`persist_docs`).

## More documentation in the repository

- [KPI catalogue](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/kpi_definitions.md): one definition, formula and owner per KPI
- [Source-to-target mapping](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/source_to_target_mapping.md): raw column to mart column, with the rule

All data is synthetic.
{% enddocs %}