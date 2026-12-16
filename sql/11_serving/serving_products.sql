/*
Purpose : Product dimension for Power BI (contract change, option 2 approved).
          One row = one product in the catalogue. Joins to serving.v_order_lines on product_id.
          Brand and category become real dimensions, instead of text repeated on every purchase line.
Task    : E11 serving contract (version 2)
Run     : after serving_views.sql.
*/
USE ecommerce_rfm_dwh;
GO

CREATE OR ALTER VIEW serving.v_products
AS
SELECT p.product_id,
       ISNULL(cat.level_1, N'unclassified') AS category_group,
       b.brand_name
FROM gold.dim_product AS p
INNER JOIN gold.dim_category AS cat ON cat.category_key = p.category_key
INNER JOIN gold.dim_brand    AS b   ON b.brand_key      = p.brand_key;
GO

-- Check: the product count must equal the catalogue (expected 206,876)
SELECT COUNT_BIG(*) AS products FROM serving.v_products;
GO
