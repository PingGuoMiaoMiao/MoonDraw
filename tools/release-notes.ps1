# Extract the CHANGELOG section for a version (defaults to moon.mod's version).
#
#   pwsh tools/release-notes.ps1                       # print to stdout
#   pwsh tools/release-notes.ps1 -Version 0.16.0 -OutFile notes.md
#
# Used by .github/workflows/release.yml to build the GitHub Release notes.
param(
  [string]$Version = '',
  [string]$OutFile = ''
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

if (-not $Version) {
  $mod = Get-Content -Raw -Encoding UTF8 (Join-Path $root 'moon.mod')
  $m = [regex]::Match($mod, '(?m)^version\s*=\s*"([^"]+)"')
  if (-not $m.Success) { throw 'cannot read version from moon.mod' }
  $Version = $m.Groups[1].Value
}

$text = (Get-Content -Raw -Encoding UTF8 (Join-Path $root 'CHANGELOG.md')) -replace "`r`n", "`n"
$pattern = '(?ms)^##\s+' + [regex]::Escape($Version) + '\b.*?(?=^##\s+|\z)'
$match = [regex]::Match($text, $pattern)
if (-not $match.Success) {
  Write-Error "CHANGELOG.md has no section for $Version"
  exit 1
}

$notes = $match.Value.TrimEnd() + "`n"
if ($OutFile) {
  [IO.File]::WriteAllText($OutFile, $notes, [Text.UTF8Encoding]::new($false))
  Write-Host ("wrote release notes for {0} to {1}" -f $Version, $OutFile)
} else {
  [Console]::OutputEncoding = [Text.UTF8Encoding]::new()
  Write-Output $notes
}
