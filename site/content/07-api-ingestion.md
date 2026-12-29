# Step 7 - Own Python ingestion from the ECB API

*Phase: Build · Step 7 of 12*

## Goal

Replace a simulated source with a real one, written by hand: euro reference rates from the
public [ECB Data Portal API](https://data.ecb.europa.eu/help/api/data), loaded into the raw layer
with the same columns as the simulated table.

## A detour from the main path

This step is a detour. The models do not depend on it, and the project would work without it.
Every other source in the project comes from the simulator, which writes files into the
landing zone. In real companies, a large part of the data arrives differently: it has to be
requested from an API, a web service that returns data when a program asks for it.

In most teams this extract and load work is done by a ready-made tool, such as Fivetran or
Airbyte, and an analytics engineer mainly works with the result. I still wanted to write one
loader myself, for three reasons:

- **To understand what these tools do.** A loader has to send the request, handle errors,
  write the data without duplicates and record where it came from. Writing it by hand shows
  why each of these steps exists.
- **To test a promise of the architecture.** Steps 3 and 5 say that a source can be replaced
  in the raw layer without changing staging or intermediate. A real source with the same
  columns as the simulated one is the simplest way to prove it.
- **To practise Python for data work.** SQL is my strongest tool, and ingestion in Python is
  one of the areas I am still developing. This script is a small, complete example of it.

## Which exchange rates are needed

The orders arrive in two currencies only, HUF and EUR. The US dollar comes from marketing:
profiling showed that Google bills the ad spend in EUR, Meta and TikTok in USD, and the
newsletter in HUF. So the warehouse needs two rates: HUF to convert the orders and the
newsletter costs, and USD to convert the ad spend of Meta and TikTok. The script requests
exactly these two (`CURRENCIES = ["HUF", "USD"]`), the same two that the simulated ECB source
delivers (see step 3).

## Why the ECB and not the MNB

As a Hungarian company, the webshop could take its exchange rates from the Hungarian central
bank (MNB) or from the European Central Bank (ECB). I chose the ECB for three reasons.

**The reporting currency is the euro.** All amounts in the marts are converted to EUR. The
ECB publishes its reference rates against the euro, for example how many forints or dollars
one euro is worth, so the HUF rate (for the orders) and the USD rate (for the ad spend of Meta
and TikTok) come directly from one source. The MNB quotes rates against the forint, so the EUR
to USD rate would have to be calculated from two MNB rates.

**The API is simpler.** The ECB Data Portal has a REST API: one web address with a few
parameters returns the data as CSV, without registration or an API key. The MNB offers a SOAP
web service, an older style of API where the request and the answer are XML documents. Its
own documentation says:

> "All outputs are strings, with each string being the source code of an XML document."
>
> ([MNB: Documentation on the MNB's web service on current and historic exchange rates](https://www.mnb.hu/letoltes/documentation-on-the-mnb-s-web-service-on-current-and-historic-exchange-rates.pdf))

So every answer would have to be unpacked twice, first the SOAP message and then the XML
inside it. For a first hand-written loader, a CSV over a simple web request is easier to
read, test and explain.

**It is the same source as the simulated table.** The simulator was built on ECB-style rates
for HUF and USD, so the real rates can be loaded with exactly the same columns, which is the
point of the test above.

### What the law says

In a real company, the choice of exchange rate is not only a technical decision, because
Hungarian law regulates it. The Accounting Act (Act C of 2000, section 60 (4)) says that
receivables and payables in a foreign currency must be converted to forint at one of three
rates: the official rate published by the MNB, the rate quoted by the ECB, or the average rate
of the company's own bank. The company records its choice in its accounting policy. The VAT
Act (Act CXXVII of 2007, section 80) has a different main rule: the VAT base is converted at
the selling rate of a bank, and a company may use the MNB or the ECB rate instead only after
notifying the tax authority in advance.

This has two consequences for the warehouse. First, the ECB rate is a legally accepted choice,
and for analytics in EUR it is a sound one. Second, the rate used for accounting and tax
figures is decided by the finance team, not by the data team. So the right question for
step 1 would be: which rate does finance use? Reports that have to agree with the books must
use the same rate as the books. The ECB itself notes that its reference rates "are meant for
information purposes only", which is one more reason to align with finance before the rates
are used for official numbers.

## How it works

`api_ingestion/ecb_rates.py` is about 100 lines of Python (`requests`, `psycopg2`):

```python
API_URL = "https://data-api.ecb.europa.eu/service/data/EXR/D.{currencies}.EUR.SP00.A"

response = requests.get(url, params={"startPeriod": ..., "format": "csvdata"}, timeout=60)
response.raise_for_status()                      # stop on HTTP errors
rows = [{"date": r["TIME_PERIOD"], "currency": r["CURRENCY"], "rate": r["OBS_VALUE"]}
        for r in csv.DictReader(io.StringIO(response.text)) if r["OBS_VALUE"]]
```

### What happens in an API call

The web address describes exactly which data I want. `EXR` is the exchange rate dataset, and
the key after it is read from left to right: `D` for daily rates, `HUF+USD` for the two
currencies, `EUR` for the currency they are measured against, `SP00` for the official
reference rate, and `A` for the average. The parameters add the period (`startPeriod`,
`endPeriod`) and the format of the answer (`csvdata`).

The rest of the code protects the load. `timeout=60` stops the script if the server does not
answer within a minute, instead of waiting forever. `raise_for_status()` stops it if the
server answers with an error code (for example 404 or 500), so an error page is never loaded
as if it was data. Days without a value are skipped, and from each row only three columns are
kept: the date, the currency and the rate.

### Raw-layer rules

- **Raw-layer rules:** every value is stored as text, plus lineage columns
  (`_batch_id`, `_source_file`, `_loaded_at`).
- **Idempotent:** running the load once or many times gives the same result. The period is
  deleted and reloaded in one transaction, so running it twice still gives 974 rates for
  487 business days, never duplicates.
- **No secrets in code:** the connection uses the same environment variables as dbt.

The loader follows the same rules as the main pipeline in step 3, on purpose. Here
`_source_file` stores the full request address, so every rate can be traced back to the exact
API call that delivered it.

The rates land in their own table, `raw_ecb.fx_rates_live`, next to the simulated
`raw_ecb.fx_rates`. Both have the same columns, so the staging model could read either of
them with one changed line.

### What idempotent means

An operation is idempotent if running it once or many times gives the same result. A lift
button is a good everyday example: however many times you press it, one lift comes. A loader
that is not idempotent is more like a shopping basket where every click adds the same product
again.

This matters because loads are re-run all the time. The network drops, a scheduler (later
Airflow, in step 12) retries a failed task automatically, or someone runs the load again by
hand. If the loader is not idempotent, every re-run duplicates the data, and the report
suddenly shows twice as much revenue.

The script solves it in a simple way. Before it loads a period, it deletes the rows of that
period, then inserts them again, and both steps happen in one transaction. If anything fails
halfway, the table stays as it was before the run. However many times the script runs, the
table always holds the same 974 rates. The main loader in step 3 works the same way, one
daily batch at a time. dbt Labs describes the same goal for dbt models:

> "A dbt model is idempotent if it produces the same results whether you run it once or a
> hundred times."
>
> ([dbt docs: Idempotence in dbt](https://docs.getdbt.com/best-practices/idempotence))

## Real vs simulated rates

| Month | Simulated HUF / EUR | Real ECB | Difference |
|---|---:|---:|---:|
| 2025-01 | 401.90 | 411.73 | -2.4 % |
| 2025-06 | 383.42 | 402.08 | -4.6 % |
| 2025-09 | 364.39 | 391.63 | -7.0 % |
| 2025-12 | 369.43 | 384.97 | -4.0 % |

The simulator follows the real trend but runs 2 to 7 % lower. **Decision:** the models keep
the simulated rates, because the synthetic company priced its HUF orders with them. Switching
would shift every HUF amount and create false differences in the finance reconciliation.
The real loader stays in the project: swapping a source in the raw layer needs no change in
staging or intermediate.

The comparison query is saved with the other explorations, in
`analyses/exploration/intermediate/ecb/ecb_api_comparison.sql`. This is also a lesson about
real data: having a better source is not enough reason to switch to it. The rate has to match
the one the business actually used, otherwise the numbers stop agreeing with each other.

## How to run it

```bash
python api_ingestion/ecb_rates.py                      # 2025-01-01 until today
python api_ingestion/ecb_rates.py --start 2026-11-01   # a shorter period
```

## Learn more

- [ECB Data Portal: API overview](https://data.ecb.europa.eu/help/api/overview)
- [ECB Data Portal: Data queries](https://data.ecb.europa.eu/help/api/data)
- [ECB Data Portal: Euro foreign exchange reference rates](https://data.ecb.europa.eu/key-figures/ecb-interest-rates-and-exchange-rates/exchange-rates)
- [MNB: Documentation on the exchange rate web service](https://www.mnb.hu/letoltes/documentation-on-the-mnb-s-web-service-on-current-and-historic-exchange-rates.pdf)
- [Adózóna: Exchange rates for invoices in foreign currency (in Hungarian)](https://adozona.hu/afa/Arfolyamok_utvesztojeben__devizas_szamlak_k_Q6XZU8)
- [dbt docs: Idempotence in dbt](https://docs.getdbt.com/best-practices/idempotence)

## Next

Marts: dimensions and facts for finance, marketing, operations and CRM.