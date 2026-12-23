# Version consistency guard.
#
# `moon.mod` is the single source of truth for the version. The README pins it
# twice (header and install line) and the monthly proposal once. Bumping four
# places by hand has been missed before, so fail when any of them disagree.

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

if ($bad -gt 0) { exit 1 }
Write-Host ("OK: version {0} consistent across moon.mod, README.md, 申报书-2026-12.md" -f $v)
exit 0
