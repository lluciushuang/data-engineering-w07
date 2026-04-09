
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
