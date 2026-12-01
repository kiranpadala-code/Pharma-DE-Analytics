SELECT
    fact.call_id,
    fact.call_date,
    fact.date_key,
    calendar.full_date
FROM {{ ref('fct_calls') }} AS fact
INNER JOIN {{ ref('dim_date') }} AS calendar
    ON fact.date_key = calendar.date_key
WHERE fact.call_date IS DISTINCT FROM calendar.full_date
