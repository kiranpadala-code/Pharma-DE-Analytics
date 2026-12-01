WITH date_spine AS (
    SELECT
        DATEADD(
            DAY,
            ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1,
            '2025-01-01'::DATE
        ) AS full_date
    FROM TABLE(GENERATOR(ROWCOUNT => 2191))
)

SELECT
    TO_NUMBER(TO_CHAR(full_date, 'YYYYMMDD')) AS date_key,
    full_date,
    YEAR(full_date) AS calendar_year,
    QUARTER(full_date) AS calendar_quarter,
    MONTH(full_date) AS month_number,
    MONTHNAME(full_date) AS month_name,
    WEEKISO(full_date) AS iso_week_number,
    YEAROFWEEKISO(full_date) AS iso_week_year,
    DAY(full_date) AS day_of_month,
    DAYOFWEEKISO(full_date) AS day_of_week,
    DAYNAME(full_date) AS day_name,
    DAYOFYEAR(full_date) AS day_of_year,
    TO_CHAR(full_date, 'YYYY-MM') AS year_month,
    DATE_TRUNC('MONTH', full_date) AS month_start_date,
    LAST_DAY(full_date, 'MONTH') AS month_end_date,
    DAYOFWEEKISO(full_date) IN (6, 7) AS is_weekend,
    full_date = DATE_TRUNC('MONTH', full_date) AS is_month_start,
    full_date = LAST_DAY(full_date, 'MONTH') AS is_month_end
FROM date_spine
