# Operational Runbook — Pharma-DE-Analytics

## 1. Purpose

This runbook provides operational instructions for:

- Recreating the project in a new Snowflake environment.
- Generating and validating synthetic source datasets.
- Configuring AWS S3 and Snowflake connectivity.
- Executing initial and subsequent monthly ingestion.
- Building and testing dbt models.
- Investigating data quality failures.
- Performing end-to-end reconciliation.
- Recovering from ingestion and transformation failures.

The current implementation uses manual orchestration. Apache Airflow is not required.

---

## 2. Environment Reference

| Component | Configuration |
|---|---|
| Repository | Pharma-DE-Analytics |
| dbt project | pharma_analytics |
| dbt profile | pharma_analytics |
| dbt execution engine | Fusion |
| Validated Fusion version | 2.0.14 |
| Snowflake database | PHARMA_DB |
| Development role | PHARMA_DEV |
| Warehouse | PHARMA_WH |
| Warehouse size | X-Small |
| Auto suspend | 60 seconds |
| Auto resume | Enabled |
| External stage | PHARMA_DB.RAW.PHARMA_STAGE |
| CSV file format | PHARMA_DB.RAW.PHARMA_CSV_FORMAT |
| Storage integration | PHARMA_S3_INTEGRATION |
| Audit schema | PHARMA_DB.DBT_TEST__AUDIT |
| Source period | January–June 2026 |
| Generator seed | 42 |

The storage integration script represents the investigated IAM role-based authentication approach. The working external stage implementation uses AWS credentials.

Account identifiers, usernames, passwords, access keys and environment-specific storage locations must be configured separately.

---

## 3. Prerequisites

Ensure the following are available:

- Git.
- Python 3.
- Python dependencies required by the data generator.
- dbt Fusion CLI.
- VS Code or another development environment.
- Snowflake account.
- AWS account and S3 bucket.
- Appropriate AWS and Snowflake permissions.
- Access to the project repository.

Before execution, verify that the latest project changes are committed.

```bash
git status
git log -1 --oneline
```

---

## 4. Repository Setup

### 4.1 Clone Repository

```bash
git clone <repository-url>
cd <repository-directory>
```

If the repository already exists locally:

```bash
git pull
```

Confirm the current working directory:

```bash
pwd
ls -la
```

The repository root should contain:

```text
data_generator/
snowflake/
models/
tests/
macros/
docs/
dbt_project.yml
.gitignore
README.md
```

### 4.2 Python Environment

Create a virtual environment if an appropriate environment is not already available.

```bash
python3 -m venv .venv
source .venv/bin/activate
```

Install generator dependencies:

```bash
python -m pip install pandas faker
```

Verify installation:

```bash
python -c "import pandas; import faker; print('Dependencies available')"
```

The repository does not currently provide a pinned Python dependency lockfile. Exact dependency versions should be recorded for stronger reproducibility.

If creating a local virtual environment, ensure `.venv/` is excluded from Git.

---

## 5. Synthetic Data Generation

### 5.1 Generate Source Files

From the repository root:

```bash
python3 data_generator/generate_pharma_data.py
```

The generator:

1. Validates configuration.
2. Creates output directories.
3. Generates product and reference datasets.
4. Generates account snapshots.
5. Generates HCP snapshots.
6. Generates representative roster snapshots.
7. Generates prescription records.
8. Generates call interaction records.
9. Generates sample distribution records.
10. Validates generated CSV files.
11. Writes the ingestion manifest.

### 5.2 Expected Output

```text
data_generator/output/
├── static/
├── dimensions/
├── facts/
└── manifest.csv
```

Expected file distribution:

| Category | CSV Files |
|---|---:|
| Static | 3 |
| Dimension snapshots | 15 |
| Facts | 18 |
| Source files | 36 |
| Manifest | 1 |
| Total CSV files | 37 |

Verify the file count:

```bash
find data_generator/output -type f -name "*.csv" | wc -l
```

Expected result for a clean output directory:

```text
37
```

### 5.3 Validate Existing Files Without Regeneration

The generator supports a validation-only option.

```bash
python3 data_generator/generate_pharma_data.py --validate-only
```

This validates existing CSV files and regenerates the manifest without regenerating the source datasets.

Use this option when source files already exist and must be preserved.

### 5.4 Manifest

The manifest contains:

| Column | Purpose |
|---|---|
| file_path | Relative source file path |
| table_name | Target dataset name |
| load_month | Source delivery month |
| row_count | Expected source record count |
| column_count | Expected source column count |

The manifest is the reference for RAW ingestion reconciliation.

### 5.5 Source Preservation

Do not regenerate or overwrite previously delivered source files during a normal monthly ingestion run.

Regeneration is appropriate when intentionally reconstructing the entire project in a fresh environment.

A fixed random seed supports reproducibility, but changes in generator code or dependency versions may affect generated output.

---

## 6. AWS S3 Setup

### 6.1 Create or Reuse S3 Bucket

Create an S3 bucket or reuse the existing project bucket.

The bucket must allow the configured Snowflake authentication mechanism to list and read source objects.

