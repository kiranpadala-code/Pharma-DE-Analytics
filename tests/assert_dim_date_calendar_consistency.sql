SELECT *
FROM {{ ref('dim_date') }}
WHERE
    calendar_year IS DISTINCT FROM YEAR(full_date)
    OR calendar_quarter IS DISTINCT FROM QUARTER(full_date)
    OR month_number IS DISTINCT FROM MONTH(full_date)
    OR month_name IS DISTINCT FROM MONTHNAME(full_date)
    OR iso_week_number IS DISTINCT FROM WEEKISO(full_date)
    OR iso_week_year IS DISTINCT FROM YEAROFWEEKISO(full_date)
    OR day_of_month IS DISTINCT FROM DAY(full_date)
    OR day_of_week IS DISTINCT FROM DAYOFWEEKISO(full_date)
    OR day_name IS DISTINCT FROM DAYNAME(full_date)
    OR day_of_year IS DISTINCT FROM DAYOFYEAR(full_date)
    OR year_month IS DISTINCT FROM TO_CHAR(full_date, 'YYYY-MM')
    OR month_start_date IS DISTINCT FROM DATE_TRUNC('MONTH', full_date)
    OR month_end_date IS DISTINCT FROM LAST_DAY(full_date, 'MONTH')
    OR is_weekend IS DISTINCT FROM (DAYOFWEEKISO(full_date) IN (6, 7))
    OR is_month_start IS DISTINCT FROM (full_date = month_start_date)
    OR is_month_end IS DISTINCT FROM (full_date = month_end_date)
