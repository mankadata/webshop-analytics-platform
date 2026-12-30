# Step 9 - Data quality tests

*Phase: Quality · Step 9 of 12*

## Goal

Turn the manual checks of steps 4, 6 and 8 into rules that dbt runs every time the warehouse
is built. A wrong number should stop the pipeline before a business user ever sees it.

## Why test the data, not only the code

In software, a test checks that the code does what it should. In a data warehouse that is not
enough, because the code can be right and the data still wrong. A source system changes a
format, a daily load stops, a supplier sends a country spelling nobody has seen before. None
of this is a bug in the SQL, but every one of them can put a wrong number into a report.

So dbt tests check the data itself. dbt describes them like this:

> "In particular, they are select statements that seek to grab "failing" records, ones that
> disprove your assertion."
>
> ([dbt docs: Add data tests to your DAG](https://docs.getdbt.com/docs/build/data-tests))

A test is a query that looks for the **bad rows**. If it returns nothing, the test passes. If
it returns rows, those rows are exactly the evidence of what is wrong, so the problem can be
found and fixed quickly.

Tests are also a form of documentation. Every assumption the model makes ("every order has a
customer", "the VAT rate of Romania is 21 % from August 2025") is written down as a test, and
the build proves every day that the assumption still holds. The numbers found during
profiling in step 4 are the baseline: they show what the tests have to catch.

## Result

```text
dbt test
Done. PASS=96 WARN=3 ERROR=0 SKIP=0 TOTAL=99
```

99 tests: 33 on the intermediate layer, 65 on the marts and one that checks the whole project
(personal data). The three warnings are known issues, kept visible on purpose:

- 35 order lines point to products that do not exist in the product list (DQ10),
- 4 products end the last day with negative stock (DQ14),
- no order in the last 7 days, because the daily load is not scheduled yet. Airflow will run
  it every day in step 12, and then this test becomes an error.

## Two kinds of test

dbt has two kinds of data tests, and the project uses both.

**Generic tests** are reusable. They are written once and then applied to any column with one
line of YAML. dbt ships four of them (`unique`, `not_null`, `accepted_values`,
`relationships`), and a project can write its own.

**Singular tests** are written for one specific rule. Each one is a single SQL file in the
`tests/` folder:

> "A singular data test, in its simplest form, is when you write a SQL query that returns
> failing rows, you can save that query in a .sql file within your test directory. It's now a
> data test, and it will be executed by the dbt test command."
>
> ([dbt docs: Add data tests to your DAG](https://docs.getdbt.com/docs/build/data-tests))

| Kind | Test | Tests | Rule |
|---|---|---:|---|
| generic, built in | `not_null` | 35 | the value is always filled in |
| generic, built in | `unique` | 27 | every key appears exactly once; also used for the grain of a table (month + country + channel in `fct_monthly_revenue`) |
| generic, built in | `relationships` | 17 | the referenced row exists: every order points to a customer, a date and a channel |
| generic, built in | `accepted_values` | 9 | only known codes: `order_status`, `segment`, `days_in_month` |
| generic, own | `non_negative` | 3 | costs, spend and line revenue are never negative |
| singular | 8 SQL files | 8 | business rules, see below |

### A generic test in YAML

Most tests are one line next to the column they protect. This one was added in step 8, when
the stock fact got its own supplier key: it proves that every supplier code in the fact exists
in the supplier dimension, so the inventory star can never point to a missing supplier.

```yaml
- name: fct_stock_daily
  columns:
    - name: supplier_code
      data_tests:
        - relationships:
            arguments:
              to: ref('dim_suppliers')
              field: supplier_code
```

### Writing my own generic test

dbt has no built-in test for "this number is never negative", so I wrote one. A generic test
is a small template with two arguments, the model and the column, and dbt fills them in for
every column that uses it
([`tests/generic/non_negative.sql`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/generic/non_negative.sql)):

```sql
{% test non_negative(model, column_name) %}

select *
from {{ model }}
where {{ column_name }} < 0

{% endtest %}
```

After that it is used like any built-in test: `data_tests: [non_negative]`.

### A singular test for a business rule

Some rules involve several tables and cannot be written as one line of YAML. This test checks
that the revenue of the order lines adds up to the invoiced order, so the two order facts of
step 8 always tell the same story
([`tests/assert_order_lines_add_up_to_orders.sql`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/assert_order_lines_add_up_to_orders.sql)):

```sql
with lines as (
    select order_id, sum(sales_eur) as lines_sales_eur
    from {{ ref('fct_order_items') }}
    where is_valid
    group by 1
)

select
    orders.order_id,
    orders.invoiced_net_eur,
    lines.lines_sales_eur
from {{ ref('fct_orders') }} as orders
join lines on lines.order_id = orders.order_id
where orders.invoiced_net_eur is not null
  and abs(orders.invoiced_net_eur - lines.lines_sales_eur) > 0.05
```

The query returns every order where the two numbers differ by more than 5 cents. The 5 cents
are a rounding tolerance, because the revenue is allocated to the lines and rounded on each
line.

### All singular tests

Each test name links to its SQL file on GitHub.

| Test | Business rule | Severity |
|---|---|---|
| [`assert_vat_rate_matches_country`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/assert_vat_rate_matches_country.sql) | each country's VAT rate is correct; Romania 19 % until 2025-07-31, 21 % after | error |
| [`assert_order_lines_add_up_to_orders`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/assert_order_lines_add_up_to_orders.sql) | revenue allocated to the lines equals the invoiced order | error |
| [`assert_reconciliation_matched_share`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/assert_reconciliation_matched_share.sql) | at least 95 % of paid orders reconcile across shop, payments and ERP | error |
| [`assert_delivery_after_order`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/assert_delivery_after_order.sql) | nothing is shipped before it is ordered, or delivered before it is shipped | error |
| [`assert_no_pii_in_marts`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/assert_no_pii_in_marts.sql) | no column tagged as personal data reaches a mart (step 10) | error |
| [`assert_gross_margin_in_range`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/assert_gross_margin_in_range.sql) | the monthly margin stays between 10 and 40 %; this would have caught the cost bug of step 8 | warn |
| [`assert_no_negative_stock_today`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/assert_no_negative_stock_today.sql) | no product ends the last day with negative stock | warn |
| [`assert_recent_orders`](https://github.com/mankadata/webshop-analytics-platform/blob/main/dbt/webshop_analytics/tests/assert_recent_orders.sql) | at least one order in the last 7 days, so a stopped load is noticed | warn |

The margin test is a good example of why business rules need their own tests. In step 8 the
margin seemed to fall from 27 % to 23 %, and the cause was a missing cost, not the business.
No `not_null` or `unique` test could have found it, because every value was there and every
key was unique. Only a rule that knows what a normal margin looks like can notice that a
number is not plausible.

## Error or warning

Every test has a severity. By default a failing test is an error, and it stops the build. A
test can also be set to only warn:

> "If `severity: warn`, dbt will skip the `error_if` condition entirely and jump straight to
> the `warn_if` condition. If the warn condition is met, the test warns; if it's not met, the
> test passes."
>
> ([dbt docs: severity, error_if, and warn_if](https://docs.getdbt.com/reference/resource-configs/severity))

The rule in this project is simple. An unknown problem stops the pipeline (`error`), because
nobody knows yet how much damage it does. A known problem that is already flagged in the data
is reported but does not block (`warn`). If known issues turned the build red every day,
people would learn to ignore red builds, and then a real error would also be ignored.

In a singular test, the severity is set in the first line of the SQL file:

```sql
{{ config(severity='warn') }}
```

## Tests in the pipeline

The tests are not a separate step that someone has to remember. The CI pipeline runs
`dbt build`, which builds every model and runs its tests right after it, in the order of the
lineage graph. If a test fails with an error, the models that depend on it are skipped, and
the build stops. The website and the dbt docs are only published when the build passes, so a
number on this site has always been tested first.

## Learn more

- [dbt docs: Add data tests to your DAG](https://docs.getdbt.com/docs/build/data-tests)
- [dbt docs: Writing custom generic data tests](https://docs.getdbt.com/best-practices/writing-custom-generic-tests)
- [dbt docs: severity, error_if, and warn_if](https://docs.getdbt.com/reference/resource-configs/severity)
- [dbt docs: Data test configurations](https://docs.getdbt.com/reference/data-test-configs)
- [dbt Learn course: dbt Fundamentals](https://learn.getdbt.com/courses/dbt-fundamentals)

## Next

Documentation: data dictionary, lineage and data governance.
