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

# Native separators on every platform: `\` is not a path separator on Linux and
# broke this script in CI the first time it ran.
$ex = Join-Path $root 'examples' 'flow'

# One row per committed example SVG. Placeholders: {IN:name} -> examples/flow/name,
# {OUT} -> temp output path, {ROOT} -> repository root.
$cases = @(
  @{ Sub = 'render';     Out = 'ticket.svg';         Args = @('{IN:ticket.mmd}', '{OUT}') }
  @{ Sub = 'render';     Out = 'ticket-mrtree.svg';  Args = @('{IN:ticket.mmd}', '{OUT}', '--algorithm', 'mrtree') }
  @{ Sub = 'mindmap';    Out = 'plan.svg';           Args = @('{IN:plan.md}', '{OUT}') }
  @{ Sub = 'chart';      Out = 'chart-bar.svg';      Args = @('{IN:sales.csv}', '{OUT}') }
  @{ Sub = 'chart';      Out = 'chart-line.svg';     Args = @('{IN:sales.csv}', '{OUT}', '--algorithm', 'line') }
  @{ Sub = 'chart';      Out = 'chart-multi-bar.svg'; Args = @('{IN:sales-multi.csv}', '{OUT}') }
  @{ Sub = 'chart';      Out = 'chart-multi-line.svg'; Args = @('{IN:sales-multi.csv}', '{OUT}', '--algorithm', 'line') }
  @{ Sub = 'gantt';      Out = 'gantt.svg';          Args = @('{IN:plan.csv}', '{OUT}') }
  @{ Sub = 'gantt';      Out = 'gantt-deps.svg';     Args = @('{IN:plan-deps.csv}', '{OUT}') }
  @{ Sub = 'render';     Out = 'shapes.svg';         Args = @('{IN:shapes.mmd}', '{OUT}') }
  @{ Sub = 'whiteboard'; Out = 'whiteboard.svg';     Args = @('{IN:sketch.txt}', '{OUT}') }
  @{ Sub = 'render';     Out = 'rotated.svg';        Args = @('{IN:rotated.moondraw}', '{OUT}') }
  @{ Sub = 'render';     Out = '_from_moondraw.svg'; Args = @('{IN:sample.moondraw}', '{OUT}') }
  @{ Sub = 'poster';     Out = 'poster.svg';         Args = @('{OUT}') }
  @{ Sub = 'deps';       Out = 'deps.svg';           Args = @('{ROOT}', '{OUT}') }
  @{ Sub = 'mermaid';    Out = 'ticket-export.mmd'; Args = @('{IN:ticket.mmd}', '{OUT}') }
  @{ Sub = 'mermaid';    Out = 'shapes-export.mmd'; Args = @('{IN:shapes.mmd}', '{OUT}') }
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
    $argsList = @($c.Args | ForEach-Object {
      if ($_ -eq '{OUT}') { $outPath }
      elseif ($_ -eq '{ROOT}') { $root }
      elseif ($_ -like '{IN:*}') { Join-Path $ex ($_ -replace '^\{IN:(.+)\}$', '$1') }
      else { $_ }
    })

    $null = & $cli $c.Sub @argsList 2>&1
    if ($LASTEXITCODE -ne 0) {
      Write-Host ("FAIL: moondraw {0} {1} exit {2}" -f $c.Sub, $c.Out, $LASTEXITCODE)
      $bad++
      continue
    }

    $repoPath = Join-Path $ex $c.Out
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
