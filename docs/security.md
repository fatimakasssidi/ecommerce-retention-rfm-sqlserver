# Security and Reliability Checklist (E9-06)

Project: E-commerce Customer Retention & RFM (SQL Server)

| Control | Implemented in | Status | Evidence |
|---|---|---|---|
| Least-privilege roles (etl, analyst, powerbi reader) | roles.sql | Done | test_powerbi denied SELECT on gold (error 229) |
| Power BI reader sees the serving layer only | roles.sql (DENY on gold, silver, audit) | Done | test_powerbi cannot read gold |
| Row-level security by category group | rls.sql | Done | test_analyst sees computers and electronics only (4b) |
| Masking of sensitive-style columns | masking.sql | Done | two runs differ for test_analyst; has_unmask = 0 (4d) |
| Masking decision: report reader sees customer_id (UNMASK for powerbi_reader) | masking.sql | Done | Join key between serving views; anonymous identifier; analyst stays masked |
| No secret in Git | .gitignore (.env, data/raw) | Done | `git ls-files` shows no .env |
| Credentials set outside Git | roles.sql (passwords set in SSMS) | Done | No password in any file |
| Weekly full and daily differential backups | backup.sql | Done (full: 2,177,522 pages in 183.9 s). Differential: confirm completion | Backup files in the backup_data volume |
| Backup verified after writing | backup.sql (CHECKSUM, RESTORE VERIFYONLY) | Done (full backup) | VERIFYONLY run on the full backup |
| Restore tested, RTO and RPO measured | backup_restore_test.md | Counts done (109,819,992 both). RTO to measure | Restored counts match |
| Backups kept in a separate volume from the data | Compose named volume backup_data | Done | Volume created, separate from sqlserver_data |
| Recovery model SIMPLE (no log growth, no log backups) | ADR-010 | Done | sys.databases shows SIMPLE |
| Recovery point one day, recovery time measured | ADR-010, backup_restore_test.md | To run | RPO and RTO recorded |

## Limits of this project

- The data has no personal information. Masking and RLS are demonstrations of the controls, applied to
  anonymous identifiers and category groups.
- The test logins are for the project only, and are not used by the application.
- The backup files are on the same PC as the database. A real deployment copies them to another machine.

## Masking decision (record)

- **Decision:** `powerbi_reader` has UNMASK on `customer_id`. The analyst (`analyst_role`) stays masked.
- **Reason:** `customer_id` is the join key between `v_customers`, `v_orders` and the RFM and churn views. Masked
  values change on each query, so the relationships in Power BI failed and the distinct count changed on each refresh.
- **Why it is acceptable:** the identifier is anonymous (no name, no contact data), and the reader is the report's own
  account, which has no other access to personal data.
- **Limit:** the analyst cannot see the real identifier. If a future source contains personal data, this decision
  must be reviewed before the reader is granted UNMASK again.

