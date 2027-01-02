# Step 4 - Data profiling

*Phase: Analyse · Step 4 of 12*

## Goal

Before I write a single model, I look at the raw data and measure what is really in it.
Profiling answers three questions for every source. How much data is there? What does it
really look like? And what is wrong with it? The answers decide what the staging layer does,
and what is left for the intermediate layer.

## Why

The documentation of a source system describes how the data should look. Profiling shows how
it actually looks, and the two are rarely the same. If I only discover the problems after the
models are built, I have to redesign them. If I discover them first, I can plan for them.
*(Redesigning a model is a lot less fun than running a few queries first.)*

Kimball puts profiling right next to the business requirements. Before a team starts
designing, it has to understand two things: the needs of the business, and the realities of
the source data ([Kimball Group](https://www.kimballgroup.com/?p=19163)).

Step 1 covered the needs of the business, and this step covers the realities of the data.
dbt Labs calls profiling the
[foundation of data quality management](https://www.getdbt.com/discover/understanding-data-profiling).

Profiling also gives me a baseline, a starting point to compare with later. When the tests in
step 9 check, for example, that there are no duplicate order lines, I already know how many
duplicates there were in the raw data. So I can show that the cleaning removed exactly those,
and nothing else.

## Reality

Messy data is the normal state of operational systems, not an exception. Every system is built
for its own job. The shop has to take orders, the ERP has to issue invoices, and the ad
platform has to sell ads. None of them was built to give clean data to an analyst, so each one
has its own formats, its own gaps and its own habits.

I wanted this project to contain all the typical problems at once. So the simulator produces
every category from the data quality list in step 3: missing values, duplicates, mixed
formats, invalid values, orphan records, late data, schema changes and personal data. Some of
them are rare in practice. But three of them show up in almost every data source I have
worked with, so I describe them in more detail.

### Placeholders

An empty field is the easy case, because a simple check for `null` finds it. The harder case
is a field that looks filled in, but says nothing: `N/A`, `-`, `0`, or the Hungarian `nincs`
(none). People type these when they have to fill in a mandatory field and don't know the
answer, or a system sets them as a default. A check for `null` misses them, so the report
counts them as real values.

Profiling looks for these placeholders column by column. Staging turns empty strings into
`null`, and the intermediate layer turns the known placeholders into `null` too. From then on,
there is only one way to say that a value is missing.

### Phone numbers

The same phone number can be written as `+36 30 123 4567`, `06 30 123 4567`,
`0036-30/123-4567` or `36301234567`. People type what they are used to, and different forms
and systems accept different formats. For a person these are clearly the same number. For a
database they are four different values. So a customer cannot be found by phone number, and
two registrations of the same person are not recognised as duplicates.

The fix is to convert every number into one standard format, E.164 (`+36301234567`), in the
intermediate layer. Profiling first shows which shapes exist, so each shape can get its own
rule, and nothing has to be guessed.

### Personal data

Names, e-mail addresses, phone numbers and birth dates are personal data. Under GDPR they may
only be used where there is a real need for them. A sales report needs the number of
customers and their revenue, but it does not need their names. So personal data has to be
found first. Then it has to be kept away from the places where it is not needed, or masked
where it has to stay.

Profiling is where this starts, because I can only protect the columns I know about. Every
column that holds personal data is marked during profiling, and step 10 shows how the project
makes sure that these columns never reach the marts.

## Method

The profiling is plain SQL against the `raw_*` schemas. The queries are saved in
`dbt/webshop_analytics/analyses/profiling/`. This is the folder dbt keeps for SQL that
belongs to the project, but does not build anything in the warehouse. I run them with `psql`,
so the results can be repeated at any time.

| File | Looks at |
|---|---|
| `01_overview.sql` | rows, daily batches and date range of all raw tables |
| `02_shop.sql` | customers, products, orders, order lines, schema drift |
| `03_payments.sql` | webhook structure, event types, retries, test transactions |
| `04_erp.sql` | Hungarian numbers and dates, VAT arithmetic, stock movements |
| `05_marketing_web_ecb.sql` | ad report gaps and delays, web event duplicates, UTM spellings (the campaign tags in web links), ECB calendar |

The work follows the usual levels of profiling.
[SAS](https://sas.com/en_gb/insights/articles/data-management/what-is-data-profiling-and-how-does-it-make-big-data-easier.html)
names four of them:

- **Column profiling** looks at one column at a time: how many values are empty, how many are
  different, and what shapes they have.
- **Cross-column profiling** compares columns of the same table, for example whether the net
  amount and the VAT add up to the gross amount.
- **Cross-table profiling** checks whether related tables agree, for example whether every
  order line points to a product that exists.
- **Data rule validation** checks business rules, for example whether the VAT on an invoice
  really is the net amount multiplied by the VAT rate.

### Techniques

Four small tricks do most of the work:

```sql
-- Completeness: count empty values and placeholders per column
count(*) filter (where lower(phone) in ('n/a', '-', 'nincs', '0'))

-- Formats: replace every digit with 9, so only the shape remains
regexp_replace(phone, '[0-9]', '9', 'g')    -- '+36 30 123 4567' becomes '+99 99 999 9999'

-- Uniqueness: rows minus distinct keys = duplicates
count(*) - count(distinct order_item_id)

-- Nested JSON: read values straight from the jsonb column
payload #>> '{data,object,order_reference}'
```

**Completeness.** The first query counts the placeholders described above, which a check for
`null` would miss.

**Formats.** The second one is my favourite. Thousands of phone numbers are impossible to read
one by one. But if every digit becomes a 9, only the pattern is left. A `group by` then shows
how many different shapes there are, and each shape can get its own cleaning rule.

**Uniqueness.** The third one compares the number of rows with the number of different keys.
If a table has 100 rows, but only 98 different order line ids, two rows are duplicates.

**Nested JSON.** The fourth one reads a value from deep inside a JSON document, without
flattening it first. This is how I could check the payment data before the staging models
even existed.

## Findings

| Source | What the data really looks like |
|---|---|
| Shop database | several rows per customer (one per change), phone numbers and countries in many spellings, placeholders instead of empty values, the same person registered more than once, one row per order status instead of one per order, a renamed column |
| Payment provider | everything inside one nested JSON document, timestamps in epoch seconds, amounts in cents, the same webhook delivered twice, test transactions mixed with real ones |
| ERP | Hungarian dates and numbers, the VAT rate written in several ways, some sales booked with the wrong sign |
| Ad platforms | spend in three currencies, some reports arriving a day late |
| Web analytics | duplicate events, events arriving a day late, the same channel tagged under many names |
| ECB | no exchange rates at weekends |

A few numbers from the queries make this more concrete. The phone numbers come in more than
fifteen different shapes. The countries are written in 35 different ways, and the product
categories in 21. There are 159 duplicate order lines, 272 retried webhooks and 3,015
duplicate web events. 35 order lines point to a product that does not exist, and 66 sales in
the ERP are booked with the wrong sign. Every one of these numbers becomes a check later: the
cleaning has to remove or fix exactly these rows.

### Grain

Two things in this list need a closer look, because they are about the structure of the data,
and not about errors.

The shop sends one row per order status (paid, shipped, delivered). So counting rows would
count the same order several times. It also sends a new customer row every time a customer
changes something, so the model has to decide which version is valid at which time.

Questions like these, about what one row means, are called questions of grain. They shape the
model more than any single error does.

### False alarms

Not everything that looks wrong is an error. Stock count corrections in the ERP are negative
on purpose, because they record goods that went missing. And the small VAT differences on some
invoices turned out to be rounding only. They are documented, but nothing has to be fixed.

So profiling also protects me from fixing things that are not broken. That is a mistake that
can cost as much time as a real bug.

## Split

Profiling shows two kinds of work, and the rule for splitting them is simple:

- **Staging** gets the mechanical fixes that never lose information.
- **Intermediate** gets everything that needs a decision, a reference list or another table.

This rule keeps staging simple and safe. It can always be checked against the raw data,
because it only renames, converts types and flattens.

| Staging (rename, cast, flatten, nothing dropped) | Intermediate (clean, decide, conform) |
|---|---|
| English column names for the Hungarian ERP export | parse Hungarian numbers and dates |
| text to integer, numeric, timestamp, boolean | convert shop local time to UTC |
| empty string to `null` | turn placeholders (`N/A`, `nincs`) into `null` |
| one column from `phone` and `phone_number` | phone numbers to E.164, e-mails to lower case |
| JSON documents flattened into columns | map countries, categories and channel names to codes |
| epoch timestamps to `timestamptz` | deduplicate order lines, webhooks and web events |
| messy values kept, marked with a `_raw` suffix | quarantine impossible lines and test payments |
| personal columns marked as personal data | merge duplicate customer accounts |
| | convert all amounts to EUR with daily ECB rates |
| | reconcile shop, payments and invoices |

Two words in the table need a short explanation. **Quarantine** means that a bad row is not
deleted, but moved to a separate table, where it can be reviewed. **Reconcile** means
comparing the same money in different systems, to see whether they agree.

## Run

```bash
docker compose exec -T postgres psql -U webshop -d warehouse \
  < dbt/webshop_analytics/analyses/profiling/02_shop.sql
```

This runs one profiling file against the warehouse. The other four files run the same way,
and each query in them has a short comment that says what it checks.

## Learn more

- [Kimball Group: dimensional modeling and source data](https://www.kimballgroup.com/?p=19163)
- [dbt Labs: Understanding data profiling](https://www.getdbt.com/discover/understanding-data-profiling)
- [dbt docs: Analyses](https://docs.getdbt.com/docs/build/analyses)
- [SAS: What is data profiling and how does it make big data easier?](https://sas.com/en_gb/insights/articles/data-management/what-is-data-profiling-and-how-does-it-make-big-data-easier.html)

## Next

Staging: one view per raw table that renames, casts and flattens, and drops nothing.
