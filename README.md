# Pharma-DE-Analytics

## Project Overview

Pharma-DE-Analytics is an end-to-end pharmaceutical commercial data engineering project built using Python, AWS S3, Snowflake and dbt Fusion.

The project simulates pharmaceutical commercial data operations, covering synthetic data generation, cloud storage, incremental file ingestion, data transformation, historical data management, automated data quality validation and dimensional modelling.

The pipeline integrates nine source datasets across six months of pharmaceutical commercial operations and delivers analytics-ready fact, dimension and bridge tables.

## Project Highlights

| Metric | Result |
|---|---:|
| Data period | January–June 2026 |
| Source datasets | 9 |
| Source CSV files | 36 |
| Snowflake RAW tables | 9 |
| dbt staging models | 9 |
| dbt intermediate models | 8 |
| dbt mart models | 11 |
| Total dbt models | 28 |
| Generic data quality tests | 405 |
| Custom singular tests | 141 |
| Total automated tests | 546 |
| Passed tests | 543 |
| Warning-level tests | 3 |
| Failed tests | 0 |
| SCD Type 2 dimensions | 3 |
| Fact tables | 3 |
| Dimension tables | 6 |
| Bridge tables | 2 |

**Project status:** Technical implementation and end-to-end validation completed with documented warning-level data quality exceptions.

## Business Use Cases

The analytical data models support the following pharmaceutical commercial analytics use cases:

- Prescription volume and product performance analysis.
- Total prescriptions (TRx), new prescriptions (NRx) and refill analysis.
- Product market share analysis.
- Healthcare Professional (HCP) segmentation and targeting.
- Healthcare Organization (HCO) and account hierarchy analysis.
- Sales representative activity and engagement analysis.
- Sales territory and geographical performance.
- Pharmaceutical sample distribution and utilization analysis.
- Historical changes in HCP, account and representative attributes.
- Cross-functional analysis of prescription activity, representative interactions and sample distribution.

## Technology Stack

| Technology | Purpose |
|---|---|
| Python | Synthetic data generation and source validation |
| Faker | Synthetic healthcare and commercial data generation |
| pandas | Dataset processing and validation |
| AWS S3 | Cloud object storage and monthly source file delivery |
| Snowflake | Cloud data warehouse, ingestion and transformation compute |
| dbt Fusion | SQL transformation, dependency management, testing and documentation |
| SQL | Data processing, business rules and analytical modelling |
| Jinja | Dynamic SQL generation and reusable configuration |
| YAML | Source definitions, model documentation and generic tests |
| SQLFluff | SQL formatting and linting |
| Git | Version control |
| GitHub | Source code management |
| VS Code | Development environment |

## Project Architecture

```mermaid
flowchart TD
    A["Python Synthetic Data Generator"] --> B["36 CSV Files + Load Manifest"]
    B --> C["AWS S3"]
    C --> D["Snowflake External Stage"]
    D --> E["RAW — 9 Tables"]
    E --> F["STAGING — 9 Views"]
    F --> G["INT — 8 Views"]
    G --> H["MARTS — 11 Tables"]
    H --> I["Analytics-Ready Datasets"]

    F -.-> J["dbt Data Quality Tests"]
    G -.-> J
    H -.-> J
    J --> K["DBT_TEST__AUDIT"]
```

### Data Layer Responsibilities

| Layer | Materialization | Responsibility |
|---|---|---|
| RAW | Tables | Source ingestion, metadata capture and source preservation |
| STAGING | Views | Standardization, cleansing, type casting and source-level validation |
| INT | Views | Historical tracking, temporal joins, enrichment and relationship normalization |
| MARTS | Tables | Analytics-ready dimensions, facts and bridge tables |
| DBT_TEST__AUDIT | Tables | Persisted failure records for selected data quality tests |

The project follows an ELT architecture, where source data is loaded into Snowflake before transformation using dbt.

## Source Datasets

All datasets are synthetic and cover January through June 2026.

| Dataset | Category | Delivery Frequency | Files |
|---|---|---|---:|
| product | Master data | Static | 1 |
| territory | Master data | Static | 1 |
| specialty_product_map | Reference data | Static | 1 |
| account_master | Dimension snapshot | Every two months | 3 |
| hcp_master | Dimension snapshot | Monthly | 6 |
| roster | Dimension snapshot | Monthly | 6 |
| xponent | Prescription fact | Monthly | 6 |
| calls_interactions | Engagement fact | Monthly | 6 |
| samples | Distribution fact | Monthly | 6 |
| **Total** | | | **36** |

### Synthetic Data Design

