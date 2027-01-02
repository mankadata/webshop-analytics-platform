# Step 5 - Staging

*Phase: Build · Step 5 of 12*

## Goal

One clean, typed view for every raw table, so that no later model ever reads `raw_*`
directly. Staging only makes **lossless** changes, which means that no information gets lost:
it renames, casts and flattens. Nothing is filtered, deduplicated or "fixed" here. Every raw
row is still visible, so the intermediate layer can decide what to do with it.

## Why

The raw tables are shaped by the source systems. Their column names, types and structures are
whatever the shop, the ERP or the payment provider decided to send. dbt Labs calls this
source-conformed data. The marts at the end of the project are business-conformed: they are
shaped by the questions people ask.

Staging is the first step on the way from one to the other. It does not change the meaning
of the data yet, only its form. After staging, every later model can work with clear names
and real data types, and nobody has to remember that `szallito_kod` means supplier code.

dbt Labs describes staging models as the
[atoms of a project](https://docs.getdbt.com/best-practices/how-we-structure/2-staging): the
small building blocks that everything else is made from.

The biggest benefit is that each transformation happens in one place only. Say a column gets
a clear English name in staging. Then no other model ever has to know the original name. And
if the source system changes a column tomorrow, I fix one staging model, and everything
downstream keeps working. This is the main idea of the
[dbt project structure guide](https://docs.getdbt.com/best-practices/how-we-structure/1-guide-overview):
modular layers, where every transformation is done in one place.

## Models

There are 14 models in `dbt/webshop_analytics/models/staging/`, one folder per source
system. All of them are views in the `staging` schema:

| Source | Models |
|---|---|
| shop | `stg_shop__customers`, `stg_shop__products`, `stg_shop__orders`, `stg_shop__order_items`, `stg_shop__returns` |
| payments | `stg_payments__events` |
| erp | `stg_erp__suppliers`, `stg_erp__purchase_orders`, `stg_erp__purchase_order_lines`, `stg_erp__stock_movements`, `stg_erp__invoices` |
| marketing | `stg_marketing__ad_campaigns` |
| web | `stg_web__events` |
| ecb | `stg_ecb__fx_rates` |

```mermaid
flowchart LR
    R[("raw_* tables<br/>all text, JSON")] --> S["staging views<br/>typed, renamed, flat"] --> I["intermediate<br/>(next step)"]
```

The folders follow the source systems, and not the departments. Tables from the same system
are delivered the same way and have the same habits. The ERP always uses Hungarian numbers,
and the payment provider always sends JSON. So it is easier to handle them together. The
folders are also selectors: `dbt build --select staging.erp` builds only the ERP models.

### One per table

Every raw table has exactly one staging model, and only staging models read from the raw
tables. dbt Labs
[makes this a rule](https://docs.getdbt.com/best-practices/how-we-structure/2-staging): a
one-to-one relationship between source tables and staging models, and the `source()`
function is used in staging only.

So every raw table has a single entry point into the project. Later models use `ref()` to
read staging models, never `source()`. This way the lineage graph shows clearly where each
piece of data enters.

It also makes checking very simple. A staging model must have exactly as many rows as its raw
table. If the two numbers are different, something went wrong.

## Naming

| Rule | Example |
|---|---|
| File name `stg_<source>__<entity>` | `stg_erp__invoices` |
| CTE (named step inside one query) pattern `source` -> `renamed` (or `flattened`, `unnested`) | every model reads like the same template |
| English column names | Hungarian ERP headers -> `supplier_code`, `invoice_date_raw` |
| Explicit casts | `cast(order_id as integer)`, `cast(shipping_fee as numeric(12, 2))` |
| `_raw` suffix = still dirty, fixed later | `email_raw`, `country_raw`, `net_amount_raw` |
| `_local` suffix = local time or original currency | `ordered_at_local`, `unit_price_local` |
| `_minor` suffix = amount in minor units (cents) | `amount_minor` |
| Lineage columns kept | `_batch_id`, `_loaded_at` |

### File names

The file name tells three things at once: the layer (`stg_`), the source system (`erp`) and
the entity (`invoices`). The double underscore is there on purpose. It
[separates the source from the entity](https://docs.getdbt.com/best-practices/how-we-structure/2-staging),
even when one of them has more than one word.

Take `stg_marketing__ad_campaigns`. Both parts contain an underscore, but it is still clear
that the source is `marketing` and the entity is `ad_campaigns`.

### Column names

The column suffixes follow the same idea: the name should tell the truth about the value.

A column called `email` suggests that it can be used as it is. A column called `email_raw`
warns the reader that it is still dirty and will be cleaned later. `_local` says that a time
is not in UTC yet, or an amount is not in EUR yet. And `_minor` says that 5285 means 52.85.

This way nobody has to open the documentation to avoid the most common mistakes. *(Which is good,
because not everybody opens the documentation.)*

### Casts

In the raw layer every column is text. Staging gives each column its real type, and it does
so explicitly, with `cast(... as integer)` or `cast(... as numeric(12, 2))`. An explicit cast
documents what the column is. And the database checks it: if a value does not fit the type,
the query fails loudly, instead of quietly returning wrong numbers.

This is exactly why some columns are not cast yet. A Hungarian number like `1 299,90` or a
date like `2025.01.01.` would make the cast fail. So these columns stay text, with a `_raw`
suffix. Turning them into real numbers and dates needs parsing rules, and rules belong in the
intermediate layer.

## Template

Here is a typical staging model:

```sql
with source as (
    select * from {{ source('shop', 'orders') }}
),

renamed as (
    select
        cast(order_id as integer)               as order_id,
        cast(customer_id as integer)            as customer_id,
        cast(ordered_at as timestamp)           as ordered_at_local,
        nullif(lower(trim(status)), '')         as status,
        upper(trim(currency))                   as currency,
        cast(shipping_fee as numeric(12, 2))    as shipping_fee_local,
        _batch_id,
        _loaded_at
    from source
)

select * from renamed
```

Every staging model follows this template, built from CTEs (common table expressions, named
steps inside one query). The first CTE only imports the source. The second one does the work.
And the last line simply selects from it. dbt Labs uses the
[same structure](https://docs.getdbt.com/best-practices/how-we-structure/2-staging) in its
guide.

Why write the steps one after the other, and not nest the queries inside each other? Because
then the logic can be read from top to bottom, like a recipe
([dbt docs: Refactoring legacy SQL to dbt](https://docs.getdbt.com/guides/refactoring-legacy-sql)).

The template has a practical benefit too. When something looks wrong, I can replace the last
line with `select * from source`, and see the data before the transformation, without
rewriting the query. And because all 14 models look the same, a reader who understands one
of them understands all of them.

## Decisions

**Nothing is filtered.** Many tutorials filter out the bad rows right here. In this project,
test payments, duplicates and impossible order lines stay in staging. Dropping them is a
business decision, so it is made and documented in intermediate.

**Messy values are kept, not guessed.** Hungarian numbers (`298 818`, `42,97`), dates
(`2025.01.01.`) and free-text countries stay as text, with a `_raw` suffix. Parsing them
needs rules, so it belongs in intermediate.

**Schema drift is absorbed here.** The shop renamed `phone` to `phone_number` on 2026-03-01.
The line `coalesce(phone_number, phone) as phone_raw` gives one column for the whole history.

**JSON is flattened here.** Payment webhooks are read with `->>` and `#>>`, and epoch seconds
become `timestamptz` with `to_timestamp()`. This is a lossless, mechanical change.

**Arrays are unnested here.** One ad report holds many campaign rows. The line
`cross join lateral jsonb_array_elements(payload -> 'rows')` gives one row per campaign per
day. This is the only model with more rows than its raw table, and that is by design.

### Why the first two matter most

If staging dropped rows or guessed values, the difference between the raw data and the clean
data would be invisible. Nobody could check later what was removed, and why. Because staging
is lossless, every decision is made in intermediate, in a named model, where it can be
documented and tested.

The schema drift fix also shows nicely why staging exists. The shop changed a column name
once, and this one line in one model is the only place in the whole project that knows about
it.

## Checks

```bash
cd dbt/webshop_analytics
dbt run --select staging        # 14 views created, PASS=14
```

I compared the row counts with the raw tables. Every staging view has exactly as many rows as
its source, except the ad campaigns model, which unnests the report arrays on purpose.

## Learn more

- [dbt docs: How we structure our dbt projects](https://docs.getdbt.com/best-practices/how-we-structure/1-guide-overview)
- [dbt docs: How we structure our dbt projects, Staging](https://docs.getdbt.com/best-practices/how-we-structure/2-staging)
- [dbt docs: How we style our SQL](https://docs.getdbt.com/best-practices/how-we-style/2-how-we-style-our-sql)
- [dbt docs: What is a CTE?](https://docs.getdbt.com/terms/cte)
- [dbt docs: Refactoring legacy SQL to dbt](https://docs.getdbt.com/guides/refactoring-legacy-sql)
- [dbt Learn course: dbt Fundamentals](https://learn.getdbt.com/courses/dbt-fundamentals)

## Next

Intermediate: cleaning, deduplication and business rules, one decision per model.
