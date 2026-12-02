# 13 – Architecture and Business Decision Log

## 1. Purpose

This document records material architectural, technical and business decisions made throughout the Pharma-DE-Analytics project.

It provides traceability for:

- Technology selection.
- Data architecture.
- Source ingestion strategy.
- Transformation design.
- Historical dimension management.
- Data quality implementation.
- Business exception handling.
- Operational limitations.
- Deferred enhancements.

The decision log distinguishes implemented decisions from deferred capabilities and superseded approaches.

## 2. Original Project Decisions

| ID | Date | Decision | Rationale | Status |
|---|---|---|---|---|
| DEC-001 | 2026-11-25 | Use synthetic pharmaceutical commercial datasets. | Demonstrate realistic commercial analytics without proprietary or sensitive healthcare data. | Implemented |
| DEC-002 | 2026-11-25 | Use AWS S3 as the cloud file landing and storage layer. | Demonstrate cloud object storage and external warehouse ingestion. | Implemented |
| DEC-003 | 2026-11-25 | Use Snowflake as the data warehouse. | Existing trial account, SQL experience and cloud warehouse learning objectives. | Implemented |
| DEC-004 | 2026-11-25 | Use dbt Core for SQL transformations, tests and documentation. | Existing dbt learning experience and SQL-based transformation requirements. | Superseded by DEC-008 |
| DEC-005 | 2026-11-25 | Use GitHub for version control and documentation. | Maintain reproducible implementation artifacts and a professional project portfolio. | Implemented |
| DEC-006 | 2026-11-25 | Defer Apache Airflow until the basic pipeline works. | Avoid introducing orchestration complexity before completing the core pipeline. | Deferred |
| DEC-007 | 2026-11-25 | Treat finalized generated files as the source baseline. | Avoid repeated generator refinement without a demonstrated material defect. | Implemented |

## 3. Technology and Environment Decisions

| ID | Phase | Decision | Status |
|---|---|---|---|
| DEC-008 | dbt implementation | Use dbt Fusion as the final transformation execution engine. | Implemented |
| DEC-009 | Environment setup | Use a dedicated Snowflake development role and warehouse. | Implemented |
| DEC-010 | Environment setup | Use an X-Small warehouse with automatic suspension and resumption. | Implemented |
| DEC-011 | Environment setup | Separate RAW, STAGING, INT and MARTS into dedicated schemas. | Implemented |
| DEC-012 | S3 integration | Investigate IAM role-based Snowflake storage integration. | Investigated |
| DEC-013 | S3 integration | Use credential-based external stage authentication for the working development implementation. | Implemented |
| DEC-014 | dbt implementation | Override default dbt custom schema naming. | Implemented |
| DEC-015 | Development | Use SQLFluff for SQL formatting and linting. | Implemented |

### DEC-008 — dbt Fusion Execution Engine

**Context:** The original project plan specified dbt Core.

**Decision:** Use dbt Fusion for the completed transformation and validation workflow.

**Implementation:** The final validated CLI version is 2.0.14, using the `dbtf` command.

**Rationale:**

- Align execution commands with the installed development engine.
- Maintain SQL-based transformations and automated testing.
- Support dependency-aware model execution.

**Consequence:** Operational documentation uses `dbtf build`, `dbtf run`, `dbtf test` and related Fusion commands.

### DEC-009 and DEC-010 — Snowflake Role and Warehouse

**Decision:** Use `PHARMA_DEV` and `PHARMA_WH` for routine project development.

**Rationale:**

- Separate development activities from administrative access.
- Demonstrate role-based access control.
- Limit unnecessary compute consumption.

**Trade-off:** A dedicated development role does not independently establish production-grade least-privilege access.

### DEC-012 and DEC-013 — S3 Authentication

**Options considered:**

1. Snowflake storage integration using an AWS IAM role.
2. External stage authentication using AWS credentials.

**Decision:** Use credential-based external stage authentication for the working development environment.

**Context:** IAM role-assumption and S3 permission issues were encountered during initial integration.

