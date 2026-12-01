SELECT
    hcp_sk,
    product_id,
    period_month,
    COUNT(*) AS record_count
FROM {{ ref('fct_xponent') }}
GROUP BY
    hcp_sk,
    product_id,
    period_month
HAVING COUNT(*) > 1
