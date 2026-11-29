/*
Purpose : Backup strategy for ecommerce_rfm_dwh (E9-04): weekly full, daily differential.
          Recovery model stays SIMPLE (decision ADR-010): the source data is public and
          reproducible, so the recovery point is one day (the last differential), not minutes.
Task    : E9-04
Layer   : ecommerce_rfm_dwh
Storage : backups go to the named volume backup_data (mounted at /var/opt/mssql/backup).
          The volume must be owned by mssql, otherwise SQL Server gets "Access is denied" (error 5).
          Fix once after the volume is created:
          docker exec -u root rfm-sqlserver chown -R mssql:root /var/opt/mssql/backup
*/
USE master;
GO

-- 1. Full backup (weekly). Compressed, checksummed, then verified.
BACKUP DATABASE ecommerce_rfm_dwh
TO DISK = N'/var/opt/mssql/backup/ecommerce_rfm_dwh_full.bak'
WITH COMPRESSION, CHECKSUM, INIT, STATS = 10,
     NAME = N'ecommerce_rfm_dwh full';
GO
RESTORE VERIFYONLY FROM DISK = N'/var/opt/mssql/backup/ecommerce_rfm_dwh_full.bak' WITH CHECKSUM;
GO

-- 2. Differential backup (daily). Changes since the last full backup.
--    Must run after step 1: it is measured from that full backup.
BACKUP DATABASE ecommerce_rfm_dwh
TO DISK = N'/var/opt/mssql/backup/ecommerce_rfm_dwh_diff.bak'
WITH DIFFERENTIAL, COMPRESSION, CHECKSUM, INIT, STATS = 10,
     NAME = N'ecommerce_rfm_dwh differential';
GO

/* Schedule: SQL Server Agent jobs, same pattern as etl_job.sql:
   - full backup: weekly (Sunday 01:00)
   - differential: daily (02:00)
   Recovery point objective (RPO) = one day (time of the last differential).
   Recovery time objective (RTO) = measured in backup_restore_test.md.
   Copy the files to the PC after each run:
   docker cp rfm-sqlserver:/var/opt/mssql/backup/ecommerce_rfm_dwh_full.bak .\backups\  */
