/*
Purpose : Short check run by CI after the schema is built (E10-06). No framework needed.
          It stops the pipeline (THROW) if a required object or value is missing.
Run     : sqlcmd -d ecommerce_rfm_dwh -i ci_check.sql
*/
USE ecommerce_rfm_dwh;
GO
SET NOCOUNT ON;

DECLARE @errors int = 0;
DECLARE @msg nvarchar(400);

-- 1. Schemas of the layers
IF SCHEMA_ID(N'silver') IS NULL OR SCHEMA_ID(N'gold') IS NULL OR SCHEMA_ID(N'audit') IS NULL
BEGIN SET @errors += 1; PRINT 'FAIL: a layer schema is missing'; END;

-- 2. Key tables exist
DECLARE @t TABLE (name sysname);
INSERT INTO @t VALUES (N'gold.fact_event'), (N'gold.fact_order'), (N'gold.fact_order_line'),
                      (N'gold.dim_customer'), (N'gold.dim_product'), (N'gold.dim_date'),
                      (N'silver.rees46_event'), (N'audit.etl_run'), (N'audit.dq_rule');
IF EXISTS (SELECT 1 FROM @t WHERE OBJECT_ID(name, N'U') IS NULL)
BEGIN SET @errors += 1; PRINT 'FAIL: a key table is missing'; END;

-- 3. The RFM segment grid is complete (25 cells)
IF (SELECT COUNT(*) FROM gold.dim_rfm_segment) <> 25
BEGIN SET @errors += 1; PRINT 'FAIL: RFM segment grid is not 25 cells'; END;

-- 4. The data quality catalog has its 13 rules
IF (SELECT COUNT(*) FROM audit.dq_rule) <> 13
BEGIN SET @errors += 1; PRINT 'FAIL: DQ catalog is not 13 rules'; END;

-- 5. The procedures the pipeline calls exist
IF OBJECT_ID(N'audit.run_full_etl', N'P') IS NULL
OR OBJECT_ID(N'gold.calc_rfm', N'P') IS NULL
OR OBJECT_ID(N'gold.apply_customer_segment_scd2', N'P') IS NULL
BEGIN SET @errors += 1; PRINT 'FAIL: a pipeline procedure is missing'; END;

IF @errors = 0
    PRINT 'CI check passed.';
ELSE
    THROW 50100, 'CI check failed: see the messages above.', 1;
GO
