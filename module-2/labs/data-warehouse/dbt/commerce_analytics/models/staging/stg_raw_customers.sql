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