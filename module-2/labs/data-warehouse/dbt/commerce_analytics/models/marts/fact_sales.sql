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
        p.price as unit_price,
        p.cost as unit_cost,
        cast(t.quantity * p.price as decimal(10,2)) as total_amount,
        cast(t.quantity * p.cost as decimal(10,2)) as total_cost,
        cast((t.quantity * p.price) - (t.quantity * p.cost) as decimal(10,2)) as gross_profit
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