Keep public access blocked.

### 6.2 Upload Source Files

Upload the following directories from `data_generator/output/`:

```text
static/
dimensions/
facts/
```

Preserve the original directory structure.

Do not introduce an additional parent directory unless the Snowflake stage URL or ingestion paths are updated accordingly.

The manifest can remain local because it is used for reconciliation rather than loaded as a business dataset.

### 6.3 Optional AWS CLI Upload

If AWS CLI is installed and securely configured:

```bash
aws s3 sync data_generator/output/static/ \
    s3://<bucket-name>/static/

aws s3 sync data_generator/output/dimensions/ \
    s3://<bucket-name>/dimensions/

aws s3 sync data_generator/output/facts/ \
    s3://<bucket-name>/facts/
```

These commands are optional alternatives to uploading through the AWS console.

Do not use destructive synchronization options during routine ingestion.

### 6.4 Access Validation

Verify:

- Correct bucket name.
- Correct source directory structure.
- Expected source files.
- Bucket-level listing permissions.
- Object-level read permissions.
- Valid authentication credentials.

---

## 7. Snowflake Environment Reconstruction

### 7.1 SQL Script Inventory

The repository contains the following setup and ingestion scripts.

| Script | Purpose |
|---|---|
| 01_database_setup.sql | Database, schemas, warehouse and role |
| 02_storage_integration.sql | IAM role-based storage integration setup |
| 03_file_format.sql | CSV file format |
| 04_external_stage.sql | External stage and credential configuration |
| 05_raw_tables.sql | RAW table definitions |
| 06_initial_load.sql | January initial ingestion |
| 08_load_validation.sql | Initial RAW validation |
| february_2026_ingestion.sql | February ingestion |
| february_2026_validation.sql | February validation |
| march_2026_ingestion.sql | March ingestion |
| march_2026_validation.sql | March validation |
| april_2026_ingestion.sql | April ingestion |
| may_2026_ingestion.sql | May ingestion |
| june_2026_ingestion.sql | June ingestion |
| final_validation.sql | Consolidated final validation |

All scripts are located in:

```text
snowflake/
```

### 7.2 Execution Warning

The setup scripts are intended primarily for environment initialization.

Do not blindly rerun all setup scripts against an existing populated database.

Some statements create or replace objects, which may affect existing data, grants or object configuration.

Review each script before execution.

### 7.3 Database, Warehouse and Role

Execute:

```text
snowflake/01_database_setup.sql
```

Before execution, replace account-specific usernames with the actual Snowflake user identifier.

The script creates:

```text
PHARMA_DB
PHARMA_DB.RAW
PHARMA_DB.STAGING
PHARMA_DB.INT
PHARMA_DB.MARTS
PHARMA_WH
PHARMA_DEV
```

Verify the environment:

```sql
SHOW DATABASES LIKE 'PHARMA_DB';

SHOW SCHEMAS IN DATABASE PHARMA_DB;

SHOW WAREHOUSES LIKE 'PHARMA_WH';

SHOW ROLES LIKE 'PHARMA_DEV';

SHOW GRANTS TO ROLE PHARMA_DEV;
```

### 7.4 Role and Object Ownership

Some setup scripts explicitly use ACCOUNTADMIN.

Objects created by ACCOUNTADMIN are not automatically owned by PHARMA_DEV.

Verify that PHARMA_DEV has the required privileges to:

- Use the warehouse.
- Access the database and schemas.
- Read RAW tables.
- Create staging and intermediate views.
- Create mart tables.
- Create or access the data quality audit schema.

If RAW tables are created under another administrative role, additional grants may be required.

Example:

```sql
GRANT SELECT
ON ALL TABLES IN SCHEMA PHARMA_DB.RAW
TO ROLE PHARMA_DEV;
```

For future RAW tables, where appropriate:

```sql
GRANT SELECT
ON FUTURE TABLES IN SCHEMA PHARMA_DB.RAW
TO ROLE PHARMA_DEV;
```

These are conditional recovery grants. Apply them only if required by the target environment.

---

## 8. Snowflake Storage Authentication

### 8.1 Authentication Options

Two approaches are represented in the project:

| Approach | Status |
|---|---|
| AWS IAM role through Snowflake storage integration | Investigated |
| AWS credentials through external stage | Working development implementation |

Do not assume that both authentication mechanisms must be configured for the same stage.

### 8.2 Working Development Approach

For reconstruction using the existing development approach:

1. Configure appropriate AWS credentials.
2. Execute the CSV file format script.
3. Configure the external stage using secure credential values.
4. Validate stage access.

Do not save actual AWS secret values in Git-tracked SQL files.

### 8.3 Storage Integration Alternative

The repository includes:

```text
snowflake/02_storage_integration.sql
```

This script creates the Snowflake storage integration object.

A fully functioning IAM role-based integration additionally requires correct AWS trust configuration and permissions.

The Snowflake integration object alone does not complete the AWS-side configuration.

If adopting this approach, the external stage must be configured to reference the storage integration rather than AWS access keys.

