WITH cte AS (
    SELECT
        max(full_date) AS max_full_date,
        min(full_date) AS min_full_date,
        count(*) AS total_rows
    FROM {{ ref('dim_date') }}

)

SELECT
    max_full_date,
    min_full_date,
    total_rows
FROM cte
WHERE
    max_full_date IS DISTINCT FROM '2030-12-31'
    OR min_full_date IS DISTINCT FROM '2025-01-01'
    OR total_rows != 2191