**Trade-off:** Credential-based authentication requires secure secret management and rotation.

**Future recommendation:** Implement a fully configured IAM role-based storage integration for production deployment.

### DEC-014 — Custom Schema Naming

**Decision:** Override the `generate_schema_name` macro to return the configured custom schema directly.

**Rationale:** Produce the intended physical schema names:

- STAGING
- INT
- MARTS

**Trade-off:** This removes the default target-schema prefix and associated developer-level isolation.

**Applicability:** Suitable for the current single-developer environment. Shared development environments require stronger isolation.

## 4. Source Data and Ingestion Decisions

| ID | Phase | Decision | Status |
|---|---|---|---|
| DEC-016 | Data generation | Use deterministic synthetic generation with a fixed random seed. | Implemented |
| DEC-017 | Data generation | Generate longitudinal master data snapshots and monthly facts. | Implemented |
| DEC-018 | Ingestion | Use one consolidated RAW table per source dataset. | Implemented |
| DEC-019 | Ingestion | Append monthly deliveries rather than replace previous source records. | Implemented |
| DEC-020 | Ingestion | Use explicit positional CSV column mapping. | Implemented |
| DEC-021 | Ingestion | Preserve source filename and ingestion timestamp. | Implemented |
| DEC-022 | Ingestion | Reconcile loaded records against the generated manifest. | Implemented |
| DEC-023 | Monthly ingestion | Validate source column names and order before loading. | Implemented |
| DEC-024 | Monthly ingestion | Load and validate source deliveries sequentially by month. | Implemented |
| DEC-025 | Final validation | Use Snowflake load metadata for file-level duplicate prevention. | Implemented |
| DEC-026 | Repository management | Exclude generated CSV files from Git version control. | Implemented |

### DEC-016 — Reproducible Data Generation

**Decision:** Use a fixed random seed of 42.

**Rationale:** Support repeatable synthetic dataset generation and consistent project validation.

**Limitation:** A fixed seed alone does not guarantee identical output when generator code or dependency versions change.

### DEC-017 — Snapshot Delivery Frequency

**Decision:** Use different delivery frequencies according to dataset characteristics.

| Dataset | Frequency |
|---|---|
| Product | Static |
| Territory | Static |
| Specialty product map | Static |
| Account master | Every two months |
| HCP master | Monthly |
| Roster | Monthly |
| Prescription facts | Monthly |
| Call facts | Monthly |
| Sample facts | Monthly |

**Rationale:** Simulate realistic source delivery patterns and historical attribute evolution.

**Consequence:** Historical dimension processing must account for different snapshot frequencies.

### DEC-018 and DEC-019 — Consolidated Append-Based RAW Tables

**Options considered:**

- Separate tables for each source file.
- Consolidated tables with monthly append operations.
- Replacing existing records.
- Business-key-based MERGE operations.

**Decision:** Maintain one RAW table per source dataset and append monthly deliveries.

**Rationale:**

- Preserve historical source snapshots.
- Retain accumulated transactional data.
- Simplify downstream model references.
- Support historical reconstruction.

**Consequence:** Snapshot datasets contain multiple records for the same business identifier across different months.

**Limitation:** Append-based ingestion does not independently prevent duplicate business records.

### DEC-020 — Positional Column Mapping

**Decision:** Explicitly map CSV positions using `$1`, `$2` and subsequent positional references in COPY INTO statements.

**Rationale:** Make source-to-target column mapping visible and controllable.

**Trade-off:** The approach depends on stable source column order.

**Compensating control:** Validate monthly CSV headers against the initial delivery.

### DEC-021 — Source Metadata Preservation

**Decision:** Capture `_source_file` and `_loaded_at` during ingestion.

**Rationale:**

- Source traceability.
- File-level reconciliation.
- Root cause investigation.
- Ingestion monitoring.

**Consequence:** Records can be traced back to the originating source file.

### DEC-022 — Manifest-Based Reconciliation

**Decision:** Use the generator-produced manifest as the expected source record count reference.

**Rationale:** Establish an independent reconciliation baseline before warehouse transformation.