This alternative was not the final validated authentication path.

---

## 9. CSV File Format and External Stage

### 9.1 Create CSV File Format

Execute:

```text
snowflake/03_file_format.sql
```

The configured file format includes:

```sql
TYPE = CSV
FIELD_DELIMITER = ','
SKIP_HEADER = 1
FIELD_OPTIONALLY_ENCLOSED_BY = '"'
EMPTY_FIELD_AS_NULL = TRUE
ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE
```

Verify:

```sql
DESC FILE FORMAT
    PHARMA_DB.RAW.PHARMA_CSV_FORMAT;
```

### 9.2 Create External Stage

Review and execute:

```text
snowflake/04_external_stage.sql
```

Replace the bucket URL and authentication placeholders with valid environment-specific values.

Verify:

```sql
DESC STAGE PHARMA_DB.RAW.PHARMA_STAGE;
```

List available files:

```sql
LIST @PHARMA_DB.RAW.PHARMA_STAGE;
```

Check individual source directories:

```sql
LIST @PHARMA_DB.RAW.PHARMA_STAGE/static/;

LIST @PHARMA_DB.RAW.PHARMA_STAGE/dimensions/;

LIST @PHARMA_DB.RAW.PHARMA_STAGE/facts/;
```

### 9.3 Preview Source Data

Example:

```sql
SELECT
    $1,
    $2,
    $3,
    METADATA$FILENAME
FROM @PHARMA_DB.RAW.PHARMA_STAGE/static/product.csv
LIMIT 5;
```

This verifies that Snowflake can access and parse the staged source file.

### 9.4 Credential Rotation

If AWS credentials expire or are rotated, update the stage credentials using the ALTER STAGE pattern available in `04_external_stage.sql`.

Validate access again using LIST.

Never commit the replacement credentials.

---

## 10. RAW Table Creation

Execute:

```text
snowflake/05_raw_tables.sql
```

Verify the expected tables:

```sql
SHOW TABLES IN SCHEMA PHARMA_DB.RAW;
```

Expected business tables:

```text
PRODUCT
TERRITORY
SPECIALTY_PRODUCT_MAP
ACCOUNT_MASTER
HCP_MASTER
ROSTER
XPONENT
CALLS_INTERACTIONS
SAMPLES
```

Expected count: nine RAW tables.

Verify individual table structures where required:

```sql
DESC TABLE PHARMA_DB.RAW.HCP_MASTER;
```

Confirm that the source column order, target column order and ingestion mappings are compatible.

---

## 11. dbt Fusion Configuration

### 11.1 Verify Installation

```bash
dbtf --version
```

The project was validated using dbt Fusion CLI version 2.0.14.

### 11.2 Configure Connection Profile

The project expects the profile:

```text
pharma_analytics
```

Configure the local dbt profile, typically located at:

```text
~/.dbt/profiles.yml
```

Illustrative password-based configuration:

```yaml
pharma_analytics:
  target: dev
  outputs:
    dev:
      type: snowflake
      account: "<snowflake-account-identifier>"
      user: "<snowflake-username>"
      password: "{{ env_var('SNOWFLAKE_PASSWORD') }}"
      role: PHARMA_DEV
      database: PHARMA_DB
      warehouse: PHARMA_WH
      schema: STAGING
      threads: 4
```

Adapt authentication to the target Snowflake account requirements.

This example is not a copy of the original private connection profile.

Supply the required password through secure local configuration. Do not store it in the repository.

### 11.3 Validate Connectivity

From the repository root:

```bash
dbtf debug
```

Resolve connectivity or permission errors before attempting model execution.

### 11.4 Verify Project Discovery

```bash
dbtf ls --resource-type model
```

Expected models: 28.

```bash
dbtf ls --resource-type test
```

Expected tests: 546.

The expected counts apply to the completed project version.

### 11.5 Schema Routing

The project uses a custom `generate_schema_name` macro.

Configured model schemas resolve directly to:

```text
STAGING
INT
MARTS
```

They do not use the standard target-schema-plus-custom-schema naming convention.

Verify the target database carefully before execution because the macro does not provide developer-specific schema isolation.

---

## 12. Initial January Ingestion

### 12.1 Pre-Load Checks

- [ ] Source generation completed.
- [ ] Generator validation passed.
- [ ] Manifest available.
- [ ] AWS S3 files uploaded.
- [ ] External stage access verified.
- [ ] RAW tables created.
- [ ] Snowflake role and warehouse verified.
- [ ] RAW tables empty for a fresh reconstruction.
- [ ] No FORCE loading configured unintentionally.

### 12.2 Execute Initial Load

Execute:

```text
snowflake/06_initial_load.sql
```

January contains nine source files:

| Dataset Category | Files |
|---|---:|
| Static datasets | 3 |
| Dimension snapshots | 3 |
| Fact datasets | 3 |
| Total | 9 |

Review each COPY INTO execution result.

Check for:

- Files loaded.
- Rows parsed.
- Rows loaded.
- Errors encountered.
- Unexpected skipped files.

### 12.3 Validate Initial Load

Execute:

