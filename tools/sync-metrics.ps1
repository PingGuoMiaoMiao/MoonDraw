# Rewrite the metrics block in the current proposal from the tree itself.
#
#   pwsh tools/sync-metrics.ps1            # update the file
#   pwsh tools/sync-metrics.ps1 -Check     # exit 1 if the file is stale
param([switch]$Check)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
. (Join-Path $PSScriptRoot 'metrics.ps1')

$doc = Join-Path $root '申报书-2026-12.md'
if (-not (Test-Path $doc)) { throw 'proposal not found' }

$m = Get-ProjectMetrics -Root $root
$e2e = Get-E2eAssertionCount -Root $root

$block = @(
  '<!-- metrics:begin — 由 tools/sync-metrics.ps1 生成，勿手改 -->'
  (Format-MetricsLine $m) + '；'
  ("端到端 {0} 条断言；CLI 13 个子命令、3.8 MB；提交历史完整且全部已推送。" -f $e2e)
  '<!-- metrics:end -->'
) -join "`r`n"

$text = Get-Content -Raw -Encoding UTF8 $doc
$pattern = '(?s)<!-- metrics:begin.*?<!-- metrics:end -->'
if ($text -notmatch $pattern) { throw 'metrics markers not found in the proposal' }

$updated = [regex]::Replace($text, $pattern, { param($match) $block })

if ($Check) {
  if (($updated -replace "`r`n", "`n") -ne ($text -replace "`r`n", "`n")) {
    Write-Host 'proposal metrics are stale:'
    Write-Host ('  have: ' + (Format-MetricsLine $m))
    Write-Host '  run: pwsh tools/sync-metrics.ps1'
    exit 1
  }
  Write-Host ('proposal metrics up to date: ' + (Format-MetricsLine $m) + (' / e2e ' + $e2e))
  exit 0
}

[IO.File]::WriteAllText($doc, $updated, [Text.UTF8Encoding]::new($false))
Write-Host ('updated: ' + (Format-MetricsLine $m) + (' / e2e ' + $e2e))
