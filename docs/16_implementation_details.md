# Technical Implementation — Pharma-DE-Analytics

## 1. Introduction

Pharma-DE-Analytics implements an end-to-end pharmaceutical commercial data engineering pipeline using Python, AWS S3, Snowflake and dbt Fusion.

The implementation covers six months of synthetic commercial data, from January through June 2026.

The primary objectives are:

- Reproducible synthetic data generation.
- Cloud-based source file ingestion.
- Layered ELT transformations.
- Historical dimension management.
- Temporal fact enrichment.
- Dimensional modelling.
- Automated data quality validation.
- Severity-based exception handling.
- End-to-end data reconciliation.
- File-level ingestion idempotency.

This document describes the completed technical implementation rather than the original project design.

---

## 2. Synthetic Data Generation

### 2.1 Generator Implementation

The source data generator is located at:

```text
data_generator/generate_pharma_data.py
```

The generator uses Python, Faker and pandas to create relationally consistent synthetic pharmaceutical commercial datasets.

A fixed random seed of 42 supports reproducible data generation.

The generated files are organized into:

```text
data_generator/output/
├── static/
├── dimensions/
├── facts/
└── manifest.csv
```

The output directory is excluded from Git version control.

### 2.2 Dataset Delivery Schedule

| Dataset | Delivery Schedule | Files |
|---|---|---:|
| Product | Static | 1 |
| Territory | Static | 1 |
| Specialty product map | Static | 1 |
| Account master | January, March and May | 3 |
| HCP master | Monthly | 6 |
| Roster | Monthly | 6 |
| Xponent | Monthly | 6 |
| Calls interactions | Monthly | 6 |
| Samples | Monthly | 6 |
| Total | | 36 |

The manifest is generated separately for file-level reconciliation.

### 2.3 Longitudinal Data Design

The generator maintains business identifiers across monthly snapshots while introducing changes to selected attributes.

| Month | Account Snapshot Headcount | HCP Headcount | Roster Headcount |
|---|---:|---:|---:|
| January | 150 | 500 | 30 |
| February | No new snapshot | 515 | 31 |
| March | 160 | 528 | 32 |
| April | No new snapshot | 540 | 32 |
| May | 168 | 551 | 33 |
| June | No new snapshot | 560 | 33 |

Prescription records are generated at 400 records per month.

Call interaction records are generated at 500 records per month.

Sample volumes depend on generated call activity and independently requested samples.

### 2.4 Pharmaceutical Domain Logic

The generator incorporates the following business concepts:

- Healthcare professional identifiers.
- Healthcare organization hierarchies.
- HCP specialty and subspecialty.
- Pharmaceutical product eligibility.
- Sales representative territory assignments.
- Prescription volume and market share.
- Product formulary status.
- Representative engagement channels and outcomes.
- Sample distribution and signature capture.
- Historical master data changes.

Important generator parameters include:

| Parameter | Configured Value |
|---|---:|
| Random seed | 42 |
| Prescription specialty-product probability | 78% |
| Call specialty-product probability | 70% |
| Target monthly prescription pair retention | 82% |
| Target unlinked sample share | 15% |

These probabilities represent generator configuration rather than guaranteed observed percentages.

### 2.5 Identifier and Relationship Integrity

Synthetic NPI identifiers are generated using checksum validation.

Geographical identifiers such as ZIP codes are treated as strings to preserve leading zeros.

The generator uses shared reference data and monthly entity pools to maintain relationships between:

- HCPs and accounts.
- HCPs and prescriptions.
- HCPs and call interactions.
- Representatives and call interactions.
- Representatives and samples.
- Products and commercial activities.
- Linked samples and call interactions.

Some samples intentionally have a NULL call identifier to represent independently requested samples.

Selected hire-date discrepancies are retained to demonstrate downstream data quality investigation.

### 2.6 Source Validation

The generator validates generated CSV files before they are used by the ingestion pipeline.

A manifest records source file information and expected record counts.

This establishes a reconciliation baseline independent of the Snowflake transformations.

---

## 3. Snowflake Environment

### 3.1 Database Architecture

The project uses the following Snowflake objects:

| Object | Name |
|---|---|
| Database | PHARMA_DB |
| Development role | PHARMA_DEV |
| Warehouse | PHARMA_WH |
| Source schema | RAW |
| Standardization schema | STAGING |
| Intermediate schema | INT |
| Analytical schema | MARTS |
| Data quality audit schema | DBT_TEST__AUDIT |

### 3.2 Warehouse Configuration

The project uses an X-Small warehouse with automatic suspension and resumption.

This configuration is appropriate for the relatively small synthetic dataset and development workload.

Automatic suspension reduces unnecessary compute consumption when the warehouse is idle.

### 3.3 Role-Based Access Control

A dedicated development role is used instead of performing routine development through ACCOUNTADMIN.

Administrative privileges are used where required for environment setup.

Environment-specific usernames, storage locations and credentials must be adapted before recreating the project.

The repository must not contain active authentication secrets.

---

