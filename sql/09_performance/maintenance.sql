/*
Purpose : Maintenance of the gold fact tables: reorganise the columnstore, update statistics,
          and log each run (E8-08).
Task    : E8-08
Layer   : gold (ecommerce_rfm_dwh)
Schedule: add a step "EXEC audit.run_maintenance;" to a SQL Agent job, as etl_job.sql does.
*/
USE ecommerce_rfm_dwh;
GO

IF OBJECT_ID(N'audit.maintenance_log', N'U') IS NULL
CREATE TABLE audit.maintenance_log
(
    maintenance_id  int           NOT NULL IDENTITY(1,1) CONSTRAINT pk_maintenance_log PRIMARY KEY,
    step_name       varchar(100)  NOT NULL,
    started_at      datetime2(0)  NOT NULL CONSTRAINT df_maintenance_started DEFAULT (SYSUTCDATETIME()),
    seconds_taken   decimal(12,1) NULL,
    status          varchar(20)   NOT NULL
);
GO

CREATE OR ALTER PROCEDURE audit.run_maintenance
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t datetime2(3), @id int;

    -- 1. Reorganise the columnstore (compresses the delta store)
    SET @t = SYSUTCDATETIME();
    INSERT INTO audit.maintenance_log (step_name, status) VALUES ('reorganise cci fact_event', 'running');
    SET @id = SCOPE_IDENTITY();
    ALTER INDEX cci_fact_event ON gold.fact_event REORGANIZE WITH (COMPRESS_ALL_ROW_GROUPS = ON);
    UPDATE audit.maintenance_log SET status = 'success', seconds_taken = DATEDIFF(millisecond, @t, SYSUTCDATETIME()) / 1000.0
    WHERE maintenance_id = @id;

    -- 2. Statistics on the fact tables (sampled, to keep it short)
    SET @t = SYSUTCDATETIME();
    INSERT INTO audit.maintenance_log (step_name, status) VALUES ('update statistics gold facts', 'running');
    SET @id = SCOPE_IDENTITY();
    UPDATE STATISTICS gold.fact_event WITH SAMPLE 10 PERCENT;
    UPDATE STATISTICS gold.fact_order WITH SAMPLE 10 PERCENT;
    UPDATE STATISTICS gold.fact_order_line WITH SAMPLE 10 PERCENT;
    UPDATE audit.maintenance_log SET status = 'success', seconds_taken = DATEDIFF(millisecond, @t, SYSUTCDATETIME()) / 1000.0
    WHERE maintenance_id = @id;
END;
GO

-- Run once to test:
-- EXEC audit.run_maintenance;
-- SELECT * FROM audit.maintenance_log ORDER BY maintenance_id;
