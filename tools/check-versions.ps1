# Version consistency guard.
#
# `moon.mod` is the single source of truth for the version. The README pins it
# twice (header and install line), the monthly proposal once, and CHANGELOG.md
# must open with the same version. Bumping by hand has been missed before, so
# fail when any of them disagree.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

$mod = Get-Content -Raw -Encoding UTF8 (Join-Path $root 'moon.mod')
$m = [regex]::Match($mod, '(?m)^version\s*=\s*"([^"]+)"')
if (-not $m.Success) {
  Write-Host 'FAIL: cannot find version in moon.mod'
  exit 1
}
$v = $m.Groups[1].Value

$pin = "moon add PingGuoMiaoMiao/moondraw@$v"
$targets = @(
  @{ File = 'README.md'; Expect = 2 },
  @{ File = '申报书-2026-12.md'; Expect = 1 }
)

$bad = 0
foreach ($t in $targets) {
  $path = Join-Path $root $t.File
  if (-not (Test-Path $path)) {
    Write-Host ("FAIL: missing " + $t.File)
    $bad++
    continue
  }
  $text = Get-Content -Raw -Encoding UTF8 $path
  $count = ([regex]::Matches($text, [regex]::Escape($pin))).Count
  if ($count -ne $t.Expect) {
    Write-Host ("FAIL: {0} pins @{1} {2} time(s), expected {3}" -f $t.File, $v, $count, $t.Expect)
    $bad++
  } else {
    Write-Host ("OK: {0} pins @{1} x{2}" -f $t.File, $v, $count)
  }
}

$changelogPath = Join-Path $root 'CHANGELOG.md'
if (-not (Test-Path $changelogPath)) {
  Write-Host 'FAIL: missing CHANGELOG.md'
  $bad++
} else {
  $changelog = Get-Content -Raw -Encoding UTF8 $changelogPath
  $head = [regex]::Match($changelog, '(?m)^##\s+(\d+\.\d+\.\d+)')
  if (-not $head.Success) {
    Write-Host 'FAIL: CHANGELOG.md has no version heading'
    $bad++
  } elseif ($head.Groups[1].Value -ne $v) {
    Write-Host ("FAIL: CHANGELOG.md top entry is {0}, expected {1}" -f $head.Groups[1].Value, $v)
    $bad++
  } else {
    Write-Host ("OK: CHANGELOG.md top entry is {0}" -f $v)
  }
}

if ($bad -gt 0) { exit 1 }
Write-Host ("OK: version {0} consistent across moon.mod, README.md, 申报书-2026-12.md, CHANGELOG.md" -f $v)
exit 0
