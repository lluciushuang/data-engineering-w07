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
                    regexp_replace(price, '[^0-9.]', '', 'g')
                ),
                ''
            ) as decimal(18,2)
        ) as price,

        try_cast(
            nullif(
                trim(
                    regexp_replace(cost, '[^0-9.]', '', 'g')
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