The Python data generator creates reproducible and relationally consistent pharmaceutical commercial datasets.

Key design considerations include:

- Deterministic data generation using a fixed random seed.
- Valid synthetic NPI identifiers using checksum validation.
- Preservation of leading zeros in geographical identifiers.
- Consistent business identifiers across monthly snapshots.
- Historical attribute changes for SCD Type 2 modelling.
- Specialty-driven product selection.
- Representative and HCP territory alignment.
- Longitudinal prescription activity.
- Sample eligibility and call relationship validation.
- Selected source discrepancies retained for data quality investigation.
- File-level manifest generation for ingestion reconciliation.

## Data Ingestion

Source CSV files are uploaded to AWS S3 and ingested into Snowflake using an external stage and `COPY INTO`.

The ingestion implementation includes:

- Dedicated Snowflake database, schemas, warehouse and development role.
- External stage and CSV file format configuration.
- Explicit positional source column mapping.
- Source filename and ingestion timestamp capture.
- Monthly append-based ingestion.
- Source file schema validation.
- File-level record count reconciliation against the generated manifest.
- Snowflake load metadata-based duplicate file prevention.

### Incremental Ingestion and Idempotency

The pipeline was validated through sequential monthly deliveries from January to June 2026.

Previously loaded June ingestion scripts were re-executed to verify file-level idempotency.

| Validation | Observed Result |
|---|---|
| Previously loaded June files reprocessed | 0 files |
| File-level ingestion idempotency | PASS |

Snowflake load metadata prevents previously loaded files from being processed again under the tested conditions.

This mechanism is subject to Snowflake load metadata retention and does not independently guarantee business-key-level idempotency.

## dbt Transformation Framework

### Staging Layer

The staging layer contains nine source-aligned views.

| Model |
|---|
| stg_pharma__product |
| stg_pharma__territory |
| stg_pharma__specialty_product_map |
| stg_pharma__account_master |
| stg_pharma__hcp_master |
| stg_pharma__roster |
| stg_pharma__xponent |
| stg_pharma__calls_interactions |
| stg_pharma__samples |

Staging transformations include:

- Data type standardization.
- String trimming and case normalization.
- Consistent column naming.
- Source metadata preservation.
- Business identifier standardization.
- Source-level data quality validation.

### Intermediate Layer

The intermediate layer implements historical data management, fact enrichment and relationship normalization.

| Model | Purpose |
|---|---|
| int_account__history | Account SCD Type 2 history |
| int_hcp__history | HCP SCD Type 2 history |
| int_roster__history | Sales representative SCD Type 2 history |
| int_xponent__enriched | Prescription fact enrichment |
| int_calls__enriched | Call interaction fact enrichment |
| int_samples__enriched | Sample distribution fact enrichment |
| int_calls__products | Call-product relationship normalization |
| int_territory__states | Territory-state relationship normalization |

### Marts Layer

The marts layer contains eleven analytical tables.

#### Dimension Tables

| Model | Description |
|---|---|
| dim_account | Historical healthcare organization dimension |
| dim_hcp | Historical healthcare professional dimension |
| dim_roster | Historical sales representative dimension |
| dim_product | Pharmaceutical product dimension |
| dim_territory | Sales territory dimension |
| dim_date | Analytical calendar dimension |

#### Fact Tables

| Model | Grain |
|---|---|
| fct_xponent | One record per prescription identifier |
| fct_calls | One record per call interaction identifier |
| fct_samples | One record per sample distribution identifier |

#### Bridge Tables

| Model | Grain |
|---|---|
| bridge_call_product | One record per call and product combination |
| bridge_territory_state | One record per territory and state code combination |

Bridge tables normalize multivalued relationships without changing the original fact table grain.

## Slowly Changing Dimensions — Type 2

SCD Type 2 historical tracking is implemented for:

- Account master.
- HCP master.
- Sales representative roster.

The implementation reconstructs historical dimension versions from accumulated source snapshots using SQL-based change detection.

Key techniques include:

- Attribute hashing to detect tracked attribute changes.
- Window functions such as `LAG()` and `LEAD()`.
- Cumulative window aggregation for version grouping.
- Gaps-and-islands logic for consecutive unchanged snapshots.
- Entity disappearance and reappearance detection.
- Deterministic surrogate key generation using MD5.
- Historical validity interval calculation.
- Version numbering and current-record identification.

Each historical version contains a surrogate key, business identifier, validity start date, validity end date, version number and current-record indicator.

Validity intervals follow an inclusive-start and exclusive-end convention:

