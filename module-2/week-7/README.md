## dbt Implementation on DuckDB

This project demonstrates how to build a **modern data warehouse** using:

* **dbt** (transformations)
* **DuckDB** (analytical database)
* **Docker Compose** (environment orchestration)

---

## Objective

1. Seed raw data into DuckDB
2. Build a dbt project
3. Transform data through:
   * **staging layer** -- in week-6
   * **mart layer (star schema)** -- in week-7
4. Explore data using tools such as **DBeaver**

---

## Architecture Overview

```
Raw Data → Staging → Marts (Star Schema)
```

Final models:

* `fact_sales`
* `dim_customer`
* `dim_product`
* `dim_date`

---

## Project Structure

```bash
.
├── app                    # Python app (data seeding)
│   ├── requirements.txt
│   └── seed.py
├── container             # Docker configurations
│   ├── app.Dockerfile
│   ├── dbt.Dockerfile
│   └── docker-compose.yml
├── data                  # DuckDB database files
└── dbt
```


---

## 3. Marts (`models/marts/`)

Open dbt_project.yml, then add this:

```yml
models:
  commerce_analytics:
    staging:
      +materialized: view
    marts:
      +materialized: table
```



The **mart layer** is the final transformation layer in the data pipeline.

Its purpose is to transform staging models into **business-ready datasets** that can be directly used for analytics, reporting, and BI tools (e.g., Metabase).

In this project, mart models are responsible for:

* aggregating and enriching data
* creating fact and dimension tables
* applying business logic
* organizing data into an analytics-friendly structure (star schema)

---

Create a `marts` directory within the `models` folder, then add the files listed below.



### `marts.yml`

Defines documentation and data tests for mart models.

```yaml
version: 2

models:
  - name: dim_customer
    columns:
      - name: customer_key
        tests: [not_null, unique]
      - name: customer_id
        tests: [not_null, unique]
      - name: email
        tests: [not_null]

  - name: dim_product
    columns:
      - name: product_key
        tests: [not_null, unique]
      - name: product_id
        tests: [not_null, unique]
      - name: price
        tests: [not_null]

  - name: dim_date
    columns:
      - name: date_key
        tests: [not_null, unique]
      - name: full_date
        tests: [not_null, unique]

  - name: fact_sales
    columns:
      - name: transaction_id
        tests: [not_null, unique]
      - name: customer_key
        tests: [not_null]
      - name: product_key
        tests: [not_null]
      - name: date_key
        tests: [not_null]
      - name: total_amount
        tests: [not_null]
```

It provides:

1. **documentation** for business-facing models
2. **data quality tests** to ensure reliability

For example:

* `dim_customer` should have exactly one row per customer
* `dim_product` should have exactly one row per product
* `dim_date` should have exactly one row per date
* `fact_sales` should represent transactional records with valid relationships

---

### `dim_customer.sql`

SQL: 

```sql

with customers as (

    select * from {{ ref('stg_raw_customers') }}

),

final as (

    select
        row_number() over (order by customer_id) as customer_key,
        customer_id,
        customer_name,
        email,
        city,
        country,
        case
            when country in ('USA', 'Canada') then 'North America'
            when country in ('UK', 'France', 'Germany') then 'Europe'
            when country in ('Japan', 'India') then 'Asia'
            else 'Other'
        end as region,
        case
            when country in ('USA', 'UK', 'Canada') then 'Consumer'
            else 'Standard'
        end as customer_segment,
        signup_date as effective_date,
        true as is_current
    from customers

)

select * from final

```

### `dim_product.sql`

SQL:

```sql
with products as (

    select *
    from {{ ref('stg_raw_products') }}

),

final as (

    select
        row_number() over (order by product_id) as product_key,
        product_id,
        product_name,
        category,
        current_price,
        standard_cost,
        case
            when current_price = 0 then null
            else round(((current_price - standard_cost) / current_price) * 100, 2)
        end as margin_percent,
        current_date as effective_date,
        true as is_current
    from products

)

select *
from final
```

---

### `dim_date.sql`

SQL:

