# Shared distribution-licence helpers.
#
# Every shipped artefact inlines a compiled copy of moonbit-community/elk, which
# is EPL-2.0. EPL-2.0 section 3.2 obliges the distributor to tell recipients how
# to obtain the corresponding source. Both release paths (web page and the
# single-file / portable exe) must therefore carry the same notice, so the text
# and the gate live here once instead of being duplicated per script.
#
# Usage:
#   . (Join-Path $PSScriptRoot 'licence.ps1')
#   $html = Add-DistributionNotice -Html $html
#   Assert-DistributionNotice -Html $html -Label 'docs/index.html'

$script:ELKVersion = $null

function Get-ElkVersion {
  param([string]$Root)
  if ($script:ELKVersion) { return $script:ELKVersion }
  $mod = Join-Path $Root 'moon.mod'
  $v = '0.4.2'
  if (Test-Path $mod) {
    $m = [regex]::Match((Get-Content -Raw -Encoding UTF8 $mod), 'moonbit-community/elk@([\d.]+)')
    if ($m.Success) { $v = $m.Groups[1].Value }
  }
  $script:ELKVersion = $v
  return $v
}

function Get-DistributionNotice {
  param([string]$Root)
  $ver = Get-ElkVersion -Root $Root
  return @"
<!--
  MoonDraw — distribution notice
  ==============================
  MoonDraw source code: MIT License.
  Copyright (c) 2026 陈永祺 (PingGuoMiaoMiao)

  This artefact inlines a compiled copy of the following upstream component:
    Component : moonbit-community/elk $ver
    License   : Eclipse Public License 2.0
    Source    : https://github.com/moonbit-community/moon_elk
    Install   : moon add moonbit-community/elk@$ver
    Licence   : https://www.eclipse.org/legal/epl-2.0/

  EPL-2.0 section 3.2 requires that recipients of object code are told how to
  obtain the corresponding source code; the URLs above satisfy that. The
  component is used unmodified. Full notices: LICENSE, LICENSE-EPL-2.0.txt,
  LICENSE-DISTRIBUTION.md in this distribution.
-->
"@
}

# Strings that must survive in any artefact that inlines ELK.
function Get-RequiredLicenceStrings {
  param([string]$Root)
  $ver = Get-ElkVersion -Root $Root
  return @(
    'MoonDraw — distribution notice',
    'Eclipse Public License 2.0',
    'moonbit-community/elk',
    "moonbit-community/elk $ver",
    'github.com/moonbit-community/moon_elk',
    'eclipse.org/legal/epl-2.0',
    'LICENSE-DISTRIBUTION.md',
    'Copyright (c) 2026'
  )
}

function Add-DistributionNotice {
  param([string]$Root, [string]$Html)
  if ($Html -match 'MoonDraw — distribution notice') { return $Html }
  $notice = Get-DistributionNotice -Root $Root
  if ($Html.Contains('<head>')) {
    return $Html.Replace('<head>', "<head>`n$notice")
  }
  throw 'cannot embed the distribution notice: no <head> element'
}

function Assert-DistributionNotice {
  param([string]$Root, [string]$Html, [string]$Label)
  $required = Get-RequiredLicenceStrings -Root $Root
  $missing = @()
  foreach ($needle in $required) {
    if (-not $Html.Contains($needle)) { $missing += $needle }
  }
  if ($missing.Count -gt 0) {
    throw ("$Label is missing required licence material: " + ($missing -join '; '))
  }
  return $required.Count
}

# Copy the licence files next to an artefact so the links in the dialog resolve.
function Copy-LicenceSidecars {
  param([string]$Root, [string]$Destination)
  New-Item -ItemType Directory -Force -Path $Destination | Out-Null
  foreach ($name in 'LICENSE', 'LICENSE-EPL-2.0.txt', 'LICENSE-DISTRIBUTION.md', 'THIRD_PARTY.md') {
    $src = Join-Path $Root $name
    if (Test-Path $src) { Copy-Item $src (Join-Path $Destination $name) -Force }
  }
}
