/*
Purpose : Baseline of six heavy analytical queries on the full data, before any tuning (E8-01).
          Record for each query: elapsed time (Messages tab, "SQL Server Execution Times")
          and logical reads (STATISTICS IO). Save the actual execution plan (Ctrl+M) for each.
Task    : E8-01
Layer   : gold (ecommerce_rfm_dwh)
Run     : one query at a time. Do not run during a load.
*/
USE ecommerce_rfm_dwh;
GO
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

PRINT 'B1  revenue by category group and month';
SELECT ISNULL(cat.level_1, N'unclassified') AS category_group,
       d.month_number,
       SUM(l.price)                         AS revenue,
       COUNT_BIG(*)                         AS purchase_lines
FROM gold.fact_order_line AS l
INNER JOIN gold.dim_product  AS p   ON p.product_key  = l.product_key
INNER JOIN gold.dim_category AS cat ON cat.category_key = p.category_key
INNER JOIN gold.dim_date     AS d   ON d.date_key     = l.date_key
GROUP BY ISNULL(cat.level_1, N'unclassified'), d.month_number;
GO

PRINT 'B2  funnel by category group and week (view)';
SELECT * FROM gold.v_funnel_category_week;
GO

PRINT 'B3  revenue and orders per customer';
SELECT customer_key, COUNT_BIG(*) AS orders, SUM(order_value) AS revenue
FROM gold.fact_order
GROUP BY customer_key;
GO

PRINT 'B4  events by hour and type';
SELECT DATEPART(hour, event_time) AS hour_utc, event_type_key, COUNT_BIG(*) AS events
FROM gold.fact_event
GROUP BY DATEPART(hour, event_time), event_type_key;
GO

PRINT 'B5  distinct sessions per product';
SELECT product_key, COUNT(DISTINCT session_id) AS sessions
FROM gold.fact_event
GROUP BY product_key;
GO

PRINT 'B6  range query: purchases in November';
SELECT COUNT_BIG(*) AS purchases, SUM(price) AS revenue
FROM gold.fact_event
WHERE date_key BETWEEN 20191101 AND 20191130
  AND event_type_key = 4;
GO

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO
