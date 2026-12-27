# Step 1 - Requirements: report inventory and KPI definitions

*Phase: Plan · Step 1 of 12*

## Goal

Before any table is built: know **who will use the data and what they need to measure**.
A real project starts with the people and their questions, not with the tables.

## Who uses the data - report inventory

Four consumer groups will read the warehouse, each with its own questions:

| Consumer group | Owner | Main questions | Maturity |
|---|---|---|---|
| Management & Finance | Finance team | net revenue, gross margin, returns, payment reconciliation | high |
| Marketing | Marketing team | ad spend, conversion, new customers, ROAS, CAC | medium - app and phone orders cannot be tracked |
| Operations | Operations team | stock on hand, stockouts, supplier lead times | medium |
| CRM | CRM team | customer segments, repeat buyers, retention | medium |

The inventory lives in the dbt project as
[exposures](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/exposures.yml),
so every group also appears at the end of the [lineage graph](dbt-docs/).

## What each KPI means - KPI definitions

Every KPI gets **one** definition, formula, source and owner in the
[KPI catalogue](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/kpi_definitions.md) -
24 KPIs, from net revenue to retention. Writing them down revealed two traps:

- **"Customer" means three numbers:** 5,106 registered, 4,405 ordered, 4,385 bought. Every
  KPI has to say which one it uses - otherwise marketing and finance report different numbers
  for the same question.
- **Email ROAS is 124 - and misleading.** The newsletter costs almost nothing, so it wins any
  ROAS ranking. The catalogue says: compare email on revenue, not on ROAS. And paid CAC is an
  upper estimate, because app and phone orders cannot be linked to an ad.

> **Why start with consumers and KPIs?** The model is built for questions. If the questions
> and their definitions are not agreed first, the warehouse answers the wrong ones correctly.

## Next

Setup: the warehouse and the dbt project that will answer these questions.