/*
Purpose : Daily aggregate of events for Power BI (E11-03).
          Grain: one row = one day, one category group, one event type.
          About 61 days x 14 category groups x 4 event types, so a few thousand rows
          instead of 110 million. Power BI imports this table.
Layer   : serving (ecommerce_rfm_dwh)
Refresh : EXEC serving.refresh_agg_events;   (after audit.run_full_etl, see serving_contract.md)
Note    : The refresh deletes and rebuilds the table in one short statement. It reads the fact once.
*/
USE ecommerce_rfm_dwh;
GO

IF SCHEMA_ID(N'serving') IS NULL EXEC(N'CREATE SCHEMA serving AUTHORIZATION dbo;');
GO

IF OBJECT_ID(N'serving.agg_events_daily', N'U') IS NULL
CREATE TABLE serving.agg_events_daily
(
    event_date      date          NOT NULL,
    category_group  varchar(100)  NOT NULL,
    event_type      varchar(20)   NOT NULL,
    events          bigint        NOT NULL,
    sessions        bigint        NOT NULL,
    refreshed_at    datetime2(0)  NOT NULL CONSTRAINT df_agg_events_refreshed DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT pk_agg_events_daily PRIMARY KEY (event_date, category_group, event_type)
);
GO

CREATE OR ALTER PROCEDURE serving.refresh_agg_events
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRANSACTION;

    DELETE FROM serving.agg_events_daily;

    INSERT INTO serving.agg_events_daily (event_date, category_group, event_type, events, sessions)
    SELECT d.full_date,
           ISNULL(cat.level_1, N'unclassified'),
           t.event_type,
           COUNT_BIG(*),
           COUNT(DISTINCT e.session_id)
    FROM gold.fact_event AS e
    INNER JOIN gold.dim_date        AS d   ON d.date_key        = e.date_key
    INNER JOIN gold.dim_product     AS p   ON p.product_key     = e.product_key
    INNER JOIN gold.dim_category    AS cat ON cat.category_key  = p.category_key
    INNER JOIN gold.dim_event_type  AS t   ON t.event_type_key  = e.event_type_key
    GROUP BY d.full_date, ISNULL(cat.level_1, N'unclassified'), t.event_type;

    COMMIT TRANSACTION;

    SELECT COUNT(*) AS rows_written, SUM(events) AS events_total
    FROM serving.agg_events_daily;
END;
GO
