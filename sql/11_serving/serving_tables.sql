/*
Purpose : Store the three slow serving results as tables (contract change 3, approved).
          v_brand_ranking, v_funnel and v_cart_abandonment scan the 110 million events on every read
          (about 6 minutes). They are now refreshed once after the ETL, and the views read the tables.
          The view names do not change, so Power BI needs no change.
Layer   : serving (ecommerce_rfm_dwh)
Run     : once to create (tables, procedure, views), then after each ETL (audit.run_full_etl does it).
*/
USE ecommerce_rfm_dwh;
GO

IF SCHEMA_ID(N'serving') IS NULL EXEC(N'CREATE SCHEMA serving AUTHORIZATION dbo;');
GO

-- 1. Tables (same columns as the views they replace)
IF OBJECT_ID(N'serving.brand_ranking', N'U') IS NULL
CREATE TABLE serving.brand_ranking
(
    brand_name          nvarchar(200)  NULL,
    revenue             decimal(18,2)  NOT NULL,
    sessions_viewed     bigint         NOT NULL,
    sessions_purchased  bigint         NOT NULL,
    conversion_pct      decimal(7,2)   NULL,
    revenue_rank        bigint         NOT NULL,
    refreshed_at        datetime2(0)   NOT NULL CONSTRAINT df_brand_ranking_refreshed DEFAULT (SYSUTCDATETIME())
);
GO

IF OBJECT_ID(N'serving.funnel_category_week', N'U') IS NULL
CREATE TABLE serving.funnel_category_week
(
    category_group          nvarchar(100) NOT NULL,
    week_start_date         date          NOT NULL,
    sessions_viewed         bigint        NOT NULL,
    sessions_carted         bigint        NOT NULL,
    sessions_purchased      bigint        NOT NULL,
    view_to_cart_pct        decimal(7,2)  NULL,
    view_to_purchase_pct    decimal(7,2)  NULL,
    refreshed_at            datetime2(0)  NOT NULL CONSTRAINT df_funnel_refreshed DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT pk_funnel_category_week PRIMARY KEY (category_group, week_start_date)
);
GO

IF OBJECT_ID(N'serving.cart_abandonment', N'U') IS NULL
CREATE TABLE serving.cart_abandonment
(
    sessions_with_cart      bigint        NULL,
    abandoned_sessions      bigint        NULL,
    abandonment_pct         decimal(6,2)  NULL,
    abandoning_customers    bigint        NULL,
    abandoned_cart_value    decimal(18,2) NULL,
    refreshed_at            datetime2(0)  NOT NULL CONSTRAINT df_cart_abandonment_refreshed DEFAULT (SYSUTCDATETIME())
);
GO

-- 2. Refresh procedure: each table is emptied and refilled in one transaction
CREATE OR ALTER PROCEDURE serving.refresh_slow_tables
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRANSACTION;

    DELETE FROM serving.brand_ranking;
    INSERT INTO serving.brand_ranking (brand_name, revenue, sessions_viewed, sessions_purchased, conversion_pct, revenue_rank)
    SELECT brand_name, revenue, sessions_viewed, sessions_purchased, conversion_pct, revenue_rank
    FROM gold.v_brand_ranking;

    DELETE FROM serving.funnel_category_week;
    INSERT INTO serving.funnel_category_week (category_group, week_start_date, sessions_viewed, sessions_carted,
                                              sessions_purchased, view_to_cart_pct, view_to_purchase_pct)
    SELECT category_group, week_start_date, sessions_viewed, sessions_carted,
           sessions_purchased, view_to_cart_pct, view_to_purchase_pct
    FROM gold.v_funnel_category_week;

    DELETE FROM serving.cart_abandonment;
    INSERT INTO serving.cart_abandonment (sessions_with_cart, abandoned_sessions, abandonment_pct,
                                          abandoning_customers, abandoned_cart_value)
    SELECT sessions_with_cart, abandoned_sessions, abandonment_pct, abandoning_customers, abandoned_cart_value
    FROM gold.v_cart_abandonment_summary;

    COMMIT TRANSACTION;

    SELECT (SELECT COUNT(*) FROM serving.brand_ranking)          AS brand_rows,
           (SELECT COUNT(*) FROM serving.funnel_category_week)   AS funnel_rows,
           (SELECT COUNT(*) FROM serving.cart_abandonment)       AS cart_rows;
END;
GO

-- 3. Views now read the tables (same names and columns as before, so Power BI is unchanged)
CREATE OR ALTER VIEW serving.v_brand_ranking
AS
SELECT brand_name, revenue, sessions_viewed, sessions_purchased, conversion_pct, revenue_rank
FROM serving.brand_ranking;
GO

CREATE OR ALTER VIEW serving.v_funnel
AS
SELECT category_group, week_start_date, sessions_viewed, sessions_carted, sessions_purchased,
       view_to_cart_pct, view_to_purchase_pct
FROM serving.funnel_category_week;
GO

CREATE OR ALTER VIEW serving.v_cart_abandonment
AS
SELECT sessions_with_cart, abandoned_sessions, abandonment_pct, abandoning_customers, abandoned_cart_value
FROM serving.cart_abandonment;
GO

-- 4. First fill (about 6 to 10 minutes, once)
EXEC serving.refresh_slow_tables;
GO
