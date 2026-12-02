-- ============================================================
-- Pharma-DE-Analytics
-- March 2026 Data Validation and Reconciliation
-- ============================================================
 
USE ROLE pharma_dev;
USE WAREHOUSE pharma_wh;
USE DATABASE pharma_db;
USE SCHEMA raw;

-- 1. RAW file-level reconciliation
-- Expected: 17 source files

SELECT
    'ACCOUNT_MASTER' AS dataset,
    _source_file,
    COUNT(*) AS row_count
FROM raw.account_master
GROUP BY _source_file

UNION ALL

SELECT
    'HCP_MASTER',
    _source_file,
    COUNT(*)
FROM raw.hcp_master
GROUP BY _source_file

UNION ALL

SELECT
    'ROSTER',
    _source_file,
    COUNT(*)
FROM raw.roster
GROUP BY _source_file

UNION ALL

SELECT
    'XPONENT',
    _source_file,
    COUNT(*)
FROM raw.xponent
GROUP BY _source_file

UNION ALL

SELECT
    'CALLS_INTERACTIONS',
    _source_file,
    COUNT(*)
FROM raw.calls_interactions
GROUP BY _source_file

UNION ALL

SELECT
    'SAMPLES',
    _source_file,
    COUNT(*)
FROM raw.samples
GROUP BY _source_file

ORDER BY dataset, _source_file;

-- 2. Identify accounts with multiple SCD2 versions
-- Result: 7 accounts

SELECT
    account_id,
    COUNT(*) AS version_count
FROM marts.dim_account
GROUP BY account_id
HAVING COUNT(*) > 1
ORDER BY version_count DESC, account_id ASC;

-- 3. Sample-level SCD2 validation
-- ACC0005: formulary_access changed from Restricted to Open

SELECT *
FROM marts.dim_account
WHERE account_id = 'ACC0005'
ORDER BY valid_from;

-- 4. Aggregate SCD2 validation
-- Total versions: 167
-- Distinct accounts: 160
-- Distinct surrogate keys: 167
-- Current versions: 160
-- Historical versions: 7

SELECT
    COUNT(*) AS total_versions,
    COUNT(DISTINCT account_id) AS distinct_accounts,
    COUNT(DISTINCT account_sk) AS distinct_surrogate_keys,
    COUNT_IF(is_current = TRUE) AS current_versions,
    COUNT_IF(is_current = FALSE) AS historical_versions
FROM marts.dim_account;

-- 5. Historical account surrogate key validation
-- Expected: 0 rows

SELECT
    f.call_id,
    f.call_date,
    f.account_sk,
    d.account_id,
    d.valid_from,
    d.valid_to
FROM marts.fct_calls AS f
LEFT JOIN marts.dim_account AS d
    ON f.account_sk = d.account_sk
WHERE
    d.account_sk IS NULL
    OR f.call_date < d.valid_from
    OR (
        d.valid_to IS NOT NULL
        AND f.call_date >= d.valid_to
    );

-- 6. RAW-to-MARTS fact reconciliation
-- Result: Zero difference across all three facts

WITH reconciliation AS (
    SELECT
        'CALLS' AS dataset,
        (SELECT COUNT(*) FROM raw.calls_interactions) AS raw_count,
        (SELECT COUNT(*) FROM marts.fct_calls) AS mart_count

    UNION ALL

    SELECT
        'SAMPLES',
        (SELECT COUNT(*) FROM raw.samples),
        (SELECT COUNT(*) FROM marts.fct_samples)

    UNION ALL

    SELECT
        'XPONENT',
        (SELECT COUNT(*) FROM raw.xponent),
        (SELECT COUNT(*) FROM marts.fct_xponent)
)

SELECT
    dataset,
    raw_count,
    mart_count,
    mart_count - raw_count AS difference
FROM reconciliation;

-- dbt build: 568 PASS, 3 WARN
-- Account SCD2 historical version creation validated.
-- Historical account validity mapping validated.
-- Fact record counts reconciled.
