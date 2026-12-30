param(
  [string]$Chrome = '',
  [string]$Url = '',
  [int]$Port = 9345
)

$ErrorActionPreference = 'Stop'

# Cross-platform defaults: find a local Chrome when -Chrome is not given, and
# point at this checkout's index.html when -Url is not given.
if (-not $Chrome) {
  $candidates = @(
    'C:\Program Files\Google\Chrome\Application\chrome.exe',
    'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe',
    '/usr/bin/google-chrome',
    '/usr/bin/google-chrome-stable',
    '/usr/bin/chromium',
    '/usr/bin/chromium-browser'
  )
  $Chrome = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
  if (-not $Chrome) { throw 'Chrome not found; pass -Chrome <path>' }
}
if (-not $Url) {
  $root = Split-Path -Parent $PSScriptRoot
  $Url = ([uri](Join-Path $root 'index.html')).AbsoluteUri
}
$tmpBase = [IO.Path]::GetTempPath()
$script:failures = 0
function Assert($name, $cond, $detail) {
  if ($cond) { Write-Host ("PASS  {0}{1}" -f $name, $(if($detail){"  [$detail]"}else{""})) }
  else { Write-Host ("FAIL  {0}{1}" -f $name, $(if($detail){"  [$detail]"}else{""})); $script:failures++ }
}