## 4. AWS S3 and External Stage Integration

### 4.1 Storage Architecture

AWS S3 acts as the source file delivery layer.

The source files are organized according to dataset category and delivery period.

Snowflake accesses these files through an external stage.

```text
Python-generated CSV files
          |
          v
       AWS S3
          |
          v
Snowflake external stage
          |
          v
     RAW tables
```

### 4.2 Authentication Investigation

The initial implementation investigated Snowflake storage integration using AWS IAM role-based authentication.

Authentication and permission issues were encountered, including role-assumption problems and an S3 ListBucket access-denied response.

The working development implementation uses external stage credentials.

The storage integration setup remains available in the repository as part of the implementation history.

### 4.3 Production Considerations

For a production implementation, role-based storage integration is preferable to long-lived access keys.

Recommended controls include:

- Least-privilege IAM policies.
- Restricted bucket and object permissions.
- Secure credential management.
- Credential rotation.
- Environment-specific configuration.

These are recommendations for future production hardening, not claims of completed production deployment.

### 4.4 File Format and Stage

The external stage uses a configured Snowflake CSV file format.

The stage provides a reusable reference to the source S3 location.

This separates source file location and parsing configuration from individual ingestion statements.

---

## 5. RAW Layer and Source Ingestion

### 5.1 RAW Table Design

The RAW layer contains nine tables corresponding to the source datasets.

```text
RAW.PRODUCT
RAW.TERRITORY
RAW.SPECIALTY_PRODUCT_MAP
RAW.ACCOUNT_MASTER
RAW.HCP_MASTER
RAW.ROSTER
RAW.XPONENT
RAW.CALLS_INTERACTIONS
RAW.SAMPLES
```

RAW tables preserve source records and ingestion metadata.

Historical snapshots and monthly facts are appended rather than replacing previously loaded records.

### 5.2 Positional Column Mapping

Source files are loaded using Snowflake COPY INTO statements with explicit positional column references.

Illustrative pattern:

```sql
COPY INTO target_table
FROM (
    SELECT
        $1,
        $2,
        $3,
        METADATA$FILENAME,
        METADATA$START_SCAN_TIME::TIMESTAMP_NTZ
    FROM @PHARMA_STAGE/source_file.csv
)
ON_ERROR = 'ABORT_STATEMENT';
```

The actual ingestion scripts contain the complete positional mapping required for each dataset.

Explicit mapping makes the relationship between CSV positions and RAW table columns visible.

However, positional loading depends on consistent source column order.

### 5.3 Source Schema Validation

Before loading subsequent monthly deliveries, CSV column structures were compared against the corresponding initial delivery.

This reduces the risk of silently loading values into incorrect target columns.

A matching column count alone is insufficient because columns can be reordered without changing the total count.

### 5.4 Ingestion Metadata

The ingestion process captures:

| Metadata Column | Purpose |
|---|---|
| `_source_file` | Identifies the source file associated with the record |
| `_loaded_at` | Records the ingestion scan timestamp |

These fields support:

- Source traceability.
- File-level reconciliation.
- Root cause analysis.
- Ingestion investigation.

### 5.5 Monthly Ingestion

January was used as the initial ingestion and transformation milestone.

Subsequent deliveries were loaded sequentially.

| Month | Source Files |
|---|---:|
| January | 9 |
| February | 5 |
| March | 6 |
| April | 5 |
| May | 6 |
| June | 5 |
| Total | 36 |

After each monthly delivery, the pipeline was rebuilt and validated.

This incremental delivery approach exposed historical changes and business discrepancies that were not visible in the initial January dataset.

### 5.6 File-Level Idempotency

Snowflake maintains load metadata for previously processed files.

After all six months were ingested, the June ingestion script was executed again.

Observed result:

```text
Files processed: 0
```

This confirmed file-level ingestion idempotency under the tested conditions.

Limitations:

- Load metadata retention is finite.
- Forced loading can bypass duplicate-file prevention.
- Renamed or newly delivered files may contain previously loaded business records.
- File-level deduplication does not guarantee business-key-level uniqueness.

Business-key-level deduplication would require additional processing logic.

---

## 6. dbt Project Configuration

### 6.1 Execution Engine

The project uses dbt Fusion.

The final validated CLI version was 2.0.14.

Primary execution command:

```bash
dbtf build
```

The project name and profile name are both `pharma_analytics`.

### 6.2 Project Structure

```text
models/
├── staging/
├── intermediate/
└── marts/

tests/
macros/
seeds/
snapshots/
analyses/
```

Model materializations are configured centrally in `dbt_project.yml`.

| Model Directory | Materialization | Custom Schema |
|---|---|---|
| staging | view | staging |
| intermediate | view | int |
| marts | table | marts |

### 6.3 Source Definitions

RAW tables are declared in:

```text
models/staging/_pharma_raw__sources.yml
```

The source name is `pharma_raw`.

Example:

```sql
SELECT *
FROM {{ source('pharma_raw', 'xponent') }}
```

The source definition resolves the physical Snowflake database, schema and table.

