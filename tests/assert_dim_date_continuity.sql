WITH cte AS (
    SELECT
        full_date,
        lag(full_date) OVER (ORDER BY full_date) AS prev_full_date
    FROM {{ ref('dim_date') }}
)

SELECT
    full_date,
    datediff(DAY, prev_full_date, full_date) AS diff
FROM cte
WHERE
    prev_full_date IS NOT NULL
    AND diff != 1
