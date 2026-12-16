param(
    [Parameter(Mandatory, Position = 0)]
    [string]$Hash
)

$ErrorActionPreference = 'Stop'
$digits = $Hash.Trim() -replace '^0x', '' -replace '_', ''
if ($digits -notmatch '\A[0-9a-f]{1,16}\z') {
    throw 'Expected a hexadecimal model hash of up to 16 digits.'
}

$key = '0x{0:x16}' -f [Convert]::ToUInt64($digits, 16)
$source = Split-Path -Parent $PSScriptRoot
$catalog = Join-Path $source 'data\menyoo-peds.tsv'
$match = Import-Csv -LiteralPath $catalog -Delimiter "`t" -Encoding UTF8 |
    Where-Object Hash -eq $key |
    Select-Object -First 1
if (-not $match) {
    throw "No ped with hash $key in the Menyoo catalog."
}
$match
