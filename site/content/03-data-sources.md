# Step 3 - Data sources

*Phase: Analyse · Step 3 of 12*

## Goal

Before anything can be modelled, the data has to arrive in the warehouse. And I have to
understand what each source really delivers. This step brings the raw data of every
department into the warehouse and documents each source: its format, what one row means,
and which problems it has. Only after that does it make sense to design any model.

## Simulation

There is no real company behind this project, so the data is synthetic. A Python simulator
(developed with AI assistance) runs the business day by day, starting from 2025-01-01.
Customers sign up, orders move from paid to shipped to delivered, stock is replenished, ads
are bought and prices change. At the end of each simulated day, every system exports its
changes in its own format and with its own quality problems, just like real systems do. And
these problems are what make the modelling interesting. *(Clean data would have made this a
much shorter build log.)*

The simulator is deterministic: it starts from a fixed random seed, so every run produces
exactly the same history. This is a big advantage over real data, because I know the correct
answers. For example, I know how many real people are behind the duplicate registrations. So
the tests can prove that the cleaning really works, and I don't have to just hope it does.

## Systems

The data comes from six systems, which belong to four departments:

| System | Department | Format | What it delivers |
|---|---|---|---|
| Shop database | Sales | CSV, local time without offset | customers, products, orders (one row per status change), order lines, returns |
| Payment provider | Finance | nested JSON webhooks, epoch timestamps, amounts in cents | charges, failed payments, refunds |
| ERP | Finance, Logistics | semicolon CSV in Windows-1250, Hungarian headers and numbers (`1 299,90`) | suppliers, purchase orders, stock movements, invoices and credit notes |
| Ad platforms | Marketing | JSON with nested campaign rows, EUR and USD | daily spend, clicks and impressions per campaign |
| Web analytics | Marketing | gzipped JSON lines, ISO-8601 UTC | page views, product views, cart, checkout, purchase |
| ECB | Finance | CSV, business days only | EUR exchange rates for HUF and USD |

Every system speaks a different language, and this is completely normal in a real company.
Two formats appear again and again. CSV is a plain text table with one row per line, and the
values are separated by a comma or a semicolon. JSON is a text format for nested, structured
data, where one record can contain lists and other records.

Let me go through the systems one by one.

**Shop.** It writes local time, but it does not say which time zone it is in.

**Payment provider.** It sends webhooks: messages that it sends automatically whenever a
payment happens. The timestamps are epoch seconds (the number of seconds since 1 January
1970), and the amounts are in cents.

**ERP.** The ERP is the company's system for finance, purchasing and stock, and it is a
Hungarian system. Its files use semicolons, Hungarian column names, a decimal comma and the
old Windows-1250 character encoding. Letters like ő and ű are only readable if the file is
opened with the right encoding. Otherwise they turn into strange symbols, which every
Hungarian who has ever opened a CSV in Excel knows very well.

**Ad platforms.** They report in two currencies, EUR and USD.

**Web analytics.** It sends one JSON object per line, compressed, with times in UTC (the
world reference time, without daylight saving).

### Grain

The table also shows the grain of each source, which means what one row represents. This is
the first question I ask about any table. The shop's order export, for example, does not have
one row per order. It has one row per status change, so a delivered order appears three times:
paid, shipped, delivered. If someone simply counted the rows, they would count every order
three times, and the sales team would be very happy for one day.

## Issues

The sources contain the following defects on purpose, at realistic rates. The intermediate
layer has to find and handle each of them.

To describe them, I used the data quality dimensions of DAMA-DMBOK, the standard reference
book of data management. A dimension is a type of question you can ask about data:

- Is anything missing? (completeness)
- Is anything there twice? (uniqueness)
- Do the values follow the rules? (validity)
- Do the systems agree with each other? (consistency)
- Does the data arrive on time? (timeliness)
- Do related records actually exist? (integrity)

Why give every issue a code and a dimension? Because "the data is messy" is a feeling, and a
feeling cannot be tested. A numbered list can be tested, one item at a time.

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

Privacy is not one of the classic quality dimensions. But personal data needs the same
attention, so it is on the list too. Step 10 shows how it is tagged and kept out of the marts.

## Loading

The data takes two steps to reach the warehouse. First, each system drops its daily export
into a landing zone, which is a folder per source and per day:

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

### ELT

