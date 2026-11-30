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

## Results (measured)

| Measure | Value |
|---|---|
| Full backup size | 7,523,712 KB (about 7.2 GiB; 7.7 GB as shown by Docker), compressed |
| Full backup duration | 183.9 s (2,177,522 pages, 92.5 MB/s), verified with RESTORE VERIFYONLY |
| Differential backup size | 184 KB (almost no data changed after the full backup) |
| Differential backup duration | 0.917 s (426 pages, 3.6 MB/s) |
| Restore duration (RTO, full + differential) | 155.7 s (about 2 min 36 s): full restore 128.3 s + differential restore 27.4 s |
| `fact_event` rows, restored | 109,819,992 (measured) |
| `fact_event` rows, live | 109,819,992 (measured) |
| Result | Pass: row counts equal, RTO measured |

## Conclusion (to write after the test)

The backups restore to an identical database: the row counts match (109,819,992 in both). The restore duration is
still to be measured. The RTO and RPO above are the figures
to quote in the report. Compare the RTO with the rebuild time from the Kaggle files (about 1.5 hours); the faster
route is the recovery procedure documented for the project.

## Restore test result (E9-05)

- The database was restored under a new name, from the full and differential backups.
- The restored copy holds 109,819,992 `fact_event` rows, equal to the live database.
- Recovery time (RTO): 155.7 s for the full restore and the differential together.
- Recovery point (RPO): one day, the time of the last differential backup (decision ADR-010).
- The restored copy is dropped after the test, to free its space.