```text
snowflake/08_load_validation.sql
```

Compare the RAW counts against the corresponding January and static records in `manifest.csv`.

Do not proceed if unexpected count differences remain unresolved.

### 12.4 Build Initial Analytical Models

```bash
dbtf build
```

Review model and test results.

The original January milestone completed with 28 models and 543 tests before the three additional hire-month tests were introduced.

When reconstructing January using the final repository version, the project contains 546 tests.

Do not expect the historical test count to match the final code version.

---

## 13. Monthly Ingestion Schedule

After the January baseline, load subsequent monthly deliveries in chronological order.

| Month | Files | Ingestion Script |
|---|---:|---|
| February | 5 | february_2026_ingestion.sql |
| March | 6 | march_2026_ingestion.sql |
| April | 5 | april_2026_ingestion.sql |
| May | 6 | may_2026_ingestion.sql |
| June | 5 | june_2026_ingestion.sql |

Account master snapshots are delivered only in January, March and May.

Static reference files are loaded during the initial ingestion.

### 13.1 Expected Cumulative File Counts

| Month | Files Added | Cumulative Files |
|---|---:|---:|
| January | 9 | 9 |
| February | 5 | 14 |
| March | 6 | 20 |
| April | 5 | 25 |
| May | 6 | 31 |
| June | 5 | 36 |

The manifest is not included in these ingestion counts.

---

## 14. Standard Monthly Execution Procedure

Repeat this procedure for each monthly delivery.

### Step 1 — Verify Source Files

Confirm that the expected monthly files exist locally and in S3.

Validate the source datasets:

```bash
python3 data_generator/generate_pharma_data.py --validate-only
```

This command validates the complete generated dataset, not only the current delivery.

### Step 2 — Verify CSV Column Structure

Compare the current delivery's CSV headers with the corresponding January file.

Example for February HCP master:

```bash
python3 - <<'PY'
from pathlib import Path
import pandas as pd

base = Path(
    "data_generator/output/dimensions/hcp_master"
)

initial = pd.read_csv(
    base / "hcp_master_2026_01.csv",
    nrows=0
)

current = pd.read_csv(
    base / "hcp_master_2026_02.csv",
    nrows=0
)

assert list(initial.columns) == list(current.columns), \
    "Column structure mismatch"

print("Schema validation passed")
PY
```

Repeat for the applicable monthly datasets.

The comparison checks column names and order.

It does not independently validate every source value or data type.

### Step 3 — Execute Monthly COPY Statements

Run the corresponding ingestion script in Snowflake.

Review every COPY INTO result.

Do not use FORCE=TRUE during routine monthly processing.

### Step 4 — Reconcile RAW Counts

Example:

```sql
SELECT
    _source_file,
    COUNT(*) AS loaded_rows
FROM PHARMA_DB.RAW.HCP_MASTER
GROUP BY _source_file
ORDER BY _source_file;
```

Compare loaded rows against the manifest.

Validate all applicable datasets.

### Step 5 — Build dbt Models and Tests

```bash
dbtf build
```

The build executes models and tests according to the dbt dependency graph.

STAGING and INT views are recreated as required.

MARTS tables are rebuilt from accumulated source data.

### Step 6 — Review Execution Status

Interpret the execution results:

| Status | Meaning |
|---|---|
| SUCCESS/PASS | Model or test completed successfully |
| WARN | Test reported a warning-level discrepancy |
| ERROR | Model or test encountered a critical failure |
| SKIP | Node was not executed, potentially due to upstream failure |

Warnings must be reviewed rather than automatically ignored.

### Step 7 — Investigate Exceptions

If tests report failures or warnings:

1. Identify the affected test.
2. Inspect its SQL or YAML definition.
3. Identify the violating records.
4. Trace the records to their source file.
5. Determine whether the issue is source data, transformation logic, test logic or configuration.
6. Apply the appropriate corrective action.
7. Execute targeted validation.
8. Rebuild affected downstream models if necessary.

### Step 8 — Validate Analytical Outputs

Perform the applicable monthly checks:

- Fact counts.
- Historical dimension versions.
- Current version counts.
- Surrogate key uniqueness.
- Temporal fact mapping.
- Business measure reconciliation.
- Bridge uniqueness.

Use the saved monthly validation scripts and consolidated final validation script.

### Step 9 — Record Execution Outcome

Record:

- Source month.
- Source files processed.
- Record reconciliation results.
- Build status.
- Warning and error counts.
- Investigated discrepancies.
- Corrective actions.
- Final execution status.

---

## 15. Monthly Validation Milestones

### 15.1 February

Execute:

```text
snowflake/february_2026_ingestion.sql
snowflake/february_2026_validation.sql
```

Important historical scenarios:

- HCP attribute changes.
- SCD2 historical version creation.
- Market share rounding discrepancy.
- Representative hire-date discrepancies.

Expected historical HCP validation:

| Metric | Count |
|---|---:|
| Historical versions | 541 |
| Distinct HCPs | 515 |
| Distinct surrogate keys | 541 |
| Current versions | 515 |
| Closed historical versions | 26 |