This order is called ELT: extract, load, transform. The data is copied into the warehouse
as it is, and all the cleaning happens there afterwards, in dbt
([dbt docs: What is ELT?](https://docs.getdbt.com/terms/elt)).

The older approach, [ETL](https://docs.getdbt.com/terms/etl), cleaned the data before loading
it. So the raw data never lived in the warehouse, only the finished result.

With ELT, the original data is always there. If a cleaning rule turns out to be wrong, I fix
the rule and rebuild, and I don't need to ask the source system for the data again. Every
transformation is SQL in git, so it is versioned, reviewed and tested like any other code.

### Landing zone

The landing zone keeps the files exactly as the systems delivered them. It is the evidence of
what arrived and when. If something goes wrong in the warehouse, any day can be loaded again
from its files (this is called a replay). And if a number looks strange, I can always open the
original file and check it.

Old landing files are deleted after a retention period with the pipeline's `prune` command.
Once the data is safely in the raw layer, the files are only needed for a while, and keeping
them forever would only fill up the disk.

### Raw layer

The loader follows four rules, and each of them protects the pipeline from a typical failure.

**Every CSV column is stored as text, and every JSON record as one `jsonb` value.** The loader
does not try to understand the data. If it tried to read `1 299,90` as a number or
`2026.11.05.` as a date, one bad value from the source would stop the whole load. Text
always fits, so the load never breaks because of the content. Converting the values into real
numbers and dates happens later in dbt, where every rule is written down and tested.

**Every row carries three lineage columns.** `_batch_id` says which daily export the row came
from, `_source_file` names the file, and `_loaded_at` records when it arrived in the
warehouse. With these, any number in a report can be traced back to the file it came from.
dbt also uses `_loaded_at` to check whether the data is fresh (see below).

**Loads are idempotent.** This means that running a load twice gives the same result as
running it once. Before loading a day, the loader deletes the rows of that day's batch. Both
steps happen in one transaction, so either everything succeeds, or nothing changes.
Pipelines often have to run again, after a network error or when a scheduler retries a task.
Without this rule, every retry would create duplicates. dbt Labs sets the same goal for
[dbt models](https://docs.getdbt.com/best-practices/idempotence): the same result whether a
model runs once or a hundred times.

**Schema drift is handled.** Source systems change without warning. In March 2026 the shop
export renamed the `phone` column to `phone_number`, and nobody told the data team. *(This
is the part that feels very realistic.)* A strict loader would fail at this point. This one
notices the new column, adds it to the raw table, writes a line to the log and keeps every
old column. Nothing is lost, and staging later combines the two columns into one.

## Sources

dbt does not create the raw tables, the loader does. So dbt has to be told that they exist,
and this is what [sources](https://docs.getdbt.com/docs/build/sources) are for. They give
every raw table a name and a description inside the project.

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

### Freshness

A report built on yesterday's data looks exactly like a report built on last week's data.
Nobody notices that the load has stopped, unless something checks it. Source freshness does
this. dbt looks at the newest `_loaded_at` value in each source and compares it with the
current time. dbt Labs describes this as a way to see whether the pipelines are healthy, and
as the basis for agreeing on how fresh the data must be
([dbt docs: Add sources to your DAG](https://docs.getdbt.com/docs/build/sources)).

The limits follow the delivery rhythm of each system:

- **Most sources** deliver once a day. dbt warns after 26 hours (one day plus a little delay)
  and raises an error after 50 hours (two missed loads).
- **The ad platforms** sometimes skip a day (DQ13), so their limits are a bit wider.
- **The ECB** publishes no rates at weekends. A gap from Friday to Monday is normal there,
  and the limits are set to allow it.

## Checks

```bash
python -m webshop_pipeline bootstrap      # simulate and load 2025-01-01 until yesterday
docker compose exec postgres psql -U webshop -d warehouse -c "\dn"   # six raw_* schemas
docker compose exec postgres psql -U webshop -d warehouse \
  -c "select * from raw_shop.orders limit 3;"                       # text columns and lineage
dbt ls --resource-type source     # 14 raw tables are visible to dbt
dbt source freshness              # PASS for all 14
```

All six raw schemas are there, the rows arrive as text with their lineage columns, dbt sees
all 14 raw tables, and every source is fresh.

## Learn more

- [dbt docs: What is ELT?](https://docs.getdbt.com/terms/elt)
- [dbt docs: Add sources to your DAG](https://docs.getdbt.com/docs/build/sources)
- [dbt docs: Source freshness (freshness property)](https://docs.getdbt.com/reference/resource-properties/freshness)
- [dbt docs: Idempotence in dbt](https://docs.getdbt.com/best-practices/idempotence)
- [dbt docs: How we structure our dbt projects, Staging](https://docs.getdbt.com/best-practices/how-we-structure/2-staging)
- DAMA International: *DAMA-DMBOK, Data Management Body of Knowledge* (2nd edition), chapter on Data Quality

## Next

Data profiling: before writing any model, measuring what is really in each raw table.
