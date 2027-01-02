-- Profiling 05: ad platforms, web analytics and ECB exchange rates


-- Ad platforms ------------------------------------------------------------------

-- 1. One report per platform and day? Count the days that are missing.
--    The newsletter only reports on the days a campaign is sent, so it is left out.
--    A report that is missing from its own daily batch arrives in a later one
--    (see the next query), so in the end no day is missing.
with reports as (
    select payload ->> 'platform' as platform, (payload ->> 'report_date')::date as report_date
    from raw_marketing.ad_reports
    where payload ->> 'platform' <> 'newsletter'
),

calendar as (
    select platform, generate_series(min(report_date), max(report_date), interval '1 day')::date as day
    from reports
    group by platform
)

select
    c.platform,
    count(*)                                          as days,
    count(*) filter (where r.report_date is null)     as days_without_report
from calendar as c
left join reports as r
    on r.platform = c.platform
   and r.report_date = c.day
group by c.platform
order by c.platform;


-- 2. Late reports: delivered in a later daily batch than the day they describe
select
    payload ->> 'platform'                                                as platform,
    count(*)                                                              as reports,
    count(*) filter (where _batch_id::date > (payload ->> 'report_date')::date) as delivered_late
from raw_marketing.ad_reports
group by 1
order by 1;


-- 3. Currencies: spend is reported in the currency of the ad account
select payload ->> 'platform' as platform, payload ->> 'account_currency' as currency, count(*) as reports
from raw_marketing.ad_reports
group by 1, 2
order by 1, 2;


-- Web analytics -----------------------------------------------------------------

-- 4. Duplicate events: the same event id delivered more than once
select
    count(*)                                        as rows,
    count(distinct payload ->> 'event_id')          as distinct_events,
    count(*) - count(distinct payload ->> 'event_id') as duplicate_rows
from raw_web.events;


-- 5. Late events: delivered in a later daily batch than the day they happened
select
    count(*) filter (where _batch_id::date > (payload ->> 'event_timestamp')::date) as delivered_late,
    count(*)                                                                         as events
from raw_web.events;


-- 6. UTM spellings: the same channel tagged under many names
select
    payload #>> '{traffic_source,source}' as utm_source,
    payload #>> '{traffic_source,medium}' as utm_medium,
    count(*)                              as events
from raw_web.events
group by 1, 2
order by events desc;


-- ECB exchange rates ------------------------------------------------------------

-- 7. Business days only: no rates at weekends
select
    to_char(date::date, 'ID Dy') as weekday,
    count(*)                     as rates
from raw_ecb.fx_rates
group by 1
order by 1;


-- 8. Currencies and the date range of the rates
select currency, count(*) as rates, min(date) as first_day, max(date) as last_day
from raw_ecb.fx_rates
group by currency
order by currency;
