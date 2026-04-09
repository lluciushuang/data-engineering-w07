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