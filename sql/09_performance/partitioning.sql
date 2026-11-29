/*
Purpose : Partition gold.fact_event by month of date_key (E8-05).
          Three partitions: before 1 November, November 2019, December 2019 and after.
          A query on November then reads only the November partition (partition elimination).
Task    : E8-05
Layer   : gold (ecommerce_rfm_dwh)
Note    : Rebuilds the columnstore index on the partition scheme. Heavy: one run only.
*/
USE ecommerce_rfm_dwh;
GO

IF NOT EXISTS (SELECT 1 FROM sys.partition_functions WHERE name = N'pf_fact_event_month')
CREATE PARTITION FUNCTION pf_fact_event_month (int)
AS RANGE RIGHT FOR VALUES (20191101, 20191201);
GO

IF NOT EXISTS (SELECT 1 FROM sys.partition_schemes WHERE name = N'ps_fact_event_month')
CREATE PARTITION SCHEME ps_fact_event_month
AS PARTITION pf_fact_event_month ALL TO ([PRIMARY]);
GO

-- Rebuild the columnstore index on the scheme (this moves the rows into the partitions)
CREATE CLUSTERED COLUMNSTORE INDEX cci_fact_event ON gold.fact_event
    WITH (DROP_EXISTING = ON)
    ON ps_fact_event_month (date_key);
GO

-- Rows per partition (expected: 2019-10 before 20191101, November, December = 0)
SELECT $PARTITION.pf_fact_event_month(date_key) AS partition_number,
       COUNT_BIG(*) AS events
FROM gold.fact_event
GROUP BY $PARTITION.pf_fact_event_month(date_key)
ORDER BY partition_number;
GO

-- Partition elimination: turn on the actual execution plan (Ctrl+M), run this, and read
-- the "Actual Partition Count" on the Columnstore Index Scan operator. It must be 1.
SELECT COUNT_BIG(*) AS purchases_in_november, SUM(price) AS revenue
FROM gold.fact_event
WHERE date_key BETWEEN 20191101 AND 20191130
  AND event_type_key = 4;
GO