```sql
activity_date >= valid_from
AND (
    activity_date < valid_to
    OR valid_to IS NULL
)
```

Temporal joins associate transactional records with the appropriate historical dimension version rather than relying exclusively on current dimension attributes.

The historical models are reconstructed from accumulated snapshots rather than implemented using dbt snapshot materializations.

## Data Quality Framework

The project implements 546 automated dbt tests across staging, intermediate and mart layers.

### Test Distribution

| Test Category | Count |
|---|---:|
| Staging generic tests | 190 |
| Intermediate generic tests | 77 |
| Mart generic tests | 138 |
| Custom singular tests | 141 |
| **Total** | **546** |

### Validation Categories

- Mandatory field validation.
- Primary and surrogate key uniqueness.
- Composite grain uniqueness.
- Accepted value validation.
- Referential integrity.
- Identifier format validation.
- Cross-dataset consistency.
- Temporal referential integrity.
- Historical dimension validity.
- SCD2 version sequencing.
- Historical interval overlap detection.
- Entity presence and snapshot coverage.
- Numerical measure validation.
- Pharmaceutical business rule validation.
- Fact and dimension reconciliation.
- Bridge relationship validation.

### Temporal Referential Integrity

Snapshot-based datasets require more than business identifier matching.

For example, account hierarchy validation verifies that a child account's parent exists within the same account snapshot month.

Similarly, representative activity validation verifies that the corresponding representative roster record exists within the activity month.

These checks prevent relationships from incorrectly resolving against records from unrelated historical periods.

## Data Quality Exception Handling

Selected source discrepancies are retained to demonstrate realistic data quality investigation and severity-based exception handling.

### Hire-Date Consistency

During monthly ingestion, representative roster and activity records were identified with dates preceding the representative's hire date.

A simulated business exception policy was implemented:

| Condition | Severity |
|---|---|
| Reference date on or after hire date | PASS |
| Reference date before hire date within the same calendar month | WARN |
| Reference date before the hire month | ERROR |
| Missing corresponding monthly roster record | ERROR |

The original warning tests were refined to restrict warning tolerance to same-calendar-month discrepancies. Separate error-level tests were introduced for earlier-month violations.

Final warning-level failure counts:

| Dataset | Warning Records |
|---|---:|
| Roster | 3 |
| Calls | 30 |
| Samples | 3 |
| **Total** | **36** |

All three earlier-month error-level tests passed.

Selected tests use dbt's `store_failures=true` configuration to persist failure records in Snowflake for investigation and root cause analysis.

```sql
{{ config(
    severity='warn',
    store_failures=true
) }}
```

Warning-level exceptions remain available in downstream analytical models under the simulated business tolerance policy.

Audit tables preserve the latest execution's failure records rather than cumulative failure history.

## Engineering Challenges and Resolutions

| Challenge | Resolution |
|---|---|
| AWS S3 authentication and permission errors | Investigated external stage authentication and bucket permissions |
| Source schema consistency across monthly deliveries | Validated CSV column structures before ingestion |
| Duplicate file ingestion risk | Used Snowflake load metadata and verified ingestion rerun behaviour |
| GitHub secret push protection | Removed sensitive credentials from tracked content |
| SQL compilation errors during dbt testing | Identified unsaved singular test files and corrected file persistence |
| Incomplete singular test execution | Investigated test selection and dependency discovery |
| Python and Snowflake rounding differences | Applied `HALF_TO_EVEN` rounding for market share validation |
| Snapshot-based referential integrity | Implemented business-key and snapshot-month joins |
| Historical dimension attribute changes | Implemented SQL-based SCD Type 2 history reconstruction |
| Entity disappearance and reappearance | Implemented snapshot presence-aware version tracking |
| Many-to-many relationships | Normalized relationships into dedicated bridge tables |
| Hire-date business discrepancies | Implemented separate warning and error severity policies |

## End-to-End Validation

The complete pipeline was validated after ingesting all six months of source data.

| Validation | Result |
|---|---|
| Source file ingestion reconciliation | PASS |
| Dimension aggregate reconciliation | PASS |
| SCD2 current version uniqueness | PASS |
| SCD2 validity period continuity for account and HCP | PASS |
| Historical dimension mapping | PASS |
| Fact grain and uniqueness | PASS |
| RAW-to-MARTS business measure reconciliation | PASS |
| Monthly fact record count reconciliation | PASS |
| Bridge composite uniqueness | PASS |
| File-level ingestion idempotency | PASS |

### Final dbt Fusion Build

Execution command:

```bash
dbtf build
```

Final execution results:

```text
SUCCESS: 571
WARN:      3
ERROR:     0
SKIP:      0
TOTAL:   574
```

| Component | Count |
|---|---:|
| Successfully built models | 28 |
| Passed tests | 543 |
| Warning-level tests | 3 |
| Failed tests | 0 |
| Total tests | 546 |
| Total executed nodes | 574 |

The three warnings correspond to documented hire-date exceptions.

## Repository Structure

```text
Pharma-DE-Analytics/
├── data_generator/
│   └── generate_pharma_data.py
├── snowflake/
│   ├── Database and security setup scripts
│   ├── Storage integration and external stage scripts
│   ├── File format and RAW table definitions
│   ├── Initial and monthly ingestion scripts
│   └── final_validation.sql
├── models/
│   ├── staging/
│   ├── intermediate/
│   └── marts/
├── tests/
│   └── Custom singular SQL tests
├── macros/
│   └── generate_schema_name.sql
├── docs/
│   └── Project and technical documentation
├── dbt_project.yml
├── .sqlfluff
├── .gitignore
└── README.md
```

## Pipeline Execution

### Prerequisites

- Python environment with required generator dependencies.
- AWS S3 bucket and appropriate access permissions.
- Snowflake account with required database privileges.
- dbt Fusion CLI.
- Configured Snowflake connection profile.

### Execution Sequence

1. Generate the synthetic source datasets.
2. Upload source CSV files to AWS S3.
3. Configure Snowflake database objects, external stage and file format.
4. Create RAW tables.
5. Execute the initial ingestion scripts.
6. Reconcile loaded records against the source manifest.
7. Validate dbt connectivity.
8. Execute the dbt build.
9. Load subsequent monthly deliveries sequentially.
10. Rebuild and validate analytical models after each delivery.
11. Execute final reconciliation and audit queries.

### dbt Commands

```bash
# Validate connectivity
dbtf debug

# List project models
dbtf ls --resource-type model

# Execute models
dbtf run

# Execute automated tests
dbtf test

# Execute models and tests in dependency order
dbtf build
```

Snowflake setup scripts must be reviewed and adapted to the target environment before execution.

## Architecture and Design Decisions

| Decision | Rationale |
|---|---|
| ELT architecture | Use Snowflake compute for SQL-based transformations |
| Append-based RAW ingestion | Preserve accumulated monthly source deliveries |
| Staging and intermediate views | Simplify transformations and avoid unnecessary persisted copies |
| Mart table materialization | Provide persisted analytics-ready datasets |
| SQL-based SCD2 reconstruction | Support historical versioning from accumulated source snapshots |
| Deterministic surrogate keys | Maintain reproducible historical dimension identifiers |
| Separate bridge tables | Preserve transactional fact grain |
| Generic and singular dbt tests | Combine standard integrity checks with domain-specific validation |
| Severity-based exception handling | Distinguish tolerated discrepancies from critical failures |
| Full mart rebuilds | Maintain simplicity for the current dataset volume and historical processing requirements |

## Security and Cost Considerations

- Dedicated Snowflake development role and warehouse.
- X-Small warehouse with automatic suspension and resumption.
- Environment-specific connection configuration.
- Generated datasets excluded from version control.
- Credentials must not be committed to the repository.
- Synthetic datasets used instead of real pharmaceutical or healthcare data.

## Current Scope and Future Enhancements

The current implementation focuses on end-to-end ingestion, transformation, historical modelling, data quality and analytical dataset delivery.

The following capabilities are outside the current implementation scope and represent potential future enhancements:

- Apache Airflow workflow orchestration.
- Automated monthly ingestion scheduling.
- dbt incremental model materialization.
- Business-key-level ingestion deduplication.
- Late-arriving data processing strategies.
- Historical data quality audit persistence.
- Automated monitoring and alerting.
- CI/CD pipeline integration.
- Production-scale performance and cost optimization.
- Business intelligence dashboards.

Incremental source ingestion is implemented. Incremental dbt model materialization and automated workflow orchestration are not implemented.

## Documentation

The `docs/` directory contains project planning, source inventory, data dictionaries, business rules, architecture, modelling standards, data quality requirements, security considerations and operational documentation.

The `snowflake/` directory contains environment setup, ingestion and validation SQL scripts.

## Disclaimer

This is an independent learning and portfolio project using entirely synthetic pharmaceutical commercial datasets.

It does not contain real patient information, real healthcare professional records or proprietary pharmaceutical company data. The project is not affiliated with any pharmaceutical organization.

Business rules and exception policies are simulated for educational and data engineering demonstration purposes.