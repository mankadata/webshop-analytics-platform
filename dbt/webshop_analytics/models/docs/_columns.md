{% docs col_order_id %}
Order identifier from the shop database. In staging one order can have several
rows (one per status change); from the intermediate layer on, one row per order.
{% enddocs %}

{% docs col_loaded_at %}
Lineage column: when the row was loaded into the raw layer by the ingestion job.
Used by `dbt source freshness`.
{% enddocs %}

{% docs col_customer_id %}
Webshop account identifier. One person can have several accounts (e.g. a guest checkout
and a later registration) - see `master_customer_id`.
{% enddocs %}

{% docs col_master_customer_id %}
One identifier per real person: the lowest `customer_id` among the accounts that share the
same normalised e-mail. Use this, not `customer_id`, to count customers.
{% enddocs %}

{% docs col_customer_key %}
Key of `dim_customers` (one row per person). Facts join to customers only through this
key - the marts contain no personal data.
{% enddocs %}

{% docs col_product_id %}
Product identifier (SKU), shared by the shop, ERP and stock systems.
{% enddocs %}

{% docs col_shipping_country %}
Two-letter ISO code of the delivery country (AT, CZ, DE, HU, PL, RO, SK). It decides the VAT rate.
{% enddocs %}

{% docs col_marketing_channel %}
Channel of the first web session linked to the order: paid_search, paid_social, email,
organic_search, direct, or `not_tracked` when no web session could be linked.
{% enddocs %}

{% docs col_net_revenue_eur %}
Revenue without VAT, in EUR: ERP invoiced net amount plus credit notes (returns, negative),
converted at the exchange rate of the order date. This is the official revenue figure.
{% enddocs %}

{% docs col_gross_sales_eur %}
Revenue without VAT before returns, in EUR.
{% enddocs %}

{% docs col_returns_eur %}
Value of credit notes (returns) without VAT, in EUR. Negative number.
{% enddocs %}

{% docs col_cost_of_goods_eur %}
Cost of the sold quantity in EUR, based on `dim_products.avg_unit_cost_eur`
(see the business rule on unit cost).
{% enddocs %}

{% docs col_is_valid %}
False when the row breaks a data quality rule. Invalid rows are kept (quarantine), but the
marts use only valid rows. The reason is in `dq_issue`.
{% enddocs %}

{% docs col_dq_issue %}
Comma-separated list of the data quality rules the row breaks, or null when the row is clean.
{% enddocs %}

{% docs col_batch_id %}
Lineage column: identifier of the load batch (one batch per simulated day, e.g. `2026-11-08`;
`api-2026-11-27` for the ECB API load). Re-loading a batch replaces its rows (idempotent load).
{% enddocs %}

{% docs col_source_file %}
Lineage column: the file or API endpoint the row came from.
{% enddocs %}