### 6.4 Model Dependencies

The `ref()` function is used to reference upstream dbt models.

Example:

```sql
SELECT *
FROM {{ ref('stg_pharma__xponent') }}
```

This provides:

- Dependency tracking.
- Relation resolution.
- DAG construction.
- Dependency-aware execution.
- Model selection and lineage.

### 6.5 Custom Schema Naming

By default, dbt commonly combines the target schema with a configured custom schema.

The project overrides this behaviour using:

```text
macros/generate_schema_name.sql
```

The macro returns the configured custom schema directly when one is supplied.

Otherwise, it returns the target schema.

This produces the intended physical schema names:

```text
PHARMA_DB.STAGING
PHARMA_DB.INT
PHARMA_DB.MARTS
```

The trade-off is that default developer-level schema isolation is removed.

This approach is appropriate for the current single-developer environment but requires reconsideration for shared development environments.

### 6.6 SQL Formatting

SQLFluff is configured to support consistent SQL formatting and linting.

VS Code is used for model development, test creation and Git operations.

---

## 7. Staging Layer

### 7.1 Purpose

The staging layer standardizes source data before business transformations.

Each RAW dataset has a corresponding staging view.

| Source | Staging Model |
|---|---|
| product | stg_pharma__product |
| territory | stg_pharma__territory |
| specialty_product_map | stg_pharma__specialty_product_map |
| account_master | stg_pharma__account_master |
| hcp_master | stg_pharma__hcp_master |
| roster | stg_pharma__roster |
| xponent | stg_pharma__xponent |
| calls_interactions | stg_pharma__calls_interactions |
| samples | stg_pharma__samples |

### 7.2 Standardization Techniques

The staging models perform transformations such as:

- Trimming whitespace.
- Standardizing identifier case.
- Renaming columns.
- Converting source date representations.
- Preserving numerical measures.
- Preserving ingestion metadata.

Example from prescription staging:

```sql
UPPER(TRIM(rx_id)) AS rx_id,
TRIM(npi) AS npi,
UPPER(TRIM(product_id)) AS product_id,
TO_DATE(
    TRIM(period) || '-01',
    'YYYY-MM-DD'
) AS period_month
```

The source prescription period is converted into a month-start date.

This allows consistent temporal comparisons and date dimension relationships.

### 7.3 Staging Grain

| Model | Intended Grain |
|---|---|
| Product | One record per product identifier |
| Territory | One record per territory identifier |
| Specialty product map | Specialty-to-product reference mapping |
| Account master | Account identifier and snapshot month |
| HCP master | HCP identifier and snapshot month |
| Roster | Representative identifier and snapshot month |
| Xponent | One record per prescription identifier |
| Calls interactions | One record per call identifier |
| Samples | One record per sample identifier |

Snapshot datasets require composite uniqueness because the same business identifier legitimately appears in multiple monthly deliveries.

### 7.4 Staging Validation

Staging tests validate source-level assumptions before downstream enrichment.

Examples include:

- Mandatory identifiers.
- Identifier formats.
- Accepted values.
- Numerical ranges.
- Composite snapshot uniqueness.
- Cross-dataset relationships.
- Temporal relationships.
- Business rule consistency.

---

## 8. Intermediate Layer

The intermediate layer contains eight views.

| Model | Responsibility |
|---|---|
| int_account__history | Account historical version reconstruction |
| int_hcp__history | HCP historical version reconstruction |
| int_roster__history | Representative historical version reconstruction |
| int_xponent__enriched | Prescription fact enrichment |
| int_calls__enriched | Call fact enrichment |
| int_samples__enriched | Sample fact enrichment |
| int_calls__products | Call-product normalization |
| int_territory__states | Territory-state normalization |

The intermediate layer separates complex business logic from final analytical table projections.

---

## 9. Slowly Changing Dimension Type 2 Implementation

### 9.1 Business Requirement

Account, HCP and representative attributes can change over time.

Overwriting previous attribute values would cause historical commercial activities to be interpreted using current master data.

SCD Type 2 preserves historical versions so that analytical facts can be associated with the relevant historical attributes.

### 9.2 Implementation Approach

The project reconstructs SCD Type 2 history from accumulated source snapshots.

It does not use native dbt snapshot materialization.

The implementation uses:

- Snapshot calendars.
- Attribute hashing.
- Window functions.
- Change detection.
- Presence detection.
- Gaps-and-islands grouping.
- Historical validity boundaries.
- Deterministic surrogate keys.

### 9.3 Snapshot Calendar

A calendar is constructed from the distinct snapshot months available in each source dataset.

The calendar uses LAG and LEAD to identify the preceding and following available snapshots.

This is important because account snapshots are delivered every two months, while HCP and roster snapshots are delivered monthly.

A missing February account snapshot is therefore not interpreted as account disappearance.

Presence is evaluated against available dataset snapshots.

### 9.4 Attribute Hashing

Tracked business attributes are combined into a Snowflake HASH value.

For example, account change detection includes attributes such as:

- Account name.
- Account type.
- Account segment.
- Address and geography.
- Parent account identifier.
- Bed count.
- Formulary access.
- Hospital classification.
- Active status.

Illustrative pattern:

```sql
HASH(
    account_name,
    account_type,
    account_segment,
    formulary_access,
    is_active
) AS attribute_hash
```

The actual account model includes additional tracked attributes.

Hashing simplifies comparison of multiple attributes between consecutive snapshots.

A hash comparison is a practical change-detection technique, although hash collisions are theoretically possible.

### 9.5 Previous Snapshot Comparison

LAG retrieves the previous attribute hash for the same business entity.

```sql
LAG(attribute_hash) OVER (
    PARTITION BY account_id
    ORDER BY snapshot_month
) AS prev_attribute_hash
```

A new historical version is required when:

- The entity appears for the first time.
- A tracked attribute changes.
- The entity reappears after being absent from an available snapshot.

### 9.6 Entity Presence Detection

The history models compare each entity's next observed snapshot with the next available dataset snapshot.

If the entity is absent from the next available snapshot, its historical presence interval is closed at that snapshot boundary.

This allows the model to distinguish:

- Consecutive unchanged snapshots.
- Attribute changes.
- Entity disappearance.
- Entity reappearance.

Entity disappearance is different from an explicit inactive-status attribute change.

### 9.7 Gaps-and-Islands Logic

Each new version is identified using a version-start flag.

A cumulative SUM assigns a version group to consecutive records belonging to the same historical version.

```sql
SUM(version_start_flag) OVER (
    PARTITION BY account_id
    ORDER BY snapshot_month
    ROWS BETWEEN UNBOUNDED PRECEDING
        AND CURRENT ROW
) AS version_group
```

This collapses multiple consecutive unchanged snapshots into a single historical version.

For example:

| Snapshot | Attribute Value | Version Start | Version Group |
|---|---|---:|---:|
| January | Restricted | 1 | 1 |
| March | Open | 1 | 2 |
| May | Open | 0 | 2 |

The resulting dimension contains two historical versions rather than three snapshot records.

### 9.8 Validity Boundaries

The validity start date is the first snapshot date belonging to the version.

The validity end date is derived from the next version start or detected disappearance boundary.

The account implementation uses LEAST_IGNORE_NULLS to select the applicable earliest closing boundary.

Historical validity intervals use:

```text
[valid_from, valid_to)
```

The start date is inclusive.

The end date is exclusive.

A NULL end date represents an open-ended version.

The exclusive-end convention prevents an activity on a version-change date from matching both the old and new versions.

### 9.9 Deterministic Surrogate Keys

Historical versions receive deterministic surrogate keys using MD5.

Actual account key pattern:

```sql
MD5(
    account_id || '|' ||
    TO_CHAR(valid_from, 'YYYY-MM-DD')
) AS account_sk
```

Equivalent patterns are used for HCP and representative historical keys.

This separates the business identifier from the historical version identifier.

For unchanged input history, rebuilding the model produces the same surrogate key.

A change to a historical version boundary can change the corresponding key.

### 9.10 Current Version Identification

The current flag is derived from the validity end date.

```sql
valid_to IS NULL AS is_current
```

An entity absent from the latest available snapshot may have no open-ended version.

Consequently, the general history design supports zero current versions for disappeared entities and one current version for currently present entities.

The final manual account and HCP validation confirmed one current version per entity for the tested dataset.

### 9.11 Historical Validation

Automated tests validate:

- Historical surrogate key uniqueness.
- Version uniqueness.
- Version sequence.
- Valid date ranges.
- Non-overlapping validity periods.
- Current flag consistency.
- Attribute consistency.
- Snapshot coverage.
- Presence consistency.

A gap caused by an actual entity disappearance is valid under the presence-aware design.

The final manual continuity checks returned no violations for the tested account and HCP data.

---

## 10. Temporal Fact Enrichment

### 10.1 Purpose

Transactional records must reference the appropriate historical dimension version.

Joining only on the business identifier can:

- Match multiple historical versions.
- Duplicate fact records.
- Assign incorrect historical attributes.
- Inflate analytical measures.

Temporal joins resolve this problem by including the activity date within the dimension validity interval.

### 10.2 Temporal Join Pattern

```sql
LEFT JOIN dimension_history AS dim
    ON fact.business_id = dim.business_id
    AND fact.activity_date >= dim.valid_from
    AND (
        fact.activity_date < dim.valid_to
        OR dim.valid_to IS NULL
    )
```

The LEFT JOIN preserves source fact records even when a historical dimension match is missing.

Subsequent tests identify unresolved surrogate keys.

### 10.3 Prescription Enrichment

`int_xponent__enriched` enriches prescription records through:

1. HCP history using NPI and prescription period.
2. Account history using the historical HCP account identifier and prescription period.

The prescription period is represented by `period_month`.

The HCP history also supplies the historical territory identifier.

Prescription enrichment does not assign a sales representative surrogate key.

