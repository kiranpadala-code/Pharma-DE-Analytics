SELECT
    fact.sample_id,
    fact.sample_date,
    fact.date_key,
    calendar.full_date
FROM {{ ref('fct_samples') }} AS fact
INNER JOIN {{ ref('dim_date') }} AS calendar
    ON fact.date_key = calendar.date_key
WHERE fact.sample_date IS DISTINCT FROM calendar.full_date
