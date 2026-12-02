-- ============================================================
-- Pharma-DE-Analytics
-- Final End-to-End Data Validation
-- Data period: January - June 2026
--
-- Objective:
-- Validate dimensional integrity, SCD2 history, fact grain,
-- business measures, monthly reconciliation and bridge tables.
--
-- Final dbt test result:
-- PASS = 540
-- WARN = 3
-- ERROR = 0
-- SKIP = 0
-- TOTAL = 543
-- ============================================================

USE ROLE pharma_dev;
USE WAREHOUSE pharma_wh;
USE DATABASE pharma_db;
USE SCHEMA marts;


-- ============================================================
-- 1. DIMENSION AGGREGATE RECONCILIATION
-- ============================================================
-- Expected:
-- 168 distinct accounts
-- 560 distinct HCPs
-- Total versions = distinct surrogate keys
-- Distinct entities = current versions
-- Total versions = current + historical versions
--
-- Result: PASS

SELECT
    'ACCOUNT' AS dimension,
    COUNT(*) AS total_versions,
    COUNT(DISTINCT account_id) AS distinct_entities,
    COUNT(DISTINCT account_sk) AS distinct_keys,
    COUNT_IF(is_current) AS current_versions,
    COUNT_IF(NOT is_current) AS historical_versions
FROM marts.dim_account

UNION ALL

SELECT
    'HCP',
    COUNT(*),
    COUNT(DISTINCT hcp_id),
    COUNT(DISTINCT hcp_sk),
    COUNT_IF(is_current),
    COUNT_IF(NOT is_current)
FROM marts.dim_hcp;


-- ============================================================
-- 2. SCD2 CURRENT VERSION UNIQUENESS
-- ============================================================
-- Every business entity must have exactly one current version.
-- Aggregate counts alone cannot guarantee this condition.
--
-- Expected: 0 rows
-- Result: PASS

SELECT
    'ACCOUNT' AS dimension,
    account_id AS entity_id,
    COUNT_IF(is_current) AS current_versions
FROM marts.dim_account
GROUP BY account_id
HAVING COALESCE(COUNT_IF(is_current), 0) <> 1

UNION ALL

SELECT
    'HCP',
    hcp_id,
    COUNT_IF(is_current)
FROM marts.dim_hcp
GROUP BY hcp_id
HAVING COALESCE(COUNT_IF(is_current), 0) <> 1;


-- ============================================================
-- 3. SCD2 VALIDITY PERIOD CONTINUITY
-- ============================================================
-- Validate:
--   a. No overlapping validity periods
--   b. No gaps between consecutive versions
--   c. No invalid date ranges
--   d. Historical versions have closed validity periods
--   e. Latest versions are current with NULL valid_to
--
-- Design convention:
-- valid_from is inclusive.
-- valid_to is exclusive.
-- NULL valid_to represents an open-ended current version.
--
-- Expected: 0 rows
-- Result: PASS

WITH dimension_history AS (

    SELECT
        'ACCOUNT' AS dimension,
        account_id AS entity_id,
        version_number,
        valid_from,
        valid_to,
        is_current
    FROM marts.dim_account

    UNION ALL

    SELECT
        'HCP',
        hcp_id,
        version_number,
        valid_from,
        valid_to,
        is_current
    FROM marts.dim_hcp

),

version_sequence AS (

    SELECT
        *,
        LEAD(valid_from) OVER (
            PARTITION BY dimension, entity_id
            ORDER BY valid_from, version_number
        ) AS next_valid_from
    FROM dimension_history

)

SELECT *
FROM version_sequence
WHERE
    valid_from IS NULL
    OR is_current IS NULL
    OR (valid_to IS NOT NULL AND valid_to <= valid_from)
    OR (
        next_valid_from IS NOT NULL
        AND (
            valid_to IS NULL
            OR valid_to <> next_valid_from
            OR is_current = TRUE
        )
    )
    OR (
        next_valid_from IS NULL
        AND (
            valid_to IS NOT NULL
            OR is_current = FALSE
        )
    );


-- ============================================================
-- 4. FACT GRAIN AND UNIQUENESS
-- ============================================================
-- FCT_CALLS:   One record per call_id
-- FCT_SAMPLES: One record per sample_id
-- FCT_XPONENT: One record per rx_id
--
-- Detect duplicate or NULL transactional identifiers.
--
-- Expected: Zero difference across all three facts
-- Result: PASS

SELECT
    'CALLS' AS fact,
    COUNT(*) AS total_records,
    COUNT(DISTINCT call_id) AS distinct_ids,
    COUNT(*) - COUNT(DISTINCT call_id) AS difference
FROM marts.fct_calls

UNION ALL

SELECT
    'SAMPLES',
    COUNT(*),
    COUNT(DISTINCT sample_id),
    COUNT(*) - COUNT(DISTINCT sample_id)
FROM marts.fct_samples

UNION ALL

SELECT
    'XPONENT',
    COUNT(*),
    COUNT(DISTINCT rx_id),
    COUNT(*) - COUNT(DISTINCT rx_id)
FROM marts.fct_xponent;


-- ============================================================
-- 5. RAW-TO-MARTS BUSINESS MEASURE RECONCILIATION
-- ============================================================
-- Verify that transformations and joins preserve source
-- numerical measures without unintended aggregation,
-- duplication or loss.
--
-- Expected: Zero difference across all six measures
-- Result: PASS
--
-- MARKET_TRX is reconciled for technical integrity only.
-- Its business-level additivity depends on its source grain.