```sql
with dates as (

    select *
    from {{ ref('stg_raw_dates') }}

),

final as (

    select
        cast(strftime(full_date, '%Y%m%d') as integer) as date_key,
        full_date,
        cast(strftime(full_date, '%w') as integer) as day_of_week,
        case cast(strftime(full_date, '%w') as integer)
            when 0 then 'Sunday'
            when 1 then 'Monday'
            when 2 then 'Tuesday'
            when 3 then 'Wednesday'
            when 4 then 'Thursday'
            when 5 then 'Friday'
            when 6 then 'Saturday'
        end as day_of_week_name,
        cast(strftime(full_date, '%d') as integer) as day_of_month,
        cast(strftime(full_date, '%m') as integer) as month_number,
        case cast(strftime(full_date, '%m') as integer)
            when 1 then 'January'
            when 2 then 'February'
            when 3 then 'March'
            when 4 then 'April'
            when 5 then 'May'
            when 6 then 'June'
            when 7 then 'July'
            when 8 then 'August'
            when 9 then 'September'
            when 10 then 'October'
            when 11 then 'November'
            when 12 then 'December'
        end as month_name,
        strftime(full_date, '%Y-%m') as year_month,
        cast(((cast(strftime(full_date, '%m') as integer) - 1) / 3) + 1 as integer) as quarter_number,
        'Q' || cast(cast(((cast(strftime(full_date, '%m') as integer) - 1) / 3) + 1 as integer) as varchar) as quarter_name,
        strftime(full_date, '%Y') || '-Q' || cast(cast(((cast(strftime(full_date, '%m') as integer) - 1) / 3) + 1 as integer) as varchar) as year_quarter,
        cast(strftime(full_date, '%Y') as integer) as year,
        case
            when cast(strftime(full_date, '%w') as integer) in (0, 6) then true
            else false
        end as is_weekend
    from dates

)

select *
from final
```

---

### `fact_sales.sql`

SQL:

```sql
with transactions as (

    select *
    from {{ ref('stg_raw_transactions') }}

),

customers as (

    select *
    from {{ ref('dim_customer') }}
    where is_current = true

),

products as (

    select *
    from {{ ref('dim_product') }}
    where is_current = true

),

dates as (

    select *
    from {{ ref('dim_date') }}

),

final as (

    select
        row_number() over (order by t.transaction_id) as sale_key,
        d.date_key,
        c.customer_key,
        p.product_key,
        t.transaction_id,
        t.quantity,
        p.current_price as unit_price,
        p.standard_cost as unit_cost,
        cast(t.quantity * p.current_price as decimal(10,2)) as total_amount,
        cast(t.quantity * p.standard_cost as decimal(10,2)) as total_cost,
        cast((t.quantity * p.current_price) - (t.quantity * p.standard_cost) as decimal(10,2)) as gross_profit
    from transactions t
    left join customers c
        on t.customer_id = c.customer_id
    left join products p
        on t.product_id = p.product_id
    left join dates d
        on t.transaction_date = d.full_date

)

select *
from final
```

---

### Run

```bash
dbt run --project-dir /workspace/commerce_analytics --select marts
```

---

### Build (run + test)

```bash
dbt build --project-dir /workspace/commerce_analytics --select marts
```

---

### Result

Example mart tables:

* `dim_customer` → customer profile & segmentation
* `dim_product` → product details
* `dim_date` → calendar attributes
* `fact_sales` → transactional facts

These models are now ready for:

* BI tools (Metabase)
* dashboards and reporting
* business analysis

---

## Generate Documentation

Run:

```bash
docker compose -f container/docker-compose.yml --profile docs up dbt-docs
```

Open in browser:

```
http://localhost:8080
```

---

## References

* dbt DuckDB adapter
  [https://github.com/duckdb/dbt-duckdb](https://github.com/duckdb/dbt-duckdb)

* Dockerizing dbt
  [https://medium.com/@vishnuteja639/modern-data-engineering-dockerizing-dbt-with-duckdb-for-faster-workflows-24e688855259](https://medium.com/@vishnuteja639/modern-data-engineering-dockerizing-dbt-with-duckdb-for-faster-workflows-24e688855259)
