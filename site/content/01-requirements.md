# Step 1 - Requirements: report inventory and KPI definitions

*Phase: Plan · Step 1 of 12*

## Goal

The Plan phase defines **what the warehouse has to deliver** before anything is built. (A data
warehouse is the central database that collects the data of every department for reporting
and analysis.) It answers who
uses the data, which decisions they make with it, and how every KPI (key performance indicator: a number that shows how well
the business is doing, such as revenue or margin) is calculated. The
result is a shared, written agreement between the business and the data team, the basis
for every model, test and report that follows.

## Report inventory

A report inventory is the list of everything the business already uses or needs: reports,
data sources, owners and the questions behind them. It is the first step of every reporting
or migration project, because it shows the current state, which areas work with which
data, how their processes run, where the same number is calculated in different ways, and
which reports are still built by hand in spreadsheets.

**Its purpose:** to know what has to be delivered, for whom, and in which order and to
make sure that nothing important is lost or built twice.

### Who uses the data

Four consumer groups will read the warehouse, each with its own questions:

| Consumer group | Owner | Main questions | Maturity |
|---|---|---|---|
| Management & Finance | Finance team | net revenue, gross margin, returns, payment reconciliation | high |
| Marketing | Marketing team | ad spend, conversion, new customers, ROAS (revenue per euro of ad spend), CAC (cost of one new customer) | medium: app and phone orders cannot be tracked |
| Operations | Operations team | stock on hand, stockouts, supplier lead times | medium |
| CRM | CRM team | customer segments, repeat buyers, retention | medium |

**The report inventory as code.** In dbt (the open-source tool that builds, tests and documents
the warehouse tables with SQL), each consumer group is an *exposure*: a declared
downstream use of the models, with an owner and a maturity level. dbt can then run and test
everything an exposure depends on (`dbt build --select +exposure:marketing_performance`),
and the [lineage graph](dbt-docs/) (the map of which table is built from which) shows each
consumer at the end, so a change to a model
immediately shows whose report it affects. The inventory lives in
[`models/exposures.yml`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/exposures.yml).

## KPI definitions

A KPI definition fixes how a metric is calculated: its formula, its grain (what one row or one number stands
for, for example one order or one day), the source it
comes from and the team that owns it. Without it, every team calculates "revenue" or
"customers" in its own way, and the same question gets several different answers, one of
the most common reasons why the business stops trusting its reports.

**Its purpose:** one agreed definition per KPI, written down once and used everywhere in
the models, in the tests and in every report.

All 24 KPIs of this project, from net revenue to retention, are in the
[KPI catalogue](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/models/docs/kpi_definitions.md).
Writing them down revealed two traps:

- **"Customer" means three numbers:** 5,106 registered, 4,405 ordered, 4,385 bought. Every
  KPI has to say which one it uses, otherwise marketing and finance report different numbers
  for the same question.
- **Email ROAS is 124 and misleading.** The newsletter costs almost nothing, so it wins any
  ROAS ranking. The catalogue says: compare email on revenue, not on ROAS. And paid CAC is an
  upper estimate, because app and phone orders cannot be linked to an ad.

> **Why start with consumers and KPIs?** The model is built for questions. If the questions
> and their definitions are not agreed first, the warehouse answers the wrong ones correctly.

## How requirements become a model

The requirements are not only a list of wishes, they decide the shape of the warehouse.
Ralph Kimball, the author of the best-known method for designing data warehouses, starts a
dimensional design from them in four steps:

1. **Select the business process**: selling, paying, stocking, marketing.
2. **Declare the grain**: what one row means, e.g. "one row per order line".
3. **Identify the dimensions**: who, what, where, when: customer, product, channel, date.
4. **Identify the facts**: the numbers: revenue, cost, quantity, spend.

Each consumer question above maps to one of these processes. "Net revenue by month and
channel" becomes a revenue fact at order grain with date and channel dimensions; the bus
matrix in step 8 shows the full mapping.

## Learn more

- Kimball Group: [The four-step dimensional design process](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/kimball-techniques/dimensional-modeling-techniques/four-4-step-design-process/)
- dbt documentation: [Add exposures to your DAG](https://docs.getdbt.com/docs/build/exposures)

## Next

Setup: the warehouse and the dbt project that will answer these questions.