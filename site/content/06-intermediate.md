# Step 6 - Intermediate

*Phase: Build · Step 6 of 12*

## Goal

Staging made the data readable. Intermediate makes it **trustworthy**. I explored every
source with SQL first, and then built a cleaning model from what the data really showed,
not from what I expected to find.

## Why

Staging gives every raw table clean names and real types, but it does not change what the data
means. The marts at the end have to answer business questions, so they need data that is
cleaned, deduplicated, converted and joined.

What if all of this happened inside the marts? Then every mart would be one long, complicated
query, and the same cleaning logic would be copied into several of them. When a rule changed,
I would have to find and fix every copy. *(And I would definitely miss one.)*

The intermediate layer sits in between and takes this work out of the marts. In the words of
the [dbt structure guide](https://docs.getdbt.com/best-practices/how-we-structure/3-intermediate),
it has a single purpose: preparing staging models for the marts, and keeping the complex
logic out of them, so that the marts stay readable.

This is also the layer where decisions are made. Staging never removes or changes anything.
So every rule that does lives here, in a named model, where it can be documented and tested.
Which value counts as missing? Which account belongs to which person? Which payment is only a
test? All of these answers are in intermediate.

Intermediate models are building blocks, not reports, so they are not meant for end users.
The [dbt structure guide](https://docs.getdbt.com/best-practices/how-we-structure/3-intermediate)
says the same: they should generally not be exposed in the main production schema. This is
why they live in their own `intermediate` schema, and analysts work only with the marts.

## Method

Every model was built in three steps:

1. **Explore** the staging model, and write down the finding next to the query.
2. **Decide** a rule for every dirty column.
3. **Build** the model, then **check** it against the numbers from the exploration.

Bad values are never dropped silently. They become `null`, the row gets `is_valid = false`,
and a `dq_issue` column says why. All queries and findings are in the
[exploration files on GitHub](https://github.com/mankadata/webshop-analytics-platform/tree/main/dbt/webshop_analytics/analyses/exploration).

### Flags

Deleting a bad row is the easiest solution, but it hides information. If 40 order lines simply
disappear, nobody can see later that they existed, why they were removed, or whether the rule
that removed them was right.

So the bad rows stay. They are marked with `is_valid = false` and a `dq_issue` code from the
data quality list in step 3. The marts use only the valid rows, but the invalid ones are still
there, and they can be counted, reviewed and reported.

This also keeps the numbers honest. The number of rows in staging always equals the number of
valid rows plus the number of flagged rows. So nothing can get lost between the two layers
without anybody noticing.

## Models

| Source | Models | Highlights |
|---|---|---|
| Shop | customers, customer identity, orders, order items, products, returns | 5,197 accounts = 5,106 people; order event log -> one row per order |
| ECB | daily FX rates | a rate for every calendar day (weekends carried forward) |
| Payments | events | 272 webhook retries removed, 103 test payments flagged |
| ERP | invoices, stock movements, purchase orders | Hungarian numbers and dates parsed; supplier lead time 7.8 days |
| Finance | order reconciliation | shop vs payments vs ERP for every order |
| Marketing | ad spend | EUR, USD and HUF spend in EUR |
| Web | events, sessions | 3,015 duplicate events removed; 12 UTM spellings -> 5 channels |

In total there are 16 models and 3 seeds (country codes, product categories, UTM channels).

### Names

dbt Labs suggests naming intermediate models after what they do to the data, with
[verbs](https://docs.getdbt.com/best-practices/how-we-structure/3-intermediate) such as
`pivoted`, `joined` or `aggregated_to_user`.

Most models here still work on one source system at a time. So they keep the double
underscore from staging, as the same guide recommends for this case. The name then has three
parts: the layer, the source, and the entity with a verb. For example:

- `int_shop__orders_cleaned` cleans the shop orders,
- `int_shop__orders_enriched` adds information from other tables,
- `int_finance__order_reconciliation` compares the orders across systems.

So the file list already tells what each model is for, without opening any of them.

### Seeds

Countries arrive as `HU`, `Hungary` or `Magyarország`, and channels as `google / CPC` or
`adwords / cpc`. To map all these spellings to one code, the project needs small lookup
tables. These are [dbt seeds](https://docs.getdbt.com/docs/build/seeds): CSV files in the
repository that `dbt seed` loads into the warehouse. Because they live in the repository, they
are version controlled and reviewed like code. dbt recommends them for exactly this kind of
static data, which rarely changes.

A mapping is business knowledge, not source data. So it belongs in the project, and not in a
source system or in a spreadsheet on someone's laptop. When a new spelling appears, I add one
line to a CSV file. That is a reviewed change in git, and every model that uses the mapping
picks it up in the next build.

### Techniques

Three techniques do the heaviest work in this layer, and each of them has a name.

**Entity resolution.** The shop has more accounts than real customers, because some people
registered more than once. `int_shop__customer_identity` decides which accounts belong to the
same person. Accounts with the same valid, normalised e-mail address are one person, and the
oldest account becomes the master. This is why the shop has 5,197 accounts, but only 5,106
people. Every customer number in the marts counts people, not accounts.

**Date spine.** The ECB publishes no rates at weekends and on holidays, but orders arrive
every day. `int_ecb__fx_rates_daily` first generates one row for every calendar day. Then it
fills each day without a rate with the last known rate. This way every order, on any day, can
be converted into EUR with a single join.

**Reconciliation.** In accounting, reconciliation means comparing the same money in different
records, to see whether they agree. `int_finance__order_reconciliation` compares every order
in three systems: what the shop says the customer ordered, what the payment provider
collected, and what the ERP invoiced. When all three agree, the order is matched. When they
don't, the model says how they differ, so finance can act on it.

## Findings

Cleaning the data was not only about fixing things. It also showed me a lot about the
business, and five findings are worth telling.

### 1. One answer

Every order was compared across the shop, the payment provider and the ERP:

| Status | Orders | Share |
|---|---:|---:|
| matched | 17,202 | 97.0 % |
| not paid (cancelled or in progress) | 438 | 2.5 % |
| distorted by an invalid order line | 56 | 0.3 % |
| underpaid | 36 | 0.2 % |
| unexplained | 9 | 0.05 % |

5.5 million EUR reconciles to 1.82 EUR of rounding. But **468 EUR is missing** on 36 orders.
19 of them paid exactly 50 less than invoiced, and 17 paid exactly 1 EUR less. Such round
differences are rarely an accident, so this is a question for finance.

### 2. Real change

Romanian invoices carry two VAT rates. The data shows 19 % until 2025-07-31 and 21 % from
2025-08-01. At first this looked like a defect. It is actually the real Romanian VAT
increase. So it is documented, and a test guards it, instead of somebody "fixing" it.

### 3. My own mistake

Profiling reported 82 invoices where the gross amount was not the net amount plus the VAT.
A closer look showed that every difference is at most a cent or a forint, because the VAT is
rounded on every line. With a rounding tolerance there is no real VAT error, so I corrected
the profiling page. *(It is a learning project, and this is exactly the kind of mistake I
want to learn from.)*

### 4. Better source

Product categories came in 21 spellings (`Electronics`, `ELECTRONICS`, `Elektronika` ...).
Instead of mapping every spelling, I took the category from the SKU (`WSP-ELE-00137`). It
matched the category of all 235 products, and it keeps working when a new spelling appears.

### 5. Second opinion

Sometimes one table repairs another:

- Two orders ended with an empty status. The returns table showed that the lost status was
  `returned`.
- Four products end with negative stock. First I checked the 66 sales with a wrong sign, but
  they were not the cause. The products were simply sold before a goods receipt was recorded.

## Learn more

- [dbt docs: How we structure our dbt projects, Intermediate](https://docs.getdbt.com/best-practices/how-we-structure/3-intermediate)
- [dbt docs: How we structure our dbt projects](https://docs.getdbt.com/best-practices/how-we-structure/1-guide-overview)
- [dbt docs: Add seeds to your DAG](https://docs.getdbt.com/docs/build/seeds)
- [dbt docs: Best practices for materializations](https://docs.getdbt.com/best-practices/materializations/5-best-practices)

## Next

ECB API: a real source next to the simulated one, loaded with my own Python script.
