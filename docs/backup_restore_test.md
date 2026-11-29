# Backup and Restore Test (E9-05)

Project: E-commerce Customer Retention & RFM (SQL Server)
Database: ecommerce_rfm_dwh. Restored under a new name, ecommerce_rfm_restore_test, so the live database is never touched.

## Objective

Prove that the backups can rebuild the database, and measure how long that takes (RTO) and how much data
could be lost (RPO).

## Definitions

| Term | Meaning | Value in this project |
|---|---|---|
| RPO (recovery point objective) | Maximum data loss, in time | One day (daily differential). Accepted: the source data is public and reproducible (ADR-010) |
| RTO (recovery time objective) | Time to get the database back | Measured below |

## Procedure

1. Take the backups (backup.sql): full and differential.
2. Restore the full backup under a new name.
3. Restore the differential on top, with RECOVERY.
4. Check the restored database against the live one.

```sql
USE master;

RESTORE DATABASE ecommerce_rfm_restore_test
FROM DISK = N'/var/opt/mssql/backup/ecommerce_rfm_dwh_full.bak'
WITH MOVE N'ecommerce_rfm_dwh'     TO N'/var/opt/mssql/data/restore_test.mdf',
     MOVE N'ecommerce_rfm_dwh_log' TO N'/var/opt/mssql/data/restore_test_log.ldf',
     NORECOVERY, STATS = 10;

RESTORE DATABASE ecommerce_rfm_restore_test
FROM DISK = N'/var/opt/mssql/backup/ecommerce_rfm_dwh_diff.bak'
WITH RECOVERY, STATS = 10;
```

Check (run against both databases; the counts must match):

```sql
SELECT 'restored' AS db, COUNT_BIG(*) AS fact_event_rows FROM ecommerce_rfm_restore_test.gold.fact_event
UNION ALL
SELECT 'live', COUNT_BIG(*) FROM ecommerce_rfm_dwh.gold.fact_event;

SELECT 'restored' AS db, COUNT_BIG(*) AS bronze_rows FROM ecommerce_rfm_restore_test.gold.dim_customer
UNION ALL
SELECT 'live', COUNT_BIG(*) FROM ecommerce_rfm_dwh.gold.dim_customer;
```

Clean up after the test (the restored copy takes about 20 GB):

```sql
DROP DATABASE ecommerce_rfm_restore_test;
```

## Results (to fill in)

| Measure | Value |
|---|---|
| Full backup size | |
| Full backup duration | |
| Restore duration (RTO, full + differential) | |
| `fact_event` rows, restored | |
| `fact_event` rows, live | |
| Result | |

## Conclusion (to write after the test)

The backups restore to an identical database if the row counts match. The RTO and RPO above are the figures
to quote in the report. Compare the RTO with the rebuild time from the Kaggle files (about 1.5 hours); the faster
route is the recovery procedure documented for the project.
