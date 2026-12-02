# E-commerce Customer Retention & RFM: SQL Server Data Platform

[![ci](https://github.com/fatimakasssidi/ecommerce-retention-rfm-sqlserver/actions/workflows/ci.yml/badge.svg)](https://github.com/fatimakasssidi/ecommerce-retention-rfm-sqlserver/actions/workflows/ci.yml)

A production-style data platform in SQL Server, built on a large e-commerce event stream, that answers four business questions: **who are our best customers, who is at risk of leaving, how well do we retain customers, and where do shoppers drop out?**

> **Status:** Part 1 (SQL Server) is complete. Part 2 (Power BI) is not started.

## Architecture

Two databases separate the raw data from the clean data. A database is the unit of backup and recovery, and only the clean data needs protection.

![Database and schema architecture](docs/database_architecture.svg)

| Database | Schemas | Purpose |
|---|---|---|
| `ecommerce_rfm_raw` | `bronze`, `audit` | Raw copy of the source files. `SIMPLE` recovery, disposable, rebuilt from the files |
| `ecommerce_rfm_dwh` | `silver`, `gold`, `audit`, `serving` | Cleaned and modeled data, protected and backed up. `serving` holds the views used by Power BI |

Data flows one way: **bronze, silver, gold, serving**. Naming rules are in [`docs/conventions.md`](docs/conventions.md).

## Data

One public dataset: **REES46 eCommerce behavior data** (Kaggle), a real multi-category online store. Two monthly files (October and November 2019, about 15 GB) of events: product views, cart additions and purchases.

Raw data is **not** included in this repository. Source, license and data policy are in [`docs/data_sources.md`](docs/data_sources.md).

**Limits, stated up front:** the data covers about two months, so retention and churn are measured in weeks. There is no order ID (an order is approximated by a session with a purchase), no quantity and no cancellations.

## Scope

**Part 1: SQL Server**
- Bulk loading of about 15 GB of CSV files into a layered architecture
- A normalized silver layer with primary and foreign keys, and a star schema with SCD Type 2
- Join and constraint experiments at scale (trusted foreign keys, join strategies, execution plans)
- Incremental ETL with audit and error logging
- Automated data quality checks with quarantine
- RFM, weekly cohort retention, churn, funnel and cart abandonment analysis
- Performance tuning with measured before/after results (indexes, columnstore, partitioning, Query Store)
- Security (roles, row-level security, masking), backup and a tested restore
- A GitHub Actions pipeline that rebuilds the database from the repository and checks its structure

**Part 2: Power BI**
- Semantic model and a documented DAX measure library
- Model performance and row-level security
- A report with insights and recommendations

## Documentation

| Document | Content |
|---|---|
| [`docs/business_requirements.md`](docs/business_requirements.md) | Business context, stakeholders, scope, questions |
| [`docs/metric_dictionary.md`](docs/metric_dictionary.md) | One definition per KPI |
| [`docs/rfm_rules.md`](docs/rfm_rules.md) | RFM scoring and segments |
| [`docs/churn_definition.md`](docs/churn_definition.md) | Churn rule and validation |
| [`docs/conventions.md`](docs/conventions.md) | Naming and T-SQL style |

## Quality and verification

Three kinds of checks, each proving something different:

| Check | Where it runs | What it proves |
|---|---|---|
| CI pipeline (`.github/workflows/ci.yml`) | GitHub, on every push | The database builds from the repository, and its structure is complete (`tests/ci_check.sql`) |
| Data quality rules (13 rules, scorecard) | Your server, after each load | The data is valid, and no row is lost between layers |
| Reconciliation and restore test | Your server | Bronze, silver and gold agree, and the backups restore the same data |

The CI pipeline does not load data, because the source files are too large and their license forbids redistribution. Data correctness is verified on the real data, as described above.

## Repository structure

![Repository structure](docs/repo_structure.svg)

## Run it locally

SQL Server runs in Docker. You need Docker Desktop and a `.env` file with your own password.

```powershell
copy .env.example .env      # then edit the password in .env
docker compose up -d
.\scripts\deploy.ps1          # builds both databases from the repository, in order
```

Connect with SSMS to `localhost,1434` (login `sa`). More setup steps will be added as the project grows.

## License

The code is released under the MIT license (see `LICENSE`). The dataset keeps its own license, listed in `docs/data_sources.md`.
