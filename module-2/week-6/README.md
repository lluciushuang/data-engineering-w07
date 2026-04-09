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

## Getting Started

### 1. Start services

Create and checkout to your new branch: `week-6/your-name`.

From `module-2/labs/data-warehouse/`:

```bash
docker compose -f container/docker-compose.yml up -d
```

This command starts the `dbt_runner` container.

---

### 2. Enter the dbt container

```bash
docker compose -f container/docker-compose.yml exec dbt bash
```

You can now run `dbt` commands inside the container.

---

## Initialize dbt Project

```bash
dbt init commerce_analytics
```

This creates:

```bash
dbt/commerce_analytics/
```

Project structure:

```sh
└── dbt
    ├── commerce_analytics
    │   ├── dbt_project.yml
    │   ├── models
    │   │   ├── staging
    │   ├── seeds
    │   ├── snapshots
    │   └── tests
    ├── .dbt              # profiles.yml (connection config)
    ├── logs
    └── placeholder.txt
```

---

Open dbt_project.yml, then add this:

```yml
models:
  commerce_analytics:
    staging:
      +materialized: view
```

## Configure DuckDB Connection

Edit:

```
dbt/.dbt/profiles.yml
```

Update:

```yaml
dev:
  type: duckdb
  path: /data/dev.duckdb
```

---

## Validate Setup

```bash
dbt debug --project-dir /workspace/commerce_analytics
```

If successful, dbt is connected to DuckDB.

---

## Seed Raw Data (Python)

From a new terminal, go to `labs/data-warehouse`.

Run:

```bash
docker compose -f container/docker-compose.yml run --rm seed_app python /app/seed.py setup
```

Or rebuild the image if needed:

```bash
docker compose -f container/docker-compose.yml run --rm --build seed_app python /app/seed.py setup
```

This command creates the `customers`, `products`, and `transactions` tables in DuckDB using the provided CSV files.

---

## Verify Data

We can verify the tables using DBeaver.

### Steps:

1. Open DBeaver
2. Create a new connection → **DuckDB**
3. Choose **File-based connection**
4. Set the path:

```text
{your-parent-directory}/data-engineering-course/module-2/labs/data-warehouse/data/dev.duckdb
```

![](./assets/dbeaver-source-path.png)

---

### Result

Successful connection:

![](./assets/dbeaver-connect.png)

List of tables:

* customers
* products
* transactions

![](./assets/dbeaver-list-tables.png)

---

## dbt Modeling Layers

### 1. Raw (Source)

Raw tables loaded into DuckDB:

* customers
* products
* transactions

---

### 2. Staging (`models/staging/`)

The **staging layer** is the first transformation layer after the raw data source.

Its purpose is to transform raw tables into **clean, consistent, and reliable inputs** for downstream models.

In this project, staging models are responsible for:

* deduplication
* column renaming
* data cleaning
* standardizing data types and formats

---

### `sources.yml`

Defines the raw source tables:

```yaml
version: 2

sources:
  - name: raw
    schema: main
    tables:
      - name: customers
      - name: products
      - name: transactions
```

Use:

* `source()` for raw tables
* `ref()` for dbt models

---

### `staging.yml`

Defines documentation and data tests for staging models.


```yaml
version: 2

models:
  - name: stg_raw_customers
    columns:
      - name: customer_id
        tests: [not_null, unique]
      - name: email
        tests: [not_null, unique]

  - name: stg_raw_products
    columns:
      - name: product_id
        tests: [not_null, unique]
      - name: price
        tests: [not_null]
      - name: cost
        tests: [not_null]

  - name: stg_raw_transactions
    columns:
      - name: transaction_id
        tests: [not_null, unique]
      - name: customer_id
        tests: [not_null]
      - name: product_id
        tests: [not_null]
      - name: transaction_date
        tests: [not_null]
      - name: total_amount
        tests: [not_null]

  - name: stg_raw_dates
    columns:
      - name: full_date
        tests: [not_null, unique]
```

It gives dbt two important things:

1. **documentation**
2. **data quality tests**

For example:

* `stg_raw_customers` should have exactly one row per `customer_id`
* `stg_raw_products` should have exactly one row per `product_id`
* `stg_raw_transactions` should have exactly one row per `transaction_id`

---

### `stg_raw_customers.sql`

SQL:

