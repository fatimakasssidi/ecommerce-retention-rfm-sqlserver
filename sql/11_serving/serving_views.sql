/*
Purpose : Serving views for Power BI, exactly as in serving_contract.md (E11-02).
          Views only. They read live data, so no refresh is needed for them.
Layer   : serving (ecommerce_rfm_dwh). Power BI reads only this schema.
Run     : after the gold layer and the RFM, churn and DQ procedures have run.
Security: views are owned by dbo, like the gold tables, so the ownership chain lets
          powerbi_reader read them without any grant on gold (verify in E11-04 test).
*/
USE ecommerce_rfm_dwh;
GO

IF SCHEMA_ID(N'serving') IS NULL EXEC(N'CREATE SCHEMA serving AUTHORIZATION dbo;');
GO

-- Orders: one row = one order (a session with a purchase)
CREATE OR ALTER VIEW serving.v_orders
AS
SELECT d.full_date AS order_date,
       c.customer_id,
       o.line_count,
       o.order_value
FROM gold.fact_order AS o
INNER JOIN gold.dim_date     AS d ON d.date_key = o.order_date_key
INNER JOIN gold.dim_customer AS c ON c.customer_key = o.customer_key;
GO

-- Order lines: one row = one product bought in an order
CREATE OR ALTER VIEW serving.v_order_lines
AS
SELECT d.full_date AS order_date,
       p.product_id,
       ISNULL(cat.level_1, N'unclassified') AS category_group,
       b.brand_name,
       l.price
FROM gold.fact_order_line AS l
INNER JOIN gold.dim_date     AS d   ON d.date_key     = l.date_key
INNER JOIN gold.dim_product  AS p   ON p.product_key  = l.product_key
INNER JOIN gold.dim_category AS cat ON cat.category_key = p.category_key
INNER JOIN gold.dim_brand    AS b   ON b.brand_key    = p.brand_key;
GO

-- Customers: one row = one customer, current segment
CREATE OR ALTER VIEW serving.v_customers
AS
SELECT v.customer_id,
       c.rfm_segment,
       v.orders,
       v.revenue,
       v.first_order_date,
       v.last_order_date
FROM gold.v_customer_value AS v
INNER JOIN gold.dim_customer AS c
        ON c.customer_id = v.customer_id AND c.dwh_is_current = 1;
GO

-- RFM at the latest snapshot: one row = one customer
CREATE OR ALTER VIEW serving.v_rfm_latest
AS
SELECT r.customer_id, r.recency_days, r.frequency_count AS frequency, r.monetary_amount AS monetary,
       r.recency_score, r.frequency_score, r.monetary_score, r.rfm_segment
FROM gold.report_customer_rfm AS r
WHERE r.snapshot_date = (SELECT MAX(snapshot_date) FROM gold.report_customer_rfm);
GO

-- Churn at the latest snapshot: one row = one customer
CREATE OR ALTER VIEW serving.v_churn_latest
AS
SELECT ch.customer_id, ch.days_since_last_order, ch.churn_status, ch.is_at_risk
FROM gold.report_customer_churn AS ch
WHERE ch.snapshot_date = (SELECT MAX(snapshot_date) FROM gold.report_customer_churn);
GO

-- Segment summary: one row = one segment
CREATE OR ALTER VIEW serving.v_segment_summary
AS
SELECT rfm_segment, customers, pct_customers, revenue, pct_revenue, avg_orders
FROM gold.v_segment_summary;
GO

-- Dates: one row = one calendar day
CREATE OR ALTER VIEW serving.v_dates
AS
SELECT full_date, week_start_date, is_partial_week, is_black_friday
FROM gold.dim_date;
GO

-- Cohorts: one row = one cohort week and weeks since first order
CREATE OR ALTER VIEW serving.v_cohort_retention
AS
SELECT cohort_week, weeks_since, cohort_size, buyers, retention_pct,
       is_partial_cohort, is_partial_observation
FROM gold.v_cohort_retention;
GO

-- Funnel: one row = one category group and week
CREATE OR ALTER VIEW serving.v_funnel
AS
SELECT category_group, week_start_date, sessions_viewed, sessions_carted, sessions_purchased,
       view_to_cart_pct, view_to_purchase_pct
FROM gold.v_funnel_category_week;
GO

-- Category ranking: one row = one category group
CREATE OR ALTER VIEW serving.v_category_ranking
AS
SELECT category_group, revenue, pct_revenue, revenue_rank
FROM gold.v_category_ranking;
GO

-- Brand ranking: one row = one brand
CREATE OR ALTER VIEW serving.v_brand_ranking
AS
SELECT brand_name, revenue, sessions_viewed, sessions_purchased, conversion_pct, revenue_rank
FROM gold.v_brand_ranking;
GO

-- Cart abandonment: one row (overall summary)
CREATE OR ALTER VIEW serving.v_cart_abandonment
AS
SELECT sessions_with_cart, abandoned_sessions, abandonment_pct, abandoning_customers, abandoned_cart_value
FROM gold.v_cart_abandonment_summary;
GO

-- Data quality: one row = one rule (latest run)
CREATE OR ALTER VIEW serving.v_data_quality
AS
SELECT rule_id, description, severity, rows_checked, rows_failed, status
FROM audit.v_dq_scorecard;
GO
