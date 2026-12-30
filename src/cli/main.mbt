// moondraw — render a Mermaid flowchart to SVG/PNG-ready geometry, headless.
//
// This is the engine's primary interface: no browser, no DOM, no canvas.
//     moondraw render <input.mmd> <output.svg> [--algorithm layered] [--direction DOWN]
//     moondraw layout <input.mmd>            # print node coordinates
//     moondraw check  <input.mmd>            # graph sanity: cycles, dangling edges

///|
struct Options {
  algorithm : String
  direction : String
  has_algorithm : Bool
  has_direction : Bool
}

///|
fn default_options() -> Options {
  Options::{
    algorithm: "layered",
    direction: "DOWN",
    has_algorithm: false,
    has_direction: false,
  }
}

///|
fn parse_options(args : Array[String]) -> Options {
  let mut opts = default_options()
  let mut i = 0
  while i < args.length() {
    let a = args[i]
    if a == "--algorithm" && i + 1 < args.length() {
      opts = {
        algorithm: args[i + 1],
        direction: opts.direction,
        has_algorithm: true,
        has_direction: opts.has_direction,
      }
      i = i + 2
    } else if a == "--direction" && i + 1 < args.length() {
      opts = {
        algorithm: opts.algorithm,
        direction: args[i + 1],
        has_algorithm: opts.has_algorithm,
        has_direction: true,
      }
      i = i + 2
    } else {
      i = i + 1
    }
  }
  opts
}

///|
fn positional(args : Array[String]) -> Array[String] {
  let out : Array[String] = []
  let mut skip = false
  for i = 0; i < args.length(); i = i + 1 {
    let a = args[i]
    if skip {
      skip = false
    } else if a == "--algorithm" || a == "--direction" {
      skip = true
    } else if a.has_prefix("--") {
      ()
    } else {
      out.push(a)
    }
  }
  out
}

///| Walk a module tree and collect (package path, moon.pkg text) pairs.

///|
/// Package identity comes from the package directory relative to `root`.
async fn scan_packages(root : String) -> Array[(String, String)] {
  let out : Array[(String, String)] = []
  let mod = module_name(root)
  let stack : Array[String] = []
  stack.push(root)
  while stack.length() > 0 {
    let dir = stack.pop().unwrap()
    let entries = @fs.readdir(dir) catch { _ => [] }
    // Sort entries so the package order - and therefore the rendered diagram -
    // does not depend on the filesystem's directory order (differs across OSes).
    entries.sort()
    for name in entries {
      if name == ".mooncakes" ||
        name == "_build" ||
        name == ".git" ||
        name == "target" {
        continue
      }
      let full = dir + "/" + name
      let k = @fs.kind(full) catch { _ => @fs.FileKind::Unknown }
      match k {
        @fs.FileKind::Directory => stack.push(full)
        @fs.FileKind::Regular =>
          if name == "moon.pkg" {
            let text = @fs.read_file(full).text() catch { _ => "" }
            out.push((pkg_id(mod, root, dir), text))
          }
        _ => ()
      }
    }
  }
  out
}

///| Build the module-qualified package id that `moon.pkg` imports use:

///|
/// `root/src/kernel` -> `<module-name>/kernel`.
fn pkg_id(module_name : String, root : String, dir : String) -> String {
  let r = root.replace_all(old="\\", new="/")
  let d = dir.replace_all(old="\\", new="/")
  let mut s = d
  if s.has_prefix(r) {
    s = s[r.length():].to_owned()
  }
  while s.has_prefix("/") {
    s = s[1:].to_owned()
  }
  if s.has_prefix("src/") {
    s = s[4:].to_owned()
  }
  if s.length() == 0 {
    module_name
  } else {
    module_name + "/" + s
  }
}

///|
/// Read `name = "..."` from a moon.mod, falling back to the directory name.
async fn module_name(root : String) -> String {
  let path = root + "/moon.mod"
  let text = @fs.read_file(path).text() catch { _ => "" }
  for part in text.split("\n") {
    let line = part.to_owned().trim().to_owned()
    if line.has_prefix("name") {
      let q1 = @k.first_quote(line)
      if q1 >= 0 {
        let v = @k.substr_until_quote(line, q1 + 1)
        if v.length() > 0 {
          return v
        }
      }
    }
  }
  "module"
}

