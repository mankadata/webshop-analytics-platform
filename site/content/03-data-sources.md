# Step 3 - Data sources

*Phase: Analyse · Step 3 of 12*

## Goal

Before anything can be modelled, the data has to arrive in the warehouse, and I have to
understand what each source really delivers. This step brings the raw data of every
department into the warehouse and documents each source: its format, what one row means, and
which problems it has. Only after that does it make sense to design any model.

## Synthetic, but realistic

There is no real company behind this project, so the data is synthetic. A Python simulator
(developed with AI assistance) runs the business day by day since 2025-01-01. Customers sign
up, orders move from paid to shipped to delivered, stock is replenished, ads are bought and
prices change. At the end of each simulated day, every system exports its changes in its own
format and with its own quality problems, just as real systems do. These problems are what
make the modelling interesting.

The simulator is deterministic: it starts from a fixed random seed, so every run produces
exactly the same history. This has a big advantage over real data. I know the correct answers,
for example how many real customers there are behind the duplicate registrations, so the
tests can prove that the cleaning really works.

## Six systems, four departments

| System | Department | Format | What it delivers |
|---|---|---|---|
| Shop database | Sales | CSV, local time without offset | customers, products, orders (one row per status change), order lines, returns |
| Payment provider | Finance | nested JSON webhooks, epoch timestamps, amounts in cents | charges, failed payments, refunds |
| ERP | Finance, Logistics | semicolon CSV in Windows-1250, Hungarian headers and numbers (`1 299,90`) | suppliers, purchase orders, stock movements, invoices and credit notes |
| Ad platforms | Marketing | JSON with nested campaign rows, EUR and USD | daily spend, clicks and impressions per campaign |
| Web analytics | Marketing | gzipped JSON lines, ISO-8601 UTC | page views, product views, cart, checkout, purchase |
| ECB | Finance | CSV, business days only | EUR exchange rates for HUF and USD |

Every system speaks a different language, and this is normal in a real company. The shop
writes local time without saying which time zone it is in. The payment provider sends
timestamps as epoch seconds (the number of seconds since 1 January 1970) and amounts in cents.
The ERP is a Hungarian system: its files use semicolons, Hungarian column names, a decimal
comma and the old Windows-1250 character encoding, so letters like ő and ű are only readable
if the file is opened with the right encoding. The ad platforms report in two currencies, and
the web analytics tool sends one JSON object per line, compressed.

The table also shows the grain of each source, which means what one row represents. This is
the first question to ask about any table. The shop's order export, for example, does not have
one row per order. It has one row per status change, so a delivered order appears three times
(paid, shipped, delivered). If someone simply counted the rows, they would count every order
three times.

## From source files to the raw layer

The data takes two steps to reach the warehouse. First, each system drops its daily export
into a landing zone, a folder per source and per day:

```text
data/landing/
  shop/2025-01-01/        customers.csv, orders.csv, order_items.csv, products.csv
  erp/2025-01-01/         szallitok.csv, keszletmozgas.csv, szamlak.csv
  web/2025-06-01/         events.jsonl.gz
  payments/  marketing/  ecb/
```

Then a loader reads these files and writes them into the warehouse, into one `raw_<source>`
schema per system:

```text
raw_shop        customers, products, orders, order_items, returns
raw_payments    events
raw_erp         suppliers, purchase_orders, purchase_order_lines, stock_movements, invoices
raw_marketing   ad_reports
raw_web         events
raw_ecb         fx_rates
```

### Why load first and transform later

This order is called ELT: extract, load, transform. The data is copied into the warehouse
as it is, and all the cleaning happens there afterwards, in dbt.