**Limitation:** Matching counts alone does not establish complete record-level equality.

### DEC-024 — Sequential Monthly Processing

**Decision:** Establish the January baseline and process February through June sequentially.

**Rationale:**

- Validate the pipeline against evolving source data.
- Observe historical dimension changes.
- Identify defects not visible in the initial delivery.
- Demonstrate incremental source ingestion.

**Observed benefit:** February processing exposed numerical rounding differences and representative hire-date discrepancies.

### DEC-025 — File-Level Idempotency

**Decision:** Use Snowflake COPY INTO load metadata to prevent reprocessing previously loaded files.

**Validation:** Re-executing the June ingestion script processed zero files.

**Limitations:**

- Load metadata retention is finite.
- Forced loading can bypass duplicate-file prevention.
- Duplicate business records can arrive under different file identities.

**Deferred enhancement:** Business-key-level deduplication.

### DEC-026 — Generated Data Exclusion

**Decision:** Exclude generated source CSV files from Git.

**Rationale:** Retain source generation logic rather than unnecessarily committing generated datasets.

**Consequence:** Exact source reconstruction requires the original files or a compatible generator environment.

## 5. Transformation Architecture Decisions

| ID | Phase | Decision | Status |
|---|---|---|---|
| DEC-027 | Architecture | Use ELT rather than ETL. | Implemented |
| DEC-028 | Staging | Maintain one source-aligned staging model per RAW dataset. | Implemented |
| DEC-029 | Transformation | Materialize staging models as views. | Implemented |
| DEC-030 | Transformation | Materialize intermediate models as views. | Implemented |
| DEC-031 | Transformation | Materialize analytical marts as tables. | Implemented |
| DEC-032 | Transformation | Use dbt source and ref functions for relation references. | Implemented |
| DEC-033 | Final architecture | Rebuild mart tables from accumulated source history. | Implemented |
| DEC-034 | Final architecture | Defer dbt incremental model materialization. | Deferred |

### DEC-027 — ELT Architecture

**Decision:** Load source records into Snowflake before performing business transformations.

**Rationale:**

- Preserve source records.
- Use Snowflake compute for SQL transformations.
- Separate ingestion from business logic.
- Enable transformation reprocessing without repeating source ingestion.

### DEC-028 — Source-Aligned Staging

**Decision:** Maintain nine staging views corresponding to the nine RAW datasets.

**Rationale:** Centralize source standardization and avoid repeating cleansing logic in downstream models.

**Consequence:** Intermediate and mart models consume standardized datasets rather than directly implementing source-specific cleansing.

### DEC-029 and DEC-030 — View Materialization

**Decision:** Materialize STAGING and INT models as views.

**Rationale:**

- Reduce persisted intermediate storage.
- Keep transformation logic modular.
- Simplify development and maintenance.

**Trade-off:** Complex view logic may be recomputed during downstream execution.

### DEC-031 — Mart Table Materialization

**Decision:** Materialize analytical dimensions, facts and bridges as tables.

**Rationale:** Provide persisted analytics-ready datasets and separate analytical consumption from complex upstream transformation logic.

**Trade-off:** Tables require rebuilding or incremental maintenance to reflect new source data.

### DEC-032 — Dependency Management

**Decision:** Use dbt `source()` and `ref()` rather than hardcoded physical table references within transformation models.

**Rationale:**

- Relation resolution.
- Dependency tracking.
- Lineage.
- Dependency-aware execution.
- Selective model execution.

### DEC-033 and DEC-034 — Full Rebuild versus Incremental Models

**Options considered:**

1. Rebuild analytical tables from accumulated RAW data.
2. Implement incremental fact models.
3. Incrementally maintain historical dimensions.

**Decision:** Retain full mart table rebuilds.

**Rationale:**

- Current synthetic data volume is small.
- Historical reconstruction remains straightforward.
- Rebuilding facts ensures historical dimension mappings are recalculated.
- Avoid premature complexity associated with late-arriving records and historical version corrections.

**Trade-off:** Full rebuilds may become inefficient at larger data volumes.

