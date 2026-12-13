# Project metrics, computed one way and reused everywhere.
#
# The proposal quotes line counts and test counts. Those drifted twice because
# they were typed by hand after the code had already changed (the second time
# by exactly +52, the number of #export_name lines added). Rather than patch the
# numbers again, everything derives from this file and `verify.ps1` fails when
# the document and the tree disagree.

function Get-ProjectMetrics {
  param([string]$Root)

  $files = & git -C $Root ls-files '*.mbt'
  if ($LASTEXITCODE -ne 0) { throw "git ls-files failed in $Root" }

  $total = 0
  $test = 0
  $code = 0
  $fileCount = 0
  foreach ($rel in $files) {
    $path = Join-Path $Root $rel
    if (-not (Test-Path $path)) { continue }
    $fileCount++
    $lines = [IO.File]::ReadAllLines($path)
    $total += $lines.Count
    $isTest = $rel -match 'wbtest|_test\.mbt'
    if ($isTest) { $test += $lines.Count }
    foreach ($l in $lines) {
      if ([string]::IsNullOrWhiteSpace($l)) { continue }
      if ($l.TrimStart() -match '^(//|///)') { continue }
      $code++
    }
  }

  return [ordered]@{
    Total  = $total
    Test   = $test
    Code   = $code
    Files  = $fileCount
  }
}

# The single line the proposal quotes, so document and script cannot diverge.
function Format-MetricsLine {
  param($m)
  return ('{0:N0} 物理行 / {1} 文件（其中测试 {2:N0} 行；去空行与注释后代码 {3:N0} 行）' -f `
    $m.Total, $m.Files, $m.Test, $m.Code)
}

function Get-E2eAssertionCount {
  param([string]$Root)
  $script = Join-Path $Root 'tools\cdp-e2e.ps1'
  if (-not (Test-Path $script)) { return 0 }
  return (Select-String -Path $script -Pattern "Assert '" | Measure-Object).Count
}
