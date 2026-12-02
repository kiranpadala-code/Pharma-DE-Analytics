-- ============================================================
-- PHARMA-DE-ANALYTICS
-- FINAL END-TO-END DATA VALIDATION
-- Data period: January - June 2026
--
-- Objective:
-- Validate dimensional integrity, SCD2 history, fact grain,
-- business measures, monthly reconciliation, bridge tables
-- and hire-date business rules.
--
-- Final dbt Fusion build results:
-- Models built: 28
-- Tests passed: 543
-- Tests warned: 3
-- Tests failed: 0
-- Total tests: 546
-- Total executed nodes: 574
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
-- Compare aggregate numerical measures between RAW and MARTS
-- to detect unintended changes during transformations.
--
-- Expected: Zero difference across all six measures
-- Result: PASS
--
-- MARKET_TRX is reconciled for technical integrity only.
-- Its business-level additivity depends on its source grain.
--
-- Aggregate equality does not independently establish
-- row-level equality.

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
-- FULL OUTER JOIN identifies periods missing from either
-- RAW or MARTS.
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
-- 8. HIRE-DATE DATA QUALITY AUDIT
-- ============================================================
--
-- Background:
-- Synthetic source data contains representatives whose
-- roster snapshot dates or activity dates precede their
-- actual hire dates.
--
-- These source discrepancies were retained to demonstrate
-- data quality monitoring, RCA and severity-based handling.
--
-- Simulated business exception policy:
--
-- PASS:
-- Reference date is on or after hire date.
--
-- WARN:
-- Reference date precedes hire date but falls within
-- the same calendar month.
--
-- ERROR:
-- Reference date falls in a calendar month preceding
-- the representative's hire month.
--
-- For roster, the reference date is snapshot_month.
-- For calls, the reference date is call_date.
-- For samples, the reference date is sample_date.
--
-- Warning-level tests:
--   assert_roster_hire_date_consistency
--   assert_call_rep_hire_date_consistency
--   assert_sample_rep_hire_date_consistency
--
-- Error-level tests:
--   assert_roster_hire_month_consistency
--   assert_call_rep_hire_month_consistency
--   assert_sample_rep_hire_month_consistency
--
-- Complementary temporal referential integrity tests:
--   assert_call_rep_snapshot_exists
--   assert_sample_rep_snapshot_exists
--
-- The snapshot existence tests detect missing same-month
-- roster records using LEFT JOIN on rep_id and snapshot_month.
-- This prevents missing roster records from silently escaping
-- validation through the hire-date tests' INNER JOIN.
--
-- All six hire-date tests use store_failures=true.
-- Failure records are persisted in DBT_TEST__AUDIT.
-- ============================================================


-- 8.1 Locate hire-date and hire-month audit tables

SELECT
    table_schema,
    table_name
FROM pharma_db.information_schema.tables
WHERE
    table_schema = 'DBT_TEST__AUDIT'
    AND (
        table_name ILIKE '%HIRE_DATE_CONSISTENCY%'
        OR table_name ILIKE '%HIRE_MONTH_CONSISTENCY%'
    )
ORDER BY table_name;


-- 8.2 Warning-level failure counts
--
-- Observed six-month results:
-- ROSTER:   3
-- CALLS:   30
-- SAMPLES:  3
-- TOTAL:   36
--
-- Result: Accepted under simulated business tolerance

SELECT
    'ROSTER' AS dataset,
    COUNT(*) AS failure_count
FROM dbt_test__audit.assert_roster_hire_date_consistency

UNION ALL

SELECT
    'CALLS',
    COUNT(*)
FROM dbt_test__audit.assert_call_rep_hire_date_consistency

UNION ALL

SELECT
    'SAMPLES',
    COUNT(*)
FROM dbt_test__audit.assert_sample_rep_hire_date_consistency;


-- 8.3 Inspect actual warning-level failure records

SELECT *
FROM dbt_test__audit.assert_roster_hire_date_consistency;

SELECT *
FROM dbt_test__audit.assert_call_rep_hire_date_consistency;

SELECT *
FROM dbt_test__audit.assert_sample_rep_hire_date_consistency;


-- 8.4 Classify warning-level violations
--
-- Observed results:
--
-- DATASET | TYPE       | FAILURES | REPS | MAX DAYS
-- CALLS   | SAME_MONTH | 30       | 3    | 23
-- ROSTER  | SAME_MONTH | 3        | 3    | 27
-- SAMPLES | SAME_MONTH | 3        | 2    | 9
--
-- Affected representative counts are dataset-specific
-- and must not be summed as globally distinct reps.
--
-- This classification was originally performed before
-- splitting the hire-date tests by severity.

WITH violations AS (

    SELECT
        'ROSTER' AS dataset,
        rep_id,
        snapshot_month AS reference_date,
        hire_date
    FROM dbt_test__audit.assert_roster_hire_date_consistency

    UNION ALL

    SELECT
        'CALLS',
        rep_id,
        call_date,
        hire_date
    FROM dbt_test__audit.assert_call_rep_hire_date_consistency

    UNION ALL

    SELECT
        'SAMPLES',
        rep_id,
        sample_date,
        hire_date
    FROM dbt_test__audit.assert_sample_rep_hire_date_consistency

),

classified AS (

    SELECT
        *,
        CASE
            WHEN
                DATE_TRUNC('MONTH', reference_date)
                = DATE_TRUNC('MONTH', hire_date)
                THEN 'SAME_MONTH'
            WHEN
                DATE_TRUNC('MONTH', reference_date)
                < DATE_TRUNC('MONTH', hire_date)
                THEN 'EARLIER_MONTH'
            ELSE 'OTHER'
        END AS violation_type
    FROM violations

)

