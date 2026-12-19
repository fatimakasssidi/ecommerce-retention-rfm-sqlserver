/*
Purpose : Row-Level Security by category group (E9-02).
          A user sees only the order lines of the category groups listed for them.
          Map: security.category_access (user_name, category_group).
Task    : E9-02
Layer   : gold (ecommerce_rfm_dwh)
Test    : run as test_analyst (not as sa: the test must use a non-administrator).
*/
USE ecommerce_rfm_dwh;
GO

IF SCHEMA_ID(N'security') IS NULL EXEC(N'CREATE SCHEMA security AUTHORIZATION dbo;');
GO

IF OBJECT_ID(N'security.category_access', N'U') IS NULL
CREATE TABLE security.category_access
(
    user_name       sysname      NOT NULL,
    category_group  varchar(100) NOT NULL,
    CONSTRAINT pk_category_access PRIMARY KEY (user_name, category_group)
);
GO

-- Test mapping: test_analyst sees electronics and computers only
MERGE security.category_access AS t
USING (VALUES (N'test_analyst', 'electronics'), (N'test_analyst', 'computers')) AS s (user_name, category_group)
ON t.user_name = s.user_name AND t.category_group = s.category_group
WHEN NOT MATCHED THEN INSERT (user_name, category_group) VALUES (s.user_name, s.category_group);
GO

CREATE OR ALTER FUNCTION security.fn_category_predicate (@product_key int)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS allowed
    FROM gold.dim_product AS p
    INNER JOIN gold.dim_category AS c ON c.category_key = p.category_key
    WHERE p.product_key = @product_key
      AND (
            -- administrators, writers and the report reader see everything
            IS_MEMBER(N'db_owner') = 1
         OR IS_MEMBER(N'etl_role') = 1
         OR IS_MEMBER(N'powerbi_reader') = 1
         OR EXISTS (SELECT 1 FROM security.category_access AS a
                    WHERE a.user_name = USER_NAME()
                      AND a.category_group = ISNULL(c.level_1, N'unclassified')));
GO

-- The policy must be dropped before its predicate function can change (SQL Server rule).
-- Run this block when the predicate changes. It is re-created enabled.
IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = N'sp_category_rls')
    DROP SECURITY POLICY dbo.sp_category_rls;
GO
CREATE SECURITY POLICY dbo.sp_category_rls
    ADD FILTER PREDICATE security.fn_category_predicate(product_key) ON gold.fact_order_line
    WITH (STATE = ON);
GO

/* Test: run as test_analyst. Expected: only electronics and computers rows.
   EXECUTE AS USER = N'test_analyst';
   SELECT ISNULL(c.level_1, N'unclassified') AS category_group, COUNT_BIG(*) AS lines
   FROM gold.fact_order_line AS l
   INNER JOIN gold.dim_product AS p ON p.product_key = l.product_key
   INNER JOIN gold.dim_category AS c ON c.category_key = p.category_key
   GROUP BY ISNULL(c.level_1, N'unclassified');
   REVERT;
   Then run the same query as sa: all category groups must appear. */
