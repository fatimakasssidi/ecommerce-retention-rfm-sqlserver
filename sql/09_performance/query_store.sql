/*
Purpose : Enable Query Store on ecommerce_rfm_dwh and read the runtime statistics (E8-02).
          It records every query, its plan and its duration, so the baseline is kept in the database.
Task    : E8-02
Layer   : ecommerce_rfm_dwh
*/
USE master;
ALTER DATABASE ecommerce_rfm_dwh SET QUERY_STORE = ON
    (OPERATION_MODE = READ_WRITE,
     CLEANUP_POLICY = (STALE_QUERY_THRESHOLD_DAYS = 30),
     DATA_FLUSH_INTERVAL_SECONDS = 900,
     INTERVAL_LENGTH_MINUTES = 15,
     MAX_STORAGE_SIZE_MB = 1024,
     QUERY_CAPTURE_MODE = AUTO,
     SIZE_BASED_CLEANUP_MODE = AUTO);
GO

USE ecommerce_rfm_dwh;
GO

-- The slowest queries recorded so far, by average duration
SELECT TOP (20)
    q.query_id,
    LEFT(qt.query_sql_text, 120)                  AS query_text,
    SUM(rs.count_executions)                      AS executions,
    CAST(SUM(rs.avg_duration * rs.count_executions) / NULLIF(SUM(rs.count_executions), 0) / 1000.0 AS decimal(12,1)) AS avg_ms,
    CAST(SUM(rs.avg_logical_io_reads * rs.count_executions) / NULLIF(SUM(rs.count_executions), 0) AS bigint)           AS avg_logical_reads
FROM sys.query_store_runtime_stats AS rs
INNER JOIN sys.query_store_plan       AS p  ON p.plan_id  = rs.plan_id
INNER JOIN sys.query_store_query      AS q  ON q.query_id = p.query_id
INNER JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
GROUP BY q.query_id, LEFT(qt.query_sql_text, 120)
ORDER BY avg_ms DESC;
GO