The original February build encountered four failing tests before rounding and hire-date handling were corrected.

Those corrections are already included in the final repository.

A fresh reconstruction using the final code should not require repeating those code changes.

### 15.2 March

Execute:

```text
snowflake/march_2026_ingestion.sql
snowflake/march_2026_validation.sql
```

Important scenario:

- Account master historical attribute changes.

Expected historical account validation:

| Metric | Count |
|---|---:|
| Historical versions | 167 |
| Distinct accounts | 160 |
| Distinct surrogate keys | 167 |
| Current versions | 160 |
| Closed historical versions | 7 |

### 15.3 April

Execute:

```text
snowflake/april_2026_ingestion.sql
```

Validate:

- Monthly file counts.
- HCP history changes.
- Account history consistency without a new account snapshot.
- Fact counts.
- Expected warning categories.

### 15.4 May

Execute:

```text
snowflake/may_2026_ingestion.sql
```

Validate:

- Third account snapshot.
- HCP historical changes.
- Account historical changes.
- Temporal dimension mappings.
- Fact counts.

### 15.5 June

Execute:

```text
snowflake/june_2026_ingestion.sql
```

Validate:

- Complete six-month source delivery.
- All 36 source files.
- Final historical dimensions.
- Fact reconciliation.
- Expected data quality warnings.
- File-level ingestion idempotency.

Use the consolidated final validation script after all deliveries are complete.

---

## 16. dbt Execution Reference

### 16.1 Connectivity

```bash
dbtf debug
```

### 16.2 Model Discovery

```bash
dbtf ls --resource-type model
```

### 16.3 Test Discovery

```bash
dbtf ls --resource-type test
```

### 16.4 Execute All Models

```bash
dbtf run
```

### 16.5 Execute All Tests

```bash
dbtf test
```

### 16.6 Execute Complete Build

```bash
dbtf build
```

### 16.7 Execute Individual Model

```bash
dbtf run --select stg_pharma__product
```

### 16.8 Execute Model and Downstream Dependencies

```bash
dbtf build --select stg_pharma__hcp_master+
```

The trailing plus includes downstream dependencies.

### 16.9 Execute Model and Upstream Dependencies

```bash
dbtf build --select +fct_calls
```

The leading plus includes upstream dependencies.

### 16.10 Execute Individual Singular Test

```bash
dbtf test --select assert_xponent_market_share_accuracy
```

### 16.11 Discover Related Tests

```bash
dbtf ls --resource-type test --select "*roster*" "*rep*"
```

### 16.12 Execute Hire-Date Test Group

```bash
dbtf test --select \
    "*hire_date_consistency" \
    "*hire_month_consistency" \
    "*rep_snapshot_exists"
```

Expected final result:

```text
PASS: 5
WARN: 3
ERROR: 0
TOTAL: 8
```

Wildcard selectors are quoted to prevent unintended shell expansion.

---

## 17. Data Quality Exception Handling

### 17.1 Approved Project Exception Policy

The project implements a simulated business tolerance for representative hire-date discrepancies.

| Condition | Expected Severity |
|---|---|
| Reference date on or after hire date | PASS |
| Earlier date within the same hire month | WARN |
| Reference date before hire month | ERROR |
| Missing corresponding roster snapshot | ERROR |

This policy applies specifically to the synthetic project.

Do not extend the tolerance to unrelated data quality failures.

### 17.2 Expected Warning Tests

```text
assert_roster_hire_date_consistency
assert_call_rep_hire_date_consistency
assert_sample_rep_hire_date_consistency
```

### 17.3 Critical Error Tests

```text
assert_roster_hire_month_consistency
assert_call_rep_hire_month_consistency
assert_sample_rep_hire_month_consistency
```

The critical tests must pass.

### 17.4 Audit Tables

Inspect available failure tables:

```sql
SHOW TABLES IN SCHEMA
    PHARMA_DB.DBT_TEST__AUDIT;
```

Inspect roster warnings:

```sql
SELECT *
FROM PHARMA_DB.DBT_TEST__AUDIT
    .ASSERT_ROSTER_HIRE_DATE_CONSISTENCY;
```

Inspect call warnings:

```sql
SELECT *
FROM PHARMA_DB.DBT_TEST__AUDIT
    .ASSERT_CALL_REP_HIRE_DATE_CONSISTENCY;
```

Inspect sample warnings:

```sql
SELECT *
FROM PHARMA_DB.DBT_TEST__AUDIT
    .ASSERT_SAMPLE_REP_HIRE_DATE_CONSISTENCY;
```

### 17.5 Expected Final Warning Records

| Dataset | Warning Records |
|---|---:|
| Roster | 3 |
| Calls | 30 |
| Samples | 3 |
| Total | 36 |

The three warning tests represent 36 violating records.

Test counts and failure record counts are different metrics.

### 17.6 Audit Retention

The stored failure tables represent the latest execution of each corresponding test.

If historical failure evidence must be retained, export or persist the required records before rerunning the tests.

Cumulative audit history is not implemented.

---

## 18. Final End-to-End Validation

