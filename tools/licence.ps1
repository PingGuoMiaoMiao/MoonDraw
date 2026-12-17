# Shared distribution-licence helpers.
#
# Every shipped artefact is compiled MoonBit, which means it contains code from
# three differently licensed sources. Each licence has its own obligation:
#
#   MoonDraw itself        MIT          include the copyright + permission text
#   moonbitlang/core       Apache-2.0   §4(a) copy of the licence, §4(d) NOTICE
#   moonbit-community/elk  EPL-2.0      §3.2 tell recipients how to get source
#
# Missing any one of them is a distribution defect, so all three are injected
# and gated here rather than per script. Both release paths (web page and the
# single-file / portable exe) call these functions.
#
# The full licence texts are embedded **into the artefact itself**, not only
# shipped as sibling files: a recipient who saves a single index.html or opens
# moondraw.html offline must still hold a copy of the licence. Referencing a
# filename satisfies nothing on its own, so the gate asserts on body text.

$script:ElkVersion = $null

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

# Licence documents that must be readable inside every artefact.
function Get-LicenceDocuments {
  return @(
    @{ File = 'LICENSE';                            Title = 'MoonDraw 自身 — MIT' }
    @{ File = 'LICENSE-APACHE-2.0.txt';             Title = 'MoonBit 标准库 moonbitlang/core — Apache License 2.0' }
    @{ File = 'NOTICE-APACHE-2.0-moonbit-core.txt'; Title = '标准库 NOTICE（Apache-2.0 §4(d)）' }
    @{ File = 'LICENSE-EPL-2.0.txt';                Title = 'ELK 布局引擎 moonbit-community/elk — Eclipse Public License 2.0' }
  )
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

  This artefact is a compiled MoonBit program. It therefore contains code from
  the following components, each under its own licence. The project's own MIT
  licence does not replace any of them.

  1) MoonBit core library — Apache License 2.0
       Component : moonbitlang/core (toolchain standard library)
       Copyright : International Digital Economy Academy (https://www.idea.edu.cn/)
       Licence   : Apache License, Version 2.0
       Full text : embedded in this file — see the "许可全文" section in the
                   licence dialog (search for "TERMS AND CONDITIONS FOR USE")
       Notice    : embedded in this file as well (Apache-2.0 section 4(d))
       Source    : https://github.com/moonbitlang/core

  2) ELK layout engine port — Eclipse Public License 2.0
       Component : moonbit-community/elk $ver
       Licence   : Eclipse Public License 2.0
       Full text : embedded in this file (search for "Eclipse Public License - v 2.0")
       Source    : https://github.com/moonbit-community/moon_elk
       Install   : moon add moonbit-community/elk@$ver

     EPL-2.0 section 3.2 requires that recipients of object code are told how to
     obtain the corresponding source code; the URL above satisfies that. The
     component is used unmodified.

  Copies are also shipped beside this artefact (LICENSE, LICENSE-APACHE-2.0.txt,
  NOTICE-APACHE-2.0-moonbit-core.txt, LICENSE-EPL-2.0.txt,
  LICENSE-DISTRIBUTION.md), but the embedded copies above are the authoritative
  ones for anyone who receives only this file.
-->
"@
}

# Strings that must survive in any artefact that bundles MoonBit code.
# The body-text entries are the ones that actually enforce the obligations; the
# filename/title entries alone used to pass while the texts were absent.
function Get-RequiredLicenceStrings {
  param([string]$Root)
  $ver = Get-ElkVersion -Root $Root
  return @(
    'MoonDraw — distribution notice',
    # unavoidable: the compiler emits its own tag into every bundle
    'moonbit',
    # Apache-2.0 (moonbitlang/core) — licence body, then NOTICE body
    'TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION',
    'Licensed under the Apache License, Version 2.0',
    'This product includes software developed at',
    'International Digital Economy Academy',
    # EPL-2.0 (elk) — licence body
    'Eclipse Public License - v 2.0',
    'eclipse.org/legal/epl-2.0',
    # MIT (own work)
    'Permission is hereby granted, free of charge',
    'Copyright (c) 2026',
    # pointers and component identity
    'LICENSE-APACHE-2.0.txt',
    'NOTICE-APACHE-2.0-moonbit-core.txt',
    'moonbit-community/elk',
    "moonbit-community/elk $ver",
    'github.com/moonbit-community/moon_elk',
    'LICENSE-DISTRIBUTION.md'
  )
}

# Embed the full licence texts into the artefact so that it is self-contained.
function Add-EmbeddedLicences {
  param([string]$Root, [string]$Html)
  if ($Html.Contains('id="licence-fulltext"')) { return $Html }

  $sections = @()
  foreach ($doc in Get-LicenceDocuments) {
    $path = Join-Path $Root $doc.File
    if (-not (Test-Path $path)) { throw "missing licence document: $($doc.File)" }
    $text = Get-Content -Raw -Encoding UTF8 $path
    # Escape even though these particular files are plain ASCII today.
    $escaped = $text.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;')
    $sections += "<h4>$($doc.Title)</h4>`n<pre class=""licence-text"">$escaped</pre>"
  }

  $block = @"
        <details class="license-fulltext" id="licence-fulltext">
          <summary>许可全文（随本文件分发，可直接阅读）</summary>
$($sections -join "`n")
        </details>

"@

  if ($Html.Contains('<form method="dialog">')) {
    return $Html.Replace('<form method="dialog">', $block + '        <form method="dialog">')
  }
  throw 'cannot embed licence texts: no license dialog form found'
}

function Add-DistributionNotice {
  param([string]$Root, [string]$Html)
  $out = $Html
  if ($out -notmatch 'MoonDraw — distribution notice') {
    $notice = Get-DistributionNotice -Root $Root
    if (-not $out.Contains('<head>')) {
      throw 'cannot embed the distribution notice: no <head> element'
    }
    $out = $out.Replace('<head>', "<head>`n$notice")
  }
  return Add-EmbeddedLicences -Root $Root -Html $out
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

# Every licence file referenced above must sit next to the artefact.
function Get-LicenceSidecars {
  return @(
    'LICENSE',
    'LICENSE-DISTRIBUTION.md',
    'LICENSE-EPL-2.0.txt',
    'LICENSE-APACHE-2.0.txt',
    'NOTICE-APACHE-2.0-moonbit-core.txt',
    'THIRD_PARTY.md'
  )
}

# Copy the licence files next to an artefact so the links in the dialog resolve.
function Copy-LicenceSidecars {
  param([string]$Root, [string]$Destination)
  New-Item -ItemType Directory -Force -Path $Destination | Out-Null
  foreach ($name in Get-LicenceSidecars) {
    $src = Join-Path $Root $name
    if (Test-Path $src) {
      Copy-Item $src (Join-Path $Destination $name) -Force
    } else {
      throw "missing licence sidecar: $name (cannot ship $Destination)"
    }
  }
}
