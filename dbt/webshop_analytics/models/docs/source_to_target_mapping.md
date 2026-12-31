# Source-to-target mapping - WebShop Pro

Where every important mart column comes from, and what happens to it on the way.
Read a row from left to right: **raw source -> staging -> intermediate -> mart**.

- **Raw** schemas (`raw_shop`, `raw_erp`, `raw_payments`, ...) hold the source exports unchanged.
- **Staging** renames and casts only, nothing is filtered (`stg_` models).
- **Intermediate** cleans, deduplicates and applies the business rules (`int_` models).
- **Marts** hold the dimensional model (`dim_` / `fct_` models).
- The ERP uses Hungarian column names; the original name is kept in the staging descriptions.
- Every column is described and searchable in the dbt docs; this mapping adds the column-level path for the most important columns.

## Orders -> `fct_orders`

| Raw source | Staging | Intermediate | Mart | Transformation rule |
|---|---|---|---|---|
| `raw_shop.orders.order_id` | `stg_shop__orders.order_id` | `int_shop__orders_cleaned.order_id` | `fct_orders.order_id` | cast to integer; status event log collapsed to one row per order |
| `raw_shop.orders.ordered_at` | `ordered_at_local` | `ordered_at` | `fct_orders.ordered_at` | Budapest local time -> UTC |
| - | - | `int_shop__orders_enriched.order_date` | `fct_orders.order_date` | calendar day in Budapest time; joins to `dim_date` |
| `raw_shop.orders.status` | `status` | `order_status` | `fct_orders.order_status` | empty -> null; highest business step reached, not the latest timestamp |
| `raw_shop.orders.customer_id` | `customer_id` | `int_shop__customer_identity.master_customer_id` | `fct_orders.customer_key` | account -> person: same normalised e-mail = same person, lowest `customer_id` is the master |
| `raw_shop.orders.shipping_country` | `shipping_country` | `shipping_country` | `fct_orders.shipping_country` | unchanged ISO code |
| `raw_web.events.payload` (UTM tags) | `stg_web__events.utm_source_raw`, `utm_medium_raw` | `int_web__sessions.channel` | `fct_orders.marketing_channel` | UTM values lower-cased, mapped with the `utm_channels` seed; no session -> `not_tracked` |
| `raw_erp.invoices.netto` | `stg_erp__invoices.net_amount_raw` | `int_erp__invoices_cleaned.net_amount` | `fct_orders.invoiced_net_eur` | Hungarian number text ('298 818', '42,97') -> numeric; sum of invoices / `units_per_eur` of the order day |
| `raw_erp.invoices.netto` (JOVAIRAS) | `net_amount_raw` | `net_amount` where `is_credit_note` | `fct_orders.credited_net_eur` | credit notes, negative, converted to EUR the same way |
| - | - | `int_shop__orders_enriched.net_revenue_eur` | `fct_orders.net_revenue_eur` | invoiced net + credit notes, EUR; null when the order has no invoice |
| `raw_erp.purchase_order_lines.egysegar` | `stg_erp__purchase_order_lines.unit_cost_raw` | `dim_products.avg_unit_cost_eur` | `fct_orders.cost_of_goods_eur` | quantity-weighted average purchase price in EUR x units kept by the customer |
| - | - | - | `fct_orders.gross_margin_eur` | net revenue - cost of goods |

## Order items -> `fct_order_items`

| Raw source | Staging | Intermediate | Mart | Transformation rule |
|---|---|---|---|---|
| `raw_shop.order_items.order_item_id` | `stg_shop__order_items.order_item_id` | `int_shop__order_items_cleaned.order_item_id` | `fct_order_items.order_item_id` | exact duplicates removed, first loaded copy kept |
| `raw_shop.order_items.product_id` | `product_id` | `product_id` | `fct_order_items.product_id` | unknown products kept and flagged (`is_valid = false`) |
| `raw_shop.order_items.quantity` | `quantity` | `quantity`, `is_valid` | `fct_order_items.quantity` | quantity <= 0 flagged as `invalid_quantity` |
| `raw_shop.order_items.unit_price`, `discount_pct` | `unit_price_local`, `discount_pct` | `net_amount_local` | used for the allocation share | quantity x unit price x (1 - discount) |
| `raw_erp.invoices.netto` | `net_amount_raw` | `int_shop__orders_enriched.invoiced_net_eur` | `fct_order_items.sales_eur` | order revenue allocated to the valid lines by their share of the order value |
| `raw_shop.returns.quantity` | `stg_shop__returns.quantity` | `int_shop__returns_cleaned.returned_quantity` | `fct_order_items.returned_quantity` | summed per order line |

