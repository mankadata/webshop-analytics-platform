{% docs rule_customer_identity %}
**Rule:** accounts with the same valid, normalised e-mail belong to the same person.
The oldest (lowest) `customer_id` becomes the master, so it never changes when a new
duplicate account arrives. Accounts without a valid e-mail stay on their own.

**Why:** one person can register several times, which would double-count customers
and break retention and segment metrics.

**Applied in:** `int_shop__customer_identity`, used by `dim_customers`.
{% enddocs %}

{% docs rule_deduplication %}
**Rule:** order lines can arrive more than once in the same export. Exact duplicates are
removed by keeping one row per `order_item_id` (the earliest loaded copy, by `_loaded_at`).

**Why:** the shop export delivers order lines "at least once", so without deduplication
units and revenue would be counted twice.

**Applied in:** `int_shop__order_items_cleaned`.
{% enddocs %}

{% docs rule_currency_conversion %}
**Rule:** every amount is converted to EUR with the ECB rate of the order day
(Budapest calendar day): `amount_eur = amount_local / units_per_eur`. The ECB publishes
rates on business days only, so weekends and holidays use the rate of the last business
day before them (`is_carried_forward = true`). EUR itself has a rate of 1.0, so every
amount is joined the same way.

**Why:** orders are paid in HUF and EUR; revenue and margin can only be added up and
compared across countries in one currency.

**Applied in:** `int_ecb__fx_rates_daily` (daily rate table), used by
`int_finance__order_reconciliation`, `int_shop__orders_enriched` and `dim_products`.
{% enddocs %}

{% docs rule_quarantine %}
**Rule:** invalid rows are never deleted silently. They stay in the intermediate layer
with `is_valid = false` and a `dq_issue` text that says what is wrong (for order lines:
`invalid_quantity`, `invalid_discount`, `unknown_product`). The marts use valid rows only.

**Why:** a dropped row cannot be explained later; a flagged row can be counted, checked
and fixed at the source.

**Applied in:** the `_cleaned` intermediate models (e.g. `int_shop__order_items_cleaned`,
`int_payments__events_cleaned`); filtered in `fct_orders` and `fct_order_items`.
{% enddocs %}

{% docs rule_payment_reconciliation %}
**Rule:** every order is checked across three systems: the shop (what should be paid),
the payment provider (what was paid) and the ERP (what was invoiced). Differences within
the rounding tolerance (2 HUF or 0.05 EUR) count as equal. Each order gets one
`reconciliation_status`: `matched`, `not_paid`, `missing_document`, `invalid_order_line`,
`underpaid` or `unexplained`. Refunds and credit notes must cancel each other out
(`is_refund_matched`).

**Why:** each team used its own system, so "revenue last month" had three different
answers. Reconciliation shows where and why the systems disagree.

**Applied in:** `int_finance__order_reconciliation`, used by `int_shop__orders_enriched`;
guarded by the test `assert_reconciliation_matched_share`.
{% enddocs %}

{% docs rule_unit_cost %}
**Rule:** the unit cost of a product is the weighted average purchase cost from the ERP
purchase orders, converted to EUR with the rate of the purchase order date. Products never
bought on a purchase order (sold from the opening stock) use the unit cost recorded on the
ERP stock movements instead. `cost_source` shows which one was used.

**Why:** the first margin check showed 27.4 % in 2025 falling to 23.2 % in 2026. The cause
was data, not the business: 23 products from the opening stock had no purchase order, so
their cost was 0. With the stock movement fallback the margin is a stable ~23 %.

**Applied in:** `dim_products` (`avg_unit_cost_eur`, `cost_source`); guarded by the
warning test `assert_gross_margin_in_range` (monthly margin between 10 % and 40 %).
{% enddocs %}