SELECT
    dataset,
    violation_type,
    COUNT(*) AS failure_count,
    COUNT(DISTINCT rep_id) AS affected_reps,
    MAX(DATEDIFF('DAY', reference_date, hire_date))
        AS max_days_before_hire
FROM classified
GROUP BY dataset, violation_type
ORDER BY dataset, violation_type;


-- 8.5 Error-level failure counts
--
-- Expected: Zero failures across all three tests
-- dbt test result: PASS for all three

SELECT
    'ROSTER' AS dataset,
    COUNT(*) AS failure_count
FROM dbt_test__audit.assert_roster_hire_month_consistency

UNION ALL

SELECT
    'CALLS',
    COUNT(*)
FROM dbt_test__audit.assert_call_rep_hire_month_consistency

UNION ALL

SELECT
    'SAMPLES',
    COUNT(*)
FROM dbt_test__audit.assert_sample_rep_hire_month_consistency;


-- ============================================================
-- 9. FINAL DBT FUSION EXECUTION SUMMARY
-- ============================================================
--
-- Execution engine: dbt Fusion
-- CLI: dbtf
-- Version at validation: 2.0.14
--
-- Targeted validation command:
--
-- dbtf test --select "*hire_date_consistency"
--     "*hire_month_consistency" "*rep_snapshot_exists"
--
-- Targeted execution results:
--   PASS:  5
--   WARN:  3
--   ERROR: 0
--   TOTAL: 8
--
-- Final complete build command:
--
-- dbtf build
--
-- Final execution results:
--   SUCCESS: 571
--   WARN:      3
--   ERROR:     0
--   SKIP:      0
--   TOTAL:   574
--
-- Breakdown:
--   Successfully built models: 28
--   Passed tests:             543
--   Warning tests:              3
--   Total tests:              546
--
-- SUCCESS = 28 models + 543 passed tests = 571
--
-- Test count increased from 543 to 546 after introducing
-- three error-level hire-month consistency tests.
-- ============================================================


-- ============================================================
-- 10. FINAL PROJECT VALIDATION SUMMARY
-- ============================================================
--
-- DATA INGESTION
--   Data period: January - June 2026
--   Source CSV files: 36
--   RAW tables: 9
--
-- DBT MODELS
--   STAGING:       9
--   INTERMEDIATE:  8
--   MARTS:        11
--   TOTAL:        28
--
-- MANUAL VALIDATION
--   Dimension aggregate reconciliation: PASS
--   SCD2 current version uniqueness:     PASS
--   SCD2 validity period continuity:     PASS
--   Fact grain and uniqueness:           PASS
--   Business measure reconciliation:    PASS
--   Monthly fact reconciliation:        PASS
--   Bridge composite uniqueness:        PASS
--
-- AUTOMATED VALIDATION
--   Passed tests: 543
--   Warning tests: 3
--   Failed tests: 0
--   Skipped tests: 0
--   Total tests: 546
--
-- ACCEPTED DATA QUALITY EXCEPTIONS
--   Roster hire-date violations: 3
--   Call hire-date violations: 30
--   Sample hire-date violations: 3
--   Total warning records: 36
--
--   All detected hire-date violations fall within the
--   simulated same-calendar-month tolerance policy.
--
--   Earlier-month hire-date violations are configured
--   as error-level tests and all three tests passed.
--
-- TECHNICAL DEBT RESOLUTION
--   Previous implementation treated all detected hire-date
--   violations as warnings.
--
--   Updated implementation separates same-month warnings
--   from earlier-month errors.
--
--   Existing temporal snapshot existence tests complement
--   the hire-date validation.
--
--   Status: RESOLVED
--
-- KNOWN LIMITATIONS
--   1. Warning-level source discrepancies are retained
--      in downstream analytics models.
--
--   2. Same-month hire-date tolerance is a simulated
--      business exception, not an industry-wide standard.
--
--   3. dbt audit tables retain the latest execution's
--      failure records, not cumulative failure history.
--
--   4. Aggregate reconciliation does not independently
--      establish row-level equality.
--
-- RELATED VALIDATION SCRIPTS
--   february_2026_validation.sql
--   march_2026_validation.sql
--   may_2026_validation.sql
--   june_2026_validation.sql
--
-- FINAL VALIDATION STATUS:
--   COMPLETED WITH ACCEPTED WARNING-LEVEL EXCEPTIONS
--
-- ============================================================
-- END OF FINAL VALIDATION
-- ============================================================
-- ============================================================
-- 11. INCREMENTAL INGESTION AND IDEMPOTENCY VALIDATION
-- ============================================================
--
-- Validation procedure:
-- Re-executed june_2026_ingestion.sql after successful
-- ingestion of all six months of source data.
--
-- Observed result:
-- Number of files processed: 0
--
-- Snowflake COPY INTO skipped previously loaded files
-- using its internal file load metadata.
--
-- Result: PASS
--
-- Architecture:
-- RAW: Incremental file-based ingestion
-- STAGING: Views
-- INTERMEDIATE: Views
-- MARTS: Full table rebuild
--
-- Limitations:
-- File-level deduplication depends on Snowflake load
-- metadata retention and COPY INTO configuration.
--
-- This does not guarantee business-key-level idempotency.
--
-- dbt incremental materialization and automated workflow
-- orchestration are outside the current project scope.
--
-- ============================================================
