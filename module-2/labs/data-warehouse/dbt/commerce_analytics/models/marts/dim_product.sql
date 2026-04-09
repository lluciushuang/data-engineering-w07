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
        price,
        cost,
        case
            when price = 0 then null
            else round(((price - cost) / price) * 100, 2)
        end as margin_percent,
        current_date as effective_date,
        true as is_current
    from products

)

select *
from final