///|
/// Graph sanity report: cycles, dangling edges, isolated nodes.
fn check_graph(scene : @k.Scene) -> StringBuilder {
  let b = StringBuilder(capacity=256)
  let n = scene.shapes.length()
  let e = scene.edges.length()
  let indeg : Array[Int32] = []
  let outdeg : Array[Int32] = []
  for i = 0; i < n; i = i + 1 {
    indeg.push(0)
    outdeg.push(0)
  }
  let ids : Array[Int32] = []
  for s in scene.shapes {
    ids.push(s.id)
  }
  let mut dangling = 0
  for edge in scene.edges {
    let fi = index_of(ids, edge.from)
    let ti = index_of(ids, edge.to)
    if fi < 0 || ti < 0 {
      dangling = dangling + 1
    } else {
      outdeg[fi] = outdeg[fi] + 1
      indeg[ti] = indeg[ti] + 1
    }
  }
  let mut isolated = 0
  for i = 0; i < n; i = i + 1 {
    if indeg[i] == 0 && outdeg[i] == 0 {
      isolated = isolated + 1
    }
  }
  b.write_string("节点 ")
  b.write_string(n.to_string())
  b.write_string(" · 边 ")
  b.write_string(e.to_string())
  if dangling > 0 {
    b.write_string(" · 悬空边 ")
    b.write_string(dangling.to_string())
  }
  if isolated > 0 {
    b.write_string(" · 孤立节点 ")
    b.write_string(isolated.to_string())
  }
  if has_cycle(scene) {
    b.write_string(" · ⚠ 存在环")
  } else {
    b.write_string(" · 无环")
  }
  b
}

///|
fn index_of(ids : Array[Int32], id : Int32) -> Int32 {
  let mut found = -1
  for i = 0; i < ids.length(); i = i + 1 {
    if ids[i] == id {
      found = i
    }
  }
  found
}

///|
/// Depth-first cycle detection over the edge set.
fn has_cycle(scene : @k.Scene) -> Bool {
  let ids : Array[Int32] = []
  for s in scene.shapes {
    ids.push(s.id)
  }
  let n = ids.length()
  let state : Array[Int32] = []
  for i = 0; i < n; i = i + 1 {
    state.push(0)
  }
  for start = 0; start < n; start = start + 1 {
    if state[start] == 0 && visit(scene, ids, state, start) {
      return true
    }
  }
  false
}

///|
fn visit(
  scene : @k.Scene,
  ids : Array[Int32],
  state : Array[Int32],
  at : Int32,
) -> Bool {
  state[at] = 1
  for e in scene.edges {
    let fi = index_of(ids, e.from)
    let ti = index_of(ids, e.to)
    if fi == at && ti >= 0 {
      if state[ti] == 1 {
        return true
      }
      if state[ti] == 0 && visit(scene, ids, state, ti) {
        return true
      }
    }
  }
  state[at] = 2
  false
}

///|
fn usage() -> Unit {
  println("moondraw — MoonBit structured diagram engine")
  println("")
  println("用法:")
  println(
    "  moondraw render <in.mmd> <out.svg> [--algorithm layered] [--direction DOWN]",
  )
  println(
    "  moondraw layout <in.mmd> [--algorithm layered] [--direction RIGHT]",
  )
  println("  moondraw check  <in.mmd>")
  println(
    "  moondraw mindmap <in.md> <out.svg>      # 缩进大纲 -> 思维导图",
  )
  println(
    "  moondraw deps <moon.mod 所在目录> <out.svg>   # MoonBit 包依赖图",
  )
  println(
    "  moondraw chart  <series.csv> <out.svg> [--type bar|line]  # 柱状/折线图",
  )
  println(
    "  moondraw gantt  <tasks.csv>  <out.svg>                  # 甘特图",
  )
  println(
    "  moondraw poster <out.svg> [--size A4|A3|16:9]           # 海报画板",
  )
  println(
    "  moondraw whiteboard <strokes.txt> <out.svg>              # 白板笔迹",
  )
  println(
    "  moondraw mermaid <in.mmd|.moondraw> <out.mmd> [--direction TD|LR]  # 场景导出为 Mermaid",
  )
  println(
    "  moondraw bench [--nodes 120] [--algorithm <name>]       # 布局算法基准矩阵",
  )
  println(
    "  moondraw pdf <in.mmd|.moondraw|.drawio> <out.pdf>       # 矢量 PDF",
  )
  println(
    "  moondraw drawio <in.mmd|.moondraw> <out.drawio>         # draw.io XML",
  )
  println("")
  println("算法: layered / force / stress / mrtree / radial / rectpacking")
  println("mindmap 默认使用 mrtree + RIGHT（树形横向展开）")
  println("方向: DOWN / RIGHT / UP / LEFT")
  println("")
  println(
    "退出码: 0 成功 · 1 输入/内容问题（解析失败、check 发现环）· 2 用法错误",
  )
}

