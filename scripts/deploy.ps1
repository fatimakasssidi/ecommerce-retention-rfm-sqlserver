<#
.SYNOPSIS
    Builds the project database from the repository, in order (E10-04).
.DESCRIPTION
    Copies the SQL scripts into the container and runs them with sqlcmd, in the folder order of the
    project. Re-runnable: every script is written to be run twice.
    Run from the repository root, with the container running.
.EXAMPLE
    .\scripts\deploy.ps1
#>
[CmdletBinding()]
param(
    [string] $Container = "rfm-sqlserver",
    [string] $SqlFolder = "sql"
)
$ErrorActionPreference = 'Stop'
$sqlcmd = "/opt/mssql-tools18/bin/sqlcmd"

# The order of the project layers (folder numbers, as in conventions.md)
$order = @(
    "00_setup\00_create_databases.sql",
    "01_bronze\rees46_events.sql",
    "03_ingestion\load_log.sql",
    "03_ingestion\load_bronze.sql",
    "04_silver\silver_tables.sql",
    "05_gold\dim_date.sql",
    "05_gold\gold_tables.sql",
    "06_etl\load_silver.sql",
    "06_etl\etl_gold.sql",
    "06_etl\gold_load_batched.sql",
    "06_etl\etl_master.sql",
    "07_dq\dq_results.sql",
    "07_dq\quarantine.sql",
    "07_dq\dq_scorecard.sql",
    "08_analytics\core_metrics.sql",
    "08_analytics\calc_rfm.sql",
    "10_security\roles.sql"
)

# Copy the whole SQL tree into the container once
docker exec $Container rm -rf /tmp/deploy | Out-Null
docker cp (Join-Path $SqlFolder ".") "${Container}:/tmp/deploy"
if ($LASTEXITCODE -ne 0) { throw "docker cp failed" }

foreach ($file in $order) {
    $path = "/tmp/deploy/" + ($file -replace '\\', '/')
    Write-Host "Running $file ..." -ForegroundColor Cyan
    docker exec $Container $sqlcmd -S localhost -U sa -P $env:MSSQL_SA_PASSWORD -C -b -I -i $path
    if ($LASTEXITCODE -ne 0) { throw "Script failed: $file (exit code $LASTEXITCODE)" }
}
Write-Host "Deployment complete." -ForegroundColor Green
