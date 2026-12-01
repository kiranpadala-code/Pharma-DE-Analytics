SELECT
    call_id,
    product_id,
    COUNT(*) AS record_count
FROM {{ ref('bridge_call_product') }}
GROUP BY
    call_id,
    product_id
HAVING COUNT(*) > 1