```sql
with source as (

    select *
    from {{ source('raw', 'customers') }}

),

cleaned as (

    select
        trim(customer_id) as customer_id,
        trim(name) as customer_name,
        lower(trim(email)) as email,
        trim(city) as city,
        trim(country) as country,
        cast(
            coalesce(
                try_strptime(trim(signup_date), '%Y-%m-%d'),
                try_strptime(trim(signup_date), '%Y/%m/%d'),
                try_strptime(trim(signup_date), '%d-%m-%Y'),
                try_strptime(trim(signup_date), '%m/%d/%Y'),
                try_strptime(trim(signup_date), '%b %d, %Y'),
                try_strptime(trim(signup_date), '%b %d, %Y'),
                try_strptime(trim(signup_date), '%B %d, %Y'),
                try_strptime(trim(signup_date), '%d %b %Y'),
                try_strptime(trim(signup_date), '%d %B %Y')
            ) as date
        ) as signup_date
    from source

),

deduplicated as (

    select
        *,
        row_number() over (
            partition by customer_id
            order by signup_date desc nulls last, email desc
        ) as row_num
    from cleaned

)

select
    customer_id,
    customer_name,
    email,
    city,
    country,
    signup_date
from deduplicated
where row_num = 1
```


Run:

```bash
dbt run --project-dir /workspace/commerce_analytics --select stg_raw_customers
```

Result:

![](./assets/stg_raw_customers-run.png)

View in DBeaver:

![](./assets/stg_raw_customers-views.png)

Build:

```bash
dbt build --project-dir /workspace/commerce_analytics --select stg_raw_customers
```

![](./assets/stg_raw_customers-build.png)

---

### `stg_raw_products.sql`

SQL script:

```sql
with source as (

    select *
    from {{ source('raw', 'products') }}

),

cleaned as (

    select
        trim(product_id) as product_id,
        trim(name) as product_name,
        trim(category) as category,

        try_cast(
            nullif(
                trim(
                    regexp_replace(
                        regexp_replace(
                            regexp_replace(lower(price), 'usd|\\$', '', 'g'),
                            ',',
                            '',
                            'g'
                        ),
                        'rp',
                        '',
                        'g'
                    )
                ),
                ''
            ) as decimal(18,2)
        ) as price,

        try_cast(
            nullif(
                trim(
                    regexp_replace(
                        regexp_replace(
                            regexp_replace(lower(cost), 'usd|\\$', '', 'g'),
                            ',',
                            '',
                            'g'
                        ),
                        'rp',
                        '',
                        'g'
                    )
                ),
                ''
            ) as decimal(18,2)
        ) as cost

    from source

),

deduplicated as (

    select
        *,
        row_number() over (
            partition by product_id
            order by price desc nulls last, cost desc nulls last, product_name desc
        ) as row_num
    from cleaned

)

select
    product_id,
    product_name,
    category,
    price,
    cost
from deduplicated
where row_num = 1

```


Run:

```bash
dbt run --project-dir /workspace/commerce_analytics --select stg_raw_products
dbt build --project-dir /workspace/commerce_analytics --select stg_raw_products
```

---

### `stg_raw_transactions.sql`

SQL script:

```sql
with source as (

    select *
    from {{ source('raw', 'transactions') }}

),

cleaned as (

    select
        trim(transaction_id) as transaction_id,
        trim(customer_id) as customer_id,
        trim(product_id) as product_id,

        try_cast(nullif(trim(quantity), '') as integer) as quantity,

        cast(
            coalesce(
                try_strptime(trim(transaction_date), '%Y-%m-%d'),
                try_strptime(trim(transaction_date), '%Y/%m/%d'),
                try_strptime(trim(transaction_date), '%d-%m-%Y'),
                try_strptime(trim(transaction_date), '%m/%d/%Y'),
                try_strptime(trim(transaction_date), '%b %d, %Y'),
                try_strptime(trim(transaction_date), '%B %d, %Y')
            ) as date
        ) as transaction_date,

        try_cast(
            nullif(
                trim(
                    regexp_replace(
                        regexp_replace(
                            regexp_replace(lower(total_amount), 'usd|\\$', '', 'g'),
                            ',',
                            '',
                            'g'
                        ),
                        'rp',
                        '',
                        'g'
                    )
                ),
                ''
            ) as decimal(18,2)
        ) as total_amount

    from source

),

deduplicated as (

    select
        *,
        row_number() over (
            partition by transaction_id
            order by transaction_date desc nulls last, total_amount desc nulls last
        ) as row_num
    from cleaned

)

select
    transaction_id,
    customer_id,
    product_id,
    quantity,
    transaction_date,
    total_amount
from deduplicated
where row_num = 1
```