After all six monthly deliveries are loaded, execute:

```text
snowflake/final_validation.sql
```

Review each validation section independently.

### 18.1 Historical Dimension Checks

Validate:

- Distinct surrogate keys.
- Distinct business identifiers.
- Current version counts.
- Historical version counts.
- Validity interval boundaries.
- Version continuity for the tested account and HCP dataset.

The final manual continuity checks reflect the observed dataset.

A legitimate entity disappearance can produce a historical gap under the presence-aware SCD2 design.

### 18.2 Fact Grain Checks

Validate uniqueness of:

```text
FCT_XPONENT.rx_id
FCT_CALLS.call_id
FCT_SAMPLES.sample_id
```

Expected duplicate count: zero.

### 18.3 Business Measure Reconciliation

Compare RAW and MARTS aggregates for:

- TRx count.
- NRx count.
- Refill count.
- Market TRx.
- Call duration.
- Sample quantity dropped.

Expected aggregate differences: zero.

### 18.4 Monthly Fact Reconciliation

Compare RAW and MARTS counts by dataset and month.

Expected result:

```text
3 fact datasets × 6 months = 18 combinations
```

Expected count differences: zero.

### 18.5 Bridge Grain Validation

Validate uniqueness of:

```text
BRIDGE_CALL_PRODUCT:
    call_id + product_id

BRIDGE_TERRITORY_STATE:
    territory_id + state_code
```

Expected duplicate combinations: zero.

### 18.6 Final Build

Execute:

```bash
dbtf build
```

Expected final result for the validated source dataset and final code:

```text
SUCCESS: 571
WARN:      3
ERROR:     0
SKIP:      0
TOTAL:   574
```

Breakdown:

| Component | Count |
|---|---:|
| Models built | 28 |
| Tests passed | 543 |
| Tests with warnings | 3 |
| Tests failed | 0 |
| Total tests | 546 |
| Total nodes | 574 |

### 18.7 File-Level Idempotency

After confirming June ingestion completed successfully, rerun:

```text
snowflake/june_2026_ingestion.sql
```

Verify that the script does not contain:

- FORCE=TRUE.
- TRUNCATE TABLE.
- RAW table recreation.
- Unintended destructive statements.

Observed validation result:

```text
Files processed: 0
```

This confirms that previously loaded June files were skipped under the tested conditions.

The validation does not establish indefinite file deduplication or business-key-level idempotency.

---

## 19. Failure Handling and Troubleshooting

### 19.1 AWS Role-Assumption Error

Possible causes:

- Incorrect IAM trust policy.
- Incorrect role ARN.
- Incorrect Snowflake integration configuration.
- Missing required trust relationship parameters.

Actions:

1. Inspect the Snowflake storage integration.
2. Verify the corresponding AWS IAM role.
3. Verify the trust relationship.
4. Verify storage permissions.
5. Retest external stage access.

The current working project uses credential-based stage authentication.

### 19.2 S3 ListBucket Access Denied

Symptoms:

- LIST command fails.
- S3 returns HTTP 403 or access denied.

Actions:

1. Verify the bucket name.
2. Verify the authentication credentials.
3. Verify bucket-level listing permissions.
4. Verify object-level read permissions.
5. Verify any applicable bucket policy restrictions.
6. Retry LIST.

Bucket listing and object reading are separate permission requirements.

### 19.3 Source File Not Found

Actions:

1. Execute LIST against the external stage.
2. Verify the exact source path.
3. Verify the source filename.
4. Check whether an extra directory was introduced during upload.
5. Compare the path against the ingestion script.

Do not modify ingestion mappings until the actual file location is confirmed.

### 19.4 CSV Parsing or Column Mapping Failure

Actions:

1. Inspect the source CSV header.
2. Compare it with the initial delivery.
3. Verify the configured CSV file format.
4. Preview staged data.
5. Inspect RAW table definitions.
6. Verify the positional COPY INTO mapping.

Do not bypass parsing errors without understanding the underlying discrepancy.

### 19.5 COPY INTO Processes Zero Files

Possible explanations:

- The files were previously loaded.
- The selected source path does not contain the expected files.
- The specified file selection excludes the intended files.

Actions:

1. Verify the staged file exists.
2. Inspect existing RAW records using `_source_file`.
3. Review load history where available.
4. Determine whether the result is expected.

If the files were already successfully loaded, zero files processed is an expected result.

Do not automatically enable FORCE.

### 19.6 RAW Record Count Mismatch

Actions:

1. Compare the loaded count against the manifest.
2. Group RAW records by `_source_file`.
3. Inspect the corresponding COPY INTO result.
4. Check for missing files.
5. Check for unexpected duplicate loading.
6. Verify that the manifest belongs to the same generated dataset.

Correct only the affected ingestion scope.

### 19.7 dbt Connection Failure

Actions:

1. Execute `dbtf debug`.
2. Verify the Snowflake account identifier.
3. Verify authentication.
4. Verify the profile name.
5. Verify the warehouse.
6. Verify the database and role.
7. Verify network and account access restrictions.

