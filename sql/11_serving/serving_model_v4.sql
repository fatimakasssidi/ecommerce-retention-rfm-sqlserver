/*
Purpose : Contract change 4 (approved). A clean star-style model for Power BI:
          - v_order_lines carries customer_id (links purchases to customers) and loses category_group and
            brand_name (those now come only from v_products, defined once).
          - v_customers carries the RFM and churn columns at the latest snapshot, so one customer
            dimension replaces v_customers + v_rfm_latest + v_churn_latest in the model.
          v_rfm_latest and v_churn_latest remain in the database (nothing breaks), but are removed from the model.
Layer   : serving (ecommerce_rfm_dwh)
Run     : after serving_views.sql, serving_products.sql and serving_tables.sql.
*/
USE ecommerce_rfm_dwh;
GO

-- 1. Purchase lines: product and customer keys, price. No text attributes (they come from v_products).
CREATE OR ALTER VIEW serving.v_order_lines
AS
SELECT d.full_date AS order_date,
       p.product_id,
       c.customer_id,
       l.price
FROM gold.fact_order_line AS l
INNER JOIN gold.dim_date     AS d ON d.date_key     = l.date_key
INNER JOIN gold.dim_product  AS p ON p.product_key  = l.product_key
INNER JOIN gold.dim_customer AS c ON c.customer_key = l.customer_key;
GO

-- 2. Customers: one row per customer, with RFM and churn at the latest snapshot
CREATE OR ALTER VIEW serving.v_customers
AS
SELECT v.customer_id,
       r.rfm_segment,
       r.recency_days,
       r.frequency_count     AS frequency,
       r.monetary_amount     AS monetary,
       r.recency_score,
       r.frequency_score,
       r.monetary_score,
       ch.churn_status,
       ch.days_since_last_order,
       ch.is_at_risk,
       v.orders,
       v.revenue,
       v.first_order_date,
       v.last_order_date
FROM gold.v_customer_value AS v
INNER JOIN gold.report_customer_rfm AS r
        ON r.customer_id = v.customer_id
       AND r.snapshot_date = (SELECT MAX(snapshot_date) FROM gold.report_customer_rfm)
LEFT JOIN gold.report_customer_churn AS ch
        ON ch.customer_id = v.customer_id
       AND ch.snapshot_date = (SELECT MAX(snapshot_date) FROM gold.report_customer_churn);
GO

-- 3. Checks (expected values)
SELECT (SELECT COUNT_BIG(*) FROM serving.v_order_lines) AS order_lines,        -- 1659703
       (SELECT COUNT_BIG(*) FROM serving.v_customers)   AS customers,          -- 697470
       (SELECT COUNT(DISTINCT customer_id) FROM serving.v_customers) AS distinct_customers,  -- 697470
       (SELECT COUNT_BIG(*) FROM serving.v_order_lines WHERE customer_id IS NULL) AS lines_without_customer; -- 0
GO
