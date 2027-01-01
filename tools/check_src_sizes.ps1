param(
    [int]$MaxKrnLines = 450,
    [int]$MaxZigLines = 800
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dirs = @('src', 'lib', 'cli', 'tests', 'tools')
$violations = @()
foreach ($d in $dirs) {
    $full = Join-Path $root $d
    if (!(Test-Path $full)) { continue }
    Get-ChildItem -Path $full -Recurse -File -Include '*.zig','*.krn','*.ps1' | ForEach-Object {
        if ($_.Extension -eq '.krn') {
            $lines = (Get-Content -LiteralPath $_.FullName | Where-Object { $_.TrimStart() -notlike '##*' }).Count
        } else {
            $lines = (Get-Content -LiteralPath $_.FullName).Count
        }
        $limit = if ($_.Extension -eq '.zig') { $MaxZigLines } else { $MaxKrnLines }
        if ($lines -gt $limit) {
            $rel = $_.FullName.Substring($root.Length + 1)
            $violations += "$rel : $lines lines (limit $limit)"
        }
    }
}
if ($violations.Count -gt 0) {
    Write-Error ("Line budget exceeded:`n" + ($violations -join "`n"))
    exit 1
}
Write-Output "All maintained KiranaUI files satisfy the line budget ($MaxKrnLines .krn / $MaxZigLines .zig)."