### 10.4 Call Enrichment

`int_calls__enriched` enriches call interactions through:

1. HCP history using NPI and call date.
2. Account history using the resolved HCP account identifier and call date.
3. Representative history using representative identifier and call date.

The resulting records contain:

- `hcp_sk`
- `account_sk`
- `rep_sk`

The original call identifier and transactional grain are preserved.

### 10.5 Sample Enrichment

`int_samples__enriched` follows a similar process using sample date.

It resolves:

- Historical HCP version.
- Historical account version.
- Historical representative version.

The optional call identifier remains available for samples associated with call interactions.

### 10.6 Temporal Referential Integrity

Historical dimension enrichment is distinct from same-month snapshot referential integrity.

The project validates both:

- Whether the corresponding source snapshot exists.
- Whether the fact maps to an appropriate historical dimension version.

These validations protect against missing relationships and incorrect historical assignments.

---

## 11. Bridge Table Implementation

### 11.1 Call-Product Relationships

A call can discuss multiple pharmaceutical products.

The source stores discussed products in a semicolon-delimited field.

The intermediate model uses SPLIT and LATERAL FLATTEN to normalize this field into individual rows.

```sql
LATERAL FLATTEN(
    INPUT => SPLIT(src.products_discussed, ';')
)
```

The extracted brand names are matched to product master records.

The model identifies whether each discussed product is the primary product associated with the call.

The final bridge grain is:

```text
call_id + product_id
```

### 11.2 Territory-State Relationships

A sales territory can cover multiple states.

The territory normalization model splits the semicolon-delimited state list into individual state records.

State codes are trimmed and converted to uppercase.

The final bridge grain is:

```text
territory_id + state_code
```

### 11.3 Fact Grain Protection

Bridge tables preserve many-to-many relationships without expanding the original fact tables.

However, joining a fact to a bridge can still produce multiple rows per fact.

For example, a 30-minute call discussing three products produces three bridge matches.

Summing call duration after that join would incorrectly report 90 minutes unless the analytical query accounts for the relationship.

The bridge design enables correct relationship representation but does not automatically prevent analytical double counting.

---

## 12. Marts Layer

The marts layer contains eleven persisted analytical tables.

### 12.1 Dimensions

| Dimension | Key | Purpose |
|---|---|---|
| dim_account | account_sk | Historical healthcare organization attributes |
| dim_hcp | hcp_sk | Historical healthcare professional attributes |
| dim_roster | rep_sk | Historical representative attributes |
| dim_product | product_id | Pharmaceutical product attributes |
| dim_territory | territory_id | Sales territory attributes |
| dim_date | date_key | Calendar attributes |

### 12.2 Date Dimension

The date dimension is generated using Snowflake GENERATOR and ROW_NUMBER.

It contains 2,191 consecutive dates beginning on January 1, 2025, covering calendar years 2025 through 2030.

Calendar attributes include:

- Calendar year and quarter.
- Month number and name.
- ISO week number and ISO week year.
- Day of month.
- Day of week.
- Day of year.
- Month start and end dates.
- Weekend indicator.
- Month boundary indicators.

The date key is represented as a numeric YYYYMMDD value.

ISO week year is retained separately because ISO week numbering can cross calendar-year boundaries.

### 12.3 Prescription Fact

`fct_xponent` contains one record per `rx_id`.

Important measures include:

- TRx count.
- NRx count.
- Refill count.
- Market TRx.
- Market share percentage.
- Average days supply.
- Change versus prior month.

The fact contains historical HCP and account surrogate keys, product identifier, territory identifier and date key.

Market share percentages must not be summed across records.

Market TRx aggregation must account for the underlying market definition and source grain.

### 12.4 Call Fact

`fct_calls` contains one record per `call_id`.

Analytical attributes include:

- Call type.
- Call channel.
- Call outcome.
- Call duration.
- Primary message.
- Sampling and detailing indicators.
- Compliance indicator.

The fact contains historical HCP, account and representative surrogate keys.

### 12.5 Sample Fact

`fct_samples` contains one record per `sample_id`.

Analytical attributes include:

- Quantity dropped.
- Sample unit type.
- Lot number.
- Expiry date.
- Sample strength.
- Request type.
- Signature capture.
- Sample program.

The fact retains an optional call identifier.

### 12.6 Bridge Tables

The final analytical bridges are:

- `bridge_call_product`
- `bridge_territory_state`

Both are materialized as tables.

---

## 13. Automated Data Quality Framework

### 13.1 Test Inventory

The completed project contains 546 automated dbt tests.

| Category | Tests |
|---|---:|
| Staging generic tests | 190 |
| Intermediate generic tests | 77 |
| Mart generic tests | 138 |
| Singular tests | 141 |
| Total | 546 |

### 13.2 Generic Tests

Generic tests provide reusable validation patterns.

Examples:

- `not_null`
- `unique`
- `accepted_values`
- `relationships`

These tests are declared in model YAML files.

Generic relationships tests are useful for straightforward key relationships but do not independently establish temporal validity.