///|
/// Commands this CLI understands.
fn is_known_command(cmd : String) -> Bool {
  let names = [
    "render", "layout", "check", "mindmap", "deps", "chart", "gantt", "poster", "whiteboard",
    "mermaid", "bench", "pdf", "drawio",
  ]
  names.contains(cmd)
}

///|
/// Read a text file, printing a readable message with the path when it fails.
async fn read_text_or_report(path : String) -> String? {
  let k = @fs.kind(path) catch { _ => @fs.FileKind::Unknown }
  match k {
    @fs.FileKind::Directory => {
      println("无法读取 " + path + "：这是目录，不是文件")
      None
    }
    @fs.FileKind::Unknown => {
      println("无法读取 " + path + "：文件不存在或不可读")
      None
    }
    _ => Some(@fs.read_file(path).text() catch { _ => "" })
  }
}

///|
/// Write a text file, printing a readable message with the path when it fails.
async fn write_text_or_report(path : String, content : String) -> Bool {
  let mut ok = true
  @fs.write_file(path, content) catch {
    _ => ok = false
  }
  if !ok {
    println("无法写入 " + path + "：路径无效或没有写入权限")
  }
  ok
}

///|
async fn run(args : Array[String]) -> Int32 {
  if args.length() < 2 {
    usage()
    return 2
  }
  let cmd = args[1]
  let rest : Array[String] = []
  for i = 1; i < args.length(); i = i + 1 {
    rest.push(args[i])
  }
  let pos = positional(rest)
  if cmd == "--help" || cmd == "-h" || cmd == "help" {
    usage()
    return 0
  }
  if !is_known_command(cmd) {
    println("未知命令: " + cmd)
    usage()
    return 2
  }
  if cmd == "bench" {
    return run_bench(rest)
  }
  if pos.length() < 2 {
    println("缺少输入文件")
    usage()
    return 2
  }
  let input = pos[1]
  // mindmap defaults to a tree layout; explicit flags still win.
  let given = parse_options(rest)
  let opts = if cmd == "mindmap" {
    Options::{
      algorithm: if given.has_algorithm {
        given.algorithm
      } else {
        "mrtree"
      },
      direction: if given.has_direction {
        given.direction
      } else {
        "RIGHT"
      },
      has_algorithm: given.has_algorithm,
      has_direction: given.has_direction,
    }
  } else {
    given
  }
  if cmd == "mermaid" {
    if pos.length() < 3 {
      println("缺少输出文件")
      return 2
    }
    let text = match read_text_or_report(pos[1]) {
      Some(t) => t
      None => return 1
    }
    let parsed = if input.has_suffix(".moondraw") || input.has_suffix(".json") {
      match @k.parse_json_text(text) {
        Some(v) => Some((@k.scene_from_json_val(v), @k.Direction::TopDown))
        None => {
          println("JSON 解析失败")
          None
        }
      }
    } else {
      let doc = @k.parse_mermaid(text)
      if doc.nodes.length() == 0 {
        println(
          "解析失败：没有识别到节点（支持 Mermaid flowchart）",
        )
        None
      } else {
        Some((@k.scene_from_mermaid(doc), doc.direction))
      }
    }
    let (scene, default_dir) = match parsed {
      Some(p) => p
      None => return 1
    }
    let dir = if given.has_direction {
      match given.direction {
        "LR" | "RL" | "RIGHT" | "LEFT" => @k.Direction::LeftRight
        "TD" | "TB" | "DOWN" => @k.Direction::TopDown
        other => {
          println("未知方向: " + other + "（TD 或 LR）")
          return 2
        }
      }
    } else {
      default_dir
    }
    let out = @k.scene_to_mermaid_dir(scene, dir)
    if !write_text_or_report(pos[2], out) {
      return 1
    }
    println(
      "已写入 " +
      pos[2] +
      " · Mermaid " +
      @k.dir_name(dir) +
      " · 节点 " +
      scene.shapes.length().to_string() +
      " · 边 " +
      scene.edges.length().to_string(),
    )
    return 0
  }
  if cmd == "whiteboard" {
    if pos.length() < 3 {
      println("缺少输入或输出文件")
      return 2
    }
    let text = match read_text_or_report(pos[1]) {
      Some(t) => t
      None => return 1
    }
    let strokes = @k.parse_strokes(text)
    if strokes.length() == 0 {
      println("解析失败：期望每行 `x,y x,y x,y`")
      return 1
    }
    let color = if given.algorithm == "red" { "#e2162a" } else { "#171717" }
    let scene = @k.scene_from_strokes(strokes, color)
    if !write_text_or_report(pos[2], @k.scene_to_svg(scene)) {
      return 1
    }
    println(
      "白板 · " +
      strokes.length().to_string() +
      " 条笔迹 · 已写入 " +
      pos[2],
    )
    return 0
  }
  if cmd == "poster" {
    let size = match given.algorithm {
      "A3" => (1191.0, 1684.0)
      "16:9" => (1920.0, 1080.0)
      _ => (794.0, 1123.0)
    }
    let scene = @k.new_scene()
    let _ = @k.add_artboard(scene, "画板", size.0, size.1)
    if pos.length() >= 2 {
      if !write_text_or_report(pos[1], @k.scene_to_svg(scene)) {
        return 1
      }
      println(
        "已写入 " +
        pos[1] +
        " · 画板 " +
        size.0.to_int().to_string() +
        "×" +
        size.1.to_int().to_string(),
      )
    } else {
      println("缺少输出文件")
      return 2
    }
    return 0
  }
  if cmd == "chart" || cmd == "gantt" {
    if pos.length() < 3 {
      println("缺少输入或输出文件")
      return 2
    }
    let text = match read_text_or_report(pos[1]) {
      Some(t) => t
      None => return 1
    }
    let scene = @k.new_scene()
    if cmd == "chart" {
      let series = @k.parse_series(text)
      if series.values.length() == 0 {
        println("解析失败：期望每行 `标签,数值`")
        return 1
      }
      let kind = if given.algorithm == "line" { "line" } else { "bar" }
      let _ = @k.add_chart(scene, series, kind, 0.0, 0.0, 460.0, 260.0)
      let nser = if series.columns.length() > 1 {
        series.columns.length()
      } else {
        1
      }
      let total = if nser > 1 {
        series.labels.length() * nser
      } else {
        series.values.length()
      }
      let extra = if nser > 1 {
        " · " + nser.to_string() + " 个系列"
      } else {
        ""
      }
      println(
        "图表 " + kind + " · " + total.to_string() + " 个数据点" + extra,
      )
    } else {
      let tasks = @k.parse_gantt(text)
      if tasks.length() == 0 {
        println("解析失败：期望每行 `任务,开始,时长`")
        return 1
      }
      @k.add_gantt(scene, tasks, 0.0, 0.0, 420.0)
      println("甘特图 · " + tasks.length().to_string() + " 个任务")
    }
    if !write_text_or_report(pos[2], @k.scene_to_svg(scene)) {
      return 1
    }
    println("已写入 " + pos[2])
    return 0
  }
  if cmd == "deps" {
    let entries = scan_packages(input)
    let pg = @k.build_project_graph(entries)
    if pg.packages.length() == 0 {
      println("没有找到 moon.pkg：请指定模块根目录")
      return 1
    }
    let (edges, max_in, max_out) = @k.graph_degrees(pg)
    println(
      "包 " +
      pg.packages.length().to_string() +
      " · 依赖 " +
      edges.to_string() +
      " · 最大入度 " +
      max_in.to_string() +
      " · 最大出度 " +
      max_out.to_string(),
    )
    let scene = @k.scene_from_project(pg)
    let err = @elk_layout.layout_with_elk(scene, "layered", "DOWN")
    if err.length() > 0 && cmd == "deps" {
      println("ELK: " + err)
    }
    if pos.length() >= 3 {
      let svg = @k.scene_to_svg(scene)
      if !write_text_or_report(pos[2], svg) {
        return 1
      }
      println("已写入 " + pos[2])
    } else {
      for s in scene.shapes {
        println(
          "  " +
          s.text +
          "  @(" +
          s.x.to_int().to_string() +
          "," +
          s.y.to_int().to_string() +
          ")",
        )
      }
    }
    return 0
  }
  let src = match read_text_or_report(input) {
    Some(s) => s
    None => return 1
  }
  let scene = if input.has_suffix(".moondraw") || input.has_suffix(".json") {
    // a saved document: parse with the kernel's FFI-free reader
    match @k.parse_json_text(src) {
      Some(v) => @k.scene_from_json_val(v)
      None => {
        println("JSON 解析失败")
        return 1
      }
    }
  } else if input.has_suffix(".drawio") {
    let sc = @k.parse_drawio(src)
    if sc.shapes.length() == 0 {
      println("解析失败：没有在 drawio 文件中识别到图形")
      return 1
    }
    sc
  } else if cmd == "mindmap" ||
    input.has_suffix(".md") ||
    input.has_suffix(".txt") {
    let mm = @k.parse_outline(src)
    if mm.texts.length() == 0 {
      println("解析失败：大纲为空")
      return 1
    }
    @k.scene_from_outline(mm)
  } else {
    let doc = @k.parse_mermaid(src)
    if doc.nodes.length() == 0 {
      println(
        "解析失败：没有识别到节点（支持 Mermaid flowchart 与缩进大纲）",
      )
      return 1
    }
    @k.scene_from_mermaid(doc)
  }
  let elk_err = @elk_layout.layout_with_elk(
    scene,
    opts.algorithm,
    opts.direction,
  )
  if elk_err.length() > 0 {
    println("ELK 布局: " + elk_err + "（已回退到内置分层布局）")
  }
  match cmd {
    "check" => {
      println(check_graph(scene).to_string())
      return if has_cycle(scene) { 1 } else { 0 }
    }
    "layout" => {
      println(check_graph(scene).to_string())
      for s in scene.shapes {
        println(
          "  " +
          s.text +
          "  @(" +
          s.x.to_int().to_string() +
          "," +
          s.y.to_int().to_string() +
          ")",
        )
      }
    }
    "pdf" => {
      if pos.length() < 3 {
        println("缺少输出文件")
        return 2
      }
      let _ = resolve_remote_images(scene)
      let pdf = @k.scene_to_pdf(scene)
      if !write_text_or_report(pos[2], pdf) {
        return 1
      }
      println(
        "已写入 " + pos[2] + " · PDF · " + check_graph(scene).to_string(),
      )
      return 0
    }
    "drawio" => {
      if pos.length() < 3 {
        println("缺少输出文件")
        return 2
      }
      let xml = @k.scene_to_drawio(scene)
      if !write_text_or_report(pos[2], xml) {
        return 1
      }
      println(
        "已写入 " +
        pos[2] +
        " · drawio · " +
        check_graph(scene).to_string(),
      )
      return 0
    }
    _ => {
      if pos.length() < 3 {
        println("缺少输出文件")
        return 2
      }
      let svg = @k.scene_to_svg(scene)
      if !write_text_or_report(pos[2], svg) {
        return 1
      }
      println("已写入 " + pos[2] + " · " + check_graph(scene).to_string())
    }
  }
  return 0
}

