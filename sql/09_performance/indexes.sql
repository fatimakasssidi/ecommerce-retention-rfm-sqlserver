/*
Purpose : Nonclustered rowstore indexes for the analytical queries (E8-03).
          Each index is justified by a measured gain: run baseline.sql, create ONE index,
          run baseline.sql again, record the change in performance_report.md, keep or drop.
Task    : E8-03
Layer   : gold (ecommerce_rfm_dwh)
Note    : Index builds need free space and log. Check C: first (above 60 GB).
*/
USE ecommerce_rfm_dwh;
GO

-- I1: B6 (purchases in a date range). Serves date_key and event type.
/*IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_fact_event_date_type' AND object_id = OBJECT_ID(N'gold.fact_event'))
CREATE NONCLUSTERED INDEX ix_fact_event_date_type
    ON gold.fact_event (date_key, event_type_key)
    INCLUDE (price);
GO*/

-- I2: B5 (sessions per product). Serves the product lookups.
/*IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_fact_event_product' AND object_id = OBJECT_ID(N'gold.fact_event'))
CREATE NONCLUSTERED INDEX ix_fact_event_product
    ON gold.fact_event (product_key)
    INCLUDE (session_id, event_type_key);
GO*/

-- I3: B3 (revenue per customer). Serves the customer totals.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_fact_order_customer' AND object_id = OBJECT_ID(N'gold.fact_order'))
CREATE NONCLUSTERED INDEX ix_fact_order_customer
    ON gold.fact_order (customer_key)
    INCLUDE (order_value, order_date_key);
GO

 
GO
