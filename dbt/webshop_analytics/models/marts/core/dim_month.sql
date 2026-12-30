-- Mart (gold): month dimension, one row per calendar month.
-- A shrunken rollup of dim_date (Kimball): built from dim_date itself, so every
-- year, quarter and month value is exactly the same as in the daily calendar.
-- The monthly marts join here on first_day_of_month.

select
    first_day_of_month,
    year,
    quarter,
    month,
    year_month,
    month_name,
    max(date_day)                                                   as last_day_of_month,
    cast(count(*) as integer)                                       as days_in_month
from {{ ref('dim_date') }}
group by 1, 2, 3, 4, 5, 6