///|
/// Exit codes: 0 = success; 1 = input/content problem (parse failure, cycle
/// found by `check`); 2 = usage error (unknown command, missing arguments).

///|
/// Extract a supported image MIME type from magic bytes / SVG text.
fn remote_image_mime(bytes : Bytes) -> String {
  let arr = bytes.to_array()
  if arr.length() >= 8 &&
    arr[0].to_int() == 0x89 &&
    arr[1].to_int() == 0x50 &&
    arr[2].to_int() == 0x4E &&
    arr[3].to_int() == 0x47 &&
    arr[4].to_int() == 0x0D &&
    arr[5].to_int() == 0x0A &&
    arr[6].to_int() == 0x1A &&
    arr[7].to_int() == 0x0A {
    return "image/png"
  }
  if arr.length() >= 2 && arr[0].to_int() == 0xFF && arr[1].to_int() == 0xD8 {
    return "image/jpeg"
  }
  let head_len = if arr.length() < 2048 { arr.length() } else { 2048 }
  let hb : Array[Byte] = []
  for i = 0; i < head_len; i = i + 1 {
    hb.push(arr[i])
  }
  let head = @utf8.decode_lossy(Bytes::from_array(hb)).to_lower()
  if head.contains("<svg") {
    "image/svg+xml"
  } else {
    ""
  }
}