### 19.8 dbt Insufficient Privileges

Actions:

1. Verify the current Snowflake role.
2. Inspect grants to PHARMA_DEV.
3. Verify RAW table read access.
4. Verify model creation privileges in target schemas.
5. Verify audit schema access.

Example diagnostic queries:

```sql
SELECT
    CURRENT_USER(),
    CURRENT_ROLE(),
    CURRENT_DATABASE(),
    CURRENT_SCHEMA(),
    CURRENT_WAREHOUSE();
```

```sql
SHOW GRANTS TO ROLE PHARMA_DEV;
```

Grant only the permissions required for the affected operation.

### 19.9 Unexpected dbt Schema Names

Inspect:

```text
dbt_project.yml
macros/generate_schema_name.sql
```

Verify the custom schema configuration and target database.

The project intentionally uses direct schema naming rather than the default concatenated schema names.

### 19.10 SQL Compilation Error in Singular Tests

Historical scenario:

- Expected tests: 40.
- Initial selection executed 30.
- Direct singular test selection discovered 12.
- Ten singular tests produced compilation errors.
- Affected SQL files were not saved properly.

Recovery:

1. Save all files in VS Code.
2. Inspect the affected SQL file contents.
3. Verify that the file contains the intended query.
4. Verify `ref()` dependencies.
5. Inspect compiled SQL where available.
6. Execute the targeted test.
7. Rerun the complete related test selection.

Do not assume every compilation error originates from invalid SQL syntax.

### 19.11 Market Share Validation Failure

Historical scenario:

```text
TRx count: 37
Market TRx: 160
Calculated percentage: 23.125
Python result: 23.12
Snowflake default result: 23.13
```

The final test uses HALF_TO_EVEN rounding.

If a similar failure occurs:

1. Inspect the source measure values.
2. Calculate the unrounded percentage.
3. Verify source and target rounding conventions.
4. Verify numerical data types.
5. Verify the configured tolerance, if applicable.
6. Execute the targeted test.

```bash
dbtf test --select assert_xponent_market_share_accuracy
```

Do not change source values solely to make a validation test pass.

### 19.12 Hire-Date Warning

Actions:

1. Inspect the corresponding audit table.
2. Compare the reference date with the hire date.
3. Confirm both dates belong to the same calendar month.
4. Verify the discrepancy falls within the documented tolerance.
5. Record the exception.

An earlier-month discrepancy must not be accepted under the same-month warning policy.

### 19.13 Historical Dimension Mapping Failure

Actions:

1. Identify the affected fact record.
2. Inspect the fact activity date.
3. Inspect the corresponding business identifier.
4. Retrieve all historical dimension versions.
5. Compare validity boundaries.
6. Check for missing snapshots.
7. Check for overlapping versions.
8. Check whether the entity disappeared from an available snapshot.
9. Verify the temporal join conditions.

Do not resolve the issue by automatically joining to the current dimension version.

### 19.14 Fact Count or Measure Inflation

Possible causes:

- Duplicate source records.
- Non-unique dimension keys.
- Overlapping historical validity intervals.
- Incorrect temporal joins.
- Many-to-many bridge fanout.

Actions:

1. Compare RAW and staging counts.
2. Compare staging and intermediate counts.
3. Compare intermediate and MARTS counts.
4. Identify the layer where the count changes.
5. Inspect duplicate business identifiers.
6. Verify join cardinality.
7. Verify the intended model grain.

### 19.15 Downstream Nodes Skipped

A critical upstream failure can cause dependent nodes to be skipped during `dbtf build`.

Actions:

1. Identify the original failing model or test.
2. Resolve the upstream issue.
3. Execute targeted validation.
4. Rebuild affected dependencies.
5. Execute the complete build when required.

A skipped node is not a successful node.

---

## 20. Recovery Procedures

### 20.1 Transformation Logic Failure

If RAW data is correct:

1. Correct the affected model or test.
2. Save the changes.
3. Execute targeted validation.
4. Rebuild the affected downstream models.
5. Execute final reconciliation.

RAW ingestion does not need to be repeated solely because a transformation failed.

### 20.2 Partial Monthly Ingestion Failure

If some COPY INTO statements succeeded and others failed:

1. Identify successful and failed files.
2. Resolve the ingestion failure.
3. Verify the source paths and existing RAW counts.
4. Rerun the applicable monthly ingestion script.
5. Confirm previously loaded files are skipped.
6. Reconcile all expected records.

This recovery relies on valid Snowflake file load metadata.

### 20.3 Incorrect Source File Loaded

If an incorrect source file was loaded:

1. Identify the affected file using `_source_file`.
2. Determine the exact impacted records.
3. Preserve evidence of the incorrect load.
4. Define a controlled correction procedure.
5. Remove or replace affected records only after confirming the scope.
6. Reload the corrected source using an appropriate controlled strategy.
7. Rebuild downstream models.
8. Perform complete reconciliation.

Deleting RAW records does not necessarily reset Snowflake file load metadata.

A corrected file may require a new file identity or an explicitly controlled forced reload.

