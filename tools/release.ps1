# Release in the only order that keeps the package equal to the tree.
#
# Line counts drifted twice because the document was written before the code
# stopped moving. The formatter is part of "stopped moving": it rewrote the demo
# and shifted the total by 8 lines. So the order here is fixed:
#
#   fmt -> sync metrics -> verify -> publish --dry-run -> publish
#
# Publishing earlier is what produced the 83/84 mismatch; skipping the sync is
# what produced the stale counts.
param(
  [switch]$SkipTests
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

Write-Host '[1/5] moon fmt'
moon fmt | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'moon fmt failed' }
moon fmt --check | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'moon fmt --check still dirty after formatting' }

Write-Host '[2/5] sync proposal metrics'
& pwsh -NoProfile -File (Join-Path $PSScriptRoot 'sync-metrics.ps1')
if ($LASTEXITCODE -ne 0) { throw 'sync-metrics failed' }
& pwsh -NoProfile -File (Join-Path $PSScriptRoot 'sync-metrics.ps1') -Check | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'proposal metrics still stale after sync' }

Write-Host '[3/5] verify'
$vArgs = @()
if ($SkipTests) { $vArgs += '-SkipE2E' }
& pwsh -NoProfile -File (Join-Path $PSScriptRoot 'verify.ps1') @vArgs
if ($LASTEXITCODE -ne 0) { throw 'verify failed' }

Write-Host '[4/5] moon publish --dry-run'
moon publish --dry-run
if ($LASTEXITCODE -ne 0) { throw 'moon publish --dry-run failed' }

Write-Host '[5/5] moon publish'
moon publish
if ($LASTEXITCODE -ne 0) { throw 'moon publish failed' }

Write-Host ''
Write-Host 'Published. Confirm the package equals the tree before announcing:'
Write-Host '  moon add PingGuoMiaoMiao/moondraw@<version>   # in a scratch module'
Write-Host '  diff every file against this checkout          # must be 0 differences'