## Customers -> `dim_customers`

| Raw source | Staging | Intermediate | Mart | Transformation rule |
|---|---|---|---|---|
| `raw_shop.customers.customer_id` | `stg_shop__customers.customer_id` | `int_shop__customer_identity.master_customer_id` | `dim_customers.customer_key` | one row per person; attributes from the master (oldest) account |
| `raw_shop.customers.email` | `email_raw` | `int_shop__customers_cleaned.email` | **not in the mart** | lower case, trimmed, validated; used only for the identity matching (personal data) |
| `raw_shop.customers.first_name`, `last_name`, `phone` / `phone_number`, `street`, `postal_code`, `birth_date` | `..._raw` | cleaned in `int_shop__customers_cleaned` | **not in the mart** | personal data stays in the intermediate layer (privacy by design) |
| `raw_shop.customers.country` | `country_raw` | `country_code` | `dim_customers.country_code` | many spellings ('hu', 'Hungary', 'Magyarország') -> ISO code with the `country_codes` seed |
| `raw_shop.customers.city` | `city` | `city` | `dim_customers.city` | trimmed |
| `raw_shop.customers.signup_at` | `signup_at_local` | `signup_at` | `dim_customers.signup_at` | Budapest local time -> UTC; oldest account of the person |
| - | - | `fct_orders` (invoiced orders) | `dim_customers.order_count`, `lifetime_revenue_eur`, `buyer_type` | aggregated per person; `buyer_type` = registered_only / one_time / repeat |

## Products -> `dim_products`

| Raw source | Staging | Intermediate | Mart | Transformation rule |
|---|---|---|---|---|
| `raw_shop.products.product_id` | `stg_shop__products.product_id` | `int_shop__products_cleaned.product_id` | `dim_products.product_id` | latest version per product |
| `raw_shop.products.sku` | `sku` | `sku` | `dim_products.sku` | upper case, trimmed |
| `raw_shop.products.category` | `category_raw` | `category_code`, `category_name` | `dim_products.category_code` | the 15+ category spellings are ignored; the SKU prefix is used (WSP-ELE-00137 -> ELE) |
| `raw_shop.products.weight` | `weight_raw` | `weight_g` | `dim_products.weight_g` | '350 g', '0,35 kg' -> grams |
| `raw_erp.purchase_order_lines.egysegar` + `raw_erp.stock_movements.egysegar_eur` | `unit_cost_raw`, `unit_cost_eur_raw` | `int_erp__stock_movements_cleaned.unit_cost_eur` | `dim_products.avg_unit_cost_eur`, `cost_source` | weighted purchase price in EUR; fallback to the stock movement cost for products without purchase orders |

## Payments -> `fct_orders.reconciliation_status`

| Raw source | Staging | Intermediate | Mart | Transformation rule |
|---|---|---|---|---|
| `raw_payments.events.payload` -> `id` | `stg_payments__events.event_id` | `int_payments__events_cleaned.event_id` | - | webhook retries removed, one row per event |
| `payload` -> `data.object.amount` | `amount_minor` | `amount_local` | - | minor units / 100 (HUF too) |
| `payload` -> `livemode` | `is_livemode` | `is_valid` | - | test transactions kept but excluded from every figure |
| `payload` -> `data.object.order_reference` | `order_reference` | `order_id` | - | 'WS-100001' -> 100001 |
| - | - | `int_finance__order_reconciliation.reconciliation_status` | `fct_orders.reconciliation_status` | shop total vs paid vs invoiced, tolerance 2 Ft / 5 cents -> matched, underpaid, ... |