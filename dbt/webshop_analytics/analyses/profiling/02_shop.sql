-- Profiling 02: shop database
-- Customers, products, orders and order lines: grain, placeholders, formats,
-- duplicates, impossible values and the renamed phone column.


-- 1. Grain of the customer export: one row per change, not one row per customer
select
    count(*)                                        as rows,
    count(distinct customer_id)                     as customers,
    round(count(*)::numeric / count(distinct customer_id), 2) as rows_per_customer
from raw_shop.customers;


-- 2. Completeness of the phone number: real nulls, empty strings and placeholders
--    (the column was renamed in March 2026, so both columns are checked)
select
    count(*)                                                              as rows,
    count(*) filter (where coalesce(phone, phone_number) is null)        as null_values,
    count(*) filter (where trim(coalesce(phone, phone_number)) = '')     as empty_strings,
    count(*) filter (where lower(trim(coalesce(phone, phone_number)))
                           in ('n/a', '-', 'nincs', '0'))                as placeholders
from raw_shop.customers;


-- 3. Formats of the phone number: every digit becomes 9, so only the shape remains
select
    regexp_replace(coalesce(phone, phone_number), '[0-9]', '9', 'g') as phone_shape,
    count(*)                                                          as rows
from raw_shop.customers
where coalesce(phone, phone_number) is not null
group by 1
order by rows desc
limit 15;


-- 4. E-mail addresses: casing, spaces around the value, and invalid addresses
select
    count(*) filter (where email <> lower(email))                  as with_upper_case,
    count(*) filter (where email <> trim(email))                   as with_spaces,
    count(*) filter (where trim(email) !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$') as invalid_format
from raw_shop.customers
where email is not null;


-- 5. Fuzzy duplicates: the same e-mail, once cleaned, behind different customer ids
select
    count(*)                 as emails_with_several_accounts,
    sum(accounts)            as accounts_involved
from (
    select lower(trim(email)) as email_clean, count(distinct customer_id) as accounts
    from raw_shop.customers
    where email is not null
    group by 1
    having count(distinct customer_id) > 1
) as duplicates;


-- 6. Country spellings: the same country written in many ways
select country, count(distinct customer_id) as customers
from raw_shop.customers
group by country
order by customers desc;


-- 7. Schema drift: which batches use "phone" and which use "phone_number"
select
    left(_batch_id, 7)                                as batch_month,
    count(*) filter (where phone is not null)         as rows_with_phone,
    count(*) filter (where phone_number is not null)  as rows_with_phone_number
from raw_shop.customers
group by 1
order by 1;


-- 8. Grain of the order export: one row per status change, not one row per order
select status, count(*) as rows, count(distinct order_id) as orders
from raw_shop.orders
group by status
order by rows desc;

select
    count(*)                                        as rows,
    count(distinct order_id)                        as orders,
    round(count(*)::numeric / count(distinct order_id), 2) as rows_per_order
from raw_shop.orders;


-- 9. Order lines: exact duplicates, impossible values and orphan products
select
    count(*) - count(distinct order_item_id)                                    as duplicate_rows,
    count(*) filter (where quantity::numeric <= 0)                              as zero_or_negative_quantity,
    count(*) filter (where discount_pct::numeric > 100)                         as discount_over_100_pct,
    count(*) filter (where product_id not in (select product_id from raw_shop.products)) as unknown_product
from raw_shop.order_items;


-- 10. Product categories and weights: many spellings and two units
select category, count(distinct product_id) as products
from raw_shop.products
group by category
order by products desc;

select
    regexp_replace(weight, '[0-9]', '9', 'g') as weight_shape,
    count(distinct product_id)                as products
from raw_shop.products
group by 1
order by products desc;
