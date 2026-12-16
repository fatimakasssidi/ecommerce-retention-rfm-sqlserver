# Runbook: Free Disk Space on C: (Docker and SQL Server)

Project: E-commerce Customer Retention & RFM (SQL Server)
Use this when C: is low, or when a load makes the free space drop quickly.

Every step below was run successfully on this PC during the project (November 2026).

---

## 0. Rules first

1. **Stop the load before anything else.** Never clean the disk while a load is running.
2. **Never delete the Docker volume** (`docker compose down -v`, or "Clean / Purge data" in Docker Desktop). It holds both databases.
3. **Never delete the `.vhdx` file** (`docker_data.vhdx`). Compact it instead.
4. **Loads must be batched** (`gold_load_batched.sql`). A single large transaction fills the log, and the log fills C:.

---

## 1. Check the situation (2 minutes)

PowerShell:
```powershell
Get-PSDrive C | Select-Object @{n='Free_GB';e={[math]::Round($_.Free/1GB,1)}}
(Get-Item "$env:LOCALAPPDATA\Docker\wsl\disk\docker_data.vhdx").Length / 1GB
```

SSMS (connected to `localhost,1434`):
```sql
SELECT DB_NAME(database_id) AS db, name, size * 8 / 1024 AS size_mb
FROM sys.master_files
WHERE database_id IN (DB_ID(N'ecommerce_rfm_raw'), DB_ID(N'ecommerce_rfm_dwh'))
ORDER BY size_mb DESC;

SELECT name, log_reuse_wait_desc FROM sys.databases WHERE name = N'ecommerce_rfm_dwh';
```

Also check whether a load or a query is running:
```sql
SELECT session_id, command, status, total_elapsed_time / 1000 AS elapsed_s
FROM sys.dm_exec_requests
WHERE database_id = DB_ID(N'ecommerce_rfm_dwh') AND session_id > 50;
```

| What you see | Meaning | Go to |
|---|---|---|
| A row with `INSERT`, `DELETE`, `SORT` | A load is running | Section 2 (stop it) |
| `ecommerce_rfm_dwh_log` is above 10 GB | The log is big (lots of space to recover) | Section 4 |
| `log_reuse_wait_desc` = `ACTIVE_TRANSACTION` | An open transaction holds the log | Section 2 |
| `Docker` `.vhdx` is much bigger than the data | Docker did not give back space | Section 5 |

---

## 2. Stop a running load safely

```sql
KILL <session_id>;   -- the session_id from section 1
```

A KILL starts a **rollback**. It does not need extra disk space, but it can take a long time. Do not KILL again. Watch it:
```sql
SELECT session_id, command, status, percent_complete, estimated_completion_time / 1000 AS remaining_s
FROM sys.dm_exec_requests WHERE session_id = <session_id>;
```
When the row disappears, the rollback is finished. Then `log_reuse_wait_desc` must show `NOTHING` or `LOG_BACKUP`.

---

## 3. Stop SQL Server and Docker

```powershell
cd C:\Projects\ecommerce-retention-rfm-sqlserver
docker compose stop
```
Then quit **Docker Desktop** from the system tray (right-click the whale icon, then Quit). Wait until its icon disappears.

```powershell
wsl --shutdown
Get-Process | Where-Object { $_.ProcessName -match "Docker|com.docker|vmmem|wsl" }
```
The last command must print nothing. If `vmmemWSL` is still listed, wait 30 seconds and check again. If `Stop-Process` says *Access is denied* for `vmmemWSL`, it stops by itself once WSL is down.

---

## 4. Shrink the transaction log (only when no load is running)

The log of `ecommerce_rfm_dwh` can grow to tens of GB after a large transaction. In SIMPLE recovery, the space is reused, but the file keeps its size until it is shrunk.

Start Docker again (section 6), then in SSMS:
```sql
USE master;
ALTER DATABASE ecommerce_rfm_dwh SET RECOVERY SIMPLE;   -- no-op if already SIMPLE

USE ecommerce_rfm_dwh;
CHECKPOINT;
DBCC SHRINKFILE (N'ecommerce_rfm_dwh_log', 1024);       -- target 1 GB
```
Check the result:
```sql
SELECT name, size * 8 / 1024 AS size_mb FROM ecommerce_rfm_dwh.sys.database_files;
```
Expected: the log is about 1,000 MB. (The silver recovery reduced it from 137,480 MB to 1,032 MB.)

