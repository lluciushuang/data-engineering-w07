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
                    regexp_replace(total_amount, '[^0-9.]', '', 'g')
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