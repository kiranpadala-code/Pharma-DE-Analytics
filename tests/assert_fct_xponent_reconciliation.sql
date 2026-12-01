WITH expected AS (
    SELECT
        COUNT(*) AS row_count,
        SUM(trx_count) AS total_trx,
        SUM(nrx_count) AS total_nrx,
        SUM(refill_count) AS total_refills,
        SUM(market_trx) AS total_market_trx
    FROM {{ ref('int_xponent__enriched') }}
),

actual AS (
    SELECT
        COUNT(*) AS row_count,
        SUM(trx_count) AS total_trx,
        SUM(nrx_count) AS total_nrx,
        SUM(refill_count) AS total_refills,
        SUM(market_trx) AS total_market_trx
    FROM {{ ref('fct_xponent') }}
)

SELECT
    expected.row_count AS expected_rows,
    actual.row_count AS actual_rows,
    expected.total_trx AS expected_trx,
    actual.total_trx AS actual_trx,
    expected.total_nrx AS expected_nrx,
    actual.total_nrx AS actual_nrx,
    expected.total_refills AS expected_refills,
    actual.total_refills AS actual_refills,
    expected.total_market_trx AS expected_market_trx,
    actual.total_market_trx AS actual_market_trx
FROM expected
CROSS JOIN actual
WHERE
    expected.row_count IS DISTINCT FROM actual.row_count
    OR expected.total_trx IS DISTINCT FROM actual.total_trx
    OR expected.total_nrx IS DISTINCT FROM actual.total_nrx
    OR expected.total_refills IS DISTINCT FROM actual.total_refills
    OR expected.total_market_trx IS DISTINCT FROM actual.total_market_trx
