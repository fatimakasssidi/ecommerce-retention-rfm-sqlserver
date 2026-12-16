<#
.SYNOPSIS
    Checks the E11-01 to E11-05 deliverables (serving layer) and prints PASS or FAIL for each check.
.DESCRIPTION
    Run from the project root, with the container running and MSSQL_SA_PASSWORD set.
    Checks files in the repository and objects and values in ecommerce_rfm_dwh.
    E11-06 (Import vs DirectQuery) is not checked: it needs Power BI Desktop.
.EXAMPLE
    .\scripts\check_e11.ps1
#>
[CmdletBinding()]
param([string] $Container = "rfm-sqlserver")

$ErrorActionPreference = 'Continue'
$results = New-Object System.Collections.Generic.List[object]

function Add-Result {
    param([string]$Task, [string]$Check, [bool]$Ok, [string]$Detail)
    $results.Add([pscustomobject]@{
        Task   = $Task
        Check  = $Check
        Result = if ($Ok) { "PASS" } else { "FAIL" }
        Detail = $Detail
    })
}

# Runs one query in ecommerce_rfm_dwh and returns its last output line (a single value)
function Get-SqlValue {
    param([string] $Query)
    $out = docker exec $Container /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P $env:MSSQL_SA_PASSWORD `
           -C -I -b -h -1 -W -d ecommerce_rfm_dwh -Q $Query 2>&1
    if ($LASTEXITCODE -ne 0) { return "ERROR: " + (($out | Select-Object -Last 1) -join ' ') }
    # Skip blank lines and the "(N rows affected)" messages that sqlcmd prints; keep the value
    $value = $out | Where-Object { $_ -and $_.Trim() -ne '' -and $_.Trim() -notmatch '^\(\d+ rows? affected\)$' } |
             Select-Object -Last 1
    return "$value".Trim()
}

# ---------- E11-01: serving contract exists and is approved ----------
$contract = "docs\serving_contract.md"
$contractText = if (Test-Path $contract) { Get-Content $contract -Raw } else { "" }
Add-Result "E11-01" "contract file exists" (Test-Path $contract) $contract
Add-Result "E11-01" "contract is approved" ($contractText -match "approved") "status line in the file"

# ---------- E11-02: the 13 serving views exist and return the expected rows ----------
$viewCount = Get-SqlValue "SELECT COUNT(*) FROM sys.views WHERE schema_id = SCHEMA_ID(N'serving');"
Add-Result "E11-02" "14 serving views exist" ($viewCount -eq "14") "found: $viewCount"

$orders = Get-SqlValue "SELECT COUNT_BIG(*) FROM serving.v_orders;"
Add-Result "E11-02" "v_orders = 1,402,758 rows" ($orders -eq "1402758") "found: $orders"

$lines = Get-SqlValue "SELECT COUNT_BIG(*) FROM serving.v_order_lines;"
$products = Get-SqlValue "SELECT COUNT_BIG(*) FROM serving.v_products;"
Add-Result "E11-02" "v_products = 206,876 rows (catalogue)" ($products -eq "206876") "found: $products"
Add-Result "E11-02" "v_order_lines = 1,659,703 rows" ($lines -eq "1659703") "found: $lines"

$rev = Get-SqlValue "SELECT CAST(SUM(order_value) AS decimal(18,2)) FROM serving.v_orders;"
$revLines = Get-SqlValue "SELECT CAST(SUM(price) AS decimal(18,2)) FROM serving.v_order_lines;"
Add-Result "E11-02" "orders revenue = lines revenue = 505126293.44" `
    (($rev -eq "505126293.44") -and ($revLines -eq "505126293.44")) "orders $rev, lines $revLines"

# ---------- E11-03: aggregate table and its refresh procedure ----------
$aggFile = "sql\11_serving\agg_events.sql"
Add-Result "E11-03" "aggregate script in repository" (Test-Path $aggFile) $aggFile
$aggTotal = Get-SqlValue "SELECT SUM(events) FROM serving.agg_events_daily;"
Add-Result "E11-03" "aggregate events = 109,819,992" ($aggTotal -eq "109819992") "found: $aggTotal"
$proc = Get-SqlValue "SELECT CASE WHEN OBJECT_ID(N'serving.refresh_agg_events', N'P') IS NULL THEN 0 ELSE 1 END;"
Add-Result "E11-03" "refresh procedure exists" ($proc -eq "1") "found: $proc"

# ---------- E11-04: limited reader can query serving only ----------
$grant = Get-SqlValue "SELECT COUNT(*) FROM sys.database_permissions AS p JOIN sys.database_principals AS r ON r.principal_id = p.grantee_principal_id WHERE r.name = N'powerbi_reader' AND p.permission_name = N'SELECT' AND p.class = 3 AND p.major_id = SCHEMA_ID(N'serving') AND p.state_desc = N'GRANT';"
Add-Result "E11-04" "powerbi_reader granted SELECT on serving" ($grant -eq "1") "found: $grant"
$deny = Get-SqlValue "SELECT COUNT(*) FROM sys.database_permissions AS p JOIN sys.database_principals AS r ON r.principal_id = p.grantee_principal_id WHERE r.name = N'powerbi_reader' AND p.permission_name = N'SELECT' AND p.class = 3 AND p.major_id = SCHEMA_ID(N'gold') AND p.state_desc = N'DENY';"
Add-Result "E11-04" "powerbi_reader denied SELECT on gold" ($deny -eq "1") "found: $deny"
$reader = Get-SqlValue "EXECUTE AS USER = N'test_powerbi'; SELECT COUNT(*) FROM serving.v_orders; REVERT;"
Add-Result "E11-04" "test_powerbi reads serving.v_orders" ($reader -eq "1402758") "found: $reader"

# ---------- E11-05: refresh order documented ----------
$hasRefresh = ($contractText -match "Refresh and dependencies")
$hasSteps = ($contractText -match "run_full_etl") -and ($contractText -match "calc_rfm") -and ($contractText -match "refresh_agg_events")
Add-Result "E11-05" "refresh section in contract" $hasRefresh "section 'Refresh and dependencies'"
Add-Result "E11-05" "steps name the ETL, RFM and aggregate refresh" $hasSteps "run_full_etl, calc_rfm, refresh_agg_events"

# ---------- Report ----------
$results | Format-Table Task, Check, Result, Detail -AutoSize -Wrap
$fails = @($results | Where-Object { $_.Result -eq "FAIL" }).Count
if ($fails -eq 0) {
    Write-Host "E11-01 to E11-05: all checks passed. Set these tasks to Done in Notion." -ForegroundColor Green
} else {
    Write-Host "$fails check(s) failed. Fix them before closing E11-01 to E11-05." -ForegroundColor Red
    exit 1
}
