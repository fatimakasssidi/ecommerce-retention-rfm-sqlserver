# Security and Reliability Checklist (E9-06)

Project: E-commerce Customer Retention & RFM (SQL Server)

| Control | Implemented in | Status | Evidence |
|---|---|---|---|
| Least-privilege roles (etl, analyst, powerbi reader) | roles.sql | Done when tested | Test users see only their schemas |
| Power BI reader sees the serving layer only | roles.sql (DENY on gold, silver, audit) | Done when tested | test_powerbi cannot read gold |
| Row-level security by category group | rls.sql | Done when tested | test_analyst sees 2 category groups |
| Masking of sensitive-style columns | masking.sql | Done when tested | test_analyst sees random customer_id |
| No secret in Git | .gitignore (.env, data/raw) | Done | `git ls-files` shows no .env |
| Credentials set outside Git | roles.sql (passwords set in SSMS) | Done | No password in any file |
| Weekly full and daily differential backups | backup.sql | To run | Backup files in the backup_data volume |
| Backup verified after writing | backup.sql (CHECKSUM, RESTORE VERIFYONLY) | To run | VERIFYONLY returns success |
| Restore tested, RTO and RPO measured | backup_restore_test.md | To run | Restored counts match |
| Backups kept in a separate volume from the data | Compose named volume backup_data | Done | Volume created, separate from sqlserver_data |
| Recovery model SIMPLE (no log growth, no log backups) | ADR-010 | Done | sys.databases shows SIMPLE |
| Recovery point one day, recovery time measured | ADR-010, backup_restore_test.md | To run | RPO and RTO recorded |

## Limits of this project

- The data has no personal information. Masking and RLS are demonstrations of the controls, applied to
  anonymous identifiers and category groups.
- The test logins are for the project only, and are not used by the application.
- The backup files are on the same PC as the database. A real deployment copies them to another machine.
