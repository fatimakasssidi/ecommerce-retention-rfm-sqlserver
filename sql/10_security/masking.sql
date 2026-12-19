/*
Purpose : Dynamic Data Masking on sensitive-style columns (E9-03).
          The source has no personal data. user_id is an anonymous identifier, so it is masked
          here as the demonstration of the control: a non-privileged reader sees random values.
Task    : E9-03
Layer   : gold (ecommerce_rfm_dwh)
Test    : run as test_analyst. The masked output must differ from the real value.
*/
USE ecommerce_rfm_dwh;
GO

ALTER TABLE gold.dim_customer ALTER COLUMN customer_id
    ADD MASKED WITH (FUNCTION = 'random(1, 9999999)');
GO

/* Test: run as test_analyst, then as sa.
   EXECUTE AS USER = N'test_analyst';
   SELECT TOP (5) customer_key, customer_id FROM gold.dim_customer;
   REVERT;
   SELECT TOP (5) customer_key, customer_id FROM gold.dim_customer;
   Expected: test_analyst sees random customer_id values; sa sees the real ones. */

-- Decision (security.md, row "Masking decision"): the report reader needs the real customer_id, because
-- it is the join key between serving views. customer_id is an anonymous identifier, not personal data.
-- The analyst (test_analyst) stays masked. Without this grant, random values break the relationships.
GRANT UNMASK TO powerbi_reader;
GO

/* Check (run as the reader): the two runs must return the same values, and the distinct count 697,470.
   EXECUTE AS USER = N'test_powerbi';
   SELECT TOP (5) customer_key, customer_id FROM serving.v_customers;
   SELECT COUNT(DISTINCT customer_id) AS distinct_customers FROM serving.v_customers;
   REVERT; */

