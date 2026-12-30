# Step 10 - Data dictionary, lineage and data governance

*Phase: Document & govern · Step 10 of 12*

## Goal

Make the warehouse understandable without reading the SQL: every column described, every
business rule written once, every mart column traceable to its source, and personal data
visibly kept out of the marts. The consumers and the KPI definitions were agreed in step 1;
this step documents what was built on top of them.

## Result

**[Browse the dbt docs](dbt-docs/)** - lineage graph, searchable data dictionary and the
business rules, rebuilt by GitHub Actions on every change.

| What | Where | Size |
|---|---|---|
| Data dictionary | column descriptions in the `*.yml` files, stored as database comments too | 538 of 538 columns |
| Business logic documentation | doc blocks, shown in the model descriptions | 11 rules, 16 shared columns |
| Source-to-target mapping | [mapping](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/source_to_target_mapping.md) | 5 entities, raw column to mart column |
| Data lineage | dbt docs lineage graph, ending in the 4 consumer groups of step 1 | 43 models |
| Governance | layer and owner (`meta`), PII tags + a test | 3 PII models, 17 PII columns, 0 in the marts |

## What writing it down revealed

- **Stock cannot be summed over days.** `stock_on_hand` is a daily snapshot (semi-additive) -
  the warning is now in the column description itself, where analysts see it.
- **The cost rule needed a "why".** Without the fallback to the stock movement cost, 23
  products had zero cost and the margin looked 27.4 % instead of 23.2 % - the business rule
  now says so, next to every model that uses it.

> **Why doc blocks?** A rule like "net revenue = ERP invoices + credit notes" is used in many
> models. Written once and referenced with `{{ doc() }}`, it has exactly one definition - the
> same idea as a conformed dimension.

> **Why also database comments?** Most people never open the dbt docs; they connect from a SQL
> client or a BI tool. With `persist_docs` the description is there too, on the table and
> every column.

> **Why a PII test?** Documentation is a promise, a test is enforcement. If a PII-tagged column
> ever reaches a mart, the build fails before the data reaches a report (policy as code).

> **Why build the docs in CI?** The docs are generated from a fresh database on every push, so
> they can never be older than the code - and a failing test stops the publication.