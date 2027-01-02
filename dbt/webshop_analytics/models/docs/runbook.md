# Runbook: WebShop Pro data platform

What to do when something goes wrong. Every step here is safe to repeat, because every load
and every build is idempotent: running it again gives the same result, and never creates
duplicates.

All dbt commands run in `dbt/webshop_analytics`, and all pipeline commands in the project
root.

## First look

1. Open the failed run in **GitHub Actions** and find the first red step. The steps run in
   order, so the first error is usually the real one, and the later errors follow from it.
2. When the build fails, **nothing is published**. The website and the dbt docs keep showing
   the last good version, so the users never see half-built data.
3. Find the owner of the failing model. The owner is in the **Details** box of the model in
   the dbt docs (`meta.owner` and the group), and the group owners are listed in
   `models/_groups.yml`. Tell them what failed, and what the users will see in the meantime.

## A test fails with an error

An error test stops the build, and the models that depend on the failing one are skipped.

1. Rerun only the failing test, and show the failing rows:

   ```bash
   dbt test --select <test_name> --store-failures
   ```

   The failing rows are saved in a table, so they can be queried.
2. Decide what kind of problem it is:
   - **The data is wrong** (for example a new country spelling): fix the rule or the mapping
     seed in the intermediate layer, then rebuild.
   - **The rule is wrong** (the business really changed, like the Romanian VAT rate in
     2025): agree the new rule with the owner first, then update the test and the business
     rule in `business_rules.md` in the same commit.
3. Rebuild the model and everything after it:

   ```bash
   dbt build --select <model_name>+
   ```

## A test only warns

A warning does not stop the build. The three known warnings (unknown products, negative
stock, no recent orders) are expected, and they are documented in step 9 of the build log.
A **new** warning needs the same check as an error, but without time pressure.

## A contract fails

The core marts have an enforced contract, so dbt checks their columns and data types
before it builds them. A failed contract means that the model no longer returns what its
YAML promises, and a Power BI report that reads it would break.

1. The error message lists every column with its expected and actual type.
2. If the change was intended, update the YAML (`data_type`) and tell the consumers before
   the change is merged. If it was not intended, fix the SQL.

## A source is not fresh

```bash
dbt source freshness
```

A warning after 26 hours means that one daily load was missed, and an error after 50 hours
means two loads were missed. Check whether the export file arrived in `data/landing/`. If it
arrived, reload the day (below). If it did not arrive, the problem is in the source system,
so contact its owner. The ECB publishes no rates at weekends, so a gap from Friday to Monday
is normal.

## Reload one day

If a day was loaded badly, or a file arrived late, load it again:

```bash
python -m webshop_pipeline load --batch-id 2026-11-05                # all sources of that day
python -m webshop_pipeline load --batch-id 2026-11-05 --source shop  # one source only
```

The loader first deletes the rows of that batch, then inserts them again, in one
transaction. Then rebuild the models:

```bash
dbt build
```

## Rebuild everything

If the warehouse is in an unknown state, rebuild it from scratch:

```bash
python -m webshop_pipeline bootstrap --end-date 2026-11-08 --force   # drops and reloads the raw layer
cd dbt/webshop_analytics
dbt seed
dbt build
```

This is the same sequence that CI runs on every push, so it always gives the same warehouse.

## After the fix

- Write down what happened, what was done, and whether anything must change, for example a
  new test that would have caught the problem earlier.
- If the fix changed a rule or a definition, update the documentation in the same commit.