**Do not shrink while a load is running.** The load would grow the log again.

---

## 5. Give the space back to Windows

This has two steps. **Both are needed**: the trim marks the free blocks, and the compaction removes them from the file.

### 5a. Trim (with Docker running)

Start Docker Desktop and wait for it to be running. Then:
```powershell
wsl -d docker-desktop fstrim -av
```
It prints how many bytes were trimmed, for example `965.5 GiB ... trimmed`. If it says the distribution is not found, Docker has not started yet.

### 5b. Stop Docker completely, then compact

```powershell
cd C:\Projects\ecommerce-retention-rfm-sqlserver
docker compose stop
```
Quit Docker Desktop from the tray, then:
```powershell
wsl --shutdown
Get-Process | Where-Object { $_.ProcessName -match "Docker|com.docker|vmmem|wsl" } | Stop-Process -Force
Get-Process | Where-Object { $_.ProcessName -match "Docker|com.docker|vmmem|wsl" }
```
The last command must print nothing.

Open **PowerShell as administrator**, type `diskpart`, then type each line on its own, pressing Enter after each:
```
select vdisk file="C:\Users\Techn\AppData\Local\Docker\wsl\disk\docker_data.vhdx"
attach vdisk readonly
compact vdisk
detach vdisk
exit
```
Expected answers: `successfully selected`, `successfully attached`, `successfully compacted` (can take several minutes), `successfully detached`.

**Common mistakes:**
- Typing `select vdisk` and `file=...` on separate lines. Keep them on one line.
- Typing PowerShell commands at the `DISKPART>` prompt.
- `attach` says "in use": a Docker process is still running. Stop it, then retry.

Check the result:
```powershell
(Get-Item "$env:LOCALAPPDATA\Docker\wsl\disk\docker_data.vhdx").Length / 1GB
Get-PSDrive C | Select-Object @{n='Free_GB';e={[math]::Round($_.Free/1GB,1)}}
```

Reference result (November 2026): the file went from 221.5 GB to 42.1 GB, and C: went from 46.9 GB to 227.7 GB free.

---

## 6. Restart the project

1. Start **Docker Desktop**, and wait until it says it is running.
2. ```powershell
   cd C:\Projects\ecommerce-retention-rfm-sqlserver
   docker compose up -d
   docker compose ps
   ```
   Wait for `healthy`. If the first command says *failed to connect to the docker API*, Docker is not running yet.
3. Check the data:
   ```sql
   SELECT name FROM sys.databases WHERE name LIKE N'ecommerce_rfm%';
   SELECT COUNT_BIG(*) FROM ecommerce_rfm_raw.bronze.rees46_events;   -- expected 109950743
   ```

---

## 7. Prevention: how to avoid the problem

| Rule | Why |
|---|---|
| Check C: free space **before** any load | A load can use 20 GB or more of log |
| Use batched loads (`gold_load_batched.sql`, batch 5 million) | Each batch is committed, the log is reused |
| Watch `audit.gold_batch_log` during a load | Shows speed and progress |
| Keep C: above **60 GB** free | Leaves room for the Docker disk and temporary files |
| Stop the load if C: drops by more than 20 GB in 10 minutes | Something is writing without committing |
| After any big rebuild, do sections 4 and 5 | Gives the space back to Windows |

---

## 8. Quick reference (copy and use)

| Step | Command |
|---|---|
| Free space | `Get-PSDrive C` (see section 1) |
| Stop a load | `KILL <session_id>;` (once only) |
| Stop Docker | `docker compose stop`, quit Docker Desktop, `wsl --shutdown` |
| Trim | `wsl -d docker-desktop fstrim -av` (Docker running) |
| Compact | `diskpart` → `select vdisk file=...`, `attach vdisk readonly`, `compact vdisk`, `detach vdisk`, `exit` |
| Restart | `docker compose up -d`, wait for `healthy` |

---

## 9. What we learned (for the README and interviews)

- A single large transaction in SQL Server needs log space for the whole transaction.
- Deleted space in a database file is not returned to Windows until the file is shrunk.
- Docker's virtual disk file never shrinks by itself. It needs a trim and a compaction.
- A rollback releases space inside SQL Server, but the disk-level release needs the steps above.
