# Step 8 - Marts

*Phase: Build · Step 8 of 12*

## Goal

Business-ready tables for the four teams, built as physical tables in the `marts` schema.
Every metric is defined once, so finance, marketing, operations and CRM get the same answer.

## Dimensional modelling in brief

The marts follow Kimball's dimensional modelling. Before the model of this project, this
section explains the main ideas it is built on.

### Facts, dimensions and grain

Kimball divides the world of a business into two kinds of data, measurements and their
context:

> "Dimensional modeling begins by dividing the world into measurements and context.
> Measurements are usually numeric and taken repeatedly. Numeric measurements are facts."
>
> ([Kimball Group: Fact tables and dimension tables](https://www.kimballgroup.com/2003/01/fact-tables-and-dimension-tables/))

> "Dimensional models focus on process measurement events, dividing data into either
> measurements or the "who, what, where, when, why, and how" descriptive context."
>
> ([Kimball Group: Star schemas and OLAP cubes](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/data-warehouse-architecture/star-schema/))

> **Why is orders a fact and customers a dimension?** A fact is a measurement of something
> that *happened* in a business process: an order, a payment, a stock movement. It has
> numbers, usually many rows, and each row describes one event. A dimension is the *context*
> of that event (who, what, where, when, how), with descriptive attributes you filter and
> group by. Quick test: "Is it a measurement?" -> fact. "Do I filter or group by it?" ->
> dimension.

The quick test is a good start, but two popular shortcuts are only partly true: "a fact never
changes later" and "if I can sum it, it is a fact". Kimball's own vocabulary shows why, with
two sets of three categories.

#### Three types of fact table

Kimball found that every fact table belongs to one of three types:

> "All fact tables are either transactional, periodic snapshots, or accumulating snapshots."
>
> ([The Kimball Group Reader, chapter 8: Fact table core concepts](https://oreilly.com/library/view/the-kimball-group/9781119216315/c08.xhtml))

| Type | One row is | Does the row change later? | In this project |
|---|---|---|---|
| Transaction | one event, such as a payment or a stock movement | no, it is written once | `fct_order_items` has this grain (one row per order line). The returned quantity is filled in later, when a return arrives. |
| Periodic snapshot | the state of something at regular intervals, such as the stock every day | no, a new period gets new rows | `fct_stock_daily` (stock per product and day), and the monthly summaries `fct_monthly_revenue`, `fct_marketing_channel_monthly` and `fct_customer_cohorts` |
| Accumulating snapshot | one process from start to end, such as an order or a loan application | yes, it is updated at every step | `fct_orders` works in a similar way: one row per order with its latest status, so the row changes when the order is shipped, delivered or returned |

So "a fact never changes later" is only true for transaction facts. An accumulating snapshot
is updated on purpose:

> "Type of fact table with multiple dates representing the major milestones of a relatively
> short-lived process or pipeline. The fact table is revisited and updated as activity occurs."
>
> ([The Data Warehouse Toolkit, glossary](https://www.oreilly.com/library/view/the-data-warehouse/9780471200246/go01.html))

`fct_orders` is a simple version of this: it keeps the latest status, but not yet a separate
date for every milestone (paid, shipped, delivered). Adding those dates would make it a full
accumulating snapshot.

#### Three kinds of additivity

> "The numeric measures in a fact table fall into three categories. The most flexible and
> useful facts are fully additive; additive measures can be summed across any of the
> dimensions associated with the fact table. Semi-additive measures can be summed across some
> dimensions, but not all; balance amounts are common semi-additive facts because they are
> additive across all dimensions except time. Finally, some measures are completely
> non-additive, such as ratios."
>
> ([Kimball Group: Additive, semi-additive, and non-additive facts](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/kimball-techniques/dimensional-modeling-techniques/additive-semi-additive-non-additive-fact/))

| Kind | Can be summed | In this project |
|---|---|---|
| Additive | across every dimension | `net_revenue_eur`, `quantity`, `units_sold`, `spend_eur`, `order_count` |
| Semi-additive | across some dimensions, but not across time | `stock_on_hand` in `fct_stock_daily`: the stock of all products today can be added up, but 10 units on Monday and 10 units on Tuesday are not 20 units. Across time it needs the last value or an average. |
| Non-additive | not at all | `retention_rate`, `roas`, `cac_eur`, `conversion_rate`, `avg_order_value_eur`, and `unique_customers` in `fct_monthly_revenue`, because the same customer can buy in two months and would be counted twice |

The non-additive measures are why the marts always store the parts next to the result:
`spend_eur` and `new_customers` next to `cac_eur`, `cohort_customers` and `active_customers`
next to `retention_rate`, `sessions` and `sessions_with_purchase` next to `conversion_rate`.
This is Kimball's own advice:

> "A good approach for non-additive facts is, where possible, to store the fully additive
> components of the non-additive measure and sum these components into the final answer set
> before calculating the final non-additive fact."
>
> ([Kimball Group: Dimensional modeling techniques](https://www.kimballgroup.com/?p=19197))

So a CAC for a whole year is total spend divided by total new customers, never the average
of twelve monthly CACs.

In Power BI, the same categories decide how a measure is written. A semi-additive measure such
as `stock_on_hand` needs a DAX function that picks one value in time, for example
`LASTNONBLANK` or `CLOSINGBALANCEMONTH`, instead of a simple `SUM` over the days. A
non-additive measure such as CAC or ROAS is calculated from its parts with `DIVIDE`
(total spend divided by total new customers), instead of averaging the monthly values with
`AVERAGE`. Microsoft's guidance for fact tables uses the same three types:
[Dimensional modeling in Microsoft Fabric Warehouse: Fact tables](https://learn.microsoft.com/en-us/fabric/data-warehouse/dimensional-modeling-fact-tables).

> **Grain first.** Every mart states its grain in its first line: "one row per order",
> "one row per product and day". Mixing grains in one table is the most common cause of
> double-counted revenue.

Dimensional models come in three common shapes. The names describe what the model looks like
on a diagram, and each shape solves a different problem.

### Star schema

A star schema has one fact table in the middle and its dimension tables around it, like the
points of a star. Every dimension joins directly to the fact, so any question needs only one
join per dimension. The dimensions are denormalized: a product table holds the product name,
its category and its brand in one row, even if the same category name is repeated on many
rows.

> "In a star schema, there's one central fact table that can join to relevant dimension
> tables."
>
> ([dbt docs: Dimensional modeling](https://docs.getdbt.com/terms/dimensional-modeling))

This is the simplest shape, and the easiest one for business users and BI tools to work with.

### Snowflake schema

A snowflake schema is a star where some dimensions are split into further tables. Instead of
keeping the category in the product table, the product points to a separate category table,
and the category might point to a department table. The dimensions are normalized, so every
piece of information is stored only once, but a question needs more joins to reach it.

> "A snowflake schema is simply an extension of a star schema; dimension tables link to other
> dimension tables making it form a snowflake-esque shape."
>
> ([dbt docs: Dimensional modeling](https://docs.getdbt.com/terms/dimensional-modeling))

A snowflake saves storage and keeps hierarchies in one place, but it is harder to read and
slower to query. With modern columnar warehouses storage is cheap, so most teams only
snowflake a dimension when there is a clear reason.

### Galaxy schema

A galaxy schema, also called a fact constellation, has several fact tables that share the
same dimensions. Each fact table is a star of its own, and the stars are connected through
their conformed dimensions:

> "Galaxy schema, also called fact constellation, is when you have multiple fact tables that
> share the same dimensions. Think of it as multiple star schemas connected through common
> dimensions."
>
> ([Holistics docs: Galaxy schema](https://docs.holistics.io/docs/modeling/modeling-patterns/galaxy-schema))

> "A galaxy schema, also known as a fact constellation, features several fact tables that
> share conformed dimensions, such as separate sales and inventory facts joining to the same
> date and product dimensions."
>
> ([Teradata: What is a star schema?](https://www.teradata.com/insights/data-architecture/what-is-a-star-schema))

So a galaxy is not a replacement for the star. It is what a dimensional model looks like when
it covers more than one business process. dbt Labs does not use the word galaxy, but its guides
on dimensional modelling build on the same Kimball idea, the conformed dimension (see Learn
more).

### Conformed dimensions

The idea that holds a galaxy together is the conformed dimension: a dimension that is built
once and used by every fact that needs it. Kimball defines it like this:

> "Conformed dimensions are common, standardized, master dimensions that are managed once in
> the extract, transformation, and load (ETL) system and then reused by multiple fact tables.
> Conformed dimensions deliver consistent descriptive attributes across dimensional models.
> They support the ability to drill across and integrate data from multiple business
> processes."
>
> ([Kimball Group: The bus architecture](https://www.kimballgroup.com/?p=19451))

In this project this means that `dim_date`, `dim_customers` or `dim_products` exist only once, in
the `core` folder, and every fact that needs them joins to the same table. March 2026 is the
same month for finance, marketing and operations, and a customer is the same customer in a CRM
report and in a finance report.

> **Why one set of conformed dimensions and not one star per team?** If marketing and finance
> had their own customer table, the same customer could look different in their reports, and
> the company would be back to "three answers to one question". The conformed dimensions live
> in the `core` folder; team folders only aggregate on top of them (Kimball's bus architecture).

### Star, snowflake and galaxy compared

| | Star | Snowflake | Galaxy |
|---|---|---|---|
| Fact tables | one | one | several |
| Dimensions | denormalized, join directly to the fact | normalized, can join to other dimensions | conformed dimensions, reused by every fact |
| Joins per question | few | more | few, as in a star |
| Strength | simple, fast, easy for BI tools | no repeated data, clear hierarchies | several business processes with one consistent set of dimensions |
| Weakness | some repeated values in dimensions | harder to read, slower to query | more tables to design and keep consistent |
| In this project | every fact is a clean star | none (the one branch was removed, see below) | the whole model |

## The model in this project

The marts form a galaxy schema: six fact tables (light blue), one for each business process
and grain, built on one set of conformed dimensions (green). The grey frames group the two
kinds of table. `dim_customer_segments` is the only dimension outside the core: it belongs to
the CRM team and adds the RFM segment to every customer.

```mermaid
flowchart LR
    subgraph FACTS["Facts · one per business process and grain"]
        direction TB
        F1[fct_orders]
        F2[fct_order_items]
        F3[fct_stock_daily]
        F4[fct_monthly_revenue]
        F5[fct_marketing_channel_monthly]
        F6[fct_customer_cohorts]
    end
    subgraph CONF["Conformed dimensions · core, built once"]
        direction TB
        D1([dim_date])
        D2([dim_month])
        D3([dim_customers])
        D4([dim_products])
        D5([dim_suppliers])
        D6([dim_channels])
    end
        D7([dim_customer_segments · CRM])
    F1 --- D1
    F1 --- D3
    F1 --- D6
    F1 --- D7
    F2 --- D1
    F2 --- D3
    F2 --- D4
    F2 --- D6
    F2 --- D7
    F3 --- D1
    F3 --- D4
    F3 --- D5
    F4 --- D2
    F4 --- D6
    F5 --- D2
    F5 --- D6
    F6 --- D2
    classDef fact fill:#dbeafe,stroke:#3b6fb6,color:#1b2430
    classDef dim fill:#dcf2e3,stroke:#2f7d4a,color:#1b2430
    class F1,F2,F3,F4,F5,F6 fact
    class D1,D2,D3,D4,D5,D6,D7 dim
    style FACTS fill:#f1f1f1,stroke:#b5b5b5
    style CONF fill:#f1f1f1,stroke:#b5b5b5
```

### One star per business process

The webshop has several business processes, and each one has its own grain: an order, an
order line, a product on a day, a month, a channel in a month, a customer cohort. Putting all
of them into one fact table would mix these grains, and mixed grains are how revenue gets
counted twice. So every process gets its own fact table, and each fact with its dimensions is
a star.

The diagram below draws each star in its own grey frame. A dimension with the same name in two
frames is the same physical table: `dim_date` in the orders star and in the inventory star is
one table, used twice. This is exactly what makes it a conformed dimension.

```mermaid
flowchart TB
    subgraph ORD["Orders star · finance and CRM"]
        direction LR
        o_date([dim_date]) --- o_fact[fct_orders]
        o_cust([dim_customers]) --- o_fact
        o_seg([dim_customer_segments]) --- o_fact
        o_fact --- o_chan([dim_channels])
    end
    subgraph ITM["Order lines star · finance and operations"]
        direction LR
        l_date([dim_date]) --- l_fact[fct_order_items]
        l_cust([dim_customers]) --- l_fact
        l_seg([dim_customer_segments]) --- l_fact
        l_fact --- l_prod([dim_products])
        l_fact --- l_chan([dim_channels])
    end
    subgraph INV["Inventory star · operations"]
        direction LR
        i_date([dim_date]) --- i_fact[fct_stock_daily]
        i_fact --- i_prod([dim_products])
        i_fact --- i_supp([dim_suppliers])
    end
    subgraph FIN["Monthly revenue star · finance"]
        direction LR
        f_month([dim_month]) --- f_fact[fct_monthly_revenue] --- f_chan([dim_channels])
    end
    subgraph MKT["Marketing star · marketing"]
        direction LR
        m_month([dim_month]) --- m_fact[fct_marketing_channel_monthly] --- m_chan([dim_channels])
    end
    subgraph RET["Retention star · CRM"]
        direction LR
        r_month([dim_month]) --- r_fact[fct_customer_cohorts]
    end
    ORD ~~~ ITM ~~~ INV ~~~ FIN ~~~ MKT ~~~ RET
    classDef fact fill:#dbeafe,stroke:#3b6fb6,color:#1b2430
    classDef dim fill:#dcf2e3,stroke:#2f7d4a,color:#1b2430
    class o_fact,l_fact,i_fact,f_fact,m_fact,r_fact fact
    class o_date,o_cust,o_seg,o_chan,l_date,l_cust,l_seg,l_prod,l_chan,i_date,i_prod,i_supp,f_month,f_chan,m_month,m_chan,r_month dim
    style ORD fill:#f1f1f1,stroke:#b5b5b5
    style ITM fill:#f1f1f1,stroke:#b5b5b5
    style INV fill:#f1f1f1,stroke:#b5b5b5
    style FIN fill:#f1f1f1,stroke:#b5b5b5
    style MKT fill:#f1f1f1,stroke:#b5b5b5
    style RET fill:#f1f1f1,stroke:#b5b5b5
```

When I drew the finished tables as a diagram, I noticed a mistake in my first version of the
model. The stock fact reached the supplier only through the product: `fct_stock_daily` joined
`dim_products`, and `dim_products` joined `dim_suppliers`. A dimension joining another
dimension is a snowflake (yellow below), so the inventory star was not a clean star.

```mermaid
flowchart TB
    subgraph BEFORE["Before · snowflake branch"]
        direction LR
        b_stock[fct_stock_daily] --- b_prod([dim_products]) --- b_supp([dim_suppliers])
    end
    subgraph AFTER["Now · clean star"]
        direction LR
        a_prod([dim_products]) --- a_stock[fct_stock_daily] --- a_supp([dim_suppliers])
    end
    BEFORE ~~~ AFTER
    classDef fact fill:#dbeafe,stroke:#3b6fb6,color:#1b2430
    classDef dim fill:#dcf2e3,stroke:#2f7d4a,color:#1b2430
    classDef snow fill:#fdf3c4,stroke:#b8962e,color:#1b2430
    class b_stock,a_stock fact
    class a_prod,a_supp dim
    class b_prod,b_supp snow
    style BEFORE fill:#f1f1f1,stroke:#b5b5b5
    style AFTER fill:#f1f1f1,stroke:#b5b5b5
```

I corrected it: the stock fact now carries the `supplier_code` itself, so `dim_suppliers`
joins the fact directly, and a test (`relationships` to `dim_suppliers`) checks that every
key exists. The product table still shows the supplier as a plain attribute, for anyone who
only looks at products.

The star is the better choice here because the marts are read by Power BI. In a snowflake, a
filter has to travel from one dimension through another before it reaches the fact, so a
supplier slicer would filter the stock only through the product table. This makes the
relationships harder to follow and the measures harder to check. In a star, every dimension
is one step away from the fact, so every filter works the same, simple way.

This is a learning project, and I think it is fine to make mistakes in it and learn from
them. So the model contains later changes and experiments, and it is not perfect, but every
change is documented, together with the reason behind it.

### Monthly facts and the month dimension

Three facts have a monthly grain: `fct_monthly_revenue`, `fct_marketing_channel_monthly` and
`fct_customer_cohorts`. They are monthly on purpose, because the KPI catalogue of step 1
defines these numbers per month. Finance closes and reports its revenue by month, marketing
plans its budget and judges ROAS and CAC by month, and retention is measured in months since
the first order. On a single day there are only a handful of new customers per channel, so a
daily CAC would jump up and down and say little. The daily detail is not lost: orders are
available per day in `fct_orders`, and ad spend per day in the intermediate layer.

A monthly row cannot join to a calendar that has one row per day, because one month matches
about thirty days. Kimball has a ready answer for this, the shrunken rollup dimension: a
smaller version of a dimension, cut from the base dimension at a higher level.

> "Shrunken dimensions are conformed dimensions that are a subset of rows and /or columns of a
> base dimension. Shrunken rollup dimensions are required when constructing aggregate fact
> tables."
>
> ([Kimball Group: Shrunken rollup dimensions](https://www.kimballgroup.com/?p=19270))

He also gives the exact example:

> "For example, a Month dimension would be a shrunken dimension of the Date dimension."
>
> ([Kimball Group: Design Tip #137, Creating and managing shrunken dimensions](https://www.kimballgroup.com/2011/08/design-tip-137-creating-and-managing-shrunken-dimensions/))

So the project has a `dim_month` table, with one row per month. It is built from `dim_date`
itself, so its year, quarter and month values are exactly the same as in the daily calendar,
and it is a conformed dimension too. The three monthly facts join to it on
`first_day_of_month`, and the relationship also works in Power BI. A test checks that every
month in `dim_date` exists in `dim_month`, so the two calendars can never drift apart.

### The finished tables

The diagram shows every mart with its keys and its most important columns. **PK** is the
primary key (the column or columns that identify one row), **FK** is a foreign key (a column
that points to a dimension). A line with one bar on one end and a fork on the other means
"one to many": one date has many orders, one product has many order lines. The full list of
columns is in the [dbt docs](https://mankadata.github.io/webshop-analytics-platform/dbt-docs/).

```mermaid
erDiagram
    dim_date ||--o{ fct_orders : "order_date"
    dim_customers ||--o{ fct_orders : "customer_key"
    dim_channels ||--o{ fct_orders : "marketing_channel"
    fct_orders ||--|{ fct_order_items : "order_id"
    dim_products ||--o{ fct_order_items : "product_id"
    dim_date ||--o{ fct_order_items : "order_date"
    dim_customers ||--o{ fct_order_items : "customer_key"
    dim_channels ||--o{ fct_order_items : "marketing_channel"
    dim_suppliers ||--o{ fct_stock_daily : "supplier_code"
    dim_products ||--o{ fct_stock_daily : "product_id"
    dim_date ||--o{ fct_stock_daily : "date_day"
    dim_channels ||--o{ fct_marketing_channel_monthly : "channel"
    dim_channels ||--o{ fct_monthly_revenue : "marketing_channel"
    dim_month ||--o{ fct_monthly_revenue : "month"
    dim_month ||--o{ fct_marketing_channel_monthly : "month"
    dim_month ||--o{ fct_customer_cohorts : "cohort_month"
    dim_customer_segments ||--o{ fct_orders : "customer_key"
    dim_customer_segments ||--o{ fct_order_items : "customer_key"

    dim_date {
        date date_day PK
        int year
        int month
        date first_day_of_month
        bool is_weekend
    }
    dim_customers {
        int customer_key PK
        text customer_type
        text country_code
        text loyalty_tier
        date first_order_date
        numeric lifetime_revenue_eur
    }
    dim_products {
        int product_id PK
        text sku
        text product_name
        text category_code
        text supplier_code
        numeric list_price_eur
    }
    dim_month {
        date first_day_of_month PK
        int year
        int month
        text month_name
        int days_in_month
    }
    dim_suppliers {
        text supplier_code PK
        text supplier_name
        text country_code
        numeric avg_lead_time_days
    }
    dim_channels {
        text channel PK
        text channel_name
        text channel_group
        bool has_ad_spend
    }
    fct_orders {
        int order_id PK
        date order_date FK
        int customer_key FK
        text marketing_channel FK
        text order_status
        numeric net_revenue_eur
        numeric gross_margin_eur
    }
    fct_order_items {
        int order_item_id PK
        int order_id FK
        int product_id FK
        date order_date FK
        int customer_key FK
        text marketing_channel FK
        int quantity
        numeric sales_eur
        numeric cost_of_goods_eur
    }
    fct_stock_daily {
        int product_id PK, FK
        date date_day PK, FK
        text supplier_code FK
        int units_sold
        int stock_on_hand
        bool is_stockout
    }
    fct_marketing_channel_monthly {
        date month PK, FK
        text channel PK, FK
        numeric spend_eur
        int new_customers
        numeric net_revenue_eur
    }
    fct_monthly_revenue {
        date month PK, FK
        text shipping_country PK
        text marketing_channel PK, FK
        int order_count
        numeric net_revenue_eur
    }
    dim_customer_segments {
        int customer_key PK
        text segment
        int frequency
        numeric monetary_eur
        int recency_days
    }
    fct_customer_cohorts {
        date cohort_month PK, FK
        int months_since_first_order PK
        int cohort_customers
        numeric retention_rate
    }
```

A few things the diagram makes visible:

- **The order facts have two grains.** `fct_orders` has one row per order, `fct_order_items`
  one row per order line, and every line belongs to exactly one order. Revenue by product is
  read from the lines, revenue by customer or channel from the orders.
- **Some keys have two or three columns.** The stock fact has one row per product and day, so
  the product and the date together identify a row. The monthly facts work the same way with
  the month and the channel (and the country for revenue).
- **Every foreign key points to a dimension, never to another dimension.** This is what makes
  each star clean, and dbt tests check every one of these relationships in each build.
- **The CRM tables work at two levels.** `dim_customer_segments` has one row per customer and
  joins the order facts on `customer_key`. `fct_customer_cohorts` is already aggregated to
  cohort month and months since the first order, so it holds counts and rates, not customers.

## Enterprise bus matrix

The galaxy diagram and the bus matrix describe the same model in two ways. The diagram is the
picture: which tables exist and how they are joined. The bus matrix is Kimball's planning
table: the business processes in the rows, the conformed dimensions in the columns, and a tick
where a process uses a dimension. Kimball designs a warehouse with the bus matrix first, and the
result of that design is a galaxy. So the matrix is not a second model, it is the plan of the
galaxy above, written as a table.

A tick means that the fact table holds the key of that dimension and a dbt test checks the
relationship.

| Fact (business process) | date | month | customers | segments | products | suppliers | channels | Team |
|---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|---|
| `fct_orders` (sales) | ✅ | | ✅ | ✅ | | | ✅ | finance, CRM |
| `fct_order_items` (sales by product) | ✅ | | ✅ | ✅ | ✅ | | ✅ | finance, operations |
| `fct_stock_daily` (inventory) | ✅ | | | | ✅ | ✅ | | operations |
| `fct_monthly_revenue` (monthly revenue) | | ✅ | | | | | ✅ | finance |
| `fct_marketing_channel_monthly` (marketing) | | ✅ | | | | | ✅ | marketing |
| `fct_customer_cohorts` (retention) | | ✅ | | | | | | CRM |

### Why a bus matrix

The bus matrix is Kimball's main planning tool for a warehouse with several business
processes. It is a simple table, but it answers two questions at once:

> "The rows of the matrix are business processes and the columns are dimensions. The shaded
> cells of the matrix indicate whether a dimension is associated with a given business
> process. The design team scans each row to test whether a candidate dimension is
> well-defined for the business process and also scans each column to see where a dimension
> should be conformed across multiple business processes."
>
> ([Kimball Group: Enterprise data warehouse bus matrix](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/kimball-techniques/dimensional-modeling-techniques/enterprise-data-warehouse-bus-matrix/))

Read across a row, the matrix shows what one fact can be analysed by: stock can be analysed by
date, product and supplier, but not by customer. Read down a column, it shows which facts use
the same conformed dimension: `dim_date` is used by the three daily facts and `dim_month` by
the three monthly ones, and `dim_customers` is used by both order facts, so a customer in a
CRM report is the same customer as in a finance report.

Kimball also uses the matrix to decide the order of the work:

> "Besides the technical design considerations, the bus matrix is used as input to prioritize
> DW/BI projects with business management as teams should implement one row of the matrix at
> a time."
>
> ([Kimball Group: Enterprise data warehouse bus matrix](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/kimball-techniques/dimensional-modeling-techniques/enterprise-data-warehouse-bus-matrix/))

So in this project the matrix has three roles:

- **A design check.** Every cell is a decision. An empty cell means that the dimension does
  not describe that process at its grain, not that it was forgotten.
- **A communication tool.** A business user can read it without knowing SQL. Each row started
  as a team's question in the report inventory of step 1, so the matrix shows how those
  questions became tables.
- **A plan.** The warehouse can grow one row at a time. A new business process, for example
  returns or customer service, becomes a new row that reuses the conformed dimensions that
  already exist, without rebuilding them.

## From the warehouse to Power BI

The marts are where two platforms meet. dbt builds the tables in the warehouse, and Power BI
reads them into its own semantic model, where it defines the relationships between the tables
and calculates the measures. A good mart has to work on both sides of this border, and the
two sides do not give exactly the same advice.

dbt Labs' own guide for marts recommends wide tables for projects without its Semantic Layer:

> "In a project without the Semantic Layer we recommend you denormalize heavily, per the best
> practices below."
>
> ([dbt docs: How we structure our dbt projects, Marts](https://docs.getdbt.com/best-practices/how-we-structure/4-marts))

A wide table is easy to query with SQL: everything is in one place, and no joins are needed.
Power BI works differently. Its engine is built around dimensions for filtering and grouping
and facts for the numbers, and Microsoft recommends the star schema for it:

> "As a data model for Power BI the star schema is highly recommended. A star schema is a
> mature modeling approach widely adopted by relational data warehouses."
>
> ([Microsoft Learn: Build the data model for Power BI](https://learn.microsoft.com/en-us/training/modules/build-power-bi-report/2-build-data-model))

The difference is easy to see in a report. With conformed dimensions, one slicer on
`dim_date` or `dim_products` filters every fact on the page at the same time. With separate
wide tables, each table needs its own date column and its own slicer, and the numbers on one
page can easily disagree. DAX measures are also simpler when they always aggregate a fact and
filter through a dimension.

So the project follows both pieces of advice where each one fits. The core of the marts is a
galaxy of clean stars with six conformed dimensions, because the main consumers are Power BI
reports. The monthly facts are ready-made, wider summaries that are also easy to query with
SQL. As a Power BI developer, I know what the semantic model on the other side needs, so I
design the marts for it instead of leaving the remodelling to every report.

## Definitions that matter

| Term | Count | Definition |
|---|---:|---|
| registered person | 5,106 | one person may have several accounts (same e-mail) |
| person with an order | 4,405 | placed at least one order, paid or not |
| buyer | 4,385 | at least one paid and invoiced order |
| net revenue | | ERP invoice net amount (without VAT) minus credit notes, in EUR at the order-day rate |

## What the marts say

| Team | Finding |
|---|---|
| Finance | Net revenue 2.10 M EUR in 2025 and 2.17 M EUR in 2026 (to 8 Nov). Gross margin a stable ~23 %. Electronics brings half of the sales at the lowest margin (21.8 %), books the highest (31.1 %). |
| Marketing | Paid search: ROAS 7.4, CAC 133 EUR. Paid social: ROAS 4.7, CAC 226 EUR, the most expensive new customer. E-mail costs 8 EUR per new customer. |
| Operations | Stockout on 0.7 % of product-days. 94 products were negative at some point, because sales are booked before the goods receipt. |
| CRM | 75 % of buyers come back and bring 93 % of revenue. Champions are 12 % of customers and 38 % of revenue; 734 customers (769 k EUR) are at risk. Retention is ~20 % after 1, 3 and 6 months. |

## A data error that almost became a business decision

The first margin check showed **27.4 % in 2025 falling to 23.2 % in 2026**. The cause was not
the business: 23 products sold from the opening stock had no purchase order, so their cost was 0.
Taking the cost from the stock movements instead, the margin is **23.5 % and 23.2 %**, which
is stable. A test now guards it (step 9).

> **Privacy by design.** `dim_customers` holds no names, e-mails or phone numbers. Personal
> data stays in the intermediate layer; the marts carry only what analysis needs.

## Learn more

- [dbt docs: Dimensional modeling](https://docs.getdbt.com/terms/dimensional-modeling)
- [dbt docs: How we structure our dbt projects, Marts](https://docs.getdbt.com/best-practices/how-we-structure/4-marts)
- [dbt blog: Building a Kimball dimensional model with dbt](https://docs.getdbt.com/blog/kimball-dimensional-model)
- [dbt Labs blog: How I set up my conformed dimensional models](https://www.getdbt.com/blog/conformed-dimensional-models)
- [dbt Labs: A complete guide to dimensional modeling with dbt](https://www.getdbt.com/blog/guide-to-dimensional-modeling)
- [Kimball Group: Fact tables and dimension tables](https://www.kimballgroup.com/2003/01/fact-tables-and-dimension-tables/)
- [Kimball Group: Star schemas and OLAP cubes](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/data-warehouse-architecture/star-schema/)
- [Kimball Group: Additive, semi-additive, and non-additive facts](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/kimball-techniques/dimensional-modeling-techniques/additive-semi-additive-non-additive-fact/)
- [Kimball Group: Dimensional modeling techniques (all fact table types)](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/kimball-techniques/dimensional-modeling/)
- [Microsoft Learn: Dimensional modeling in Fabric Warehouse, fact tables](https://learn.microsoft.com/en-us/fabric/data-warehouse/dimensional-modeling-fact-tables)
- Ralph Kimball, Margy Ross: *The Data Warehouse Toolkit* (3rd edition), chapter 1: Fact tables for measurements, Dimension tables for descriptive context
- [Kimball Group: Enterprise data warehouse bus matrix](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/kimball-techniques/dimensional-modeling-techniques/enterprise-data-warehouse-bus-matrix/)
- [Kimball Group: The bus architecture and conformed dimensions](https://www.kimballgroup.com/?p=19451)
- [Kimball Group: Shrunken rollup dimensions](https://www.kimballgroup.com/?p=19270)
- [Kimball Group: Design Tip #137, Creating and managing shrunken dimensions](https://www.kimballgroup.com/2011/08/design-tip-137-creating-and-managing-shrunken-dimensions/)
- [Microsoft Learn: Understand star schema and the importance for Power BI](https://learn.microsoft.com/power-bi/guidance/star-schema)
- [Holistics docs: Galaxy schema](https://docs.holistics.io/docs/modeling/modeling-patterns/galaxy-schema)
- [Teradata: What is a star schema?](https://www.teradata.com/insights/data-architecture/what-is-a-star-schema)

## Next

Tests: proving that the cleaning and the business rules really work.