### 13.3 Singular Tests

Singular tests are custom SQL queries that return violating records.

A singular test passes when its failure result is zero under the configured failure conditions.

Singular tests are used for:

- Composite uniqueness.
- Conditional business rules.
- Temporal relationships.
- Cross-table consistency.
- Historical version validation.
- Numerical reconciliation.
- Domain-specific constraints.

### 13.4 Temporal Self-Join

An important account validation is:

```text
assert_account_parent_snapshot_exists
```

The test verifies that a child account's parent account exists within the same snapshot month.

The relationship must satisfy both:

```sql
child.parent_account_id = parent.account_id
AND child.snapshot_month = parent.snapshot_month
```

A LEFT JOIN identifies unresolved parent relationships.

NULL parent identifiers are permitted because not every account has a parent.

Matching only the parent business identifier would allow a parent from a different historical period to satisfy the relationship incorrectly.

### 13.5 Monthly Representative Snapshot Validation

The following tests validate representative snapshot availability:

```text
assert_call_rep_snapshot_exists
assert_sample_rep_snapshot_exists
```

The tests use a LEFT JOIN on representative identifier and the corresponding activity month.

Example:

```sql
LEFT JOIN roster
    ON calls.rep_id = roster.rep_id
    AND DATE_TRUNC('MONTH', calls.call_date)
        = roster.snapshot_month
WHERE roster.rep_id IS NULL
```

This detects activity records for which the required monthly roster record is missing.

---

## 14. Engineering Challenges and Root Cause Analysis

### 14.1 AWS Authentication and Permissions

**Issue:** External stage authentication and S3 access initially failed.

**Investigation:** IAM role assumption, storage access and bucket permissions were reviewed.

**Resolution:** The development external stage was configured with working credentials and required S3 access.

**Learning:** Authentication success and resource authorization are separate concerns.

### 14.2 GitHub Secret Push Protection

**Issue:** GitHub detected sensitive authentication information during repository operations.

**Resolution:** Sensitive values were removed from tracked repository content.

**Learning:** Credentials must be separated from version-controlled configuration.

Any exposed active credentials should be revoked or rotated.

### 14.3 Singular Test Compilation Errors

During CALLS_INTERACTIONS staging development, 40 tests were expected:

- 28 generic tests.
- 12 singular tests.

An initial selection executed only 30 tests.

Direct selection of singular tests discovered all 12, but 10 produced SQL compilation errors.

The reported Snowflake error included an unexpected closing parenthesis.

Investigation showed that affected SQL files had not been saved properly.

After saving all files in VS Code, the complete set of 40 tests passed.

**Learning:**

- Verify file persistence before investigating SQL syntax.
- Distinguish test discovery from test execution.
- Inspect compiled SQL when diagnosing compilation errors.
- Check dependency declarations when model-based test selection behaves unexpectedly.

### 14.4 Market Share Rounding Difference

During February validation, a prescription market share test failed for record `RX0000734`.

Observed values:

| Attribute | Value |
|---|---:|
| TRx count | 37 |
| Market TRx | 160 |
| Unrounded percentage | 23.125 |
| Source market share | 23.12 |
| Snowflake default rounded result | 23.13 |

The Python generator used:

```python
round(trx / market * 100, 2)
```

The discrepancy resulted from different rounding behaviour at the midpoint.

The Snowflake validation was updated to use:

```sql
ROUND(
    trx_count * 100.0 / NULLIF(market_trx, 0),
    2,
    'HALF_TO_EVEN'
)
```

The targeted market share test passed after the correction.

**Learning:**

- Rounding policy is part of numerical business logic.
- Source and target calculations must use compatible precision conventions.
- NULLIF protects against division by zero.
- Python binary floating-point arithmetic and Snowflake fixed-point arithmetic can still differ in other numerical cases.

### 14.5 Representative Hire-Date Discrepancies

February ingestion introduced representative records with hire dates later than their roster snapshot dates.

Associated call and sample activities also occurred before the recorded hire dates.

The initial February build detected:

| Dataset | Violations |
|---|---:|
| Roster | 1 |
| Calls | 7 |
| Samples | 2 |

The source records were retained rather than regenerated or silently corrected.

A simulated business tolerance policy was introduced.

The initial implementation treated all detected hire-date discrepancies as warnings.

This allowed pipeline processing to continue but created technical debt because earlier-month violations would also have been downgraded.

The final implementation separates same-month warning conditions from earlier-month error conditions.

---

## 15. Severity-Based Exception Handling

### 15.1 Final Business Policy

| Condition | Severity |
|---|---|
| Reference date on or after hire date | PASS |
| Reference date before hire date within the same calendar month | WARN |
| Reference date before the hire month | ERROR |
| Missing corresponding monthly roster record | ERROR |

The reference date depends on the dataset:

- Roster: snapshot month.
- Calls: call date.
- Samples: sample date.

This is a simulated business policy for the portfolio project.

It is not a general pharmaceutical industry standard.

### 15.2 Warning Tests

