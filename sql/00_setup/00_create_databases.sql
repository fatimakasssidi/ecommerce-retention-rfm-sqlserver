/*
Purpose : Create the two databases and their schemas (ADR-001 and ADR-002).
          ecommerce_rfm_raw : bronze, audit          (disposable raw copy)
          ecommerce_rfm_dwh : silver, gold, audit, serving, security (the warehouse)
Task    : E0 setup, written to the repository so the build is reproducible (E10-04)
Re-run  : safe. Each step checks whether it already exists.
*/
USE master;
GO

IF DB_ID(N'ecommerce_rfm_raw') IS NULL
    CREATE DATABASE ecommerce_rfm_raw;
GO
IF DB_ID(N'ecommerce_rfm_dwh') IS NULL
    CREATE DATABASE ecommerce_rfm_dwh;
GO

ALTER DATABASE ecommerce_rfm_raw SET RECOVERY SIMPLE;
ALTER DATABASE ecommerce_rfm_dwh SET RECOVERY SIMPLE;
GO

USE ecommerce_rfm_raw;
GO
IF SCHEMA_ID(N'bronze') IS NULL EXEC(N'CREATE SCHEMA bronze AUTHORIZATION dbo;');
IF SCHEMA_ID(N'audit')  IS NULL EXEC(N'CREATE SCHEMA audit  AUTHORIZATION dbo;');
GO

USE ecommerce_rfm_dwh;
GO
IF SCHEMA_ID(N'silver')  IS NULL EXEC(N'CREATE SCHEMA silver  AUTHORIZATION dbo;');
IF SCHEMA_ID(N'gold')    IS NULL EXEC(N'CREATE SCHEMA gold    AUTHORIZATION dbo;');
IF SCHEMA_ID(N'audit')   IS NULL EXEC(N'CREATE SCHEMA audit   AUTHORIZATION dbo;');
IF SCHEMA_ID(N'serving') IS NULL EXEC(N'CREATE SCHEMA serving AUTHORIZATION dbo;');
IF SCHEMA_ID(N'security') IS NULL EXEC(N'CREATE SCHEMA security AUTHORIZATION dbo;');
GO