**Important distinction:**

- Incremental source ingestion: implemented.
- Incremental dbt materialization: not implemented.

## 6. Historical Dimension Decisions

| ID | Phase | Decision | Status |
|---|---|---|---|
| DEC-035 | Historical modelling | Implement SCD Type 2 for account, HCP and roster. | Implemented |
| DEC-036 | Historical modelling | Reconstruct history using SQL rather than native dbt snapshots. | Implemented |
| DEC-037 | Historical modelling | Use attribute hashing for change detection. | Implemented |
| DEC-038 | Historical modelling | Use window functions and gaps-and-islands grouping. | Implemented |
| DEC-039 | Historical modelling | Detect entity disappearance and reappearance. | Implemented |
| DEC-040 | Historical modelling | Use inclusive-start and exclusive-end validity intervals. | Implemented |
| DEC-041 | Historical modelling | Generate deterministic historical surrogate keys using MD5. | Implemented |
| DEC-042 | Historical modelling | Derive current-record status from open-ended validity. | Implemented |
| DEC-043 | Historical modelling | Resolve facts against historical dimension versions. | Implemented |

### DEC-035 — SCD Type 2 Selection

**Options considered:**

- SCD Type 1 attribute replacement.
- SCD Type 2 historical versioning.
- Retaining every source snapshot as a separate analytical version.

**Decision:** Use SCD Type 2 for account, HCP and representative attributes.

**Rationale:** Preserve historical business context without creating unnecessary versions for consecutive unchanged snapshots.

**Consequence:** One business entity can have multiple historical dimension records.

### DEC-036 — SQL-Based History Reconstruction

**Decision:** Reconstruct SCD2 history from accumulated source snapshots using SQL models.

**Rationale:**

- Source data already contains historical snapshots.
- Historical reconstruction can be repeated from RAW.
- Demonstrates explicit change detection and validity interval logic.

**Trade-off:** Custom SQL requires more implementation and testing than using a managed historical tracking mechanism.

**Clarification:** The project does not use native dbt snapshot materializations.

### DEC-037 — Attribute Hashing

**Decision:** Compare hashes of tracked business attributes between snapshots.

**Rationale:** Simplify multi-attribute change detection.

**Trade-offs:**

- Hash collisions are theoretically possible.
- Changes to the tracked attribute list can alter historical version boundaries.
- Attribute normalization affects change detection results.

### DEC-038 — Gaps-and-Islands Version Grouping

**Decision:** Use window functions and cumulative version-start flags to group consecutive unchanged snapshots.

**Rationale:** Avoid creating a new historical version for every snapshot when tracked attributes remain unchanged.

**Implementation techniques:**

- LAG.
- LEAD.
- Cumulative SUM.
- ROW_NUMBER.
- Version grouping.

### DEC-039 — Presence-Aware History

**Decision:** Consider entity presence across available source snapshots.

**Rationale:** An entity may disappear and subsequently reappear without necessarily changing its tracked attributes.

**Important distinction:** A missing scheduled dataset delivery is different from an entity missing within an available dataset snapshot.

**Consequence:** Legitimate historical validity gaps may exist.

An entity absent from the latest available snapshot may have no current open-ended version.

### DEC-040 — Validity Interval Convention

**Decision:** Use half-open validity intervals:

```text
[valid_from, valid_to)
```

**Rationale:** Prevent an activity occurring on a historical version boundary from matching two versions.

**Implementation:**

```sql
activity_date >= valid_from
AND (
    activity_date < valid_to
    OR valid_to IS NULL
)
```

### DEC-041 — Deterministic Surrogate Keys

**Options considered:**

- Business identifier as the dimension key.
- Sequential surrogate keys.
- Deterministic hash-based surrogate keys.

**Decision:** Generate MD5-based surrogate keys using the business identifier and historical validity start date.

**Rationale:**

- Distinguish historical versions.
- Support repeatable key generation.
- Avoid dependency on sequence state during rebuilds.

**Trade-off:** Changes to historical validity boundaries can change surrogate keys.

