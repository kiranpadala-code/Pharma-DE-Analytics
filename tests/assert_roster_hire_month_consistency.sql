{{ config(
    severity='error',
    store_failures=true
) }}

SELECT
    rep_id,
    rep_name,
    hire_date,
    snapshot_month
FROM {{ ref('stg_pharma__roster') }}
WHERE snapshot_month < DATE_TRUNC('MONTH', hire_date)
