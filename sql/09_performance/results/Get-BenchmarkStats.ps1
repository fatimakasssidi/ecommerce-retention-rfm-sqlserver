<#
.SYNOPSIS
    Extracts elapsed time and read counts per query from SSMS Messages output (.txt),
    and computes the median over several runs.

.DESCRIPTION
    Each query must be labelled by a PRINT line starting with its id (B1, B2, ...).
    Per query it reads:
      - ElapsedMs       : the largest "SQL Server Execution Times" elapsed value
                          (the first block is always 0 ms, so the largest is the real one)
      - LogicalReads    : sum of "logical reads" (rowstore), "lob logical reads" excluded
      - LobLogicalReads : sum of "lob logical reads" (columnstore)
      - SegmentsRead / SegmentsSkipped : columnstore segment counts
    With several files, it also gives the median per query.

.EXAMPLE
    .\Get-BenchmarkStats.ps1 -Files final_run1.txt, final_run2.txt, final_run3.txt -Csv final_summary.csv
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string[]] $Files,
    [string]   $Csv = ""
)

$ErrorActionPreference = 'Stop'

function Get-Median {
    param([double[]] $Values)
    $v = @($Values | Sort-Object)
    $n = $v.Count
    if ($n -eq 0) { return $null }
    if ($n % 2 -eq 1) { return $v[[int](($n - 1) / 2)] }
    return ($v[$n / 2 - 1] + $v[$n / 2]) / 2
}

function Get-QueryStats {
    param([string] $Path)

    $results = [ordered]@{}
    $current = $null
    $expectElapsed = $false

    foreach ($line in Get-Content -LiteralPath $Path) {
        # 1. Query label, for example "B2  funnel by category group and week (view)"
        if ($line -match '^\s*(B\d+)\s') {
            $current = $matches[1]
            if (-not $results.Contains($current)) {
                $results[$current] = [pscustomobject]@{
                    File             = (Split-Path $Path -Leaf)
                    Query            = $current
                    ElapsedMs        = $null
                    LogicalReads     = 0
                    LobLogicalReads  = 0
                    SegmentsRead     = 0
                    SegmentsSkipped  = 0
                }
            }
            $expectElapsed = $false
            continue
        }
        if (-not $current) { continue }

        # 2. Elapsed time: keep the LARGEST value, so the 0 ms placeholder blocks never win
        if ($line -match 'SQL Server Execution Times') { $expectElapsed = $true; continue }
        if ($expectElapsed -and $line -match 'elapsed time\s*=\s*(\d+)\s*ms') {
            $value = [double]$matches[1]
            $r = $results[$current]
            if ($null -eq $r.ElapsedMs -or $value -gt $r.ElapsedMs) { $r.ElapsedMs = $value }
            $expectElapsed = $false
            continue
        }

        # 3. Reads of each table
        if ($line -match "Table '") {
            if ($line -match '(?<!lob )logical reads\s+(\d+)') { $results[$current].LogicalReads += [double]$matches[1] }
            if ($line -match 'lob logical reads\s+(\d+)')      { $results[$current].LobLogicalReads += [double]$matches[1] }
        }

        # 4. Columnstore segments: "Table 'fact_event'. Segment reads 107, segment skipped 0."
        if ($line -match 'Segment reads\s+(\d+),\s*segment skipped\s+(\d+)') {
            $results[$current].SegmentsRead    += [double]$matches[1]
            $results[$current].SegmentsSkipped += [double]$matches[2]
        }
    }
    return $results.Values
}

$all = foreach ($f in $Files) { Get-QueryStats -Path $f }

Write-Host ''
Write-Host 'Per file:' -ForegroundColor Cyan
$all | Format-Table File, Query, ElapsedMs, LogicalReads, LobLogicalReads, SegmentsRead, SegmentsSkipped -AutoSize

$summary = $all | Group-Object Query | ForEach-Object {
    $elapsed = @($_.Group | Where-Object { $null -ne $_.ElapsedMs } | ForEach-Object { $_.ElapsedMs })
    [pscustomobject]@{
        Query            = $_.Name
        Runs             = $_.Count
        MedianElapsedMs  = Get-Median -Values $elapsed
        MedianLogicalReads    = Get-Median -Values @($_.Group | ForEach-Object { $_.LogicalReads })
        MedianLobReads        = Get-Median -Values @($_.Group | ForEach-Object { $_.LobLogicalReads })
        MedianSegmentsRead    = Get-Median -Values @($_.Group | ForEach-Object { $_.SegmentsRead })
        MedianSegmentsSkipped = Get-Median -Values @($_.Group | ForEach-Object { $_.SegmentsSkipped })
    }
}

Write-Host 'Median over the runs (values for performance_report.md):' -ForegroundColor Cyan
$summary | Format-Table -AutoSize

if ($Csv) {
    $summary | Export-Csv -LiteralPath $Csv -NoTypeInformation -Encoding UTF8
    Write-Host "Saved: $Csv" -ForegroundColor Green
}