```text
assert_roster_hire_date_consistency
assert_call_rep_hire_date_consistency
assert_sample_rep_hire_date_consistency
```

These tests detect only same-calendar-month discrepancies.

Configuration:

```sql
{{ config(
    severity='warn',
    store_failures=true
) }}
```

### 15.3 Error Tests

```text
assert_roster_hire_month_consistency
assert_call_rep_hire_month_consistency
assert_sample_rep_hire_month_consistency
```

These tests detect reference dates belonging to months preceding the representative's hire month.

Configuration:

```sql
{{ config(
    severity='error',
    store_failures=true
) }}
```

Error severity is dbt's default unless overridden.

It is explicitly specified here to communicate the intended distinction between the two test categories.

### 15.4 Complementary Snapshot Tests

The hire-date activity tests use INNER JOIN to resolve the corresponding roster snapshot.

An INNER JOIN alone would exclude activity records with no matching monthly roster.

The existing monthly snapshot existence tests complement the hire-date tests by identifying those missing relationships.

This prevents missing monthly roster records from silently escaping validation.

### 15.5 Final Exception Counts

| Dataset | Warning Records | Affected Representatives | Maximum Days Before Hire |
|---|---:|---:|---:|
| Calls | 30 | 3 | 23 |
| Roster | 3 | 3 | 27 |
| Samples | 3 | 2 | 9 |
| Total warning records | 36 | | |

Affected representative counts are dataset-specific and cannot be summed to obtain a globally distinct representative count.

All detected discrepancies fall within the simulated same-month tolerance.

All three earlier-month error tests passed.

### 15.6 Downstream Impact

Warning-level discrepancies are retained in downstream analytical models.

The tests report the exceptions but do not modify, quarantine or remove source records.

A production implementation could introduce quarantine tables, remediation workflows or explicit analytical exclusion flags.

---

## 16. Data Quality Audit Mechanism

Selected singular tests use `store_failures=true`.

The failure records are persisted in:

```text
PHARMA_DB.DBT_TEST__AUDIT
```

Example:

```sql
SELECT *
FROM PHARMA_DB.DBT_TEST__AUDIT
    .ASSERT_CALL_REP_HIRE_DATE_CONSISTENCY;
```

Audit tables support:

- Failure record inspection.
- Root cause analysis.
- Affected entity identification.
- Failure count analysis.
- Business exception classification.

The project used these audit tables to classify all 36 hire-date warning records.

The audit tables represent the latest execution of each stored test.

They do not provide an accumulated historical audit trail.

Historical monitoring would require additional persistence of execution identifiers, timestamps, test names and failure records.

---

## 17. End-to-End Validation

### 17.1 Monthly Validation Strategy

January established the initial model and test baseline.

Each subsequent monthly delivery was followed by:

1. Source schema validation.
2. RAW ingestion.
3. Source record count reconciliation.
4. dbt build.
5. Data quality failure investigation where required.
6. Historical dimension validation.
7. Fact reconciliation.

This approach validated the pipeline against evolving source data rather than a single static delivery.

### 17.2 February Historical Validation

February introduced observable HCP attribute changes.

An example involved HCP00028, whose active status changed between January and February.

The dimension contained two historical versions with separate surrogate keys.

Observed February HCP results:

| Metric | Count |
|---|---:|
| Total historical versions | 541 |
| Distinct HCPs | 515 |
| Distinct surrogate keys | 541 |
| Current versions | 515 |
| Historical closed versions | 26 |

Temporal fact mapping was validated against the HCP validity intervals.

### 17.3 March Historical Validation

March introduced the second account snapshot.

Account ACC0005 demonstrated a formulary access change from Restricted to Open.

Observed March account results:

| Metric | Count |
|---|---:|
| Total historical versions | 167 |
| Distinct accounts | 160 |
| Distinct surrogate keys | 167 |
| Current versions | 160 |
| Historical closed versions | 7 |

Temporal account mapping was validated using the call date and account historical validity interval.

### 17.4 Final Manual Validation

After June ingestion, the following validations were completed:

| Validation | Result |
|---|---|
| Dimension aggregate reconciliation | PASS |
| Account and HCP current version uniqueness | PASS |
| Account and HCP validity period continuity | PASS |
| Fact identifier uniqueness | PASS |
| RAW-to-MARTS business measure reconciliation | PASS |
| Monthly fact count reconciliation | PASS |
| Bridge composite uniqueness | PASS |
| June ingestion rerun | PASS |

### 17.5 Business Measure Reconciliation

The following numerical measures were compared between RAW and MARTS:

- TRx count.
- NRx count.
- Refill count.
- Market TRx.
- Sample quantity dropped.
- Call duration.

All six aggregate differences were zero.

Aggregate equality is useful for detecting measure loss or inflation but does not independently prove row-level equality.

### 17.6 Monthly Reconciliation

Fact counts were compared at dataset and month grain.

A FULL OUTER JOIN was used to identify mismatched or missing periods between RAW and MARTS.

The expected result was 18 monthly dataset combinations:

