with dates as (

    select distinct
        cast(transaction_date as date) as full_date
    from {{ ref('stg_raw_transactions') }}
    where transaction_date is not null

)

select
    full_date
from dates