### DEC-042 — Current Version Identification

**Decision:** Identify current versions using NULL `valid_to`.

**Rationale:** Maintain a consistent relationship between historical validity and current-record status.

**Limitation:** Presence-aware history does not require every historical entity to have a current version.

### DEC-043 — Historical Fact Mapping

**Decision:** Resolve fact records using business identifiers and activity dates against historical validity intervals.

**Rejected approach:** Joining all historical facts exclusively to current dimension records.

**Rationale:**

- Preserve historical analytical context.
- Avoid incorrect attribute assignments.
- Prevent multiple historical versions from matching the same fact.

## 7. Dimensional Modelling and Business Decisions

| ID | Phase | Decision | Status |
|---|---|---|---|
| DEC-044 | Dimensional modelling | Maintain separate prescription, call and sample fact tables. | Implemented |
| DEC-045 | Dimensional modelling | Preserve the original business grain of each fact. | Implemented |
| DEC-046 | Dimensional modelling | Use dedicated call-product and territory-state bridge tables. | Implemented |
| DEC-047 | Dimensional modelling | Generate a reusable calendar dimension. | Implemented |
| DEC-048 | Business modelling | Allow NULL call identifiers for independently requested samples. | Implemented |
| DEC-049 | Business modelling | Use product-level rather than NDC package-level analytical grain. | Implemented |
| DEC-050 | Business modelling | Treat market share as a non-additive measure. | Confirmed |

### DEC-044 and DEC-045 — Fact Separation and Grain

**Decision:** Maintain three independent fact tables.

| Fact | Grain |
|---|---|
| fct_xponent | One record per rx_id |
| fct_calls | One record per call_id |
| fct_samples | One record per sample_id |

**Rationale:** Each commercial process has distinct transactional characteristics and analytical measures.

**Rejected approach:** Combining prescription, call and sample records into a single flattened transactional table.

**Risk avoided:** Fact multiplication and ambiguous analytical grain.

### DEC-046 — Bridge Tables

**Decision:** Normalize multivalued call-product and territory-state relationships into dedicated bridge tables.

| Bridge | Grain |
|---|---|
| bridge_call_product | call_id + product_id |
| bridge_territory_state | territory_id + state_code |

**Rationale:** Preserve original fact grain while supporting many-to-many relationships.

**Implementation:** SPLIT and LATERAL FLATTEN.

**Trade-off:** Analytical queries joining facts to bridges must account for fanout.

Bridge tables do not automatically prevent double counting.

### DEC-047 — Date Dimension

**Decision:** Generate a reusable calendar dimension using Snowflake SQL.

**Rationale:** Provide consistent calendar attributes across analytical facts.

**Implementation:** GENERATOR, ROW_NUMBER and calendar date functions.

### DEC-048 — Optional Sample-to-Call Relationship

**Decision:** Allow sample records without a call identifier.

**Rationale:** Independently requested samples do not necessarily originate from a recorded call interaction.

**Consequence:** Call identifiers cannot be universally mandatory for sample records.

When a call identifier is present, the applicable relationship and business consistency rules must hold.

### DEC-049 — Product Analytical Grain

**Decision:** Use the pharmaceutical product identifier as the product dimension grain.

**Rationale:** The current project focuses on commercial product performance rather than package-level distribution analytics.

**Limitation:** Package-specific NDC analysis would require additional product packaging attributes or a separate package-level dimension.

### DEC-050 — Market Share Aggregation

**Decision:** Treat market share percentages as non-additive.

**Rationale:** Summing percentages across prescription records produces misleading results.

Where the numerator and denominator are valid for the selected analytical grain, market share can be recalculated as:

```sql
SUM(trx_count) * 100.0
/ NULLIF(SUM(market_trx), 0)
```

**Important limitation:** Market TRx must be additive at the selected aggregation grain. Repeated or overlapping market denominators must not be summed indiscriminately.

The project does not define a universal market share aggregation rule for every possible reporting hierarchy.

## 8. Data Quality and Exception Decisions

