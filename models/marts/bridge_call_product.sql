SELECT
    call_id,
    product_id,
    is_primary_product
FROM {{ ref('int_calls__products') }}