Do not force-load an entire delivery without understanding the duplication risk.

### 20.4 Complete Environment Reconstruction

If the Snowflake trial expires or the environment is lost:

1. Obtain access to a new Snowflake environment.
2. Clone or restore the repository.
3. Restore the original source CSV files or regenerate them.
4. Validate the source files.
5. Configure or reuse AWS S3.
6. Recreate Snowflake database objects.
7. Configure the file format and external stage.
8. Create RAW tables.
9. Configure the dbt profile.
10. Execute January ingestion.
11. Execute subsequent monthly ingestion scripts in chronological order.
12. Build the analytical models.
13. Execute the final validation script.
14. Verify the expected warning policy.
15. Confirm file-level idempotency.

A fresh environment has no previous file load history.

All required source files must be loaded again.

---

## 21. Security and Cost Management

### 21.1 Credential Management

Never commit:

- Snowflake passwords.
- AWS access keys.
- AWS secret access keys.
- Private authentication keys.
- Personal connection profiles containing secrets.

If credentials are accidentally committed or exposed, revoke or rotate them.

Removing a secret from the latest file does not necessarily remove it from Git history.

### 21.2 Generated Data

The repository excludes:

```text
data_generator/output/
```

This prevents unnecessary source CSV files from being committed.

Retain a separate source backup if exact reconstruction is required.

### 21.3 Warehouse Cost Management

The project uses:

```text
PHARMA_WH
X-SMALL
AUTO_SUSPEND = 60
AUTO_RESUME = TRUE
```

Avoid unnecessary repeated full builds.

Use targeted execution during development when the affected dependency scope is understood.

Suspend the warehouse manually if required:

```sql
ALTER WAREHOUSE PHARMA_WH SUSPEND;
```

This operation requires appropriate warehouse privileges.

### 21.4 Trial Expiry Preparation

Before the Snowflake trial expires, retain:

- Latest repository version.
- Source generator.
- Original generated CSV files or S3 source objects.
- Manifest.
- Snowflake setup scripts.
- Monthly ingestion scripts.
- Validation queries.
- Final execution results.
- Required data quality failure evidence.
- Secure environment configuration references.

Do not rely on continued access to the expired Snowflake environment.

---

## 22. Operational Run Log

Use the following template for future executions.

| Field | Value |
|---|---|
| Run identifier | |
| Execution date and time | |
| Environment | |
| Git commit identifier | |
| Source delivery month | |
| Expected files | |
| Files processed | |
| Files skipped | |
| RAW reconciliation status | |
| Models completed | |
| Tests passed | |
| Warning tests | |
| Failed tests | |
| Skipped nodes | |
| Warning record count | |
| Root cause investigation | |
| Corrective action | |
| Final reconciliation status | |
| Final run status | |

This is a manual operational log template.

Automated run-history persistence is not currently implemented.

---

## 23. Final Operational Acceptance Checklist

### Source and Ingestion

- [ ] All 36 expected source files available.
- [ ] Source generator validation completed.
- [ ] Manifest available.
- [ ] S3 access verified.
- [ ] RAW tables available.
- [ ] All expected files ingested.
- [ ] RAW counts reconciled.
- [ ] No unintended duplicate ingestion.

### Transformation

- [ ] Nine staging views available.
- [ ] Eight intermediate views available.
- [ ] Eleven mart tables available.
- [ ] Historical dimension versions validated.
- [ ] Temporal relationships validated.
- [ ] Fact grain preserved.
- [ ] Bridge grain validated.

### Data Quality

- [ ] All 546 tests discovered.
- [ ] 543 tests passed.
- [ ] Three expected warning tests reviewed.
- [ ] No failed tests.
- [ ] No skipped nodes.
- [ ] Earlier-month hire-date tests passed.
- [ ] Failure audit tables reviewed.

### Reconciliation

- [ ] Fact counts reconciled.
- [ ] Business measures reconciled.
- [ ] Monthly fact counts reconciled.
- [ ] Historical dimension checks completed.
- [ ] June ingestion rerun processed zero files.

### Documentation and Recovery

- [ ] Latest SQL scripts committed.
- [ ] Final validation results documented.
- [ ] Environment-specific credentials excluded.
- [ ] Source files recoverable.
- [ ] Operational run status recorded.

---

## 24. Scope and Limitations

The current operational implementation is manually executed.

The following capabilities are not implemented:

- Airflow orchestration.
- Automated source delivery monitoring.
- Automated retries.
- Business-key-level ingestion deduplication.
- Incremental dbt model materialization.
- Automated late-arriving data processing.
- Persistent historical audit logging.
- Automated alerting.
- CI/CD deployment.

The runbook provides controlled manual procedures for the completed project scope.

---

## 25. Final Operational Status

The original project successfully completed:

- Six months of source ingestion.
- All 28 dbt models.
- All 546 automated tests with three documented warnings.
- Historical dimension validation.
- RAW-to-MARTS reconciliation.
- Business measure reconciliation.
- File-level ingestion idempotency validation.

The pipeline is operational within the defined synthetic pharmaceutical commercial analytics project scope.