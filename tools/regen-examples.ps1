# Regenerate the example SVGs from their sources with the current CLI.
#
# The committed examples drifted from the renderer twice (Y-axis ticks, edge
# routing). They are generated, and CI runs `-Check` to fail when the checked-in
# files no longer match what the CLI produces today.
#
#   pwsh tools/regen-examples.ps1          # rewrite examples/flow/*.svg
#   pwsh tools/regen-examples.ps1 -Check   # compare only, exit 1 on drift

param([switch]$Check)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$cli = Join-Path $root '_build\native\release\build\cli\cli.exe'
if (-not (Test-Path $cli)) {
  moon build src/cli --target native --release | Out-Null
  if ($LASTEXITCODE -ne 0) { throw 'moon build src/cli --target native --release failed' }
}

$ex = 'examples\flow'

# One row per committed example SVG. `{OUT}` is replaced by the temp output path.
$cases = @(
  @{ Sub = 'render';     Out = 'ticket.svg';           Args = @("$ex\ticket.mmd", '{OUT}') }
  @{ Sub = 'render';     Out = 'ticket-mrtree.svg';    Args = @("$ex\ticket.mmd", '{OUT}', '--algorithm', 'mrtree') }
  @{ Sub = 'mindmap';    Out = 'plan.svg';             Args = @("$ex\plan.md", '{OUT}') }
  @{ Sub = 'chart';      Out = 'chart-bar.svg';        Args = @("$ex\sales.csv", '{OUT}') }
  @{ Sub = 'chart';      Out = 'chart-line.svg';       Args = @("$ex\sales.csv", '{OUT}', '--algorithm', 'line') }
  @{ Sub = 'gantt';      Out = 'gantt.svg';            Args = @("$ex\plan.csv", '{OUT}') }
  @{ Sub = 'whiteboard'; Out = 'whiteboard.svg';       Args = @("$ex\sketch.txt", '{OUT}') }
  @{ Sub = 'render';     Out = 'rotated.svg';          Args = @("$ex\rotated.moondraw", '{OUT}') }
  @{ Sub = 'render';     Out = '_from_moondraw.svg';   Args = @("$ex\sample.moondraw", '{OUT}') }
  @{ Sub = 'poster';     Out = 'poster.svg';           Args = @('{OUT}') }
  @{ Sub = 'deps';       Out = 'deps.svg';             Args = @($root, '{OUT}') }
)

$tmp = Join-Path ([IO.Path]::GetTempPath()) ('moondraw-regen-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tmp | Out-Null
$bad = 0

function Normalize([string]$s) {
  if ($null -eq $s) { return $null }
  return ($s -replace "`r`n", "`n")
}

try {
  foreach ($c in $cases) {
    $outPath = Join-Path $tmp $c.Out
    $argsList = @($c.Args | ForEach-Object { if ($_ -eq '{OUT}') { $outPath } else { $_ } })

    $null = & $cli $c.Sub @argsList 2>&1
    if ($LASTEXITCODE -ne 0) {
      Write-Host ("FAIL: moondraw {0} {1} exit {2}" -f $c.Sub, $c.Out, $LASTEXITCODE)
      $bad++
      continue
    }

    $repoPath = Join-Path $root (Join-Path $ex $c.Out)
    if ($Check) {
      $fresh = Normalize (Get-Content -Raw $outPath)
      $committed = if (Test-Path $repoPath) { Normalize (Get-Content -Raw $repoPath) } else { $null }
      if ($fresh -ceq $committed) {
        Write-Host ("OK  " + $c.Out)
      } else {
        Write-Host ("STALE " + $c.Out + " (differs from current CLI output; run tools/regen-examples.ps1)")
        $bad++
      }
    } else {
      Copy-Item $outPath $repoPath -Force
      Write-Host ("wrote " + $c.Out)
    }
  }
} finally {
  Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($bad -gt 0) { exit 1 }
exit 0