///|
async fn fetch_remote_bytes(url : String) -> (String, Bytes)? {
  let res = @http.get(url) catch {
    _ => {
      println("远程图片下载失败: " + url)
      return None
    }
  }
  let (resp, body) = res
  if resp.code < 200 || resp.code >= 300 {
    println(
      "远程图片下载失败（HTTP " + resp.code.to_string() + "）: " + url,
    )
    return None
  }
  Some((url, body.binary()))
}

///|
/// Download remote Image shapes before PDF export and replace their `text`
/// with self-contained data URIs (PNG / JPEG / SVG).
async fn resolve_remote_images(scene : @k.Scene) -> Int32 {
  let mut resolved = 0
  for s in scene.shapes {
    match s.kind {
      @k.Image =>
        if @k.is_remote_image_url(s.text) {
          let url = s.text
          let fetched = @async.with_timeout_opt(15000, async fn() {
            fetch_remote_bytes(url)
          }) catch {
            _ => None
          }
          match fetched {
            Some(Some(pair)) => {
              let bytes = pair.1
              let mime = remote_image_mime(bytes)
              if mime.length() > 0 {
                s.set_text(@k.image_data_uri(mime, bytes))
                resolved = resolved + 1
              } else {
                println(
                  "远程图片格式不支持（仅 PNG/JPEG/SVG）: " + url,
                )
              }
            }
            Some(None) => ()
            None => println("远程图片下载超时: " + url)
          }
        }
      _ => ()
    }
  }
  resolved
}

