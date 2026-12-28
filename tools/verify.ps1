param(
  [switch]$SkipE2E,
  [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
# The CLI prints UTF-8 Chinese; a GBK console would garble it and turn the
# string matches below into false failures. Idempotent, and a no-op on UTF-8.
[Console]::OutputEncoding = [Text.UTF8Encoding]::new()
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$script:fail = 0

function Section($name) {
  Write-Host ""
  Write-Host "=== $name ===" -ForegroundColor Cyan
}

function Fail($msg) {
  Write-Host "FAIL: $msg" -ForegroundColor Red
  $script:fail++
}

function Ok($msg) {
  Write-Host "OK: $msg" -ForegroundColor Green
}

# --- type check + unit tests ------------------------------------------------
Section 'moon check'
moon check --deny-warn --target js
if ($LASTEXITCODE -ne 0) { Fail 'moon check' }
moon check --deny-warn --target native
if ($LASTEXITCODE -ne 0) { Fail 'moon check native' }

Section 'moon check (wasm targets)'
moon check --deny-warn --target wasm-gc
if ($LASTEXITCODE -ne 0) { Fail 'moon check wasm-gc' }
moon check --deny-warn --target wasm
if ($LASTEXITCODE -ne 0) { Fail 'moon check wasm' }

Section 'moon test'
moon test --deny-warn --target js
if ($LASTEXITCODE -ne 0) { Fail 'moon test' }

# --- build artifacts --------------------------------------------------------
if (-not $SkipBuild) {
  Section 'build single-file + portable exe'
  pwsh -NoProfile -File tools\build-exe.ps1
  if ($LASTEXITCODE -ne 0) { Fail 'build-exe' }
}

# --- engine CLI (native, headless) ------------------------------------------
Section 'cli (native)'
moon build src/cli --target native --release
if ($LASTEXITCODE -ne 0) {
  Fail 'cli build'
} else {
  $cli = Join-Path $root '_build\native\release\build\cli\cli.exe'
  $mmd = Join-Path $root 'examples\flow\ticket.mmd'
  $out = Join-Path $root 'examples\flow\_verify.svg'
  if ((Test-Path $cli) -and (Test-Path $mmd)) {
    $res = & $cli render $mmd $out 2>&1
    if ((Test-Path $out) -and ((Get-Item $out).Length -gt 1000)) {
      Ok ('cli render -> ' + (Get-Item $out).Length + ' bytes')
    } else {
      Fail ('cli render produced nothing: ' + ($res -join ' '))
    }
    $chk = & $cli check $mmd 2>&1
    if (($chk -join ' ') -match '无环') {
      Ok ('cli check -> ' + ($chk -join ' '))
    } else {
      Fail ('cli check unexpected: ' + ($chk -join ' '))
    }
    $cyc = & $cli check (Join-Path $root 'examples\flow\cycle.mmd') 2>&1
    if (($cyc -join ' ') -match '存在环') {
      Ok ('cli cycle detection -> ' + ($cyc -join ' '))
    } else {
      Fail ('cli cycle detection failed: ' + ($cyc -join ' '))
    }
    # mindmap: outline -> tree layout, horizontal by default
    $mdFile = Join-Path $root 'examples\flow\plan.md'
    $mdOut = Join-Path $root 'examples\flow\_verify_plan.svg'
    $mdDown = Join-Path $root 'examples\flow\_verify_plan_down.svg'
    if (Test-Path $mdFile) {
      $null = & $cli mindmap $mdFile $mdOut 2>&1
      $null = & $cli mindmap $mdFile $mdDown --direction DOWN 2>&1
      if ((Test-Path $mdOut) -and (Test-Path $mdDown)) {
        $s1 = Get-Content $mdOut -Raw
        $s2 = Get-Content $mdDown -Raw
        if (($s1 -ne $s2) -and ((Get-Item $mdOut).Length -gt 1000)) {
          Ok ('cli mindmap -> ' + (Get-Item $mdOut).Length + ' bytes, direction override differs')
        } else {
          Fail 'cli mindmap: default and DOWN produced identical output'
        }
      } else {
        Fail 'cli mindmap produced nothing'
      }
      Remove-Item $mdOut, $mdDown -Force -ErrorAction SilentlyContinue
    }
    # deps: scan this project's own moon.pkg files
    $depsOut = Join-Path $root 'examples\flow\_verify_deps.svg'
    $depsRes = & $cli deps $root $depsOut 2>&1
    if ((Test-Path $depsOut) -and (($depsRes -join ' ') -match '依赖 [3-9]')) {
      Ok ('cli deps -> ' + ($depsRes -join ' '))
    } else {
      Fail ('cli deps unexpected: ' + ($depsRes -join ' '))
    }
    Remove-Item $depsOut -Force -ErrorAction SilentlyContinue
    # mermaid export: scene -> Mermaid text, round-trips through check
    $mmdOut = Join-Path $root 'examples\flow\_verify_export.mmd'
    $mmdRes = & $cli mermaid $mmd $mmdOut 2>&1
    if ((Test-Path $mmdOut) -and ((Get-Content -Raw $mmdOut) -match '(?m)^flowchart TD') -and (($mmdRes -join ' ') -match 'Mermaid TD')) {
      $chk2 = & $cli check $mmdOut 2>&1
      $chk2Code = $LASTEXITCODE
      if ($chk2Code -eq 0 -and (($chk2 -join ' ') -match '节点 7 · 边 7')) {
        Ok ('cli mermaid -> ' + (Get-Content -Raw $mmdOut).Length + ' chars, round-trip check passes')
      } else {
        Fail ('cli mermaid round-trip check failed: ' + ($chk2 -join ' '))
      }
    } else {
      Fail ('cli mermaid unexpected: ' + ($mmdRes -join ' '))
    }
    Remove-Item $mmdOut -Force -ErrorAction SilentlyContinue
    # bench: layout algorithm matrix + kernel serialisation
    $benchRes = & $cli bench --nodes 16 2>&1
    $benchCode = $LASTEXITCODE
    if ($benchCode -eq 0 -and (($benchRes -join ' ') -match 'layered') -and (($benchRes -join ' ') -match '内核序列化') -and (($benchRes -join ' ') -match '基准 · 节点 16')) {
      Ok 'cli bench -> algorithm matrix printed'
    } else {
      Fail ('cli bench unexpected: ' + ($benchRes -join ' '))
    }
    # pdf / drawio export + drawio round-trip render
    $pdfOut = Join-Path $root 'examples\flow\_verify_out.pdf'
    $drOut = Join-Path $root 'examples\flow\_verify_out.drawio'
    $drSvg = Join-Path $root 'examples\flow\_verify_drawio.svg'
    & $cli pdf $mmd $pdfOut | Out-Null
    $pdfCode = $LASTEXITCODE
    & $cli drawio $mmd $drOut | Out-Null
    $drCode = $LASTEXITCODE
    if ($pdfCode -eq 0 -and (Test-Path $pdfOut) -and ((Get-Content -Raw $pdfOut).StartsWith('%PDF-1.4'))) {
      Ok 'cli pdf -> %PDF-1.4 header'
    } else {
      Fail 'cli pdf'
    }
    if ($drCode -eq 0 -and (Test-Path $drOut) -and ((Get-Content -Raw $drOut) -match '<mxfile')) {
      Ok 'cli drawio -> mxfile'
      & $cli render $drOut $drSvg | Out-Null
      if ($LASTEXITCODE -eq 0 -and (Test-Path $drSvg) -and ((Get-Content -Raw $drSvg) -match '<svg')) {
        Ok 'cli render .drawio round-trip'
      } else {
        Fail 'cli render drawio'
      }
    } else {
      Fail 'cli drawio'
    }
    Remove-Item $pdfOut, $drOut, $drSvg -Force -ErrorAction SilentlyContinue

  # The proposal quotes the deps numbers; a new package changes them. Compare
  # against what the CLI just reported so a stale document fails here.
  $depsLine = ($depsRes | Select-Object -First 1)
  if ($depsLine -match '包 (\d+) · 依赖 (\d+) · 最大入度 (\d+) · 最大出度 (\d+)') {
    $needle = "$($Matches[1]) 包 / $($Matches[2]) 依赖 / 最大入度 $($Matches[3]) / 最大出度 $($Matches[4])"
    $propPath = Join-Path $root '申报书-2026-12.md'
    if ((Get-Content -Raw -Encoding UTF8 $propPath).Contains($needle)) {
      Ok ('proposal deps numbers match: ' + $needle)
    } else {
      Fail ('proposal deps numbers stale, expected: ' + $needle)
    }
  } else {
    Fail ('could not parse deps output: ' + $depsLine)
  }
    # chart / gantt / poster: the three content types beyond diagrams
    $sales = Join-Path $root 'examples\flow\sales.csv'
    $tasks = Join-Path $root 'examples\flow\plan.csv'
    $barSvg = Join-Path $root 'examples\flow\_v_bar.svg'
    $lineSvg = Join-Path $root 'examples\flow\_v_line.svg'
    $ganttSvg = Join-Path $root 'examples\flow\_v_gantt.svg'
    $posterSvg = Join-Path $root 'examples\flow\_v_poster.svg'
    if ((Test-Path $sales) -and (Test-Path $tasks)) {
      $null = & $cli chart $sales $barSvg 2>&1
      $null = & $cli chart $sales $lineSvg --algorithm line 2>&1
      $null = & $cli gantt $tasks $ganttSvg 2>&1
      $null = & $cli poster $posterSvg 2>&1
      $bar = Get-Content $barSvg -Raw
      $line = Get-Content $lineSvg -Raw
      $gantt = Get-Content $ganttSvg -Raw
      if ($bar -ne $line) {
        Ok ('cli chart: bar and line differ (' + (Get-Item $barSvg).Length + ' vs ' + (Get-Item $lineSvg).Length + ' bytes)')
      } else {
        Fail 'cli chart: bar and line produced identical SVG'
      }
      if (([regex]::Matches($gantt, '<rect')).Count -ge 5) {
        Ok ('cli gantt: ' + ([regex]::Matches($gantt, '<rect')).Count + ' rects')
      } else {
        Fail 'cli gantt: too few bars'
      }
    if (([regex]::Matches($gantt, '<line')).Count -ge 2) {
      Ok ('gantt axis: ' + ([regex]::Matches($gantt, '<line')).Count + ' ticks')
    } else {
      Fail 'gantt axis missing'
    }
    if (([regex]::Matches($bar, '<line')).Count -ge 2) {
      Ok ('chart Y axis: ' + ([regex]::Matches($bar, '<line')).Count + ' gridlines')
    } else {
      Fail 'chart Y axis gridlines missing'
    }    if (([regex]::Matches($bar, '<text')).Count -ge 8) {
      Ok ('chart labels: ' + ([regex]::Matches($bar, '<text')).Count + ' texts')
    } else {
      Fail 'chart labels missing'
    }      if ((Test-Path $posterSvg) -and ((Get-Item $posterSvg).Length -gt 200)) {
        Ok ('cli poster: ' + (Get-Item $posterSvg).Length + ' bytes')
      } else {
        Fail 'cli poster: empty'
      }
      Remove-Item $barSvg, $lineSvg, $ganttSvg, $posterSvg -Force -ErrorAction SilentlyContinue
    }
    Remove-Item $out -Force -ErrorAction SilentlyContinue
  } else {
    Fail 'cli binary or fixture missing'
  }
}
# --- artifact freshness -----------------------------------------------------
# dist must be newer than every source input, otherwise the shipped exe is
# stale. Checked after the build so it validates the end state.
Section 'artifact freshness'
$inputs = @(Get-ChildItem src -Filter *.mbt) + @(
  Get-Item -Path index.html
  Get-Item -Path style.css
  Get-Item -Path shell\launcher\main.rs
)
$artifacts = @(Get-Item dist\moondraw.html, dist\MoonDraw.exe -ErrorAction SilentlyContinue)
if ($artifacts.Count -lt 2) {
  if ($SkipBuild) {
    Ok 'dist artifacts not built (skipped with -SkipBuild)'
  } else {
    Fail 'dist artifacts missing (run tools/build-exe.ps1)'
  }
} else {
  $newestInput = $inputs | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  $oldestArtifact = $artifacts | Sort-Object LastWriteTime | Select-Object -First 1
  if ($newestInput.LastWriteTime -gt $oldestArtifact.LastWriteTime) {
    Fail ("{0} ({1:HH:mm:ss}) is newer than {2} ({3:HH:mm:ss}); artifacts are stale" -f `
        $newestInput.Name, $newestInput.LastWriteTime, $oldestArtifact.Name, $oldestArtifact.LastWriteTime)
  } else {
    Ok ("newest input {0} @ {1:HH:mm:ss}, oldest artifact {2} @ {3:HH:mm:ss}" -f `
        $newestInput.Name, $newestInput.LastWriteTime, $oldestArtifact.Name, $oldestArtifact.LastWriteTime)
  }
  $exeSize = (Get-Item dist\MoonDraw.exe).Length
  $htmlSize = (Get-Item dist\moondraw.html).Length
  Write-Host ("    MoonDraw.exe {0:N0} B  ·  moondraw.html {1:N0} B" -f $exeSize, $htmlSize)
}

# --- CLI exit codes ---------------------------------------------------------
# 0 success / 1 content problem / 2 usage error. Scripts depend on this, so it
# is verified rather than described.
Section 'cli exit codes'
$cliExe = Join-Path $root '_build\native\release\build\cli\cli.exe'
if (Test-Path $cliExe) {
  $cases = @(
    @{ Name = 'check cycle -> 1';   Args = @('check', (Join-Path $root 'examples\flow\cycle.mmd'));        Want = 1 }
    @{ Name = 'check acyclic -> 0'; Args = @('check', (Join-Path $root 'examples\flow\ticket.mmd'));       Want = 0 }
    @{ Name = 'render ok -> 0';     Args = @('render', (Join-Path $root 'examples\flow\ticket.mmd'), (Join-Path $root 'examples\flow\_verify_ec.svg')); Want = 0 }
    @{ Name = 'unknown cmd -> 2';   Args = @('nonsense');                                                   Want = 2 }
    @{ Name = 'missing input -> 2'; Args = @('render');                                                     Want = 2 }
  )
  foreach ($c in $cases) {
    $null = & $cliExe @($c.Args) 2>&1
    if ($LASTEXITCODE -eq $c.Want) {
      Ok ($c.Name)
    } else {
      Fail ($c.Name + ' (got ' + $LASTEXITCODE + ')')
    }
  }
  # bad input must be non-zero
  $badFile = Join-Path $root 'examples\flow\_verify_bad.mmd'
  Set-Content -Path $badFile -Value '' -Encoding UTF8
  $null = & $cliExe render $badFile (Join-Path $root 'examples\flow\_verify_bad.svg') 2>&1
  if ($LASTEXITCODE -eq 1) { Ok 'bad input -> 1' } else { Fail ('bad input expected 1, got ' + $LASTEXITCODE) }
  # unreadable input must give a readable message that names the path - never a
  # raw OSError trace.
  $missPath = Join-Path $root 'examples\flow\_verify_missing.mmd'
  $missOut = & $cliExe render $missPath (Join-Path $root 'examples\flow\_verify_missing.svg') 2>&1
  $missText = ($missOut | Out-String).Trim()
  if ($LASTEXITCODE -ne 1) {
    Fail ('missing input expected 1, got ' + $LASTEXITCODE)
  } elseif ($missText -match 'OSError') {
    Fail ('missing input leaked raw OSError: ' + $missText)
  } elseif (($missText -notmatch '无法读取') -or (-not $missText.Contains($missPath))) {
    Fail ('missing input message not readable or pathless: ' + $missText)
  } else {
    Ok 'missing input -> readable message with path, exit 1'
  }
  Remove-Item $badFile, (Join-Path $root 'examples\flow\_verify_bad.svg'), (Join-Path $root 'examples\flow\_verify_ec.svg'), (Join-Path $root 'examples\flow\_verify_missing.svg') -Force -ErrorAction SilentlyContinue
} else {
  Fail 'cli binary missing for exit-code checks'
}
# --- example fixtures must exist (a missing one breaks the CLI demos) ------
Section 'example fixtures'
$required = @(
  'examples\flow\ticket.mmd', 'examples\flow\cycle.mmd', 'examples\flow\plan.md',
  'examples\flow\sales.csv', 'examples\flow\plan.csv', 'examples\flow\sketch.txt'
)
$missing = @()
foreach ($rel in $required) {
  if (-not (Test-Path (Join-Path $root $rel))) { $missing += $rel }
}
if ($missing.Count -eq 0) {
  Ok ('all ' + $required.Count + ' fixtures present')
} else {
  Fail ('missing fixtures: ' + ($missing -join ', '))
}
# --- distribution licence (EPL-2.0 for the inlined ELK) ---------------------
# Both release paths inline ELK: docs/ (web) and dist/ (single file + exe).
# They must each carry the notice, and both are checked here so a regression in
# either script is caught.
Section 'distribution licence'
. (Join-Path $PSScriptRoot 'licence.ps1')

$artefacts = @(
  @{ Label = 'docs/index.html'; Path = (Join-Path $root 'docs\index.html'); Dir = (Join-Path $root 'docs'); Required = $true },
  @{ Label = 'dist/moondraw.html'; Path = (Join-Path $root 'dist\moondraw.html'); Dir = (Join-Path $root 'dist'); Required = $false }
)

foreach ($a in $artefacts) {
  if (-not (Test-Path $a.Path)) {
    if ($a.Required) {
      Fail ($a.Label + ' missing; run tools/publish-pages.ps1')
    } else {
      Ok ($a.Label + ' not built (skipped)')
    }
    continue
  }
  $html = Get-Content -Raw $a.Path
  $required = Get-RequiredLicenceStrings -Root $root
  $miss = @()
  foreach ($needle in $required) {
    if (-not $html.Contains($needle)) { $miss += $needle }
  }
  if ($miss.Count -eq 0) {
    Ok ($a.Label + ' carries all ' + $required.Count + ' licence strings')
  } else {
    Fail ($a.Label + ' missing: ' + ($miss -join '; '))
  }
}

# Licence files must ship next to each artefact that links to them.
$sidecars = Get-LicenceSidecars
foreach ($a in $artefacts) {
  if (-not (Test-Path $a.Dir)) { continue }
  $missingFiles = @()
  foreach ($n in $sidecars) {
    if (-not (Test-Path (Join-Path $a.Dir $n))) { $missingFiles += $n }
  }
  if ($missingFiles.Count -eq 0) {
    Ok ('sidecars ok in ' + $a.Dir)
  } else {
    Fail ('sidecars missing in ' + $a.Dir + ': ' + ($missingFiles -join ', '))
  }
}

# Being present locally is not enough: the file must be git-tracked, or Pages
# never serves it (this exact bug shipped once via a *.txt ignore rule).
$untracked = @()
foreach ($n in $sidecars) {
  $rel = 'docs/' + $n
  & git -C $root ls-files --error-unmatch $rel 2>&1 | Out-Null
  if ($LASTEXITCODE -ne 0) { $untracked += $rel }
}
if ($untracked.Count -eq 0) {
  Ok 'licence sidecars are git-tracked'
} else {
  Fail ('licence files exist but are not git-tracked: ' + ($untracked -join ', '))
}
# --- proposal metrics stay in sync with the tree ----------------------------
# These numbers drifted twice; deriving them from one script and checking here
# makes a stale document impossible to ship.
Section 'proposal metrics'
$sync = Join-Path $PSScriptRoot 'sync-metrics.ps1'
$out = & pwsh -NoProfile -File $sync -Check 2>&1
if ($LASTEXITCODE -eq 0) {
  Ok (($out | Select-Object -Last 1) -replace 'proposal metrics up to date: ', '')
} else {
  Fail ('proposal metrics stale; run tools/sync-metrics.ps1: ' + ($out -join ' '))
}
# --- version strings and generated examples ---------------------------------
Section 'versions and examples'
$out = & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'check-versions.ps1') 2>&1
if ($LASTEXITCODE -eq 0) { Ok 'version consistent' } else { Fail ('version mismatch: ' + ($out -join ' ')) }
$notes = & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'release-notes.ps1') 2>&1
if ($LASTEXITCODE -eq 0 -and (($notes -join "`n") -match '(?m)^##\s+\d+\.\d+\.\d+')) {
  Ok 'release notes extract from CHANGELOG'
} else {
  Fail ('release notes extraction failed: ' + ($notes -join ' '))
}
$out = & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'regen-examples.ps1') -Check 2>&1
if ($LASTEXITCODE -eq 0) { Ok 'examples match current CLI output' } else { Fail ('stale examples: ' + (($out | Where-Object { $_ -match 'STALE|FAIL' }) -join '; ')) }
# --- end-to-end -------------------------------------------------------------
if (-not $SkipE2E) {
  Section 'cdp end-to-end'
  pwsh -NoProfile -File tools\cdp-e2e.ps1
  if ($LASTEXITCODE -ne 0) { Fail 'cdp-e2e' }
}

Write-Host ""
if ($script:fail -eq 0) {
  Write-Host 'ALL CHECKS PASSED' -ForegroundColor Green
  exit 0
} else {
  Write-Host ("{0} CHECK(S) FAILED" -f $script:fail) -ForegroundColor Red
  exit 1
}