| ID | Phase | Decision | Status |
|---|---|---|---|
| DEC-051 | Data quality | Combine generic and custom singular dbt tests. | Implemented |
| DEC-052 | Data quality | Validate composite snapshot grain. | Implemented |
| DEC-053 | Data quality | Validate temporal account hierarchy relationships. | Implemented |
| DEC-054 | Data quality | Validate same-month representative snapshot availability. | Implemented |
| DEC-055 | Data quality | Preserve source defects for investigation rather than silently modify records. | Implemented |
| DEC-056 | February validation | Align market share validation with half-even rounding. | Implemented |
| DEC-057 | February validation | Initially downgrade all hire-date consistency failures to warnings. | Superseded by DEC-058 |
| DEC-058 | Final validation | Separate same-month warnings from earlier-month errors. | Implemented |
| DEC-059 | Data quality | Persist selected test failure records using store_failures. | Implemented |
| DEC-060 | Final validation | Retain documented warning records in analytical outputs. | Implemented |
| DEC-061 | Final validation | Combine automated tests with manual reconciliation. | Implemented |

### DEC-051 — Generic and Singular Tests

**Decision:** Use generic tests for reusable integrity rules and singular tests for custom business logic.

**Rationale:** Standard tests alone cannot adequately express every pharmaceutical, temporal or historical consistency requirement.

**Final test inventory:**

| Category | Count |
|---|---:|
| Generic tests | 405 |
| Singular tests | 141 |
| Total | 546 |

### DEC-052 — Composite Snapshot Grain

**Decision:** Validate uniqueness using the business identifier and snapshot month for snapshot datasets.

**Rationale:** Repeated business identifiers across different snapshot months are legitimate.

**Rejected approach:** Applying unconditional uniqueness to the business identifier across accumulated snapshots.

### DEC-053 — Temporal Account Hierarchy

**Decision:** Validate parent account existence within the same snapshot month.

**Implementation reference:**

```text
assert_account_parent_snapshot_exists
```

**Join conditions:**

```sql
child.parent_account_id = parent.account_id
AND child.snapshot_month = parent.snapshot_month
```

**Rationale:** A parent account from a different historical snapshot must not satisfy the relationship.

**Business exception:** NULL parent identifiers are permitted for accounts without a parent.

### DEC-054 — Representative Snapshot Availability

**Decision:** Independently validate that each call and sample activity has the corresponding monthly representative roster record.

**Implementation references:**

```text
assert_call_rep_snapshot_exists
assert_sample_rep_snapshot_exists
```

**Rationale:** Hire-date tests using INNER JOIN would otherwise exclude activity records with missing roster matches.

The complementary LEFT JOIN existence tests identify those missing relationships.

### DEC-055 — Source Defect Preservation

**Options considered:**

- Regenerate the synthetic dataset.
- Modify violating source records.
- Retain the records and investigate the discrepancies.

**Decision:** Retain the source baseline and investigate the discrepancies through the data quality framework.

**Rationale:**

- Demonstrate realistic data quality operations.
- Preserve source traceability.
- Avoid silently changing source data to satisfy downstream tests.

**Consequence:** Selected documented discrepancies remain in the pipeline.

### DEC-056 — Numerical Rounding Policy

**Context:** February validation identified a market share discrepancy.

| Measure | Value |
|---|---:|
| TRx | 37 |
| Market TRx | 160 |
| Exact midpoint | 23.125 |
| Python source result | 23.12 |
| Snowflake default result | 23.13 |

**Decision:** Use Snowflake HALF_TO_EVEN rounding in the market share validation test.

**Implementation:**

```sql
ROUND(
    trx_count * 100.0 / NULLIF(market_trx, 0),
    2,
    'HALF_TO_EVEN'
)
```

**Rationale:** Align the validation calculation with the observed source rounding convention.

**Limitation:** Python binary floating-point arithmetic and Snowflake fixed-point arithmetic can still differ in other numerical cases.

### DEC-057 — Initial Hire-Date Warning Policy

**Context:** February ingestion introduced representative roster and activity dates preceding recorded hire dates.

