/*
Purpose : Least-privilege roles and users (E9-01).
          etl_role       : loads bronze, silver, gold and writes audit
          analyst_role   : reads gold, serving and audit
          powerbi_reader : reads serving only (the Power BI contract)
Task    : E9-01
Layer   : ecommerce_rfm_dwh (roles are database-level; logins are created at server level)
Re-run  : safe.
Note    : Test users are created WITHOUT the password here. Set it in SSMS, never in Git.
*/
USE ecommerce_rfm_dwh;
GO

IF DATABASE_PRINCIPAL_ID(N'etl_role') IS NULL CREATE ROLE etl_role;
IF DATABASE_PRINCIPAL_ID(N'analyst_role') IS NULL CREATE ROLE analyst_role;
IF DATABASE_PRINCIPAL_ID(N'powerbi_reader') IS NULL CREATE ROLE powerbi_reader;
GO

-- etl_role: read and write the load schemas, read the raw database through the load procedure
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON SCHEMA::silver TO etl_role;
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON SCHEMA::gold   TO etl_role;
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON SCHEMA::audit  TO etl_role;
GRANT SELECT, EXECUTE ON SCHEMA::serving TO etl_role;
GO

-- analyst_role: read gold, serving and audit. No write.
GRANT SELECT ON SCHEMA::gold    TO analyst_role;
GRANT SELECT ON SCHEMA::serving TO analyst_role;
GRANT SELECT ON SCHEMA::audit   TO analyst_role;
GO

-- powerbi_reader: the serving views only. Nothing else.
GRANT SELECT ON SCHEMA::serving TO powerbi_reader;
DENY  SELECT ON SCHEMA::gold    TO powerbi_reader;
DENY  SELECT ON SCHEMA::silver  TO powerbi_reader;
DENY  SELECT ON SCHEMA::audit   TO powerbi_reader;
GO

/* Test users (run once per user; set the password in SSMS):
CREATE LOGIN test_analyst  WITH PASSWORD = '<set in SSMS>', CHECK_POLICY = ON;
CREATE USER   test_analyst FOR LOGIN test_analyst;
ALTER ROLE analyst_role ADD MEMBER test_analyst;

CREATE LOGIN test_powerbi  WITH PASSWORD = '<set in SSMS>', CHECK_POLICY = ON;
CREATE USER   test_powerbi FOR LOGIN test_powerbi;
ALTER ROLE powerbi_reader ADD MEMBER test_powerbi;
*/