///|
async fn main {
  let args = @env.args()
  let code = run(args)
  if code != 0 {
    @env.exit(code)
  }
}

///|
fn bench_arg(args : Array[String], flag : String) -> String? {
  let mut i = 0
  while i + 1 < args.length() {
    if args[i] == flag {
      return Some(args[i + 1])
    }
    i = i + 1
  }
  None
}

///|
/// Synthetic graph used by `moondraw bench`: a grid of nodes in chain order.
fn bench_scene(count : Int32) -> @k.Scene {
  let sc = @k.new_scene()
  let cols = 10
  let ids : Array[Int32] = []
  for i = 0; i < count; i = i + 1 {
    let col = i % cols
    let row = i / cols
    let s = @k.add_shape(
      sc,
      @k.Rect,
      col.to_double() * 180.0,
      row.to_double() * 110.0,
      130.0,
      56.0,
      "节点 " + i.to_string(),
    )
    ids.push(s.id)
    if i > 0 {
      let _ = @k.add_edge(sc, ids[i - 1], s.id, "")
    }
  }
  sc
}

///|
fn algo_list(all : Array[String]) -> String {
  let b = StringBuilder(capacity=64)
  for i = 0; i < all.length(); i = i + 1 {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(all[i])
  }
  b.to_string()
}

///|
/// `moondraw bench [--nodes N] [--algorithm name]`.
///
/// Runs every algorithm ELK actually registers over the same synthetic scene,
/// prints elapsed milliseconds and success/failure per algorithm, then the
/// kernel's own JSON/SVG serialisation bench. Timings are machine-specific;
/// the table structure and algorithm names are stable.
fn run_bench(rest : Array[String]) -> Int32 {
  let nodes = match bench_arg(rest, "--nodes") {
    Some(raw) =>
      match @k.parse_number(raw) {
        Some(v) =>
          if v >= 2.0 && v <= 5000.0 {
            v.to_int()
          } else {
            println("无效的节点数: " + raw + "（范围 2..5000）")
            return 2
          }
        None => {
          println("无效的节点数: " + raw)
          return 2
        }
      }
    None => 120
  }
  let all = @elk_layout.known_algorithms()
  let algos : Array[String] = []
  match bench_arg(rest, "--algorithm") {
    Some(name) =>
      if all.contains(name) {
        algos.push(name)
      } else {
        println(
          "未知算法: " + name + "（可用: " + algo_list(all) + "）",
        )
        return 2
      }
    None =>
      for a in all {
        algos.push(a)
      }
  }
  println(
    "基准 · 节点 " +
    nodes.to_string() +
    " · 边 " +
    (nodes - 1).to_string() +
    " · 算法 " +
    algos.length().to_string(),
  )
  println("算法\t耗时(ms)\t状态")
  for a in algos {
    let sc = bench_scene(nodes)
    let t0 = @async.now()
    let err = @elk_layout.layout_with_elk(sc, a, "DOWN")
    let t1 = @async.now()
    let status = if err.length() == 0 { "ok" } else { err }
    println(a + "\t" + (t1 - t0).to_string() + "\t" + status)
  }
  let report = @k.kernel_bench(nodes, () => @async.now().to_double())
  println("内核序列化: " + report)
  0
}
