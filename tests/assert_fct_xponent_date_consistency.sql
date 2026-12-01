SELECT
    fact.rx_id,
    fact.period_month,
    fact.date_key,
    calendar.full_date
FROM {{ ref('fct_xponent') }} AS fact
INNER JOIN {{ ref('dim_date') }} AS calendar
    ON fact.date_key = calendar.date_key
WHERE
    fact.period_month IS DISTINCT FROM calendar.full_date
    OR calendar.is_month_start IS DISTINCT FROM TRUE
