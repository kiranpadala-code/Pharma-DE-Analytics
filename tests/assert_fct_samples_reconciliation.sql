WITH expected AS (
    SELECT
        COUNT(*) AS row_count,
        SUM(qty_dropped) AS total_quantity,
        COUNT(call_id) AS linked_samples,
        COUNT_IF(call_id IS NULL) AS standalone_samples
    FROM {{ ref('int_samples__enriched') }}
),

actual AS (
    SELECT
        COUNT(*) AS row_count,
        SUM(qty_dropped) AS total_quantity,
        COUNT(call_id) AS linked_samples,
        COUNT_IF(call_id IS NULL) AS standalone_samples
    FROM {{ ref('fct_samples') }}
)

SELECT
    expected.row_count AS expected_rows,
    actual.row_count AS actual_rows,
    expected.total_quantity AS expected_quantity,
    actual.total_quantity AS actual_quantity,
    expected.linked_samples AS expected_linked,
    actual.linked_samples AS actual_linked,
    expected.standalone_samples AS expected_standalone,
    actual.standalone_samples AS actual_standalone
FROM expected
CROSS JOIN actual
WHERE
    expected.row_count IS DISTINCT FROM actual.row_count
    OR expected.total_quantity IS DISTINCT FROM actual.total_quantity
    OR expected.linked_samples IS DISTINCT FROM actual.linked_samples
    OR expected.standalone_samples IS DISTINCT FROM actual.standalone_samples