WITH reconciliation AS (

    SELECT
        'TRX_COUNT' AS measure,
        (SELECT SUM(trx_count) FROM raw.xponent) AS raw_total,
        (SELECT SUM(trx_count) FROM marts.fct_xponent) AS mart_total

    UNION ALL

    SELECT
        'NRX_COUNT',
        (SELECT SUM(nrx_count) FROM raw.xponent),
        (SELECT SUM(nrx_count) FROM marts.fct_xponent)

    UNION ALL

    SELECT
        'REFILL_COUNT',
        (SELECT SUM(refill_count) FROM raw.xponent),
        (SELECT SUM(refill_count) FROM marts.fct_xponent)

    UNION ALL

    SELECT
        'MARKET_TRX',
        (SELECT SUM(market_trx) FROM raw.xponent),
        (SELECT SUM(market_trx) FROM marts.fct_xponent)

    UNION ALL

    SELECT
        'QTY_DROPPED',
        (SELECT SUM(qty_dropped) FROM raw.samples),
        (SELECT SUM(qty_dropped) FROM marts.fct_samples)

    UNION ALL

    SELECT
        'CALL_DURATION_MIN',
        (SELECT SUM(call_duration_min) FROM raw.calls_interactions),
        (SELECT SUM(call_duration_min) FROM marts.fct_calls)

)

SELECT
    measure,
    raw_total,
    mart_total,
    mart_total - raw_total AS difference
FROM reconciliation;


-- ============================================================
-- 6. MONTHLY FACT RECORD COUNT RECONCILIATION
-- ============================================================
-- Compare RAW and MARTS record counts at monthly grain.
--
-- FULL OUTER JOIN ensures that periods missing from either
-- RAW or MARTS are also identified.
--
-- Expected:
-- 18 rows (3 fact tables x 6 months)
-- Zero difference for every dataset and month
--
-- Result: PASS

WITH raw_counts AS (

    SELECT
        'CALLS' AS dataset,
        load_month AS period,
        COUNT(*) AS row_count
    FROM raw.calls_interactions
    GROUP BY load_month

    UNION ALL

    SELECT
        'SAMPLES',
        load_month,
        COUNT(*)
    FROM raw.samples
    GROUP BY load_month

    UNION ALL

    SELECT
        'XPONENT',
        load_month,
        COUNT(*)
    FROM raw.xponent
    GROUP BY load_month

),

mart_counts AS (

    SELECT
        'CALLS' AS dataset,
        TO_CHAR(call_date, 'YYYY-MM') AS period,
        COUNT(*) AS row_count
    FROM marts.fct_calls
    GROUP BY 2

    UNION ALL

    SELECT
        'SAMPLES',
        TO_CHAR(sample_date, 'YYYY-MM'),
        COUNT(*)
    FROM marts.fct_samples
    GROUP BY 2

    UNION ALL

    SELECT
        'XPONENT',
        TO_CHAR(period_month, 'YYYY-MM'),
        COUNT(*)
    FROM marts.fct_xponent
    GROUP BY 2

)

SELECT
    COALESCE(r.dataset, m.dataset) AS dataset,
    COALESCE(r.period, m.period) AS period,
    COALESCE(r.row_count, 0) AS raw_count,
    COALESCE(m.row_count, 0) AS mart_count,
    mart_count - raw_count AS difference
FROM raw_counts AS r
FULL OUTER JOIN mart_counts AS m
    ON
        r.dataset = m.dataset
        AND r.period = m.period
ORDER BY dataset, period;


-- ============================================================
-- 7. BRIDGE TABLE COMPOSITE GRAIN VALIDATION
-- ============================================================

-- 7.1 BRIDGE_CALL_PRODUCT
-- Grain: One record per call_id and product_id combination
--
-- Expected: 0 rows
-- Result: PASS

SELECT
    call_id,
    product_id,
    COUNT(*) AS duplicate_count
FROM marts.bridge_call_product
GROUP BY call_id, product_id
HAVING COUNT(*) > 1;


-- 7.2 BRIDGE_TERRITORY_STATE
-- Grain: One record per territory_id and state_code combination
--
-- Expected: 0 rows
-- Result: PASS

SELECT
    territory_id,
    state_code,
    COUNT(*) AS duplicate_count
FROM marts.bridge_territory_state
GROUP BY territory_id, state_code
HAVING COUNT(*) > 1;


-- ============================================================
-- FINAL VALIDATION SUMMARY
-- ============================================================
--
-- Source files ingested: 36
-- RAW tables: 9
--
-- dbt models:
--   STAGING:      9
--   INTERMEDIATE: 8
--   MARTS:       11
--   TOTAL:       28
--
-- Manual validation:
--   Dimension aggregate reconciliation: PASS
--   SCD2 current version uniqueness:     PASS
--   SCD2 validity period continuity:     PASS
--   Fact grain and uniqueness:           PASS
--   Business measure reconciliation:    PASS
--   Monthly fact reconciliation:         PASS
--   Bridge composite uniqueness:         PASS
--
-- Automated validation (dbt test):
--   PASS:  540
--   WARN:    3
--   ERROR:   0
--   SKIP:    0
--   TOTAL: 543
--
-- Known warning-level tests:
--   assert_roster_hire_date_consistency
--   assert_call_rep_hire_date_consistency
--   assert_sample_rep_hire_date_consistency
--
-- Outstanding technical debt:
--   Restrict hire-date warning tolerance to violations
--   occurring within the same calendar month.
--   Earlier-month violations should generate errors.
--
-- Related validation scripts:
--   february_2026_validation.sql
--   march_2026_validation.sql
--   may_2026_validation.sql
--   june_2026_validation.sql
--
-- ============================================================
-- END OF FINAL VALIDATION
-- ============================================================
