# Step 7 - Own Python ingestion from the ECB API

*Phase: Build · Step 7 of 12*

## Goal

Replace a simulated source with a real one, written by hand: the euro reference rates from the
public [ECB Data Portal API](https://data.ecb.europa.eu/help/api/data). The rates are loaded
into the raw layer, with the same columns as the simulated table.

## Detour

This step is a small detour. The models do not depend on it, and the project would work
without it.

Every other source in the project comes from the simulator, which writes files into the
landing zone. In real companies, a large part of the data arrives differently. It has to be
requested from an API, a web service that returns data when a program asks for it.

In most teams this extract and load work is done by a ready-made tool, such as Fivetran or
Airbyte, and an analytics engineer mainly works with the result. So why write a loader myself?
I had three reasons:

- **To understand what these tools do.** A loader has to send the request, handle the errors,
  write the data without duplicates and record where it came from. When I write it by hand,
  I see why each of these steps exists.
- **To test a promise of the architecture.** Steps 3 and 5 say that a source can be replaced
  in the raw layer without changing staging or intermediate. A real source with the same
  columns as the simulated one is the simplest way to prove it.
- **To practise Python for data work.** SQL is my strongest tool, and ingestion in Python is
  one of the areas I am still developing. This script is a small, but complete example of it.

## Currencies

Which exchange rates does the warehouse need at all? The orders arrive in two currencies only,
HUF and EUR. The US dollar comes from marketing. Profiling showed that Google bills the ad
spend in EUR, Meta and TikTok in USD, and the newsletter in HUF.

So the warehouse needs two rates:

- **HUF**, to convert the orders and the newsletter costs,
- **USD**, to convert the ad spend of Meta and TikTok.

The script requests exactly these two (`CURRENCIES = ["HUF", "USD"]`), the same two that the
simulated ECB source delivers (see step 3).

## ECB or MNB

As a Hungarian company, the webshop could take its exchange rates from the Hungarian central
bank (MNB) or from the European Central Bank (ECB). I chose the ECB, for three reasons.

**The reporting currency is the euro.** All amounts in the marts are converted to EUR. The ECB
publishes its reference rates against the euro, for example how many forints or dollars one
euro is worth. So the HUF rate (for the orders) and the USD rate (for the ad spend of Meta and
TikTok) come directly from one source. The MNB quotes its rates against the forint, so the
EUR to USD rate would have to be calculated from two MNB rates.

**The API is simpler.** The ECB Data Portal has a REST API: one web address with a few
parameters returns the data as CSV, without registration or an API key. The MNB offers a SOAP
web service. This is an older style of API, where both the request and the answer are XML
documents. Its
[documentation](https://www.mnb.hu/letoltes/documentation-on-the-mnb-s-web-service-on-current-and-historic-exchange-rates.pdf)
explains that every answer is a text field that holds a whole XML document.

So every answer would have to be unpacked twice: first the SOAP message, and then the XML
inside it. *(Like a parcel inside a parcel.)* For a first hand-written loader, a CSV over a
simple web request is easier to read, test and explain.

**It is the same source as the simulated table.** The simulator was built on ECB-style rates
for HUF and USD. So the real rates can be loaded with exactly the same columns, which is the
point of the test above.

### Law

In a real company, the choice of exchange rate is not only a technical decision, because
Hungarian law regulates it.

**Accounting.** The Accounting Act (Act C of 2000, section 60 (4)) says that receivables and
payables in a foreign currency must be converted to forint at one of three rates: the official
rate published by the MNB, the rate quoted by the ECB, or the average rate of the company's
own bank. The company records its choice in its accounting policy.

**VAT.** The VAT Act (Act CXXVII of 2007, section 80) has a different main rule. The VAT base
is converted at the selling rate of a bank. A company may use the MNB or the ECB rate
instead, but only after notifying the tax authority in advance.

This has two consequences for the warehouse. First, the ECB rate is a legally accepted choice,
and for analytics in EUR it is a sound one. Second, the rate used for accounting and tax
figures is decided by the finance team, and not by the data team. So the right question for
step 1 would be: which rate does finance use? Reports that have to agree with the books must
use the same rate as the books.

The ECB itself says that its
[reference rates](https://data.ecb.europa.eu/key-figures/ecb-interest-rates-and-exchange-rates/exchange-rates)
are only published for information. That is one more reason to agree with finance before the
rates are used for official numbers.

## Script

`api_ingestion/ecb_rates.py` is about 100 lines of Python, using `requests` for the web
call and `psycopg2` for the database. The heart of it looks like this:

```python
API_URL = "https://data-api.ecb.europa.eu/service/data/EXR/D.{currencies}.EUR.SP00.A"

response = requests.get(url, params={"startPeriod": ..., "format": "csvdata"}, timeout=60)
response.raise_for_status()                      # stop on HTTP errors
rows = [{"date": r["TIME_PERIOD"], "currency": r["CURRENCY"], "rate": r["OBS_VALUE"]}
        for r in csv.DictReader(io.StringIO(response.text)) if r["OBS_VALUE"]]
```

### The call

The web address describes exactly which data I want. `EXR` is the exchange rate dataset, and
the key after it is read from left to right:

| Part | Meaning |
|---|---|
| `D` | daily rates |
| `HUF+USD` | the two currencies |
| `EUR` | the currency they are measured against |
| `SP00` | the official reference rate |
| `A` | the average |

The parameters add the period (`startPeriod`, `endPeriod`) and the format of the answer
(`csvdata`).

The rest of the code protects the load. `timeout=60` stops the script if the server does not
answer within a minute, so it does not wait forever. `raise_for_status()` stops it if the
server answers with an error code, for example 404 or 500. This way an error page is never
loaded as if it was data. Days without a value are skipped, and from each row only three
columns are kept: the date, the currency and the rate.

### Rules

The loader follows the same rules as the main pipeline in step 3, on purpose:

- **Raw-layer format:** every value is stored as text, plus the lineage columns
  (`_batch_id`, `_source_file`, `_loaded_at`). Here `_source_file` stores the full request
  address, so every rate can be traced back to the exact API call that delivered it.
- **Idempotent:** running the load once or many times gives the same result. Running it twice
  still gives 974 rates for 487 business days, and never duplicates.
- **No secrets in the code:** the connection uses the same environment variables as dbt.

The rates land in their own table, `raw_ecb.fx_rates_live`, next to the simulated
`raw_ecb.fx_rates`. Both have the same columns, so the staging model could read either of
them with one changed line.

### Idempotence

An operation is idempotent if running it once or many times gives the same result. A lift
button is a good everyday example: however many times you press it, one lift comes. A loader
that is not idempotent is more like a shopping basket, where every click adds the same product
again.

Why does this matter? Because loads are run again all the time. The network drops, a scheduler
(later Airflow, in step 12) retries a failed task automatically, or someone runs the load
again by hand. If the loader is not idempotent, every re-run duplicates the data. And the
report suddenly shows twice as much revenue, which makes everybody happy until finance looks
at it.

The script solves this in a simple way. Before it loads a period, it deletes the rows of that
period, then inserts them again, and both steps happen in one transaction. If anything fails
halfway, the table stays as it was before the run. However many times the script runs, the
table always holds the same 974 rates. The main loader in step 3 works the same way, one daily
batch at a time, and dbt Labs sets the same goal for
[dbt models](https://docs.getdbt.com/best-practices/idempotence).

## Comparison

How close is the simulator to reality? Here are four months side by side:

| Month | Simulated HUF / EUR | Real ECB | Difference |
|---|---:|---:|---:|
| 2025-01 | 401.90 | 411.73 | -2.4 % |
| 2025-06 | 383.42 | 402.08 | -4.6 % |
| 2025-09 | 364.39 | 391.63 | -7.0 % |
| 2025-12 | 369.43 | 384.97 | -4.0 % |

The simulator