Run:

```bash
dbt run --project-dir /workspace/commerce_analytics --select stg_raw_transactions
dbt build --project-dir /workspace/commerce_analytics --select stg_raw_transactions
```

---

### `stg_raw_dates.sql`

```sql

with dates as (

    select distinct
        cast(transaction_date as date) as full_date
    from {{ ref('stg_raw_transactions') }}
    where transaction_date is not null

)

select
    full_date
from dates

```

Run:

```bash
dbt run --project-dir /workspace/commerce_analytics --select stg_raw_dates
dbt build --project-dir /workspace/commerce_analytics --select stg_raw_dates
```

---

## 3. Marts (`models/marts/`)

To be continued in Week 7.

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

## Add Description to `staging.yml`

```yml

version: 2

models:
  - name: stg_raw_customers
    description: >
      Cleaned and deduplicated customer data from the raw customers source.
      This model standardizes text fields, normalizes email format, parses
      mixed-format signup dates, and keeps one trusted row per customer_id.

    columns:
      - name: customer_id
        description: Business key identifying each customer.
        tests: [not_null, unique]

      - name: customer_name
        description: Customer name after trimming whitespace.

      - name: email
        description: Normalized email (lowercase + trimmed).
        tests: [not_null, unique]

      - name: city
        description: Cleaned customer city.

      - name: country
        description: Cleaned customer country.

      - name: signup_date
        description: Parsed signup date from multiple raw formats.

  - name: stg_raw_products
    description: >
      Cleaned and deduplicated product data from the raw products source.
      This model standardizes text fields and converts messy currency strings
      into numeric values.

    columns:
      - name: product_id
        description: Business key identifying each product.
        tests: [not_null, unique]

      - name: product_name
        description: Product name after trimming whitespace.

      - name: category
        description: Product category used for grouping in marts.

      - name: price
        description: Parsed product selling price as decimal.
        tests: [not_null]

      - name: cost
        description: Parsed product cost as decimal.
        tests: [not_null]

  - name: stg_raw_transactions
    description: >
      Cleaned and deduplicated transaction data from the raw transactions source.
      This model standardizes keys, parses numeric and date fields, and prepares
      data for fact table construction.

    columns:
      - name: transaction_id
        description: Business key identifying each transaction.
        tests: [not_null, unique]

      - name: customer_id
        description: Customer reference for the transaction.
        tests:
          - not_null
          - relationships:
              to: ref('stg_raw_customers')
              field: customer_id

      - name: product_id
        description: Product reference for the transaction.
        tests:
          - not_null
          - relationships:
              to: ref('stg_raw_products')
              field: product_id

      - name: quantity
        description: Parsed quantity as integer.

      - name: transaction_date
        description: Parsed transaction date from multiple formats.
        tests: [not_null]

      - name: total_amount
        description: Parsed transaction total amount as decimal.
        tests: [not_null]

  - name: stg_raw_dates
    description: >
      Derived date dimension staging model containing unique dates extracted
      from transaction data.

    columns:
      - name: full_date
        description: Unique calendar date.
        tests: [not_null, unique]

```

After updating, restart the docs container:

```bash
docker compose -f container/docker-compose.yml restart dbt-docs
```

![](./assets/dbt-docs.png)

---

## Troubleshooting

### DuckDB path not working

Ensure:

```yaml
DUCKDB_PATH: /workspace/data/dev.duckdb
```

and mounted:

```yaml
- ../data:/workspace/data
```

---

### dbt cannot find profiles

Ensure:

```yaml
DBT_PROFILES_DIR: /workspace/.dbt
```

---

### Data disappears

This means the DuckDB file is not stored in a mounted volume.

---

## References

* dbt DuckDB adapter
  [https://github.com/duckdb/dbt-duckdb](https://github.com/duckdb/dbt-duckdb)

* Dockerizing dbt
  [https://medium.com/@vishnuteja639/modern-data-engineering-dockerizing-dbt-with-duckdb-for-faster-workflows-24e688855259](https://medium.com/@vishnuteja639/modern-data-engineering-dockerizing-dbt-with-duckdb-for-faster-workflows-24e688855259)
