/*
Purpose : Clustered columnstore index on gold.fact_event (E8-04).
          The primary key of fact_event is a clustered rowstore index. A columnstore index is
          clustered too, so the key becomes nonclustered first.
Task    : E8-04
Layer   : gold (ecommerce_rfm_dwh)
Before  : record the size and the baseline timings (baseline.sql, sp_spaceused) first.
Undo    : DROP INDEX cci_fact_event ON gold.fact_event; then add the clustered primary key again.
Note    : Heavy build (110 million rows). Check free space and log first. One run only.
*/
USE ecommerce_rfm_dwh;
GO

EXEC sp_spaceused N'gold.fact_event';   -- size BEFORE (rowstore)
GO

ALTER TABLE gold.fact_event DROP CONSTRAINT pk_fact_event;
GO
CREATE CLUSTERED COLUMNSTORE INDEX cci_fact_event ON gold.fact_event;
GO
ALTER TABLE gold.fact_event ADD CONSTRAINT pk_fact_event PRIMARY KEY NONCLUSTERED (event_key);
GO

EXEC sp_spaceused N'gold.fact_event';   -- size AFTER (columnstore)
GO

-- Row groups: how the data is compressed
SELECT state_desc, COUNT(*) AS row_groups, SUM(total_rows) AS rows_in_groups
FROM sys.dm_db_column_store_row_group_physical_stats
WHERE object_id = OBJECT_ID(N'gold.fact_event')
GROUP BY state_desc;
GO
