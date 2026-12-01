SELECT
    full_date,
    date_key,
    TO_NUMBER(TO_CHAR(full_date, 'YYYYMMDD')) AS expected_date_key
FROM {{ ref('dim_date') }}
WHERE date_key IS DISTINCT FROM expected_date_key
