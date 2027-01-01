{{ config(severity='warn') }}

-- Singular test (warning): no product ends the last day with negative stock.
-- Known cause: products sold before the goods receipt was recorded (DQ14).
-- The warning keeps the list visible for the warehouse team.

select product_id, date_day, stock_on_hand
from {{ ref('fct_stock_daily') }}
where date_day = (select max(date_day) from {{ ref('fct_stock_daily') }})
  and stock_on_hand < 0
