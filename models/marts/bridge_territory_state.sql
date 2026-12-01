SELECT
    territory_id,
    state_code
FROM {{ ref('int_territory__states') }}
