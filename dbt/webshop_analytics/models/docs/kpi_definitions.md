# KPI catalogue - WebShop Pro

Every KPI has **one** definition, **one** formula and **one** source model. Reports and
dashboards read the KPI from the mart named here; they do not recalculate it.

- **Amounts** are in EUR, without VAT, converted at the exchange rate of the order day.
- **Revenue** comes from the ERP invoices, not from the shop orders - only invoiced orders count.
- **Customers** are people (`customer_key`), not webshop accounts.
- **Example values** come from the current data (2025-01-01 to 2026-11-08) and are only there
  to show the order of magnitude.

## Counting customers

The same word means different numbers, so the catalogue fixes which one is meant.

| Term | Definition | Count | Source |
|---|---|---|---|
| Registered customer | A person with at least one webshop account | 5,106 | `dim_customers` (all rows) |
| Ordering customer | A person with at least one order, cancelled included | 4,405 | `int_shop__orders_enriched` |
| **Buyer** | A person with at least one **invoiced** order | **4,385** | `dim_customers` where `order_count > 0` |
| New customer | A buyer in the month of their first invoiced order | - | `fct_orders.is_first_order` |
| Repeat buyer | A buyer with 2 or more invoiced orders | 3,276 | `dim_customers.buyer_type = 'repeat'` |

## Management & Finance

Owner: Finance team. Mart: `fct_monthly_revenue`, `fct_orders`.

| KPI | Formula | Source | Example value |
|---|---|---|---|
| Net revenue | invoiced net amount + credit notes (credit notes are negative) | `fct_monthly_revenue.net_revenue_eur` | 2,096,153 EUR (2025) |
| Gross sales | invoiced net amount, before returns | `fct_monthly_revenue.gross_sales_eur` | 2,204,255 EUR (2025) |
| Returns | credit notes, negative | `fct_monthly_revenue.returns_eur` | -108,102 EUR (2025) |
| Return rate | - returns / gross sales | `fct_monthly_revenue` | 5.4 % |
| Orders | number of invoiced orders | `fct_monthly_revenue.order_count` | 8,375 (2025) |
| Average order value (AOV) | net revenue / orders | `fct_monthly_revenue.avg_order_value_eur` | 250 EUR (2025) |
| Gross margin | net revenue - cost of goods | `fct_orders.gross_margin_eur` | - |
| Gross margin % | gross margin / net revenue | `fct_orders` | 23.5 % (2025), 23.2 % (2026) |
| Payment reconciliation rate | orders with status `matched` / paid orders | `fct_orders.reconciliation_status` | 99.4 % (test: at least 95 %) |
| Contribution margin | gross margin - shipping cost - allocated marketing spend | *planned* | - |

**Contribution margin is planned, not built.** It needs the shipping cost per order, which
no source system delivers today. Until then gross margin is the margin KPI.

## Marketing

Owner: Marketing team. Mart: `fct_marketing_channel_monthly`. Grain: month x channel.

| KPI | Formula | Source | Example value |
|---|---|---|---|
| Ad spend | spend of the ad platforms, in EUR | `spend_eur` | 155,227 EUR (all paid + email) |
| Sessions | web sessions that started from the channel | `sessions` | - |
| Conversion rate | sessions with purchase / sessions | `conversion_rate` | 3.6 % (all channels) |
| New customers | first invoiced orders attributed to the channel | `new_customers` | - |
| ROAS | net revenue / ad spend | `roas` | paid search 7.4, paid social 4.7 |
| CAC | ad spend / new customers | `cac_eur` | paid search 133 EUR, paid social 226 EUR |

- **Attribution:** an order belongs to the channel of the web session in which it was placed
  (session-level attribution, no multi-touch). Orders from the app or by phone have no web
  session: `not_tracked`.
- **Email ROAS is not comparable** to the paid channels: the newsletter costs almost nothing,
  so its ROAS (124) and CAC (8 EUR) look far better than they are. Compare email on revenue,
  not on ROAS.
- ROAS and CAC are null for channels without spend (organic, direct).
- **Paid CAC is an upper estimate:** 953 new customers are `not_tracked` (app, phone) and
  1,088 came `direct`. Some of them first saw an ad, but without a tracked web session the
  order cannot be attributed to it, so the paid channels get fewer new customers than they
  really brought.

## Operations

Owner: Operations team. Mart: `fct_stock_daily` (grain: product x day), `dim_suppliers`.

| KPI | Formula | Source | Example value |
|---|---|---|---|
| Stock on hand | running sum of the stock changes, end of day | `fct_stock_daily.stock_on_hand` | - |
| Stockout rate | product-days with `is_stockout` / all product-days | `fct_stock_daily` | 0.7 % |
| Negative stock | products with stock below zero on a day | `fct_stock_daily.is_negative_stock` | 4 products today |
| Supplier lead time | days from purchase order to first goods receipt, average | `dim_suppliers.avg_lead_time_days` | 7.8 days |

- **Stock on hand is semi-additive:** it can be summed over products, but **never over days**
  (take the last day of the period instead).
- Negative stock means sales were booked before the goods receipt. It is flagged, not hidden,
  and checked by the warning test `assert_no_negative_stock_today`.

## CRM

Owner: CRM team. Marts: `dim_customer_segments` (grain: customer), `fct_customer_cohorts`
(grain: cohort month x months since first order).

| KPI | Formula | Source | Example value |
|---|---|---|---|
| Repeat buyer share | repeat buyers / buyers | `dim_customers.buyer_type` | 75 % of buyers, 93 % of revenue |
| Customer lifetime revenue | net revenue of all invoiced orders of the person | `dim_customers.lifetime_revenue_eur` | - |
| Retention rate | active customers of the cohort / cohort customers | `fct_customer_cohorts.retention_rate` | ~20 % after 1, 3 and 6 months |
| RFM segment | recency, frequency, monetary rules (see the model description) | `dim_customer_segments.segment` | 603 champions, 734 at risk |

- **Recency is measured against the last order date in the data**, not today, so segments
  do not shift when no new data arrives.

## Rules behind the numbers

The rules are documented once, as doc blocks in `models/docs/business_rules.md`, and shown in
the dbt docs next to every model that uses them: net revenue, new customer, customer identity,
currency conversion, unit cost, order item allocation, payment reconciliation, VAT.