```text
3 fact datasets × 6 months = 18 combinations
```

All expected combinations reconciled.

### 17.7 Validation SQL

The consolidated validation script is:

```text
snowflake/final_validation.sql
```

It records manual validation queries, hire-date audit queries, final build results and ingestion idempotency observations.

---

## 18. Final Execution Results

### 18.1 Targeted Hire-Date Validation

The three warning tests, three error tests and two snapshot existence tests were executed together.

| Status | Count |
|---|---:|
| Passed | 5 |
| Warnings | 3 |
| Errors | 0 |
| Total | 8 |

### 18.2 Complete dbt Fusion Build

```bash
dbtf build
```

Observed final result:

```text
SUCCESS: 571
WARN:      3
ERROR:     0
SKIP:      0
TOTAL:   574
```

### 18.3 Execution Breakdown

| Component | Count |
|---|---:|
| Staging models | 9 |
| Intermediate models | 8 |
| Mart models | 11 |
| Successfully built models | 28 |
| Passed tests | 543 |
| Warning tests | 3 |
| Failed tests | 0 |
| Total tests | 546 |
| Total executed nodes | 574 |

The project completed successfully with three documented warning-level business exceptions.

---

## 19. Materialization and Processing Strategy

### 19.1 Incremental Source Ingestion

Monthly source deliveries are appended to RAW tables.

This preserves historical snapshots and accumulated transactional data.

### 19.2 View-Based Transformations

STAGING and INT models are materialized as views.

Advantages:

- Reduced persisted intermediate storage.
- Centralized transformation logic.
- Immediate visibility of accumulated source data.
- Simpler development and maintenance.

Trade-offs:

- Transformation logic may be recomputed during downstream queries.
- Complex views can increase query execution cost at larger data volumes.

### 19.3 Full Mart Rebuilds

MARTS models are materialized as tables.

The current pipeline rebuilds these tables from accumulated source history.

This simplifies historical dimension reconstruction and ensures that downstream facts are recalculated using the current historical dimension definitions.

The project does not implement dbt incremental model materialization.

### 19.4 Incremental Materialization Considerations

A future incremental implementation would need to address:

- Business-key deduplication.
- Updated source records.
- Late-arriving snapshots.
- Historical version boundary changes.
- Surrogate key stability.
- Reprocessing affected fact records.
- Incremental reconciliation.

These requirements were intentionally excluded from the current implementation scope.

---

## 20. Security, Reproducibility and Operational Limitations

### 20.1 Security

The project uses synthetic data and does not contain real patient or proprietary pharmaceutical company records.

Generated datasets are excluded from Git.

Snowflake connection configuration is environment-specific.

Authentication credentials must be stored securely outside tracked repository content.

### 20.2 Reproducibility

The repository retains:

- Synthetic data generation code.
- Snowflake setup scripts.
- RAW table definitions.
- Monthly ingestion scripts.
- dbt models.
- Data quality tests.
- Model configurations.
- Validation queries.
- Project documentation.

These artifacts support reconstruction of the pipeline in another Snowflake environment.

Environment-specific values must be replaced before execution.

### 20.3 Known Limitations

- Source ingestion and dbt execution are manually coordinated.
- Snowflake file-level deduplication is subject to load metadata retention.
- Business-key-level ingestion deduplication is not implemented.
- MARTS tables are rebuilt rather than incrementally maintained.
- Audit tables preserve the latest test failures rather than cumulative history.
- Warning-level source discrepancies remain in analytical outputs.
- The custom schema macro removes default developer-level schema isolation.
- The project has not been benchmarked at production-scale data volumes.
- Source snapshot dates represent observed historical boundaries, not necessarily exact real-world attribute change timestamps.
- Aggregate reconciliation does not independently establish complete row-level equality.

---

## 21. Future Enhancements

Potential future development includes:

- Apache Airflow orchestration.
- Automated monthly ingestion.
- Storage integration hardening.
- Business-key-level idempotency.
- Incremental dbt models.
- Late-arriving data handling.
- Persistent data quality execution history.
- Automated monitoring and alerting.
- CI/CD integration.
- Environment isolation.
- Production-scale performance optimization.
- Business intelligence reporting.

These enhancements are outside the completed project scope.

---

## 22. Conclusion

Pharma-DE-Analytics demonstrates a complete pharmaceutical commercial data engineering workflow using synthetic source data, cloud object storage, Snowflake and dbt Fusion.

The implementation delivers:

- Six months of source ingestion.
- Nine standardized staging models.
- Eight intermediate transformation models.
- Three presence-aware SCD Type 2 historical dimensions.
- Eleven analytical mart tables.
- Temporal fact enrichment.
- Normalized many-to-many relationships.
- 546 automated data quality tests.
- Severity-based business exception handling.
- Persisted data quality failure records.
- End-to-end reconciliation.
- Verified file-level ingestion idempotency.

The final pipeline completed with 543 passing tests, three documented warning-level tests and zero errors.

The implementation is complete within the defined learning and portfolio scope.