# Step 6 - Intermediate

*Phase: Build · Step 6 of 12*

## Goal

Staging made the data readable; intermediate makes it **trustworthy**. Every source was explored
with SQL first, then cleaned by a model built from what the data really showed.

## Why an intermediate layer

Staging gives every raw table clean names and real types, but it does not change what the data
means. The marts at the end have to answer business questions, and they need data that is
cleaned, deduplicated, converted and joined. If all of this happened inside the marts, every
mart would be a long, complicated query, and the same cleaning logic would be copied into
several of them. The intermediate layer sits in between and takes this work out of the marts:

> "Intermediate models serve a clear, single purpose: preparing staging models for marts.
> Common patterns include grouping and pivoting to a different grain, fanning out rows, or
> isolating complex logic so marts stay readable."
>
> ([dbt docs: How we structure our dbt projects, Intermediate](https://docs.getdbt.com/best-practices/how-we-structure/3-intermediate))

This is also the layer where decisions are made. Staging never removes or changes anything,
so every rule that does (which value counts as missing, which account belongs to which person,
which payment is a test) lives here, in a named model, where it can be documented and tested.

Intermediate models are building blocks, not reports, so they are not meant for end users.
dbt Labs says it clearly: "Intermediate models should generally not be exposed in the main
production schema." This is why they live in their own `intermediate` schema, and analysts
work only with the marts.

## How

1. **Explore** the staging model and write down the finding next to the query.
2. **Decide** a rule for every dirty column.
3. **Build** the model, then **check** it against the exploration numbers.

Bad values are never dropped silently: they become `null`, the row gets `is_valid = false`
and a `dq_issue` column says why. All queries and findings are in the
[exploration files on GitHub](https://github.com/mankadata/webshop-analytics-platform/tree/main/dbt/webshop_analytics/analyses/exploration).

### Flag, do not delete

Deleting a bad row is the easiest solution, but it hides information. If 40 order lines simply
disappear, nobody can see later that they existed, why they were removed, or whether the rule
that removed them was right. So the bad rows stay, marked with `is_valid = false` and a
`dq_issue` code from the data quality list in step 3. The marts use only valid rows, but the
invalid ones are still there and can be counted, reviewed and reported.

This also keeps the numbers honest. The number of rows in staging always equals the number of
valid rows plus the number of flagged rows, so nothing can get lost between the two layers
without being noticed.

## What was built

| Source | Models | Highlights |
|---|---|---|
| Shop | customers, customer identity, orders, order items, products, returns | 5,197 accounts = 5,106 people; order event log -> one row per order |
| ECB | daily FX rates | a rate for every calendar day (weekends carried forward) |
| Payments | events | 272 webhook retries removed, 103 test payments flagged |
| ERP | invoices, stock movements, purchase orders | Hungarian numbers and dates parsed; supplier lead time 7.8 days |
| Finance | order reconciliation | shop vs payments vs ERP for every order |
| Marketing | ad spend | EUR, USD and HUF spend in EUR |
| Web | events, sessions | 3,015 duplicate events removed; 12 UTM spellings -> 5 channels |

16 models and 3 seeds (country codes, product categories, UTM channels).

### Names that say what the model does

dbt Labs suggests naming intermediate models after what they do to the data:

> "The best guiding principle is to think about *verbs* (e.g. `pivoted`,
> `aggregated_to_user`, `joined`, `fanned_out_by_quantity`, `funnel_created`, etc.) in the
> intermediate layer."
>
> ([dbt docs: How we structure our dbt projects, Intermediate](https://docs.getdbt.com/best-practices/how-we-structure/3-intermediate))

Most models here still work on one source system at a time, so they keep the double
underscore from staging, as the same guide recommends for this case. The name then has three
parts: the layer, the source and the entity with a verb. `int_shop__orders_cleaned` cleans
the shop orders, `int_shop__orders_enriched` adds information from other tables, and
`int_finance__order_reconciliation` compares orders across systems. Anyone can read from the
file list what each model is for, without opening it.

### Seeds for the mapping tables

Countries arrive as `HU`, `Hungary` or `Magyarország`, and channels as `google / CPC` or
`adwords / cpc`. To map all these spellings to one code, the project needs small lookup
tables. These are dbt seeds: CSV files in the repository that `dbt seed` loads into the
warehouse.

> "Because these CSV files are located in your dbt repository, they are version controlled
> and code reviewable. Seeds are best suited to static data which changes infrequently."
>
> ([dbt docs: Add seeds to your DAG](https://docs.getdbt.com/docs/build/seeds))

A mapping is business knowledge, not source data, so it belongs in the project and not in a
source system or a spreadsheet on someone's laptop. When a new spelling appears, adding one
line to a CSV file is a reviewed change in git, and every model that uses the mapping picks
it up in the next build.

### Three techniques worth naming

**Entity resolution.** The shop has more accounts than real customers, because some people
registered more than once. `int_shop__customer_identity` decides which accounts belong to the
same person: accounts with the same valid, normalised e-mail address are one person, and the
oldest account becomes the master. This is why the shop has 5,197 accounts but 5,106 people.
Every customer number in the marts counts people, not accounts.

**Date spine.** The ECB publishes no rates at weekends and on holidays, but orders arrive
every day. `int_ecb__fx_rates_daily` first generates one row for every calendar day, then
fills each day without a rate with the last known rate. This is how every order, on any day,
can be converted into EUR with a single join.

**Reconciliation.** In accounting, reconciliation means comparing the same money in
different records to see if they agree. `int_finance__order_reconciliation` compares every
order in three systems: what the shop says the customer ordered, what the payment provider
collected, and what the ERP invoiced. When all three agree, the order is matched. When they
do not, the model says how they differ, so finance can act on it.

## Five findings worth telling

### 1. Three systems, one answer

Every order was compared across the shop, the payment provider and the ERP:

| Status | Orders | Share |
|---|---:|---:|
| matched | 17,202 | 97.0 % |
| not paid (cancelled or in progress) | 438 | 2.5 % |
| distorted by an invalid order line | 56 | 0.3 % |
| underpaid | 36 | 0.2 % |
| unexplained | 9 | 0.05 % |

5.5 million EUR reconciles to 1.82 EUR of rounding. **468 EUR is missing** on 36 orders:
19 paid exactly 50 less than invoiced, 17 exactly 1 EUR less.

### 2. Not every oddity is an error

Romanian invoices carry two VAT rates. The data shows 19 % until 2025-07-31 and 21 % from
2025-08-01. This is the real Romanian VAT increase, not a defect. It is documented and will
be guarded by a test instead of being "fixed".

### 3. Correcting my own profiling

Profiling reported 82 invoices where gross was not net plus VAT. A closer look showed that
every difference is at most 2 cents or 1.56 Ft, because VAT is rounded per line. With a
rounding tolerance there is no material VAT error, and the profiling page was corrected.

### 4. A better source than the dirty column

Product categories came in 21 spellings (`Electronics`, `ELECTRONICS`, `Elektronika` ...).
Instead of mapping every spelling, the category was taken from the SKU (`WSP-ELE-00137`),
which matched the category of all 235 products, and keeps working when a new spelling
appears.

### 5. One table repairs another

- Two orders ended with an empty status; the returns table showed the lost status was `returned`.
- Four products end with negative stock. The 66 sales with a wrong sign were checked first,
  and they were not the cause: the products were sold before a goods receipt was recorded.

## Learn more

- [dbt docs: How we structure our dbt projects, Intermediate](https://docs.getdbt.com/best-practices/how-we-structure/3-intermediate)
- [dbt docs: How we structure our dbt projects](https://docs.getdbt.com/best-practices/how-we-structure/1-guide-overview)
- [dbt docs: Add seeds to your DAG](https://docs.getdbt.com/docs/build/seeds)
- [dbt docs: Best practices for materializations](https://docs.getdbt.com/best-practices/materializations/5-best-practices)

## Next

ECB API: a real source next to the simulated one, loaded with my own Python script.