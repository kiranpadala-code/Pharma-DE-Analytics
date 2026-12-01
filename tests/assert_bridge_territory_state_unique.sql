SELECT
    territory_id,
    state_code,
    COUNT(*) AS record_count
FROM {{ ref('bridge_territory_state') }}
GROUP BY
    territory_id,
    state_code
HAVING COUNT(*) > 1