> "Extract, Load, Transform (ELT) is the process of first extracting data from different data
> sources, then loading it into a target data warehouse, and finally transforming it."
>
> ([dbt docs: What is ELT?](https://docs.getdbt.com/terms/elt))

The older approach, ETL, cleaned the data before loading it, so the warehouse only ever saw
the finished result:

> "The ETL workflow implies that your raw data does not live in your data warehouse."
>
> ([dbt docs: What is ETL?](https://docs.getdbt.com/terms/etl))

With ELT, the original data is always there. If a cleaning rule turns out to be wrong, I fix
the rule and rebuild, and I do not need to ask the source system for the data again. Every
transformation is SQL in git, so it is versioned, reviewed and tested like any other code.

### Why a landing zone before the raw layer

The landing zone keeps the files exactly as the systems delivered them. It is the evidence of
what arrived and when. If something goes wrong in the warehouse, any day can be loaded again
from its files (this is called a replay), and if a number looks strange, I can always open the
original file and check it. Old landing files are deleted after a retention period with the
pipeline's `prune` command, because once the data is safely in the raw layer, the files are
only needed for a while.

### How the raw layer is built

The loader follows a few rules, and each of them protects the pipeline from a typical
failure.

**Every CSV column is stored as text, and every JSON record as one `jsonb` value.** The loader
does not try to understand the data. If it tried to read `1 299,90` as a number or
`2026.11.05.` as a date, one bad value from the source would stop the whole load. Text
always fits, so the load never breaks because of the content. Converting the values into real
numbers and dates happens later in dbt, where every rule is written down and tested.

**Every row carries three lineage columns.** `_batch_id` says which daily export the row came
from, `_source_file` names the file, and `_loaded_at` records when it arrived in the
warehouse. With these, any number in a report can be traced back to the file it came from,
and dbt can check whether the data is fresh (see below).

**Loads are idempotent.** This means that running a load twice gives the same result as
running it once. Before loading a day, the loader deletes the rows of that day's batch, and
both steps happen in one transaction, so either everything succeeds or nothing changes.
Pipelines often have to be re-run, after a network error or when a scheduler retries a task,
and without this rule each retry would create duplicates. dbt Labs describes the same goal for
dbt models:

> "A dbt model is idempotent if it produces the same results whether you run it once or a
> hundred times."
>
> ([dbt docs: Idempotence in dbt](https://docs.getdbt.com/best-practices/idempotence))

**Schema drift is handled.** Source systems change without warning. In March 2026 the shop
export renamed the `phone` column to `phone_number`. A strict loader would fail at this
point. This one notices the new column, adds it to the raw table, writes a line to the log and
keeps every old column. Nothing is lost, and staging later combines the two columns into
one.

## Known data quality issues

The sources contain the following defects on purpose, at realistic rates. The intermediate
layer has to find and handle each of them.

To describe them, I used the data quality dimensions of DAMA-DMBOK, the standard reference
book of data management. A dimension is a type of question you can ask about data: is
anything missing (completeness), is anything there twice (uniqueness), do the values follow
the rules (validity), do the systems agree with each other (consistency), does the data arrive
on time (timeliness), and do related records actually exist (integrity). Giving every issue a
code and a dimension turns a vague feeling that "the data is messy" into a list that can be
tested, one item at a time.

| Code | Issue | Dimension | Example |
|---|---|---|---|
| DQ01 | Missing or placeholder values | Completeness | phone `N/A`, `-`, `nincs`; order event without status |
| DQ02 | Exact duplicates | Uniqueness | order line delivered twice, webhook retried |
| DQ03 | Fuzzy duplicates | Uniqueness | same person registered twice as `ANNA.KISS@Gmail.com ` |
| DQ04 | Inconsistent formatting | Consistency | six phone formats, e-mail casing, `KISS anna` |
| DQ05 | Invalid formats | Validity | `anna@gmail`, postal code `H-1051` |
| DQ06 | Mixed date formats and time zones | Consistency | local time, epoch seconds, UTC, `2026.11.05.` |
| DQ07 | Mixed currencies and units | Consistency | HUF, EUR and USD, cents, `350 g` vs `0,35 kg` |
| DQ08 | Locale-specific numbers | Validity | `1 299,90`, VAT as `27%`, `27`, `27,00` |
| DQ09 | Impossible values | Validity | quantity 0 or negative, 120 % discount |
| DQ10 | Orphan records | Integrity | order line for an unknown product, sandbox payments |
| DQ11 | Non-standard codes | Validity | `Magyarország`, `Hungary`, `hu`; 15+ category spellings |
| DQ12 | Late-arriving data | Timeliness | web events delivered a day late |
| DQ13 | Missing or delayed loads | Timeliness | an ad report missing for a day |
| DQ14 | Cross-system inconsistencies | Consistency | paid amount differs from order total; stock below zero |
| DQ15 | Schema drift | Consistency | `phone` renamed to `phone_number` |
| DQ16 | Personal data (GDPR) | Privacy | names, e-mails, phones, birth dates |

Privacy is not one of the classic quality dimensions, but personal data needs the same
attention, so it is on the list too. Step 10 shows how it is tagged and kept out of the marts.

## Declaring the sources in dbt

dbt does not create the raw tables, the loader does. So dbt has to be told that they exist,
and this is what sources are for:

> "Sources make it possible to name and describe the data loaded into your warehouse by your
> Extract and Load tools."
>
> ([dbt docs: Add sources to your DAG](https://docs.getdbt.com/docs/build/sources))

All six systems are declared in `models/staging/_sources.yml`:

```yaml
sources:
  - name: shop
    schema: raw_shop
    loaded_at_field: _loaded_at
    config:
      freshness:
        warn_after: {count: 26, period: hour}
        error_after: {count: 50, period: hour}
    tables:
      - name: customers
      - name: orders
      # ...
```

The models read raw data only through the `source()` function, for example
`{{ source('shop', 'orders') }}`, and never through a hard-coded table name. This has two
benefits. If a raw schema or table is renamed, only this one file has to change. And because
dbt knows which model reads which source, it can draw the full lineage, from the raw table
all the way to the report.

### Freshness checks

A report built on yesterday's data looks exactly like a report built on last week's data.
Nobody notices that the load has stopped, unless something checks it. Source freshness does
this: dbt looks at the newest `_loaded_at` value in each source and compares it with the
current time.

> "This is useful for understanding if your data pipelines are in a healthy state, and is a
> critical component of defining SLAs for your warehouse."
>
> ([dbt docs: Add sources to your DAG](https://docs.getdbt.com/docs/build/sources))

The limits follow the delivery rhythm of each system. Most sources deliver once a day, so dbt
warns after 26 hours (one day plus a little delay) and raises an error after 50 hours (two
missed loads). The ad platforms sometimes skip a day (DQ13), so their limits are a bit wider.
The ECB publishes no rates at weekends, so a gap from Friday to Monday is normal there and
the limits are set to allow it.

## How I verified it

```bash
python -m webshop_pipeline bootstrap      # simulate and load 2025-01-01 until yesterday
docker compose exec postgres psql -U webshop -d warehouse -c "\dn"   # six raw_* schemas
docker compose exec postgres psql -U webshop -d warehouse \
  -c "select * from raw_shop.orders limit 3;"                       # text columns and lineage
dbt ls --resource-type source     # 14 raw tables are visible to dbt
dbt source freshness              # PASS for all 14
```

## Learn more

- [dbt docs: What is ELT?](https://docs.getdbt.com/terms/elt)
- [dbt docs: Add sources to your DAG](https://docs.getdbt.com/docs/build/sources)
- [dbt docs: Source freshness (freshness property)](https://docs.getdbt.com/reference/resource-properties/freshness)
- [dbt docs: Idempotence in dbt](https://docs.getdbt.com/best-practices/idempotence)
- [dbt docs: How we structure our dbt projects, Staging](https://docs.getdbt.com/best-practices/how-we-structure/2-staging)
- DAMA International: *DAMA-DMBOK, Data Management Body of Knowledge* (2nd edition), chapter on Data Quality

## Next

Data profiling: before writing any model, measuring what is really in each raw table.