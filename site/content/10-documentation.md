# Step 10 - Documentation and data governance

## Goal

Make the warehouse understandable without reading the SQL: every column described, every
business rule written once, every KPI defined once, and personal data visibly kept out of the
marts. Step 10 was done before step 9 because documentation is worth more early.

## Result

**[Browse the dbt docs](dbt-docs/)** - lineage graph, searchable data dictionary and the
business rules, rebuilt by GitHub Actions on every change.

| What | Where | Size |
|---|---|---|
| Data dictionary | column descriptions in the `*.yml` files, stored as database comments too | 538 of 538 columns |
| Business logic documentation | doc blocks, shown in the model descriptions | 11 rules, 16 shared columns |
| Standardized KPI definitions | [KPI catalogue](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/kpi_definitions.md) | 24 KPIs, formula, source and owner |
| Source-to-target mapping | [mapping](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/source_to_target_mapping.md) | 5 entities, raw column to mart column |
| Report inventory | exposures (end of the lineage graph) | 4 consumer groups |
| Data lineage | dbt docs lineage graph | 42 models |
| Governance | layer and owner (`meta`), PII tags + a test | 3 PII models, 17 PII columns, 0 in the marts |
## What writing it down revealed

- **"Customer" means three numbers:** 5,106 registered, 4,405 ordered, 4,385 bought. The KPI
  catalogue fixes which one each KPI uses.
- **Email ROAS is 124 - and misleading.** The newsletter costs almost nothing, so it wins any
  ROAS ranking. The catalogue says: compare email on revenue, not on ROAS.
- **Paid CAC is an upper estimate.** 953 new customers ordered by app or phone (`not_tracked`)
  and 1,088 came `direct`; some of them first saw an ad. The paid channels get fewer new
  customers than they really brought.
- **Stock cannot be summed over days.** `stock_on_hand` is a daily snapshot (semi-additive) -
  the warning is now in the column description itself.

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