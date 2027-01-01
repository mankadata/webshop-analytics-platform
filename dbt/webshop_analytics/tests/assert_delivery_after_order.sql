-- Singular test: an order cannot be shipped before it was placed, and cannot be
-- delivered before it was shipped. Returns that arrive before the delivery are a
-- known source issue, flagged in the intermediate layer, so they are not checked here.

select
    order_id,
    ordered_at,
    shipped_at,
    delivered_at
from {{ ref('int_shop__orders_cleaned') }}
where shipped_at   < ordered_at
   or delivered_at < shipped_at