-- Profiling 03: payment provider
-- Webhooks arrive as one nested JSON document per event. Before any staging model
-- exists, the values are read straight from the jsonb column.


-- 1. Structure: which keys does one webhook contain?
select jsonb_object_keys(payload) as top_level_key, count(*) as events
from raw_payments.events
group by 1
order by 1;

select jsonb_object_keys(payload #> '{data,object}') as object_key, count(*) as events
from raw_payments.events
group by 1
order by 1;


-- 2. Event types: successful charges, failed payments and refunds
select payload ->> 'type' as event_type, count(*) as events
from raw_payments.events
group by 1
order by events desc;


-- 3. Timestamps in epoch seconds and amounts in cents
select
    min(to_timestamp((payload ->> 'created')::bigint))  as first_event_utc,
    max(to_timestamp((payload ->> 'created')::bigint))  as last_event_utc,
    min((payload #>> '{data,object,amount}')::int)      as min_amount_cents,
    max((payload #>> '{data,object,amount}')::int)      as max_amount_cents
from raw_payments.events;

select upper(payload #>> '{data,object,currency}') as currency, count(*) as events
from raw_payments.events
group by 1
order by events desc;


-- 4. Retries: the same webhook id delivered more than once
select
    count(*)                                   as rows,
    count(distinct payload ->> 'id')           as distinct_events,
    count(*) - count(distinct payload ->> 'id') as duplicate_rows
from raw_payments.events;


-- 5. Test transactions mixed with real ones (livemode = false)
select payload ->> 'livemode' as livemode, count(*) as events
from raw_payments.events
group by 1;


-- 6. Orphan payments: order references that do not exist in the shop
select count(*) as events_without_shop_order
from raw_payments.events as e
where not exists (
    select 1
    from raw_shop.orders as o
    where 'WS-' || o.order_id = e.payload #>> '{data,object,order_reference}'
);