**Initial decision:** Configure the three hire-date consistency tests as warnings.

**Rationale:** Allow the pipeline to continue while retaining source discrepancies for investigation.

**Identified technical debt:** The initial warning configuration did not distinguish same-month discrepancies from more serious earlier-month violations.

**Status:** Superseded by DEC-058.

### DEC-058 — Refined Hire-Date Severity Policy

**Decision:** Separate tolerated same-calendar-month discrepancies from critical earlier-month discrepancies.

| Condition | Severity |
|---|---|
| Reference date on or after hire date | PASS |
| Reference date before hire date within the same calendar month | WARN |
| Reference date before the hire month | ERROR |
| Missing corresponding monthly roster record | ERROR |

**Implementation:**

Existing warning tests:

```text
assert_roster_hire_date_consistency
assert_call_rep_hire_date_consistency
assert_sample_rep_hire_date_consistency
```

Additional error-level tests:

```text
assert_roster_hire_month_consistency
assert_call_rep_hire_month_consistency
assert_sample_rep_hire_month_consistency
```

**Rationale:** Avoid broadly downgrading all hire-date violations.

**Validation:** All three earlier-month error tests passed. The three same-month tests reported warnings.

**Business policy clarification:** This is a simulated business-approved tolerance for the learning project, not a general pharmaceutical industry policy.

### DEC-059 — Failure Record Persistence

**Decision:** Use `store_failures=true` for selected singular tests.

**Rationale:**

- Inspect actual violating records.
- Support root cause analysis.
- Identify affected representatives.
- Classify warning and error conditions.

**Observed final warning records:**

| Dataset | Records |
|---|---:|
| Roster | 3 |
| Calls | 30 |
| Samples | 3 |
| Total | 36 |

**Limitation:** Stored failure tables represent the latest execution rather than accumulated historical audit records.

### DEC-060 — Downstream Warning Record Retention

**Decision:** Retain records associated with the documented warning-level exceptions in analytical outputs.

**Rationale:** The simulated tolerance permits continued analytical processing.

**Trade-off:** Warning-level discrepancies remain present in downstream datasets.

**Clarification:** dbt warning tests report discrepancies; they do not automatically correct, quarantine or remove records.

### DEC-061 — Automated and Manual Validation

**Decision:** Supplement automated dbt tests with explicit Snowflake reconciliation queries.

**Rationale:** Validate end-to-end outcomes in addition to individual model and business rules.

**Manual validation coverage:**

- Source file record counts.
- Historical dimension aggregate checks.
- Current version uniqueness.
- Validity interval checks.
- Historical fact mapping.
- Fact grain.
- Business measure reconciliation.
- Monthly fact counts.
- Bridge uniqueness.
- File-level ingestion idempotency.

**Limitation:** Aggregate reconciliation does not independently establish complete row-level equality.

## 9. Operational and Security Decisions

| ID | Phase | Decision | Status |
|---|---|---|---|
| DEC-062 | Development | Keep authentication secrets outside tracked repository content. | Confirmed |
| DEC-063 | Development | Save environment setup and ingestion SQL in the repository. | Implemented |
| DEC-064 | Validation | Save reusable reconciliation and investigation queries. | Implemented |
| DEC-065 | Final architecture | Use manual pipeline execution rather than introduce orchestration. | Implemented |
| DEC-066 | Final architecture | Defer cumulative data quality audit history. | Deferred |
| DEC-067 | Final architecture | Defer production-scale performance optimization. | Deferred |
| DEC-068 | Documentation | Separate portfolio documentation from private study notes. | Confirmed |

### DEC-062 — Credential Management

**Decision:** Do not commit active authentication secrets.

**Context:** GitHub secret push protection identified sensitive information during repository operations.

**Rationale:** Protect cloud and warehouse credentials.

**Operational requirement:** Exposed credentials should be revoked or rotated. Removing them from the latest file does not necessarily remove them from Git history.

### DEC-063 and DEC-064 — Reproducibility and Recovery

