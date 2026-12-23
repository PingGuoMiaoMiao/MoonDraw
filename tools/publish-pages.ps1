# Build the single-file app and publish it into docs/ for GitHub Pages.
# GitHub Pages serves static files only, so the built JS/CSS is inlined into one
# self-contained index.html — no asset paths, no build step on the server.

param(
  [string]$OutDir = 'docs'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'licence.ps1')
Set-Location $root

# Digest of everything the page is built from. Embedded in the page and checked
# in CI: if sources change without rebuilding docs/index.html, the digests
# differ. (Byte comparison of the compiled JS is not stable across MoonBit
# toolchain releases, so this digest is the stable contract.)
function Get-SourceDigest {
  param([string]$Root)
  $files = @(
    'moon.mod', 'index.html', 'style.css',
    'LICENSE', 'LICENSE-APACHE-2.0.txt', 'LICENSE-EPL-2.0.txt',
    'LICENSE-DISTRIBUTION.md', 'NOTICE-APACHE-2.0-moonbit-core.txt',
    'THIRD_PARTY.md', 'tools/licence.ps1'
  )
  $src = Join-Path $Root 'src'
  foreach ($p in (Get-ChildItem -Path $src -Recurse -File | Where-Object { $_.Extension -in '.mbt', '.pkg' })) {
    $rel = $p.FullName.Substring($Root.Length + 1).Replace('\', '/')
    $files += $rel
  }
  $arr = [string[]]@($files | ForEach-Object { $_.Replace('\', '/') })
  [Array]::Sort($arr, [StringComparer]::Ordinal)
  $sha = [Security.Cryptography.SHA256]::Create()
  $ms = New-Object IO.MemoryStream
  try {
    $nl = [byte[]](10)
    foreach ($rel in $arr) {
      $path = [IO.Path]::Combine($Root, $rel.Replace('/', [IO.Path]::DirectorySeparatorChar))
      $text = [IO.File]::ReadAllText($path)
      $norm = $text.Replace("`r`n", "`n").Replace("`r", "`n")
      $pb = [Text.Encoding]::UTF8.GetBytes($rel + "`n")
      $ms.Write($pb, 0, $pb.Length)
      $cb = [Text.Encoding]::UTF8.GetBytes($norm)
      $ms.Write($cb, 0, $cb.Length)
      $ms.Write($nl, 0, 1)
    }
    $hash = $sha.ComputeHash($ms.ToArray())
    return (($hash | ForEach-Object { $_.ToString('x2') }) -join '')
  } finally {
    $sha.Dispose()
    $ms.Dispose()
  }
}

Write-Host '[1/3] moon build --target js --release'
moon build --target js --release | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'moon build failed' }

$jsPath = Join-Path $root '_build/js/release/build/app/app.js'
if (-not (Test-Path $jsPath)) { throw "missing $jsPath" }

Write-Host '[2/3] inline js + css'
$js = Get-Content -Raw -Encoding UTF8 $jsPath
$css = Get-Content -Raw -Encoding UTF8 (Join-Path $root 'style.css')
$html = Get-Content -Raw -Encoding UTF8 (Join-Path $root 'index.html')

$html = $html.Replace('<link rel="stylesheet" href="style.css" />', "<style>`n$css`n</style>")
$html = $html.Replace('<script src="_build/js/release/build/app/app.js"></script>', "<script>`n$js`n</script>")
if ($html -match 'src="_build' -or $html -match 'href="style\.css"') {
  throw 'inlining failed: external references remain'
}

# Pages-specific head bits
$html = $html.Replace(
  '<title>MoonDraw',
  '<meta name="description" content="MoonDraw — 用 MoonBit 写的流程图 / 白板编辑器，纯前端，离线可用。" />' + "`n    " + '<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns=''http://www.w3.org/2000/svg'' viewBox=''0 0 32 32''%3E%3Crect width=''32'' height=''32'' rx=''8'' fill=''%232f6fed''/%3E%3Ctext x=''16'' y=''23'' font-size=''20'' font-family=''sans-serif'' fill=''white'' text-anchor=''middle''%3EM%3C/text%3E%3C/svg%3E" />' + "`n    " + '<title>MoonDraw'
)

# --- embedded licence notice (EPL-2.0 compliance for the inlined ELK) -------
Write-Host '[2.5/3] embed licence notice'

$html = Add-DistributionNotice -Root $root -Html $html
$n = Assert-DistributionNotice -Root $root -Html $html -Label 'docs/index.html'
Write-Host ("      licence notice embedded; {0} required strings verified" -f $n)

$outDir = Join-Path $root $OutDir
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$outFile = Join-Path $outDir 'index.html'
$digest = Get-SourceDigest -Root $root
if (-not $html.Contains('</head>')) { throw 'index.html has no </head>' }
$html = $html.Replace('</head>', "<!-- source-digest: $digest -->`n  </head>")
Write-Host ("      source digest: {0}" -f $digest)
[IO.File]::WriteAllText($outFile, $html, [Text.UTF8Encoding]::new($false))

# Ship the licence files next to the page so the links in the dialog resolve.
Copy-LicenceSidecars -Root $root -Destination $outDir

Write-Host '[3/3] verify'
if ($html -notmatch 'globalThis\.boot') { throw 'bundle does not export boot()' }
$size = (Get-Item $outFile).Length
Write-Host ("      {0}  {1:N0} bytes" -f (Join-Path $OutDir 'index.html'), $size)
Write-Host ("      self-contained: no external <script src> or <link href>: " +
  (-not ($html -match '<script src=' -or $html -match '<link rel="stylesheet"')))
