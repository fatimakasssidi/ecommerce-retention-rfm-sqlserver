<#
.SYNOPSIS
    Generates a small synthetic sample shaped like the REES46 files (E10-05). No real rows.
.DESCRIPTION
    Writes data/sample/sample_events.csv with the same 9 columns and header as the source file.
    It contains the issues the pipeline must handle: identical duplicate rows, empty brand, empty
    category code, a zero price on a view, a purchase, a cart, and an event without a session.
.EXAMPLE
    .\scripts\generate_sample.ps1
#>
[CmdletBinding()]
param(
    [int]    $Rows = 3000,
    [string] $Out  = "data\sample\sample_events.csv",
    [int]    $Seed = 42
)
$ErrorActionPreference = 'Stop'
$rnd = New-Object System.Random $Seed

$header = "event_time,event_type,product_id,category_id,category_code,brand,price,user_id,user_session"
$brands = "apple","samsung","xiaomi","huawei","lg","sony",""
$cats = @(
    @{ id = "2053013555631882655"; code = "electronics.smartphone" },
    @{ id = "2053013553853497823"; code = "computers.notebook" },
    @{ id = "2053013557792633100"; code = "" }
)
$types = "view","view","view","cart","purchase"

$lines = New-Object System.Collections.Generic.List[string]
$lines.Add($header)
$start = [datetime]'2019-10-01T00:00:00Z'

for ($i = 0; $i -lt $Rows; $i++) {
    $t = $start.AddSeconds($rnd.Next(0, 61 * 24 * 3600)).ToString("yyyy-MM-dd HH:mm:ss") + " UTC"
    $type = $types[$rnd.Next(0, $types.Count)]
    $prod = $rnd.Next(1000000, 1000500)
    $cat = $cats[$rnd.Next(0, $cats.Count)]
    $brand = $brands[$rnd.Next(0, $brands.Count)]
    $price = [math]::Round(5 + $rnd.NextDouble() * 900, 2)
    if ($type -eq "view" -and $rnd.Next(0, 100) -lt 2) { $price = "0.00" }     # zero price on a view
    $user = $rnd.Next(500000000, 500005000)
    $session = [guid]::NewGuid().ToString()
    if ($rnd.Next(0, 1000) -lt 3) { $session = "" }                             # event without a session

    $line = "$t,$type,$prod,$($cat.id),$($cat.code),$brand,$price,$user,$session"
    $lines.Add($line)
    if ($rnd.Next(0, 100) -lt 2) { $lines.Add($line) }                          # identical duplicate row
}

New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
[System.IO.File]::WriteAllLines((Resolve-Path (Split-Path $Out)).Path + "\" + (Split-Path $Out -Leaf), $lines, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "Written $($lines.Count - 1) rows to $Out" -ForegroundColor Green