**Decision:** Retain setup, ingestion and validation SQL scripts in the repository.

**Rationale:**

- Recreate the project after Snowflake trial expiry.
- Preserve implementation history.
- Repeat validation procedures.
- Reduce dependence on conversational instructions.

**Limitation:** Environment-specific configuration must be adapted before execution.

### DEC-065 — Manual Orchestration

**Decision:** Execute monthly ingestion and dbt transformations manually.

**Rationale:** Complete the core data engineering pipeline before introducing orchestration dependencies.

**Trade-off:** Scheduling, automated retries and automated dependency coordination are not implemented.

### DEC-066 — Audit History

**Decision:** Retain dbt's latest stored failure results rather than implement a separate historical audit framework.

**Rationale:** Sufficient for the current investigation and validation requirements.

**Future enhancement:** Persist execution identifiers, timestamps, test outcomes and failure records across multiple runs.

### DEC-067 — Performance Optimization

**Decision:** Prioritize correctness, reproducibility and maintainability over production-scale performance optimization.

**Rationale:** The synthetic dataset is relatively small.

**Limitation:** No production-scale performance benchmark has been established.

### DEC-068 — Documentation Separation

**Decision:** Maintain separate documentation for portfolio presentation, technical implementation, operations and private learning.

**Rationale:** Avoid overloading the GitHub README while preserving detailed engineering knowledge.

**Documentation structure:**

```text
README.md
docs/13_decision_log.md
docs/16_implementation_details.md
docs/17_operational_runbook.md
personal/project_study_notes.md
personal/interview_preparation.md
```

The personal study documents are intended for private reference.

## 10. Deferred Enhancement Register

| Enhancement | Reason for Deferral | Status |
|---|---|---|
| Apache Airflow | Core pipeline and Python learning prioritized | Deferred |
| Automated source ingestion | Manual ingestion sufficient for current scope | Deferred |
| dbt incremental models | Full rebuilds simplify historical processing | Deferred |
| Business-key deduplication | File-level duplicate prevention sufficient for tested deliveries | Deferred |
| Late-arriving data handling | Requires additional historical correction strategies | Deferred |
| IAM role-based storage integration hardening | Credential-based stage established for development | Deferred |
| Historical data quality audit persistence | Latest failure tables sufficient for current investigations | Deferred |
| Automated monitoring and alerting | No automated operational framework implemented | Deferred |
| CI/CD | Manual development and deployment used | Deferred |
| Multi-developer schema isolation | Single-developer project environment | Deferred |
| Production-scale performance optimization | Synthetic data volume does not establish production requirements | Deferred |
| Business intelligence dashboards | Project focuses on analytical data delivery | Deferred |

Deferred capabilities must not be represented as completed implementation features.

## 11. Final Decision Outcomes

The completed architecture delivers:

| Component | Final Outcome |
|---|---:|
| Source datasets | 9 |
| Source files | 36 |
| Staging views | 9 |
| Intermediate views | 8 |
| Mart tables | 11 |
| SCD Type 2 dimensions | 3 |
| Automated tests | 546 |
| Passed tests | 543 |
| Warning tests | 3 |
| Failed tests | 0 |
| Skipped nodes | 0 |
| Stored warning records | 36 |
| Files processed during June ingestion rerun | 0 |

The final implementation satisfies the defined project scope with documented warning-level exceptions and architectural limitations.

## 12. Decision Template

Use the following template when recording future material decisions.

| Field | Entry |
|---|---|
| ID | DEC-XXX |
| Date | YYYY-MM-DD |
| Phase | Relevant implementation phase |
| Context | What decision is required? |
| Options considered | What alternatives were evaluated? |
| Decision | What was selected? |
| Rationale | Why was it selected? |
| Consequences | What changes because of this decision? |
| Trade-offs | What limitations or risks are introduced? |
| Validation evidence | How was the decision validated? |
| Status | Proposed / Confirmed / Implemented / Investigated / Deferred / Superseded |

Existing decision identifiers should remain stable. When a decision changes, record a new decision and mark the previous decision as superseded rather than deleting its history.