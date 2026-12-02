-- Pharma-DE-Analytics
-- April 2026 RAW Data Ingestion

USE ROLE pharma_dev;
USE WAREHOUSE pharma_wh;
USE DATABASE pharma_db;
USE SCHEMA raw;

-- Verify source files

LIST @PHARMA_STAGE
PATTERN = '.*2026_04[.]csv';

-- 1. HCP_MASTER

COPY INTO hcp_master
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        $6,
        $7,
        $8,
        $9,
        $10,
        $11,
        $12,
        $13,
        $14,
        $15,
        $16,
        $17,
        $18,
        $19,
        $20,
        $21,
        $22,
        $23,
        $24,
        $25,
        metadata$filename,
        metadata$start_scan_time::TIMESTAMP_NTZ
    FROM @PHARMA_STAGE/dimensions/hcp_master/hcp_master_2026_04.csv
)
ON_ERROR = 'ABORT_STATEMENT';

-- 2. ROSTER

COPY INTO roster
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        $6,
        $7,
        $8,
        $9,
        $10,
        $11,
        $12,
        $13,
        $14,
        $15,
        $16,
        $17,
        $18,
        metadata$filename,
        metadata$start_scan_time::TIMESTAMP_NTZ
    FROM @PHARMA_STAGE/dimensions/roster/roster_2026_04.csv
)
ON_ERROR = 'ABORT_STATEMENT';

-- 3. XPONENT

COPY INTO xponent
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        $6,
        $7,
        $8,
        $9,
        $10,
        $11,
        $12,
        $13,
        $14,
        $15,
        $16,
        $17,
        $18,
        metadata$filename,
        metadata$start_scan_time::TIMESTAMP_NTZ
    FROM @PHARMA_STAGE/facts/xponent/xponent_2026_04.csv
)
ON_ERROR = 'ABORT_STATEMENT';

-- 4. CALLS_INTERACTIONS

COPY INTO calls_interactions
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        $6,
        $7,
        $8,
        $9,
        $10,
        $11,
        $12,
        $13,
        $14,
        $15,
        $16,
        $17,
        $18,
        $19,
        $20,
        metadata$filename,
        metadata$start_scan_time::TIMESTAMP_NTZ
    FROM @PHARMA_STAGE/facts/calls_interactions/calls_interactions_2026_04.csv
)
ON_ERROR = 'ABORT_STATEMENT';

-- 5. SAMPLES

COPY INTO samples
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        $6,
        $7,
        $8,
        $9,
        $10,
        $11,
        $12,
        $13,
        $14,
        $15,
        $16,
        $17,
        $18,
        metadata$filename,
        metadata$start_scan_time::TIMESTAMP_NTZ
    FROM @PHARMA_STAGE/facts/samples/samples_2026_04.csv
)
ON_ERROR = 'ABORT_STATEMENT';

-- No ACCOUNT_MASTER snapshot for April.
-- Static datasets remain unchanged.
