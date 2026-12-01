WITH expected AS (
    SELECT
        territory_id,
        state_code
    FROM {{ ref('int_territory__states') }}
),

actual AS (
    SELECT
        territory_id,
        state_code
    FROM {{ ref('bridge_territory_state') }}
)

SELECT
    expected.territory_id AS expected_territory_id,
    actual.territory_id AS actual_territory_id,
    expected.state_code AS expected_state_code,
    actual.state_code AS actual_state_code
FROM expected
FULL OUTER JOIN actual
    ON
        expected.territory_id = actual.territory_id
        AND expected.state_code = actual.state_code
WHERE
    expected.territory_id IS NULL
    OR actual.territory_id IS NULL
