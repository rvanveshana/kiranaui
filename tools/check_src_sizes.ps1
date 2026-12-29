param([int]$MaxLines = 450)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dirs = @('src', 'bindings', 'tests', 'tools')
$violations = @()
foreach ($d in $dirs) {
    $full = Join-Path $root $d
    if (!(Test-Path $full)) { continue }
    Get-ChildItem -Path $full -Recurse -File -Include '*.zig','*.krn','*.py','*.ps1' | ForEach-Object {
        $lines = (Get-Content -LiteralPath $_.FullName).Count
        if ($lines -gt $MaxLines) {
            $rel = $_.FullName.Substring($root.Length + 1)
            $violations += "$rel : $lines lines (limit $MaxLines)"
        }
    }
}
if ($violations.Count -gt 0) {
    Write-Error ("Line budget exceeded:`n" + ($violations -join "`n"))
    exit 1
}
Write-Output "All maintained KiranaUI files satisfy the $MaxLines-line budget."
