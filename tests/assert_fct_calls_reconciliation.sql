WITH expected AS (
    SELECT
        COUNT(*) AS row_count,
        SUM(call_duration_min) AS total_duration,
        COUNT_IF(was_sampled) AS sampled_calls,
        COUNT_IF(was_detailed) AS detailed_calls,
        COUNT_IF(is_compliant_call) AS compliant_calls
    FROM {{ ref('int_calls__enriched') }}
),

actual AS (
    SELECT
        COUNT(*) AS row_count,
        SUM(call_duration_min) AS total_duration,
        COUNT_IF(was_sampled) AS sampled_calls,
        COUNT_IF(was_detailed) AS detailed_calls,
        COUNT_IF(is_compliant_call) AS compliant_calls
    FROM {{ ref('fct_calls') }}
)

SELECT
    expected.row_count AS expected_rows,
    actual.row_count AS actual_rows,
    expected.total_duration AS expected_duration,
    actual.total_duration AS actual_duration,
    expected.sampled_calls AS expected_sampled,
    actual.sampled_calls AS actual_sampled,
    expected.detailed_calls AS expected_detailed,
    actual.detailed_calls AS actual_detailed,
    expected.compliant_calls AS expected_compliant,
    actual.compliant_calls AS actual_compliant
FROM expected
CROSS JOIN actual
WHERE
    expected.row_count IS DISTINCT FROM actual.row_count
    OR expected.total_duration IS DISTINCT FROM actual.total_duration
    OR expected.sampled_calls IS DISTINCT FROM actual.sampled_calls
    OR expected.detailed_calls IS DISTINCT FROM actual.detailed_calls
    OR expected.compliant_calls IS DISTINCT FROM actual.compliant_calls
