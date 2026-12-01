WITH expected AS (
    SELECT
        call_id,
        product_id,
        is_primary_product
    FROM {{ ref('int_calls__products') }}
),

actual AS (
    SELECT
        call_id,
        product_id,
        is_primary_product
    FROM {{ ref('bridge_call_product') }}
)

SELECT
    expected.call_id AS expected_call_id,
    actual.call_id AS actual_call_id,
    expected.product_id AS expected_product_id,
    actual.product_id AS actual_product_id,
    expected.is_primary_product AS expected_primary,
    actual.is_primary_product AS actual_primary
FROM expected
FULL OUTER JOIN actual
    ON
        expected.call_id = actual.call_id
        AND expected.product_id = actual.product_id
WHERE
    expected.call_id IS NULL
    OR actual.call_id IS NULL
    OR expected.is_primary_product IS DISTINCT FROM actual.is_primary_product