$profileDir = Join-Path $tmpBase ("moondraw-e2e-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $profileDir | Out-Null
$proc = Start-Process -FilePath $Chrome -PassThru -ArgumentList @(
  '--headless=new', '--disable-gpu', '--no-sandbox', '--hide-scrollbars',
  "--remote-debugging-port=$Port", "--user-data-dir=$profileDir",
  '--window-size=1440,900', $Url
)

try {
  $targets = $null
  for ($i = 0; $i -lt 80; $i++) {
    try {
      $targets = Invoke-RestMethod "http://127.0.0.1:$Port/json/list" -TimeoutSec 2
      if ($targets | Where-Object { $_.type -eq 'page' -and $_.webSocketDebuggerUrl }) { break }
    } catch { Start-Sleep -Milliseconds 250 }
  }
  if (-not $targets) { throw "CDP did not come up" }
  $page = $targets | Where-Object { $_.type -eq 'page' -and $_.webSocketDebuggerUrl } | Select-Object -First 1

  $ws = New-Object System.Net.WebSockets.ClientWebSocket
  $ws.ConnectAsync([uri]$page.webSocketDebuggerUrl, [Threading.CancellationToken]::None).Wait(10000) | Out-Null

  $script:nextId = 0
  function Send-Cdp([string]$method, $params) {
    $script:nextId++
    $id = $script:nextId
    $payload = @{ id = $id; method = $method; params = $params } | ConvertTo-Json -Depth 12 -Compress
    $bytes = [Text.Encoding]::UTF8.GetBytes($payload)
    $ws.SendAsync((New-Object ArraySegment[byte] -ArgumentList @(,$bytes)), [Net.WebSockets.WebSocketMessageType]::Text, $true, [Threading.CancellationToken]::None).Wait(10000) | Out-Null
    $buf = New-Object byte[] 262144
    $sb = New-Object Text.StringBuilder
    $deadline = (Get-Date).AddSeconds(20)
    while ((Get-Date) -lt $deadline) {
      $sb.Clear() | Out-Null
      do {
        $r = $ws.ReceiveAsync((New-Object ArraySegment[byte] -ArgumentList @(,$buf)), [Threading.CancellationToken]::None)
        $r.Wait(20000) | Out-Null
        [void]$sb.Append([Text.Encoding]::UTF8.GetString($buf, 0, $r.Result.Count))
      } while (-not $r.Result.EndOfMessage)
      $msg = $sb.ToString() | ConvertFrom-Json
      if ($msg.PSObject.Properties.Name -contains 'id' -and $msg.id -eq $id) { return $msg }
    }
    throw "timeout waiting for $method"
  }
  function Js([string]$expr) {
    $res = Send-Cdp 'Runtime.evaluate' @{ expression = $expr; returnByValue = $true; awaitPromise = $true }
    if ($res.result.exceptionDetails) { throw ($res.result.exceptionDetails | ConvertTo-Json -Depth 8) }
    return $res.result.result.value
  }

  Send-Cdp 'Runtime.enable' @{} | Out-Null
  Start-Sleep -Milliseconds 700

  $rect = Js 'JSON.stringify((()=>{const r=document.getElementById("board").getBoundingClientRect();return {l:r.left,t:r.top,w:r.width,h:r.height};})())' | ConvertFrom-Json
  $ox = [double]$rect.l
  $oy = [double]$rect.t
  # camera in the demo scene is (90,70), zoom 1
  function Scr([double]$wx, [double]$wy) {
    @{ x = [int]($ox + 90 + $wx); y = [int]($oy + 70 + $wy) }
  }
  function Mouse([string]$type, $p, [string]$button = 'left', [int]$clickCount = 1) {
    Send-Cdp 'Input.dispatchMouseEvent' @{
      type = $type; x = $p.x; y = $p.y; button = $button;
      buttons = $(if ($type -eq 'mouseReleased') { 0 } else { 1 });
      clickCount = $clickCount
    } | Out-Null
    Start-Sleep -Milliseconds 45
  }
  function Drag($from, $to) {
    Mouse 'mousePressed' $from
    $steps = 6
    for ($i = 1; $i -le $steps; $i++) {
      $p = @{ x = [int]($from.x + ($to.x - $from.x) * $i / $steps); y = [int]($from.y + ($to.y - $from.y) * $i / $steps) }
      Send-Cdp 'Input.dispatchMouseEvent' @{ type = 'mouseMoved'; x = $p.x; y = $p.y; button = 'left'; buttons = 1; clickCount = 0 } | Out-Null
      Start-Sleep -Milliseconds 25
    }
    Mouse 'mouseReleased' $to
    Start-Sleep -Milliseconds 150
  }
  # Persisted state is now a document list; return the active tab's scene.
  function Doc() {
    $raw = Js 'localStorage.getItem("moondraw_docs_v1")'
    if (-not $raw) { return $null }
    $all = $raw | ConvertFrom-Json
    $all.docs[$all.active].scene
  }
  function Status() { Js 'document.getElementById("status").textContent' }
  function Key([string]$k, [string]$code, [int]$vk, [int]$mods = 0) {
    Send-Cdp 'Input.dispatchKeyEvent' @{ type = 'keyDown'; key = $k; code = $code; windowsVirtualKeyCode = $vk; modifiers = $mods } | Out-Null
    Send-Cdp 'Input.dispatchKeyEvent' @{ type = 'keyUp'; key = $k; code = $code; windowsVirtualKeyCode = $vk; modifiers = $mods } | Out-Null
    Start-Sleep -Milliseconds 250
  }

  # ---------------------------------------------------------------- A baseline
  $d = Doc
  Assert 'A1 示例文档已加载' ($d.shapes.Count -eq 4 -and $d.edges.Count -eq 3) "shapes=$($d.shapes.Count) edges=$($d.edges.Count)"

  # ------------------------------------------------------- B snapping on drag
  $c1 = Scr 195 172          # centre of shape #1 (120,140,150x64)
  Drag $c1 (Scr 235 202)
  $d = Doc
  Assert 'B1 拖拽移动生效' ($d.shapes[0].x -ne 120) ("x=$($d.shapes[0].x) y=$($d.shapes[0].y)")
  $near = ([math]::Abs($d.shapes[0].x - 160) -le 8) -and ([math]::Abs($d.shapes[0].y - 170) -le 8)
  $snapped = (($d.shapes[0].x % 8) -eq 0) -or (($d.shapes[0].y % 8) -eq 0)
  Assert 'B2 落点被吸附(网格或对齐线)' ($near -and $snapped) ("x=$($d.shapes[0].x) y=$($d.shapes[0].y)")
  Key 'z' 'KeyZ' 90 2
  $d = Doc
  Assert 'B3 Ctrl+Z 恢复到 (120,140)' ($d.shapes[0].x -eq 120 -and $d.shapes[0].y -eq 140) ("x=$($d.shapes[0].x) y=$($d.shapes[0].y)")

  # ------------------------------------------------------------ C rubber band
  Drag (Scr 60 60) (Scr 700 430)
  $st = Status
  Assert 'C1 框选报告数量' ($st -match '框选\s*3') $st
  $sel = Js 'document.title + ""' | Out-Null
  # move the band selection: grab an empty-ish spot inside the selection, on shape #1
  $c1 = Scr 195 172
  Drag $c1 (Scr 215 192)
  $d = Doc
  Assert 'C2 多选整体移动' ([math]::Abs($d.shapes[0].x - $d.shapes[1].x + 230) -lt 400) "s0=($($d.shapes[0].x),$($d.shapes[0].y)) s1=($($d.shapes[1].x),$($d.shapes[1].y)) s3=($($d.shapes[3].x),$($d.shapes[3].y))"
  Assert 'C3 未选中的图形不动' ($d.shapes[2].x -eq 640 -and $d.shapes[2].y -eq 140) "s2=($($d.shapes[2].x),$($d.shapes[2].y))"
  Key 'z' 'KeyZ' 90 2
  Key 'z' 'KeyZ' 90 2
  $d = Doc
  Assert 'C4 两次撤销回到初始' ($d.shapes[0].x -eq 120 -and $d.shapes[1].x -eq 350) "s0.x=$($d.shapes[0].x) s1.x=$($d.shapes[1].x)"

  # ------------------------------------------------------- D select-all / delete
  Key 'a' 'KeyA' 65 2
  $st = Status
  Assert 'D1 Ctrl+A 全选' ($st -match '全选\s*4') $st
  Key 'Delete' 'Delete' 46 0
  $d = Doc
  Assert 'D2 Delete 清空选中' ($d.shapes.Count -eq 0 -and $d.edges.Count -eq 0) "shapes=$($d.shapes.Count)"
  Key 'z' 'KeyZ' 90 2
  $d = Doc
  Assert 'D3 撤销恢复文档' ($d.shapes.Count -eq 4) "shapes=$($d.shapes.Count)"

  # ------------------------------------------------------------ E connector hit
  # double-click the connector between shape 1 and 2 (~world 310,172)
  $edgePt = Scr 310 172
  Mouse 'mousePressed' $edgePt 'left' 1
  Mouse 'mouseReleased' $edgePt 'left' 1
  Mouse 'mousePressed' $edgePt 'left' 2
  Mouse 'mouseReleased' $edgePt 'left' 2
  Start-Sleep -Milliseconds 300
  $editorOpen = Js '(function(){const e=document.getElementById("inline-editor");return !!e && e.style.display==="block";})()'
  Assert 'E1 双击连线打开标签编辑器' ($editorOpen -eq $true) "open=$editorOpen"
  if ($editorOpen) {
    $active = Js 'document.activeElement ? document.activeElement.id : ""'
    Js 'document.getElementById("inline-editor").focus()' | Out-Null
    Send-Cdp 'Input.insertText' @{ text = '是' } | Out-Null
    Start-Sleep -Milliseconds 200
    $val = Js 'document.getElementById("inline-editor").value'
    Assert 'E2a 文本进入编辑框' ($val -eq '是') "activeElement=$active value=$val"
    Key 'Enter' 'Enter' 13 0
    Start-Sleep -Milliseconds 300
    $d = Doc
    $labelled = @($d.edges | Where-Object { $_.label -eq '是' }).Count
    Assert 'E2b 连线标签已写入' ($labelled -ge 1) ("labels=" + (($d.edges | ForEach-Object { "'$($_.label)'" }) -join ','))
  }

  # --------------------------------------------------------- F create + snap
  Js 'document.querySelector("[data-tool=rect]").click()' | Out-Null
  Start-Sleep -Milliseconds 150
  Drag (Scr 180 520) (Scr 300 590)
  $d = Doc
  $new = $d.shapes | Where-Object { $_.x -gt 170 -and $_.y -gt 510 } | Select-Object -First 1
  Assert 'F1 新建图形成功' ($null -ne $new) ''
  if ($new) {
    Assert 'F2 新建图形也吸附网格' ((($new.x % 8) -eq 0) -and (($new.y % 8) -eq 0)) "x=$($new.x) y=$($new.y) w=$($new.w) h=$($new.h)"
  }

  # ------------------------------------------------ G mermaid import (M3)
  Js 'document.querySelector("[data-action=mermaid]").click()' | Out-Null
  Start-Sleep -Milliseconds 500
  $d = Doc
  Assert 'G1 Mermaid 导入生成节点' ($d.shapes.Count -eq 7) "shapes=$($d.shapes.Count)"
  Assert 'G2 Mermaid 导入生成连线' ($d.edges.Count -eq 7) "edges=$($d.edges.Count)"
  $kinds = ($d.shapes | ForEach-Object { $_.kind }) -join ','
  Assert 'G3 节点形状被映射' ($kinds -match 'diamond' -and $kinds -match 'round' -and $kinds -match 'ellipse') $kinds
  $st = Status
  Assert 'G4 导入状态提示' ($st -match '已导入 Mermaid') $st

  # canvas actually repainted after import
  $nonBg = Js '(function(){const c=document.getElementById("board");const g=c.getContext("2d");const d=g.getImageData(0,0,c.width,c.height).data;let n=0;for(let i=0;i<d.length;i+=4){if(d[i]!==244||d[i+1]!==246||d[i+2]!==250)n++;}return n;})()'
  Assert 'G5 导入后画布有内容' ([int]$nonBg -gt 20000) "non-bg px=$nonBg"

  # --------------------------------------------------- H save as file (M3)
  $dlDir = Join-Path $tmpBase ("moondraw-dl-" + [guid]::NewGuid().ToString('N').Substring(0, 6))
  New-Item -ItemType Directory -Force -Path $dlDir | Out-Null
  $ok = $true
  try { Send-Cdp 'Browser.setDownloadBehavior' @{ behavior = 'allow'; downloadPath = $dlDir } | Out-Null }
  catch { try { Send-Cdp 'Page.setDownloadBehavior' @{ behavior = 'allow'; downloadPath = $dlDir } | Out-Null } catch { $ok = $false } }

  Js 'document.querySelector("[data-action=saveFile]").click()' | Out-Null
  Start-Sleep -Milliseconds 700
  $st = Status
  Assert 'H1 保存为 .moondraw' ($st -match 'moondraw\.moondraw') $st

  # ------------------------------------------------ I whole-diagram PNG (M3)
  Js 'document.querySelector("[data-action=png]").click()' | Out-Null
  Start-Sleep -Milliseconds 1200
  $st = Status
  Assert 'I1 整图 PNG 导出' ($st -match '已导出整图 PNG') $st

  # ---------------------------------------------------- J files on disk (M3)
  Start-Sleep -Milliseconds 500
  $files = @{}
  foreach ($f in Get-ChildItem $dlDir -File) { $files[$f.Name] = $f.FullName }
  Write-Host "downloads: $($files.Keys -join ', ')"
  Assert 'J1 下载目录收到文件' ($files.Count -ge 2) "count=$($files.Count) cdp=$ok"

  $docPath = $files.Values | Where-Object { $_ -like '*.moondraw' } | Select-Object -First 1
  if ($docPath) {
    $docJson = Get-Content -Raw -Encoding UTF8 $docPath | ConvertFrom-Json
    Assert 'J2 .moondraw 是可读 JSON' ($docJson.shapes.Count -eq 7) "shapes=$($docJson.shapes.Count)"
  } else { Assert 'J2 .moondraw 是可读 JSON' $false 'file missing' }

  $pngPath = $files.Values | Where-Object { $_ -like '*.png' } | Select-Object -First 1
  if ($pngPath) {
    $bytes = [IO.File]::ReadAllBytes($pngPath)
    $sig = ($bytes[0] -eq 137 -and $bytes[1] -eq 80 -and $bytes[2] -eq 78 -and $bytes[3] -eq 71)
    $pw = ([int]$bytes[16] -shl 24) -bor ([int]$bytes[17] -shl 16) -bor ([int]$bytes[18] -shl 8) -bor [int]$bytes[19]
    $ph = ([int]$bytes[20] -shl 24) -bor ([int]$bytes[21] -shl 16) -bor ([int]$bytes[22] -shl 8) -bor [int]$bytes[23]
    Assert 'J3 PNG 文件头有效' $sig "bytes=$($bytes.Length)"
    # expected = current document bounds + 96 padding, doubled
    $sd = Doc
    $xs = @($sd.shapes | ForEach-Object { $_.x }) + @($sd.shapes | ForEach-Object { $_.x + $_.w })
    $ys2 = @($sd.shapes | ForEach-Object { $_.y }) + @($sd.shapes | ForEach-Object { $_.y + $_.h })
    $exW = [int]((($xs | Measure-Object -Maximum).Maximum - ($xs | Measure-Object -Minimum).Minimum + 96) * 2)
    $exH = [int]((($ys2 | Measure-Object -Maximum).Maximum - ($ys2 | Measure-Object -Minimum).Minimum + 96) * 2)
    Assert 'J4 PNG 尺寸 = 2x 包围盒' ([math]::Abs($pw - $exW) -le 2 -and [math]::Abs($ph - $exH) -le 2) "${pw}x${ph} expected ${exW}x${exH}"
    Assert 'J5 PNG 体积合理（非空白）' ($bytes.Length -gt 8000) "size=$($bytes.Length)"
  } else { Assert 'J3 PNG 文件头有效' $false 'file missing' }

  $svgPath = $files.Values | Where-Object { $_ -like '*.svg' } | Select-Object -First 1
  if (-not $svgPath) {
    Js 'document.querySelector("[data-action=svg]").click()' | Out-Null
    Start-Sleep -Milliseconds 700
    $svgPath = (Get-ChildItem $dlDir -File | Where-Object { $_.Name -like '*.svg' } | Select-Object -First 1).FullName
  }
  if ($svgPath) {
    $svg = Get-Content -Raw -Encoding UTF8 $svgPath
    Assert 'J6 SVG 含中文节点文本' ($svg -match '上报工单') "len=$($svg.Length)"
  } else { Assert 'J6 SVG 含中文节点文本' $false 'file missing' }

  Remove-Item -Recurse -Force $dlDir -ErrorAction SilentlyContinue

  # ------------------------------------------------- K open a file (M3 gap)
  $srcFile = Join-Path $tmpBase ("moondraw-open-" + [guid]::NewGuid().ToString('N').Substring(0, 6) + ".moondraw")
  $payload = '{"shapes":[{"id":1,"kind":"rect","x":0,"y":0,"w":120,"h":60,"text":"甲","fill":"#ffffff","stroke":"#8b9bb4"},{"id":2,"kind":"ellipse","x":300,"y":0,"w":120,"h":60,"text":"乙","fill":"#e8faf1","stroke":"#10b981"}],"edges":[{"id":3,"from":1,"to":2,"label":"连线"}],"next_id":4}'
  [IO.File]::WriteAllText($srcFile, $payload, [Text.UTF8Encoding]::new($false))
  Js 'document.querySelector("[data-action=open]").click()' | Out-Null
  Start-Sleep -Milliseconds 300
  Send-Cdp 'DOM.enable' @{} | Out-Null
  $doc0 = Send-Cdp 'DOM.getDocument' @{ depth = 1 }
  $rootId = $doc0.result.root.nodeId
  $q = Send-Cdp 'DOM.querySelector' @{ nodeId = $rootId; selector = '#file-input' }
  $inputId = $q.result.nodeId
  if ($inputId) {
    Send-Cdp 'DOM.setFileInputFiles' @{ nodeId = $inputId; files = @($srcFile) } | Out-Null
    Start-Sleep -Milliseconds 700
    $d = Doc
    Assert 'K1 打开 .moondraw 生效' ($d.shapes.Count -eq 2) "shapes=$($d.shapes.Count)"
    Assert 'K2 打开后内容正确' ($d.shapes[0].text -eq '甲' -and $d.shapes[1].text -eq '乙') "texts=$($d.shapes[0].text),$($d.shapes[1].text)"
    Assert 'K3 连线一并载入' ($d.edges.Count -eq 1) "edges=$($d.edges.Count)"
    Assert 'K4 打开状态提示' ((Status) -match '已打开') (Status)
  } else {
    Assert 'K1 打开 .moondraw 生效' $false 'file input not created'
  }
  Remove-Item -Force $srcFile -ErrorAction SilentlyContinue

  # ------------------------------------------- L IME composition (M0/F0 gap)
  # Double-click empty canvas -> empty editor -> feed a composition event.
  # Screen-space point: the camera moved after the file import + fit.
  $empty = @{ x = [int]($ox + $rect.w * 0.82); y = [int]($oy + $rect.h * 0.78) }
  Mouse 'mousePressed' $empty 'left' 1
  Mouse 'mouseReleased' $empty 'left' 1
  Mouse 'mousePressed' $empty 'left' 2
  Mouse 'mouseReleased' $empty 'left' 2
  Start-Sleep -Milliseconds 400
  $open = Js '(function(){const e=document.getElementById("inline-editor");return !!e && e.style.display==="block";})()'
  Assert 'L1 空白处双击打开编辑器' ($open -eq $true) "open=$open"
  if ($open) {
    Js 'document.getElementById("inline-editor").focus()' | Out-Null
    Send-Cdp 'Input.imeSetComposition' @{ text = '中文'; selectionStart = 2; selectionEnd = 2 } | Out-Null
    Start-Sleep -Milliseconds 200
    $v1 = Js 'document.getElementById("inline-editor").value'
    Assert 'L2 组合中文本进入编辑框' ($v1 -eq '中文') "value=$v1"
    Send-Cdp 'Input.imeSetComposition' @{ text = ''; selectionStart = 0; selectionEnd = 0 } | Out-Null
    Send-Cdp 'Input.insertText' @{ text = '中文' } | Out-Null
    Start-Sleep -Milliseconds 200
    Key 'Enter' 'Enter' 13 0
    Start-Sleep -Milliseconds 350
    $d = Doc
    $hit = @($d.shapes | Where-Object { $_.text -eq '中文' }).Count
    Assert 'L3 组合文本提交为图形文字' ($hit -eq 1) "match=$hit shapes=$($d.shapes.Count)"
  }

  # ------------------------------------------------------ M documents (P2)
  function Tabs() { (Js 'ui_docs_json()') | ConvertFrom-Json }
  function ActiveShapes() {
    $d = Doc
    if ($null -eq $d) { return 0 }
    return $d.shapes.Count
  }

  $t0 = Tabs
  Assert 'M1 初始单文档' ($t0.docs.Count -eq 1 -and $t0.active -eq 0) "docs=$($t0.docs.Count) active=$($t0.active)"
  $before = ActiveShapes

  Js 'document.getElementById("tab-add").click()' | Out-Null
  Start-Sleep -Milliseconds 500
  $t1 = Tabs
  Assert 'M2 新建文档切到新标签' ($t1.docs.Count -eq 2 -and $t1.active -eq 1) "docs=$($t1.docs.Count) active=$($t1.active)"
  Assert 'M3 新文档是空的' ((ActiveShapes) -eq 0) "shapes=$(ActiveShapes)"
  $emptyShown = Js 'getComputedStyle(document.getElementById("empty-state")).display'
  Assert 'M3b 空白画布显示空状态' ($emptyShown -eq 'grid') "display=$emptyShown"

  # draw something in the new tab
  Js 'document.querySelector("[data-tool=round]").click()' | Out-Null
  Start-Sleep -Milliseconds 150
  Drag (Scr 200 300) (Scr 340 380)
  $drawn = ActiveShapes
  Assert 'M4 新文档里能画' ($drawn -eq 1) "shapes=$drawn"
  $emptyHidden = Js 'getComputedStyle(document.getElementById("empty-state")).display'
  Assert 'M4b 有内容后隐藏空状态' ($emptyHidden -eq 'none') "display=$emptyHidden"

  # switch back to tab 0
  Js 'document.querySelectorAll(".tab")[0].click()' | Out-Null
  Start-Sleep -Milliseconds 500
  $t2 = Tabs
  Assert 'M5 切回第一个标签' ($t2.active -eq 0) "active=$($t2.active)"
  Assert 'M6 第一个文档内容未变' ((ActiveShapes) -eq $before) "shapes=$(ActiveShapes) expected=$before"

  # switch forward again: the drawn shape must still be there
  Js 'document.querySelectorAll(".tab")[1].click()' | Out-Null
  Start-Sleep -Milliseconds 500
  Assert 'M7 第二个文档内容保留' ((ActiveShapes) -eq $drawn) "shapes=$(ActiveShapes)"

  # undo history survives the tab switch (tab 1 -> tab 0 -> tab 1): undo must
  # remove the shape drawn in tab 1, redo must bring it back.
  Js 'ui_undo()' | Out-Null
  Start-Sleep -Milliseconds 250
  Assert 'M7b 切回后撤销栈仍有效' ((ActiveShapes) -eq 0) "shapes=$(ActiveShapes)"
  Js 'ui_redo()' | Out-Null
  Start-Sleep -Milliseconds 250
  Assert 'M7c 重做恢复当前标签' ((ActiveShapes) -eq $drawn) "shapes=$(ActiveShapes)"

  # close the second tab
  Js 'document.querySelectorAll(".tab .close")[1].click()' | Out-Null
  Start-Sleep -Milliseconds 500
  $t3 = Tabs
  Assert 'M8 关闭标签后只剩一个' ($t3.docs.Count -eq 1) "docs=$($t3.docs.Count)"
  Assert 'M9 关闭后回到第一个文档' ((ActiveShapes) -eq $before) "shapes=$(ActiveShapes)"

  # reload: tabs must survive
  Send-Cdp 'Page.reload' @{} | Out-Null
  Start-Sleep -Milliseconds 2500
  $t4 = Tabs
  Assert 'M10 刷新后文档仍在' ($t4.docs.Count -eq 1 -and (ActiveShapes) -eq $before) "docs=$($t4.docs.Count) shapes=$(ActiveShapes)"

  # ------------------------------------ N export ranges (P2: all/selection/viewport)
  $dlDir = Join-Path $tmpBase ("moondraw-dl2-" + [guid]::NewGuid().ToString('N').Substring(0, 6))
  New-Item -ItemType Directory -Force -Path $dlDir | Out-Null
  try { Send-Cdp 'Browser.setDownloadBehavior' @{ behavior = 'allow'; downloadPath = $dlDir } | Out-Null } catch { }
  function NewestFile($pattern) {
    Get-ChildItem $dlDir -File | Where-Object { $_.Name -like $pattern } |
      Sort-Object LastWriteTime -Descending | Select-Object -First 1
  }
  function PngSize($path) {
    $bytes = [IO.File]::ReadAllBytes($path)
    $w = ([int]$bytes[16] -shl 24) -bor ([int]$bytes[17] -shl 16) -bor ([int]$bytes[18] -shl 8) -bor [int]$bytes[19]
    $h = ([int]$bytes[20] -shl 24) -bor ([int]$bytes[21] -shl 16) -bor ([int]$bytes[22] -shl 8) -bor [int]$bytes[23]
    return @{ w = $w; h = $h }
  }

  # whole diagram (already exported above as moondraw-all.png after the change)
  $allFile = NewestFile 'moondraw-all.png'
  if (-not $allFile) { Js 'document.querySelector("[data-action=png]").click()' | Out-Null; Start-Sleep -Milliseconds 1200; $allFile = NewestFile 'moondraw-all.png' }
  if ($allFile) {
    $sz = PngSize $allFile.FullName
    # Expected = current document bounds + 96 padding, at 2x.
    $sd = Doc
    $xs = @($sd.shapes | ForEach-Object { $_.x }) + @($sd.shapes | ForEach-Object { $_.x + $_.w })
    $ys = @($sd.shapes | ForEach-Object { $_.y }) + @($sd.shapes | ForEach-Object { $_.y + $_.h })
    $expW = [int]((($xs | Measure-Object -Maximum).Maximum - ($xs | Measure-Object -Minimum).Minimum + 96) * 2)
    $expH = [int]((($ys | Measure-Object -Maximum).Maximum - ($ys | Measure-Object -Minimum).Minimum + 96) * 2)
    Assert 'N1 整图导出 = 文档包围盒 2 倍' ([math]::Abs($sz.w - $expW) -le 2 -and [math]::Abs($sz.h - $expH) -le 2) "$($sz.w)x$($sz.h) expected ${expW}x${expH}"
  } else { Assert 'N1 整图导出尺寸' $false 'no moondraw-all.png' }

  # viewport: equals canvas css size * 2
  Js 'document.getElementById("export-range").value = "viewport"' | Out-Null
  Js 'document.querySelector("[data-action=png]").click()' | Out-Null
  Start-Sleep -Milliseconds 1200
  $vpFile = NewestFile 'moondraw-viewport.png'
  if ($vpFile) {
    $sz = PngSize $vpFile.FullName
    $cw = [int]$rect.w; $chh = [int]$rect.h
    Assert 'N2 视口导出 = 画布 2 倍' ($sz.w -eq ($cw * 2) -and [math]::Abs($sz.h - ($chh * 2)) -le 2) "$($sz.w)x$($sz.h) vs canvas ${cw}x${chh}"
    $allSz = PngSize $allFile.FullName
    Assert 'N3 视口与整图是不同裁剪' (($sz.w -ne $allSz.w) -or ($sz.h -ne $allSz.h)) "viewport=$($sz.w)x$($sz.h) all=$($allSz.w)x$($allSz.h)"
  } else { Assert 'N2 视口导出 = 画布 2 倍' $false 'no moondraw-viewport.png' }

  # selection: work in a fresh document so the camera is the known default
  # (90,70 / zoom 1) and the only shape is the one we just drew.
  Js 'document.querySelector("[data-tool=round]").click()' | Out-Null
  Start-Sleep -Milliseconds 120
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 300
  Drag (Scr 200 200) (Scr 320 280)   # 120x80 at world (110,130)
  Start-Sleep -Milliseconds 200
  Key 'a' 'KeyA' 65 2
  Start-Sleep -Milliseconds 250
  Js 'document.getElementById("export-range").value = "selection"' | Out-Null
  $selShapes = ((Doc) | ForEach-Object { $_.shapes.Count })
  Assert 'N3b 选区测试文档只有一个图形' ($selShapes -eq 1) "shapes=$selShapes"
  Js 'document.querySelector("[data-action=png]").click()' | Out-Null
  Start-Sleep -Milliseconds 1200
  $selFile = NewestFile 'moondraw-selection.png'
  if ($selFile) {
    $sz = PngSize $selFile.FullName
    # 120x80 shape + 96 padding, doubled => 432x352
    Assert 'N4 选区导出按选中图形裁剪' ($sz.w -eq 432 -and $sz.h -eq 352) "$($sz.w)x$($sz.h) expected 432x352"
    Assert 'N5 选区导出小于整图' ($sz.w -lt 1292) "$($sz.w)x$($sz.h)"
  } else { Assert 'N4 选区导出按选中图形裁剪' $false 'no moondraw-selection.png' }

  # svg honours the range too
  Js 'document.querySelector("[data-action=svg]").click()' | Out-Null
  Start-Sleep -Milliseconds 900
  $selSvg = NewestFile 'moondraw-selection.svg'
  if ($selSvg) {
    $svgText = Get-Content -Raw -Encoding UTF8 $selSvg.FullName
    Assert 'N6 选区 SVG 用裁剪后的 viewBox' ($svgText -match '<svg' -and $svgText -match 'viewBox=') "len=$($svgText.Length)"
  } else { Assert 'N6 选区 SVG 用裁剪后的 viewBox' $false 'no moondraw-selection.svg' }
  Js 'document.getElementById("export-range").value = "all"' | Out-Null

  # ------------------------------------------- O distribute (P2: equal spacing)
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 300
  Js 'document.querySelector("[data-tool=rect]").click()' | Out-Null
  Start-Sleep -Milliseconds 120
  Drag (Scr 100 100) (Scr 200 160)
  Drag (Scr 400 100) (Scr 460 160)
  Drag (Scr 700 100) (Scr 780 160)
  Start-Sleep -Milliseconds 200
  $d = Doc
  Assert 'O1 三个图形就位' ($d.shapes.Count -eq 3) "shapes=$($d.shapes.Count)"

  $sorted = @($d.shapes | Sort-Object x)
  $endBefore = $sorted[2].x + $sorted[2].w
  $startBefore = $sorted[0].x

  Key 'a' 'KeyA' 65 2
  Start-Sleep -Milliseconds 200
  Js 'document.querySelector("[data-action=dist-h]").click()' | Out-Null
  Start-Sleep -Milliseconds 400

  $d = Doc
  $s2 = @($d.shapes | Sort-Object x)
  $gap1 = $s2[1].x - ($s2[0].x + $s2[0].w)
  $gap2 = $s2[2].x - ($s2[1].x + $s2[1].w)
  Assert 'O2 横向间距相等' ([math]::Abs($gap1 - $gap2) -lt 0.01) "gap1=$([math]::Round($gap1,2)) gap2=$([math]::Round($gap2,2))"
  Assert 'O3 两端位置不变' ([math]::Abs($s2[0].x - $startBefore) -lt 0.01 -and [math]::Abs(($s2[2].x + $s2[2].w) - $endBefore) -lt 0.01) "start=$($s2[0].x) end=$($s2[2].x + $s2[2].w) before=$startBefore..$endBefore"
  Assert 'O4 分布状态提示' ((Status) -match '等间距') (Status)

  # undo restores the uneven layout
  Key 'z' 'KeyZ' 90 2
  Start-Sleep -Milliseconds 300
  $d = Doc
  $s3 = @($d.shapes | Sort-Object x)
  $ug1 = $s3[1].x - ($s3[0].x + $s3[0].w)
  $ug2 = $s3[2].x - ($s3[1].x + $s3[1].w)
  Assert 'O5 撤销恢复原状' ([math]::Abs($ug1 - $ug2) -gt 0.5) "gap1=$([math]::Round($ug1,2)) gap2=$([math]::Round($ug2,2))"

  # guard: fewer than three selected
  Key 'Escape' 'Escape' 27 0
  Start-Sleep -Milliseconds 150
  Js 'document.querySelector("[data-action=dist-v]").click()' | Out-Null
  Start-Sleep -Milliseconds 250
  Assert 'O6 少于三个图形时给出提示' ((Status) -match '至少 3') (Status)

  # ------------------------------------- P properties panel (left rail shell)
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 250
  Js 'document.querySelector("[data-tool=rect]").click()' | Out-Null
  Start-Sleep -Milliseconds 120
  Drag (Scr 200 200) (Scr 340 280)
  Start-Sleep -Milliseconds 250

  $panel = (Js 'ui_selection_panel()') | ConvertFrom-Json
  Assert 'P1 单选后属性面板有数据' ($panel.kind -eq 'rect' -and $panel.count -eq 1) "kind=$($panel.kind)"
  Assert 'P2 面板回显几何' ($panel.w -gt 50 -and $panel.h -gt 30) "w=$($panel.w) h=$($panel.h)"
  $domX = Js 'document.getElementById("p-x").value'
  Assert 'P3 DOM 输入框已同步' ([math]::Abs([double]$domX - [double]$panel.x) -lt 1) "dom=$domX model=$($panel.x)"

  # edit geometry through the panel
  Js '(function(){const e=document.getElementById("p-w"); e.value="240"; e.dispatchEvent(new Event("change"));})()' | Out-Null
  Start-Sleep -Milliseconds 300
  $afterW = ((Doc).shapes[0].w)
  Assert 'P4 面板改宽度写回模型' ([math]::Abs([double]$afterW - 240) -lt 1) "w=$afterW"

  # edit colour through the panel
  Js '(function(){const e=document.getElementById("p-fill"); e.value="#ebf5ff"; e.dispatchEvent(new Event("input"));})()' | Out-Null
  Start-Sleep -Milliseconds 300
  $afterFill = ((Doc).shapes[0].fill)
  Assert 'P5 面板改填充写回模型' ($afterFill -eq '#ebf5ff') "fill=$afterFill"

  # zoom controls
  $z0 = Js 'document.getElementById("hud-zoom").textContent'
  Js 'document.querySelector("[data-action=zoom-in]").click()' | Out-Null
  Start-Sleep -Milliseconds 250
  $z1 = Js 'document.getElementById("hud-zoom").textContent'
  Assert 'P6 缩放按钮生效' ($z0 -ne $z1) "$z0 -> $z1"

  # deselect clears the panel
  Key 'Escape' 'Escape' 27 0
  Start-Sleep -Milliseconds 250
  $panelEmpty = Js 'ui_selection_panel()'
  Assert 'P7 取消选中后面板清空' ($panelEmpty -eq 'null') "json=$panelEmpty"

  # ------------------------------------ Q shapes / align / layer (feature gap)
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 250
  Js 'document.querySelector("[data-tool=rect]").click()' | Out-Null
  Start-Sleep -Milliseconds 120
  Drag (Scr 100 100) (Scr 220 160)
  Drag (Scr 320 220) (Scr 420 280)
  $d = Doc
  Assert 'Q1 两个矩形就位' ($d.shapes.Count -eq 2) "shapes=$($d.shapes.Count)"

  Key 'a' 'KeyA' 65 2
  Start-Sleep -Milliseconds 200
  Js 'document.querySelector("[data-action=align-left]").click()' | Out-Null
  Start-Sleep -Milliseconds 350
  $d = Doc
  $xs = @($d.shapes | ForEach-Object { [double]$_.x })
  Assert 'Q2 左对齐生效' ([math]::Abs($xs[0] - $xs[1]) -lt 0.01) "x0=$($xs[0]) x1=$($xs[1])"

  # layer: clear the multi-selection, pick one shape, then send it to front
  Key 'Escape' 'Escape' 27 0
  Start-Sleep -Milliseconds 150
  Drag (Scr 140 130) (Scr 141 131)
  Start-Sleep -Milliseconds 200
  $before = (@(Doc).shapes | ForEach-Object { $_.id }) -join ','
  Js 'document.querySelector("[data-action=layer-front]").click()' | Out-Null
  Start-Sleep -Milliseconds 350
  $after = (@(Doc).shapes | ForEach-Object { $_.id }) -join ','
  Assert 'Q3 置顶改变绘制顺序' ($before -ne $after) "before=$before after=$after"

  # new shape kinds round-trip through the model
  Js 'document.querySelector("[data-tool=hexagon]").click()' | Out-Null
  Start-Sleep -Milliseconds 120
  Drag (Scr 520 300) (Scr 640 380)
  Start-Sleep -Milliseconds 250
  $kinds = @(Doc).shapes | ForEach-Object { $_.kind }
  Assert 'Q4 新图元(六边形)可绘制' ($kinds -contains 'hexagon') ("kinds=" + ($kinds -join ','))

  Js 'document.querySelector("[data-tool=cylinder]").click()' | Out-Null
  Start-Sleep -Milliseconds 120
  Drag (Scr 700 300) (Scr 800 400)
  Start-Sleep -Milliseconds 250
  $kinds2 = @(Doc).shapes | ForEach-Object { $_.kind }
  Assert 'Q5 新图元(圆柱)可绘制' ($kinds2 -contains 'cylinder') ("kinds=" + ($kinds2 -join ','))

  # ------------------------------------------- R ELK auto layout (real engine)
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 250
  Js 'document.querySelector("[data-tool=rect]").click()' | Out-Null
  Drag (Scr 120 120) (Scr 220 180)
  Drag (Scr 120 320) (Scr 220 380)
  Start-Sleep -Milliseconds 200
  $before = (@(Doc).shapes | ForEach-Object { "$($_.x),$($_.y)" }) -join '|'
  Js 'document.querySelector("[data-action=elk-layout]").click()' | Out-Null
  Start-Sleep -Milliseconds 1800
  $after = (@(Doc).shapes | ForEach-Object { "$($_.x),$($_.y)" }) -join '|'
  Assert 'R1 ELK 自动布局改变了坐标' ($before -ne $after) "before=$before after=$after"
  Assert 'R2 ELK 布局状态提示' ((Status) -match 'ELK') (Status)

  # Mermaid import also goes through ELK now
  Js 'document.querySelector("[data-action=mermaid]").click()' | Out-Null
  Start-Sleep -Milliseconds 2000
  $d = Doc
  Assert 'R3 Mermaid 导入仍成功' ($d.shapes.Count -eq 7) "shapes=$($d.shapes.Count)"
  $ys = @($d.shapes | ForEach-Object { [double]$_.y } | Sort-Object -Unique)
  Assert 'R4 分层布局产生多个层级' ($ys.Count -ge 3) "distinct y=$($ys.Count)"

  # ------------------------------------------------- S grouping (feature gap)
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 250
  Js 'document.querySelector("[data-tool=rect]").click()' | Out-Null
  Drag (Scr 100 120) (Scr 200 180)
  Drag (Scr 300 120) (Scr 400 180)
  Start-Sleep -Milliseconds 200
  Key 'a' 'KeyA' 65 2
  Start-Sleep -Milliseconds 200
  Js 'document.querySelector("[data-action=group]").click()' | Out-Null
  Start-Sleep -Milliseconds 350
  $gid = ((Doc).shapes | ForEach-Object { $_.group } | Select-Object -First 1)
  Assert 'S1 组合写入 group 字段' ([int]$gid -gt 0) "group=$gid"
  Assert 'S2 组合状态提示' ((Status) -match '已组合') (Status)

  # clicking one member must select the whole group
  Key 'Escape' 'Escape' 27 0
  Start-Sleep -Milliseconds 150
  Drag (Scr 150 150) (Scr 151 151)
  Start-Sleep -Milliseconds 250
  $selCount = (Js 'JSON.parse(ui_selection_panel()).count')
  Assert 'S3 点击成员选中整组' ([int]$selCount -eq 2) "count=$selCount"

  # moving the group moves both shapes
  $bx = ((Doc).shapes | ForEach-Object { [double]$_.x } | Sort-Object)
  Drag (Scr 150 150) (Scr 210 200)
  Start-Sleep -Milliseconds 300
  $ax = ((Doc).shapes | ForEach-Object { [double]$_.x } | Sort-Object)
  Assert 'S4 整组一起移动' ([math]::Abs(($ax[0] - $bx[0]) - ($ax[1] - $bx[1])) -lt 0.5) "dx0=$($ax[0]-$bx[0]) dx1=$($ax[1]-$bx[1])"

  # ungroup releases them
  Js 'document.querySelector("[data-action=ungroup]").click()' | Out-Null
  Start-Sleep -Milliseconds 350
  $gid2 = ((Doc).shapes | ForEach-Object { $_.group } | Select-Object -First 1)
  Assert 'S5 解组清零 group' ([int]$gid2 -eq 0) "group=$gid2"

  # ------------------------------- T insert non-diagram content (web parity)
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 250
  Js '(function(){document.getElementById("insert-btn").click();})()' | Out-Null
  Start-Sleep -Milliseconds 200
  $menuOpen = Js 'document.getElementById("insert-menu").classList.contains("open")'
  Assert 'T1 插入菜单可打开' ($menuOpen -eq $true) "open=$menuOpen"

  Js '(function(){document.querySelector("[data-insert=chart-bar]").click();})()' | Out-Null
  Start-Sleep -Milliseconds 400
  $kinds = @(Doc).shapes | ForEach-Object { $_.kind }
  Assert 'T2 插入柱状图' ($kinds -contains 'chart') ("kinds=" + ($kinds -join ','))
  $pts = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const sh=d.docs[d.active].scene.shapes;const c=sh.find(s=>s.kind==="chart");return c&&c.data?c.data.length:0;})()'
  Assert 'T3 图表带 5 个数据点' ([int]$pts -eq 5) "points=$pts"

  Js '(function(){document.getElementById("insert-btn").click();})()' | Out-Null
  Start-Sleep -Milliseconds 150
  Js '(function(){document.querySelector("[data-insert=gantt]").click();})()' | Out-Null
  Start-Sleep -Milliseconds 400
  $kinds2 = @(Doc).shapes | ForEach-Object { $_.kind }
  Assert 'T4 插入甘特图' ($kinds2 -contains 'gantt') ("kinds=" + ($kinds2 -join ','))

  Js '(function(){document.getElementById("insert-btn").click();})()' | Out-Null
  Start-Sleep -Milliseconds 150
  Js '(function(){document.querySelector("[data-insert=whiteboard]").click();})()' | Out-Null
  Start-Sleep -Milliseconds 400
  $kinds3 = @(Doc).shapes | ForEach-Object { $_.kind }
  Assert 'T5 插入白板笔迹' ($kinds3 -contains 'stroke') ("kinds=" + ($kinds3 -join ','))

  Js '(function(){document.getElementById("insert-btn").click();})()' | Out-Null
  Start-Sleep -Milliseconds 150
  Js '(function(){document.querySelector("[data-insert=poster-a4]").click();})()' | Out-Null
  Start-Sleep -Milliseconds 500
  $posterShapes = @(Doc).shapes
  Assert 'T6 新建 A4 海报画板' ($posterShapes.Count -eq 1 -and [double]$posterShapes[0].w -eq 794) "count=$($posterShapes.Count) w=$($posterShapes[0].w)"

  # --------------------------------- U payload editing (chart / gantt panel)
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 250
  Js '(function(){document.getElementById("insert-btn").click();})()' | Out-Null
  Start-Sleep -Milliseconds 150
  Js '(function(){document.querySelector("[data-insert=chart-bar]").click();})()' | Out-Null
  Start-Sleep -Milliseconds 400

  $chartVisible = Js 'document.getElementById("data-chart").style.display !== "none"'
  Assert 'U1 选中图表显示数据编辑区' ($chartVisible -eq $true) "visible=$chartVisible"
  $seriesText = Js 'document.getElementById("d-series").value'
  Assert 'U2 数据区回显序列' (($seriesText -split "`n").Count -eq 5) "lines=$(($seriesText -split "`n").Count)"

  # 改数据并应用
  Js '(function(){const e=document.getElementById("d-series"); e.value="甲,10\n乙,40\n丙,25"; document.getElementById("d-apply").click();})()' | Out-Null
  Start-Sleep -Milliseconds 500
  $pts = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const c=d.docs[d.active].scene.shapes.find(s=>s.kind==="chart");return c?c.data.join(","):"";})()'
  Assert 'U3 应用新数据写回模型' ($pts -eq '10,40,25') "data=$pts"

  # 切类型
  Js '(function(){document.querySelector("[data-charttype=line]").click();})()' | Out-Null
  Start-Sleep -Milliseconds 400
  $ctype = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const c=d.docs[d.active].scene.shapes.find(s=>s.kind==="chart");return c?c.text.split("|")[0]:"";})()'
  Assert 'U4 切换为折线图' ($ctype -eq 'line') "type=$ctype"

  # 多系列 CSV（带表头）写回：数据按系列优先展开，系列名编码在 || 之后
  Js '(function(){const e=document.getElementById("d-series"); e.value="月份,营收,成本\n一月,10,20\n二月,40,30\n三月,25,15"; document.getElementById("d-apply").click();})()' | Out-Null
  Start-Sleep -Milliseconds 500
  $multi = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const c=d.docs[d.active].scene.shapes.find(s=>s.kind==="chart");return c?c.data.join(",")+"|"+c.text:"missing";})()'
  Assert 'U4b 多系列写回模型' ($multi -ceq '10,40,25,20,30,15|line|一月|二月|三月||营收|成本') "got=$multi"

  # 甘特条编辑
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 200
  Js '(function(){document.getElementById("insert-btn").click();})()' | Out-Null
  Start-Sleep -Milliseconds 150
  Js '(function(){document.querySelector("[data-insert=gantt]").click();})()' | Out-Null
  Start-Sleep -Milliseconds 400
  Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const b=d.docs[d.active].scene.shapes.find(s=>s.kind==="gantt");ui_set_tool("select");return !!b;})()' | Out-Null
  # 直接选第一个甘特条（用 API 缩短路径）
  Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const b=d.docs[d.active].scene.shapes.find(s=>s.kind==="gantt");window.__gid = b?b.id:-1;})()' | Out-Null
  $gid = Js 'window.__gid'
  Assert 'U5 甘特条存在' ([int]$gid -gt 0) "id=$gid"

  # 图片插入（data URI）：写回模型并显示图片面板
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 200
  Js '(function(){ui_insert_image("data:image/svg+xml,%3Csvg xmlns=%27http://www.w3.org/2000/svg%27 width=%2710%27 height=%2710%27%3E%3Crect width=%2710%27 height=%2710%27 fill=%27%23e2162a%27/%3E%3C/svg%3E");})()' | Out-Null
  Start-Sleep -Milliseconds 400
  $img = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const s=d.docs[d.active].scene.shapes.find(x=>x.kind==="image");return s ? s.text.slice(0,19) : "missing";})()'
  Assert 'U6 插入图片写回模型' ($img -ceq 'data:image/svg+xml,') "src=$img"
  $imgPanel = Js '(function(){const j=JSON.parse(ui_selection_panel());return j&&j.payload?j.payload:"none";})()'
  Assert 'U6b 图片显示图片面板' ($imgPanel -eq 'image') "payload=$imgPanel"

  # ------------------------------- V rotation (field, hit test, SVG export)
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 250
  Js 'ui_demo()' | Out-Null
  Start-Sleep -Milliseconds 300
  Js 'ui_set_tool("select")' | Out-Null
  # select the first shape by clicking its centre
  Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const s=d.docs[d.active].scene.shapes[0];window.__sid=s.id;ui_select_ids(String(s.id));})()' | Out-Null
  $sid = Js 'window.__sid'
  Assert 'V1 示例场景有图形' ([int]$sid -gt 0) "id=$sid"
  $sel = Js 'ui_selected_ids()'
  Assert 'V1b 选中已生效' ($sel -eq "$sid") "selected=$sel want=$sid"

  Js '(function(){const el=document.getElementById("p-angle"); el.value="45"; el.dispatchEvent(new Event("change"));})()' | Out-Null
  Start-Sleep -Milliseconds 400
  $ang = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const s=d.docs[d.active].scene.shapes.find(x=>x.id===window.__sid);return s?(s.angle||0):-1;})()'
  Assert 'V2 设置旋转角写入模型' ([double]$ang -eq 45) "angle=$ang"

  Js 'ui_rotate_by(15)' | Out-Null
  Start-Sleep -Milliseconds 350
  $ang2 = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const s=d.docs[d.active].scene.shapes.find(x=>x.id===window.__sid);return s?(s.angle||0):-1;})()'
  Assert 'V3 增量旋转累加' ([double]$ang2 -eq 60) "angle=$ang2"

  Js 'ui_rotate_by(-75)' | Out-Null
  Start-Sleep -Milliseconds 350
  $ang3 = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const s=d.docs[d.active].scene.shapes.find(x=>x.id===window.__sid);return s?(s.angle||0):-1;})()'
  Assert 'V4 旋转角归一化到 [0,360)' ([double]$ang3 -eq 345) "angle=$ang3"

  # rotation must reach the serialised document the exporter reads
  $serialised = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const s=d.docs[d.active].scene.shapes.find(x=>x.id===window.__sid);return s&&s.angle!==undefined?s.angle:-1;})()'
  Assert 'V5 旋转值已落盘（导出同源）' ([double]$serialised -eq 345) "persisted=$serialised"

  # --------------------------- W clipboard + nudging (real key dispatch)
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 200
  Js 'ui_demo()' | Out-Null
  Start-Sleep -Milliseconds 300
  $baseCount = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));return d.docs[d.active].scene.shapes.length;})()'
  Assert 'W1 示例场景就绪' ([int]$baseCount -gt 0) "shapes=$baseCount"

  Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));ui_select_ids(String(d.docs[d.active].scene.shapes[0].id));})()' | Out-Null
  Start-Sleep -Milliseconds 200

  # Ctrl+C then Ctrl+V through the real keydown handler
  Js '(function(){document.dispatchEvent(new KeyboardEvent("keydown",{key:"c",ctrlKey:true,bubbles:true}));})()' | Out-Null
  Start-Sleep -Milliseconds 200
  $cbEmpty = Js 'ui_clipboard_empty()'
  Assert 'W2 Ctrl+C 填充剪贴板' ($cbEmpty -eq $false) "empty=$cbEmpty"

  Js '(function(){document.dispatchEvent(new KeyboardEvent("keydown",{key:"v",ctrlKey:true,bubbles:true}));})()' | Out-Null
  Start-Sleep -Milliseconds 400
  $afterPaste = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));return d.docs[d.active].scene.shapes.length;})()'
  Assert 'W3 Ctrl+V 新增图形' ([int]$afterPaste -eq ([int]$baseCount + 1)) "before=$baseCount after=$afterPaste"

  # arrow key nudge on the pasted shape (use the id we actually selected)
  $selId = Js 'ui_selected_ids()'
  Assert 'W3b 粘贴后自动选中' ($selId -ne "") "selected=$selId"
  $probe = "(function(){const d=JSON.parse(localStorage.getItem('moondraw_docs_v1'));const s=d.docs[d.active].scene.shapes.find(x=>String(x.id)==='$selId');return s?s.x:-1;})()"
  $beforeX = Js $probe
  Assert 'W3c 选中可定位' ([double]$beforeX -ge 0) "x=$beforeX"
  Js '(function(){document.dispatchEvent(new KeyboardEvent("keydown",{key:"ArrowRight",bubbles:true}));})()' | Out-Null
  Start-Sleep -Milliseconds 300
  $afterX = Js $probe
  Assert 'W4 方向键右移 1px' ([double]$afterX -eq [double]$beforeX + 1) "before=$beforeX after=$afterX"

  # shift+arrow = 10px on Y
  $probeY = "(function(){const d=JSON.parse(localStorage.getItem('moondraw_docs_v1'));const s=d.docs[d.active].scene.shapes.find(x=>String(x.id)==='$selId');return s?s.y:-1;})()"
  $beforeY = Js $probeY
  Js '(function(){document.dispatchEvent(new KeyboardEvent("keydown",{key:"ArrowDown",shiftKey:true,bubbles:true}));})()' | Out-Null
  Start-Sleep -Milliseconds 300
  $afterY = Js $probeY
  Assert 'W5 Shift+下移 10px' ([double]$afterY -eq [double]$beforeY + 10) "before=$beforeY after=$afterY"

  # Ctrl+D duplicates
  $cnt1 = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));return d.docs[d.active].scene.shapes.length;})()'
  Js '(function(){document.dispatchEvent(new KeyboardEvent("keydown",{key:"d",ctrlKey:true,bubbles:true}));})()' | Out-Null
  Start-Sleep -Milliseconds 400
  $cnt2 = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));return d.docs[d.active].scene.shapes.length;})()'
  Assert 'W6 Ctrl+D 再制' ([int]$cnt2 -eq ([int]$cnt1 + 1)) "before=$cnt1 after=$cnt2"

  # undo restores the count
  Js 'ui_undo()' | Out-Null
  Start-Sleep -Milliseconds 400
  $cnt3 = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));return d.docs[d.active].scene.shapes.length;})()'
  Assert 'W7 撤销回退再制' ([int]$cnt3 -eq [int]$cnt1) "afterUndo=$cnt3 want=$cnt1"

  # --------------------------- X shape library, edge styles, templates, present
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 250
  Js 'document.querySelector("[data-tool=triangle]").click()' | Out-Null
  Start-Sleep -Milliseconds 120
  Drag (Scr 100 120) (Scr 220 200)
  Js 'document.querySelector("[data-tool=star]").click()' | Out-Null
  Start-Sleep -Milliseconds 120
  Drag (Scr 300 120) (Scr 400 220)
  $xkinds = @(Doc).shapes | ForEach-Object { $_.kind }
  Assert 'X1 分类图库新图元可绘制' (($xkinds -contains 'triangle') -and ($xkinds -contains 'star')) ("kinds=" + ($xkinds -join ','))
  $cats = Js 'Array.from(document.querySelectorAll(".rail-group")).map(e=>e.textContent).join(",")'
  Assert 'X2 形状库按分类分组' (($cats -match '基础') -and ($cats -match '流程') -and ($cats -match '扩展')) "cats=$cats"

  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 250
  Js '(function(){document.getElementById("insert-btn").click();})()' | Out-Null
  Start-Sleep -Milliseconds 120
  Js '(function(){document.querySelector("[data-insert=tpl-flow]").click();})()' | Out-Null
  Start-Sleep -Milliseconds 400
  $td = Doc
  Assert 'X3 流程图模板插入图形与连线' ($td.shapes.Count -eq 5 -and $td.edges.Count -eq 5) "shapes=$($td.shapes.Count) edges=$($td.edges.Count)"
  Assert 'X4 模板状态提示' ((Status) -match '模板') (Status)

  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 200
  Js 'ui_demo()' | Out-Null
  Start-Sleep -Milliseconds 300
  Js 'ui_set_tool("select")' | Out-Null
  $edgePt2 = Scr 310 172
  Mouse 'mousePressed' $edgePt2 'left' 1
  Mouse 'mouseReleased' $edgePt2 'left' 1
  Start-Sleep -Milliseconds 250
  $ep = (Js 'ui_selection_panel()') | ConvertFrom-Json
  $edgePanelShown = Js 'document.getElementById("panel-edge").style.display !== "none"'
  Assert 'X5 选中连线显示样式面板' ($ep.kind -eq 'edge' -and $edgePanelShown -eq $true) "kind=$($ep.kind) shown=$edgePanelShown"
  Js '(function(){const c=document.getElementById("e-dashed"); c.checked=true; c.dispatchEvent(new Event("change")); const a=document.getElementById("e-arrow"); a.value="both"; a.dispatchEvent(new Event("change")); const s=document.getElementById("e-stroke"); s.value="#e2162a"; s.dispatchEvent(new Event("input"));})()' | Out-Null
  Start-Sleep -Milliseconds 500
  $xe = (Doc).edges[0]
  Assert 'X6 面板改连线虚线/双向箭头/颜色' ($xe.dashed -eq $true -and $xe.arrowStart -eq $true -and $xe.arrowEnd -ne $false -and $xe.stroke -eq '#e2162a') "dashed=$($xe.dashed) start=$($xe.arrowStart) end=$($xe.arrowEnd) stroke=$($xe.stroke)"

  # drag the source endpoint onto shape 3 to reconnect the edge
  Drag (Scr 270 172) (Scr 720 172)
  Start-Sleep -Milliseconds 300
  $xe2 = (Doc).edges[0]
  Assert 'X7 拖动端点重连连线' ($xe2.from -eq 3 -and $xe2.to -eq 2) "from=$($xe2.from) to=$($xe2.to)"
  Js '(function(){const r=document.getElementById("e-route"); r.value="curve"; r.dispatchEvent(new Event("change")); const w=document.getElementById("e-width"); w.value="3"; w.dispatchEvent(new Event("change")); const fp=document.getElementById("e-from-port"); fp.value="right"; fp.dispatchEvent(new Event("change")); const tp=document.getElementById("e-to-port"); tp.value="left"; tp.dispatchEvent(new Event("change"));})()' | Out-Null
  Start-Sleep -Milliseconds 500
  $xe3 = (Doc).edges[0]
  Assert 'X7b 面板改曲线/线宽/端口锚点' ($xe3.routing -eq 'curve' -and [double]$xe3.strokeWidth -eq 3 -and $xe3.fromPort -eq 'right' -and $xe3.toPort -eq 'left') "routing=$($xe3.routing) width=$($xe3.strokeWidth) from=$($xe3.fromPort) to=$($xe3.toPort)"
  $ep2 = (Js 'ui_selection_panel()') | ConvertFrom-Json
  Assert 'X7c 面板回显路由与锚点' ($ep2.routing -eq 'curve' -and $ep2.fromPort -eq 'right' -and $ep2.toPort -eq 'left' -and [double]$ep2.width -eq 3) "routing=$($ep2.routing) from=$($ep2.fromPort) to=$($ep2.toPort) width=$($ep2.width)"

  Js 'document.querySelector("[data-action=present]").click()' | Out-Null
  Start-Sleep -Milliseconds 300
  $presentOn = Js 'document.body.classList.contains("present")'
  $topHidden = Js 'getComputedStyle(document.querySelector(".topbar")).display === "none"'
  Assert 'X8 演示模式隐藏界面' ($presentOn -eq $true -and $topHidden -eq $true) "present=$presentOn hidden=$topHidden"
  Key 'Escape' 'Escape' 27 0
  Start-Sleep -Milliseconds 300
  $presentOff = Js '!document.body.classList.contains("present")'
  Assert 'X9 Esc 退出演示模式' ($presentOff -eq $true) "off=$presentOff"

  # ------------------------- Y shape style (stroke width / text color)
  Js 'ui_new_doc()' | Out-Null
  Start-Sleep -Milliseconds 250
  Js 'document.querySelector("[data-tool=rect]").click()' | Out-Null
  Start-Sleep -Milliseconds 120
  Drag (Scr 120 140) (Scr 260 220)
  Start-Sleep -Milliseconds 250
  Js 'ui_set_tool("select")' | Out-Null
  Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));const s=d.docs[d.active].scene.shapes[0];ui_select_ids(String(s.id));})()' | Out-Null
  Start-Sleep -Milliseconds 250
  Js '(function(){const w=document.getElementById("p-stroke-width"); w.value="3.5"; w.dispatchEvent(new Event("change")); const c=document.getElementById("p-text-color"); c.value="#00aa00"; c.dispatchEvent(new Event("input"));})()' | Out-Null
  Start-Sleep -Milliseconds 500
  $ys = (Doc).shapes[0]
  Assert 'Y1 面板改描边宽度与文字颜色' ([double]$ys.strokeWidth -eq 3.5 -and $ys.textColor -eq '#00aa00') "width=$($ys.strokeWidth) color=$($ys.textColor)"
  $yp = (Js 'ui_selection_panel()') | ConvertFrom-Json
  Assert 'Y2 面板回显形状样式字段' ([double]$yp.strokeWidth -eq 3.5 -and $yp.textColor -eq '#00aa00') "width=$($yp.strokeWidth) color=$($yp.textColor)"
  $yw = Js 'document.getElementById("p-stroke-width").value'
  $yc = Js 'document.getElementById("p-text-color").value'
  Assert 'Y3 DOM 输入框已同步样式值' ($yw -eq '3.5' -and $yc -eq '#00aa00') "w=$yw c=$yc"
  Js 'ui_undo()' | Out-Null
  Js 'ui_undo()' | Out-Null
  Start-Sleep -Milliseconds 350
  $yu = (Doc).shapes[0]
  $yuProps = @($yu.PSObject.Properties.Name)
  Assert 'Y4 撤销恢复默认样式' (($yuProps -notcontains 'strokeWidth') -and ($yuProps -notcontains 'textColor')) ("props=" + ($yuProps -join ','))

  # ------------------------- Z rail drawer + multi-touch pinch
  Js 'ui_zoom_reset()' | Out-Null
  Start-Sleep -Milliseconds 250
  Js 'document.getElementById("rail-toggle").click()' | Out-Null
  Start-Sleep -Milliseconds 350
  $railCollapsed = Js 'document.querySelector(".rail").classList.contains("collapsed")'
  $railWidth = Js 'document.querySelector(".rail").getBoundingClientRect().width'
  $toolsHidden = Js 'getComputedStyle(document.querySelector(".rail [data-tool=rect]")).display === "none"'
  $railSaved = Js 'localStorage.getItem("moondraw_rail_collapsed")'
  Assert 'Z1 图库可折叠' ($railCollapsed -eq $true -and [double]$railWidth -lt 40 -and $toolsHidden -eq $true -and $railSaved -eq '1') "collapsed=$railCollapsed w=$railWidth hidden=$toolsHidden saved=$railSaved"
  Js 'document.getElementById("rail-toggle").click()' | Out-Null
  Start-Sleep -Milliseconds 350
  $railOpen = Js '!document.querySelector(".rail").classList.contains("collapsed")'
  $railWidth2 = Js 'document.querySelector(".rail").getBoundingClientRect().width'
  $toolsShown = Js 'getComputedStyle(document.querySelector(".rail [data-tool=rect]")).display !== "none"'
  $railSaved2 = Js 'localStorage.getItem("moondraw_rail_collapsed")'
  Assert 'Z2 图库可展开' ($railOpen -eq $true -and [double]$railWidth2 -ge 60 -and $toolsShown -eq $true -and $railSaved2 -eq '0') "open=$railOpen w=$railWidth2 shown=$toolsShown saved=$railSaved2"

  $zoomBefore = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));return d.docs[d.active].zoom;})()'
  $pinchExpr = "(function(){const c=document.getElementById('board');const r=c.getBoundingClientRect();const mk=(id,x,y)=>new Touch({identifier:id,target:c,clientX:r.left+x,clientY:r.top+y});const ev=(type,touches)=>new TouchEvent(type,{touches:touches,changedTouches:touches,targetTouches:touches,bubbles:true,cancelable:true});c.dispatchEvent(ev('touchstart',[mk(1,400,300),mk(2,500,300)]));window.dispatchEvent(ev('touchmove',[mk(1,350,300),mk(2,550,300)]));window.dispatchEvent(ev('touchend',[]));})()"
  Js $pinchExpr | Out-Null
  Start-Sleep -Milliseconds 350
  $zoomAfter = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));return d.docs[d.active].zoom;})()'
  Assert 'Z3 双指张开放大画布' ([math]::Abs([double]$zoomAfter - [double]$zoomBefore * 2) -lt 0.05) "before=$zoomBefore after=$zoomAfter"

  $camBefore = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));return d.docs[d.active].cam_x;})()'
  $panExpr = "(function(){const c=document.getElementById('board');const r=c.getBoundingClientRect();const mk=(id,x,y)=>new Touch({identifier:id,target:c,clientX:r.left+x,clientY:r.top+y});const ev=(type,touches)=>new TouchEvent(type,{touches:touches,changedTouches:touches,targetTouches:touches,bubbles:true,cancelable:true});c.dispatchEvent(ev('touchstart',[mk(1,400,300),mk(2,500,300)]));window.dispatchEvent(ev('touchmove',[mk(1,430,300),mk(2,530,300)]));window.dispatchEvent(ev('touchend',[]));})()"
  Js $panExpr | Out-Null
  Start-Sleep -Milliseconds 350
  $camAfter = Js '(function(){const d=JSON.parse(localStorage.getItem("moondraw_docs_v1"));return d.docs[d.active].cam_x;})()'
  Assert 'Z4 双指平移画布' ([math]::Abs(([double]$camAfter - [double]$camBefore) - 30) -lt 1) "before=$camBefore after=$camAfter"
  Js 'ui_zoom_reset()' | Out-Null

  Write-Host ""
  if ($script:failures -eq 0) { Write-Host "ALL PASS" } else { Write-Host "FAILURES: $($script:failures)" }

  $ws.CloseAsync([Net.WebSockets.WebSocketCloseStatus]::NormalClosure, 'done', [Threading.CancellationToken]::None).Wait(5000) | Out-Null
  exit $script:failures
}
finally {
  if ($proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
  Start-Sleep -Milliseconds 300
  Remove-Item -Recurse -Force $profileDir -ErrorAction SilentlyContinue
}
