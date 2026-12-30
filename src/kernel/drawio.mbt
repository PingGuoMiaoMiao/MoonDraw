// draw.io (.drawio / mxGraph XML) import + export.
//
// Export covers diagram shapes, images, and edges (including edge waypoints).
// Charts, gantt bars/axes and strokes are embedded as SVG image cells with a
// `moondrawKind` marker plus their payload in the style, so they display in
// draw.io and round-trip back to native shapes. Import is a small tag/attribute
// reader for mxCell / mxGeometry / mxPoint: enough for files written by
// draw.io and by this exporter.

///|
fn drawio_chars_to_string(
  cs : Array[Char],
  start : Int32,
  stop : Int32,
) -> String {
  let b = StringBuilder(capacity=32)
  let mut i = start
  while i < stop && i < cs.length() {
    b.write_char(cs[i])
    i = i + 1
  }
  b.to_string()
}

///|
fn xml_unescape(s : String) -> String {
  let cs = s.to_array()
  let b = StringBuilder(capacity=32)
  let mut i = 0
  while i < cs.length() {
    let c = cs[i]
    if c == '&' {
      let mut end = -1
      let mut j = i + 1
      while j < cs.length() && j < i + 10 {
        if cs[j] == ';' {
          end = j
          break
        }
        j = j + 1
      }
      if end > i + 1 {
        let ent = drawio_chars_to_string(cs, i + 1, end)
        let decoded = match ent {
          "quot" => Some("\"")
          "apos" => Some("'")
          "lt" => Some("<")
          "gt" => Some(">")
          "amp" => Some("&")
          "nbsp" => Some(" ")
          _ => None
        }
        match decoded {
          Some(d) => {
            b.write_string(d)
            i = end + 1
            continue
          }
          None => ()
        }
      }
    }
    b.write_char(c)
    i = i + 1
  }
  b.to_string()
}

///|
fn drawio_strip_html(s : String) -> String {
  let lower = s.to_lower()
  let has_html = lower.contains("<div") ||
    lower.contains("<span") ||
    lower.contains("<br") ||
    lower.contains("<p") ||
    lower.contains("<b>") ||
    lower.contains("<i>") ||
    lower.contains("<font")
  if !has_html {
    return s.trim().to_owned()
  }
  let cs = s.to_array()
  let b = StringBuilder(capacity=32)
  let mut in_tag = false
  for c in cs {
    if c == '<' {
      in_tag = true
    } else if c == '>' {
      in_tag = false
      b.write_char(' ')
    } else if !in_tag {
      b.write_char(c)
    }
  }
  b.to_string().trim().to_owned()
}

///|
/// Parse the attributes of a tag body (without `<` / `>` / `/`).
fn drawio_attrs(tag : String) -> Array[(String, String)] {
  let out : Array[(String, String)] = []
  let cs = tag.to_array()
  let n = cs.length()
  let mut i = 0
  // Skip the tag name.
  while i < n && cs[i] != ' ' && cs[i] != '\t' && cs[i] != '\n' && cs[i] != '\r' {
    i = i + 1
  }
  while i < n {
    while i < n &&
          (cs[i] == ' ' || cs[i] == '\t' || cs[i] == '\n' || cs[i] == '\r') {
      i = i + 1
    }
    if i >= n {
      break
    }
    let key_start = i
    while i < n && cs[i] != '=' && cs[i] != ' ' && cs[i] != '\t' {
      i = i + 1
    }
    let key = drawio_chars_to_string(cs, key_start, i)
    while i < n && (cs[i] == ' ' || cs[i] == '\t') {
      i = i + 1
    }
    if i >= n || cs[i] != '=' {
      continue
    }
    i = i + 1
    while i < n && (cs[i] == ' ' || cs[i] == '\t') {
      i = i + 1
    }
    if i >= n || (cs[i] != '"' && cs[i] != '\'') {
      continue
    }
    let quote = cs[i]
    i = i + 1
    let val_start = i
    while i < n && cs[i] != quote {
      i = i + 1
    }
    let raw = drawio_chars_to_string(cs, val_start, i)
    out.push((key, xml_unescape(raw)))
    if i < n {
      i = i + 1
    }
  }
  out
}

///|
fn attr_get(attrs : Array[(String, String)], key : String) -> String {
  for a in attrs {
    if a.0 == key {
      return a.1
    }
  }
  ""
}

///|
fn drawio_style_get(style : String, key : String) -> String {
  let prefix = key + "="
  for part in style.split(";") {
    let p = part.to_owned().trim().to_owned()
    if p.has_prefix(prefix) {
      return p[prefix.length():].trim().to_owned()
    }
  }
  ""
}

///|
fn drawio_kind(style : String) -> ShapeKind {
  let s = style.to_lower()
  if s.contains("shape=star") || s.contains("star;") {
    Star
  } else if s.contains("shape=triangle") || s.contains("triangle;") {
    Triangle
  } else if s.contains("rhombus") {
    Diamond
  } else if s.contains("shape=circle") || s.contains("ellipse") {
    Ellipse
  } else if s.contains("shape=hexagon") {
    Hexagon
  } else if s.contains("parallelogram") {
    Parallelogram
  } else if s.contains("cylinder") {
    Cylinder
  } else if s.contains("document") {
    Document
  } else if s.contains("shape=image") {
    Image
  } else if s.contains("text;") || s.has_prefix("text") {
    Text
  } else if s.contains("rounded=1") {
    Round
  } else {
    Rect
  }
}

///|
fn drawio_number(
  attrs : Array[(String, String)],
  key : String,
  default : Double,
) -> Double {
  match parse_number(attr_get(attrs, key)) {
    Some(v) => v
    None => default
  }
}

///|
priv struct DrawioCell {
  id : String
  value : String
  style : String
  is_vertex : Bool
  is_edge : Bool
  source : String
  target : String
  parent : String
  mut x : Double
  mut y : Double
  mut w : Double
  mut h : Double
  via : Array[(Double, Double)]
}

///|
/// Parse a `.drawio` / mxGraph XML document into a Scene.
pub fn parse_drawio(xml : String) -> Scene {
  let cells : Array[DrawioCell] = []
  let cs = xml.to_array()
  let n = cs.length()
  let mut i = 0
  let mut cur = -1
  let mut in_points = false
  while i < n {
    if cs[i] != '<' {
      i = i + 1
      continue
    }
    let start = i + 1
    let mut j = start
    let mut quote : Char = ' '
    while j < n {
      let c = cs[j]
      if quote != ' ' {
        if c == quote {
          quote = ' '
        }
      } else if c == '"' || c == '\'' {
        quote = c
      } else if c == '>' {
        break
      }
      j = j + 1
    }
    if j >= n {
      break
    }
    let raw_tag = drawio_chars_to_string(cs, start, j).trim().to_owned()
    i = j + 1
    if raw_tag.length() == 0 ||
      raw_tag.has_prefix("?") ||
      raw_tag.has_prefix("!") {
      continue
    }
    let closing = raw_tag.has_prefix("/")
    let mut body = if closing { raw_tag[1:].trim().to_owned() } else { raw_tag }
    if body.has_suffix("/") {
      body = body[:body.length() - 1].trim().to_owned()
    }
    let ccs = body.to_array()
    let mut k = 0
    while k < ccs.length() && ccs[k] != ' ' && ccs[k] != '\t' {
      k = k + 1
    }
    let name = drawio_chars_to_string(ccs, 0, k)
    let attrs = if closing { [] } else { drawio_attrs(body) }
    if name == "mxCell" && !closing {
      let value = drawio_strip_html(attr_get(attrs, "value"))
      cells.push(DrawioCell::{
        id: attr_get(attrs, "id"),
        value,
        style: attr_get(attrs, "style"),
        is_vertex: attr_get(attrs, "vertex") == "1",
        is_edge: attr_get(attrs, "edge") == "1",
        source: attr_get(attrs, "source"),
        target: attr_get(attrs, "target"),
        parent: attr_get(attrs, "parent"),
        x: 0.0,
        y: 0.0,
        w: 80.0,
        h: 40.0,
        via: [],
      })
      cur = cells.length() - 1
    } else if name == "mxCell" && closing {
      cur = -1
    } else if name == "mxGeometry" && cur >= 0 {
      cells[cur].x = drawio_number(attrs, "x", cells[cur].x)
      cells[cur].y = drawio_number(attrs, "y", cells[cur].y)
      cells[cur].w = drawio_number(attrs, "width", cells[cur].w)
      cells[cur].h = drawio_number(attrs, "height", cells[cur].h)
    } else if name == "Array" && cur >= 0 && attr_get(attrs, "as") == "points" {
      in_points = true
    } else if name == "Array" && closing {
      in_points = false
    } else if name == "mxPoint" && cur >= 0 && in_points {
      cells[cur].via.push(
        (drawio_number(attrs, "x", 0.0), drawio_number(attrs, "y", 0.0)),
      )
    }
  }
  let sc = new_scene()
  let id_map : Array[(String, Int32)] = []
  // Group cells carry bounds; children store coordinates relative to them.
  let group_infos : Array[(String, Int32, Double, Double)] = []
  let mut next_group = 1
  for cell in cells {
    if cell.is_vertex &&
      !cell.is_edge &&
      cell.style.to_lower().trim().has_prefix("group") {
      let id = cell.id
      let mut gid = if id.has_prefix("g") && id.length() > 1 {
        parse_nonneg_int(id[1:].to_owned())
      } else {
        -1
      }
      if gid <= 0 {
        gid = next_group
      }
      if gid >= next_group {
        next_group = gid + 1
      }
      group_infos.push((cell.id, gid, cell.x, cell.y))
    }
  }
  for cell in cells {
    if cell.is_vertex && !cell.is_edge {
      let lower = cell.style.to_lower()
      if lower.trim().has_prefix("group") {
        continue
      }
      let marker = drawio_style_get(cell.style, "moondrawKind")
      let kind = if marker == "chart" {
        Chart
      } else if marker == "gantt" {
        GanttBar
      } else if marker == "gantt-axis" {
        GanttAxis
      } else if marker == "stroke" {
        Stroke
      } else {
        drawio_kind(cell.style)
      }
      let text = match kind {
        Image => drawio_unescape_image(drawio_style_get(cell.style, "image"))
        _ => cell.value
      }
      let mut gid = 0
      let mut ax = cell.x
      let mut ay = cell.y
      for gi in group_infos {
        if gi.0 == cell.parent {
          gid = gi.1
          ax = ax + gi.2
          ay = ay + gi.3
        }
      }
      let s = add_shape(
        sc,
        kind,
        ax,
        ay,
        maxd(cell.w, 1.0),
        maxd(cell.h, 1.0),
        text,
      )
      if gid > 0 {
        s.set_group(gid)
      }
      let fill = drawio_style_get(cell.style, "fillColor")
      let stroke = drawio_style_get(cell.style, "strokeColor")
      if fill.length() > 0 || stroke.length() > 0 {
        s.restyle(
          if fill.length() > 0 {
            fill
          } else {
            s.fill
          },
          if stroke.length() > 0 {
            stroke
          } else {
            s.stroke
          },
        )
      }
      let sw = drawio_style_get(cell.style, "strokeWidth")
      match parse_number(sw) {
        Some(w) => if w > 0.0 { s.set_border_width(w) }
        None => ()
      }
      let fc = drawio_style_get(cell.style, "fontColor")
      if fc.length() > 0 {
        s.set_text_color(fc)
      }
      if marker == "chart" || marker == "stroke" {
        let vals = drawio_parse_numbers(
          drawio_style_get(cell.style, "moondrawData"),
        )
        if vals.length() > 0 {
          s.set_data(vals)
        }
      }
      if marker == "gantt" || marker == "gantt-axis" {
        let st = drawio_number_from_style(cell.style, "moondrawStart", 0.0)
        let en = drawio_number_from_style(cell.style, "moondrawEnd", 0.0)
        let lane = drawio_number_from_style(cell.style, "moondrawLane", 0.0).to_int()
        if st != 0.0 || en != 0.0 || lane != 0 {
          s.set_span(st, en, lane)
        }
      }
      id_map.push((cell.id, s.id))
    }
  }
  for cell in cells {
    if cell.is_edge {
      let mut from = -1
      let mut to = -1
      for m in id_map {
        if m.0 == cell.source {
          from = m.1
        }
        if m.0 == cell.target {
          to = m.1
        }
      }
      if from >= 0 && to >= 0 {
        let e = add_edge(sc, from, to, cell.value)
        e.set_stroke(drawio_style_get(cell.style, "strokeColor"))
        let dash_attr = drawio_style_get(cell.style, "dashed")
        let dash_pattern = drawio_style_get(cell.style, "dashPattern")
        if dash_attr == "1" || dash_pattern.length() > 0 {
          e.set_dashed(true)
        }
        let end_arrow = drawio_style_get(cell.style, "endArrow")
        let start_arrow = drawio_style_get(cell.style, "startArrow")
        e.set_arrows(
          start_arrow.length() > 0 && start_arrow != "none",
          end_arrow != "none",
        )
        let sw = drawio_style_get(cell.style, "strokeWidth")
        match parse_number(sw) {
          Some(w) => if w > 0.0 { e.set_stroke_width(w) }
          None => ()
        }
        if drawio_style_get(cell.style, "curved") == "1" {
          e.set_routing("curve")
        } else if drawio_style_get(cell.style, "edgeStyle") == "none" {
          e.set_routing("straight")
        }
        let fp = drawio_port_from_xy(
          drawio_style_get(cell.style, "exitX"),
          drawio_style_get(cell.style, "exitY"),
        )
        let tp = drawio_port_from_xy(
          drawio_style_get(cell.style, "entryX"),
          drawio_style_get(cell.style, "entryY"),
        )
        if fp.length() > 0 || tp.length() > 0 {
          e.set_ports(fp, tp)
        }
        for p in cell.via {
          e.via.push(p)
        }
      }
    }
  }
  sc
}

///|
fn drawio_style_for(s : Shape) -> String {
  let b = StringBuilder(capacity=64)
  match s.kind {
    Rect => b.write_string("rounded=0;whiteSpace=wrap;html=1;")
    Round => b.write_string("rounded=1;whiteSpace=wrap;html=1;")
    Diamond => b.write_string("rhombus;whiteSpace=wrap;html=1;")
    Ellipse => b.write_string("ellipse;whiteSpace=wrap;html=1;")
    Circle => b.write_string("ellipse;whiteSpace=wrap;html=1;")
    Triangle => b.write_string("triangle;whiteSpace=wrap;html=1;")
    Star =>
      b.write_string(
        "shape=star;perimeter=starPerimeter;fixedSize=1;whiteSpace=wrap;html=1;",
      )
    Image => {
      b.write_string(
        "shape=image;verticalLabelPosition=bottom;verticalAlign=top;imageAspect=0;aspect=fixed;image=",
      )
      b.write_string(drawio_escape_image(s.text))
      b.write_string(";")
    }
    Text => b.write_string("text;html=1;strokeColor=none;fillColor=none;")
    Parallelogram =>
      b.write_string(
        "shape=parallelogram;perimeter=parallelogramPerimeter;whiteSpace=wrap;html=1;",
      )
    Hexagon =>
      b.write_string(
        "shape=hexagon;perimeter=hexagonPerimeter2;whiteSpace=wrap;html=1;",
      )
    Cylinder =>
      b.write_string(
        "shape=cylinder3;whiteSpace=wrap;html=1;boundedLbl=1;backgroundOutline=1;size=15;",
      )
    Document =>
      b.write_string("shape=document;whiteSpace=wrap;html=1;boundedLbl=1;")
    _ => b.write_string("rounded=0;whiteSpace=wrap;html=1;")
  }
  match s.kind {
    Text => ()
    Image => ()
    _ => {
      b.write_string("fillColor=")
      b.write_string(s.fill)
      b.write_string(";strokeColor=")
      b.write_string(s.stroke)
      b.write_string(";")
    }
  }
  if s.stroke_width > 0.0 && s.stroke_width == s.stroke_width {
    b.write_string("strokeWidth=")
    b.write_string(fmt(s.stroke_width))
    b.write_string(";")
  }
  if s.text_color.length() > 0 {
    b.write_string("fontColor=")
    b.write_string(s.text_color)
    b.write_string(";")
  }
  b.to_string()
}

///|
fn drawio_exportable(_kind : ShapeKind) -> Bool {
  true
}

///|
fn drawio_parse_numbers(s : String) -> Array[Double] {
  let out : Array[Double] = []
  for part in s.split(",") {
    let t = part.to_owned().trim().to_owned()
    if t.length() > 0 {
      match parse_number(t) {
        Some(v) => out.push(v)
        None => ()
      }
    }
  }
  out
}

///|
fn drawio_number_from_style(
  style : String,
  key : String,
  default : Double,
) -> Double {
  match parse_number(drawio_style_get(style, key)) {
    Some(v) => v
    None => default
  }
}

///|
fn drawio_base64(data : Bytes) -> String {
  let alpha = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".to_array()
  let arr = data.to_array()
  let n = arr.length()
  let b = StringBuilder(capacity=(n + 2) / 3 * 4)
  let mut i = 0
  while i < n {
    let b0 = arr[i].to_int()
    let has1 = i + 1 < n
    let has2 = i + 2 < n
    let b1 = if has1 { arr[i + 1].to_int() } else { 0 }
    let b2 = if has2 { arr[i + 2].to_int() } else { 0 }
    let v = b0 * 65536 + b1 * 256 + b2
    b.write_char(alpha[v / 262144])
    b.write_char(alpha[v / 4096 % 64])
    b.write_char(if has1 { alpha[v / 64 % 64] } else { '=' })
    b.write_char(if has2 { alpha[v % 64] } else { '=' })
    i = i + 3
  }
  b.to_string()
}

///|
/// Render one non-diagram shape as a standalone SVG image cell.
fn drawio_shape_svg(s : Shape) -> String {
  let tmp = new_scene()
  let w = maxd(s.w, 1.0)
  let h = maxd(s.h, 1.0)
  let c = add_shape(tmp, s.kind, s.x, s.y, w, h, s.text)
  c.restyle(s.fill, s.stroke)
  c.set_data(s.data.copy())
  c.set_span(s.start, s.end, s.lane)
  if s.angle != 0.0 && s.angle == s.angle {
    c.set_angle(s.angle)
  }
  if s.stroke_width > 0.0 && s.stroke_width == s.stroke_width {
    c.set_border_width(s.stroke_width)
  }
  if s.text_color.length() > 0 {
    c.set_text_color(s.text_color)
  }
  let pad = match s.kind {
    GanttAxis => 24.0
    _ => 4.0
  }
  scene_to_svg_in(tmp, (s.x, s.y, s.x + w, s.y + h), pad)
}

///|
fn drawio_special_kind(kind : ShapeKind) -> String {
  match kind {
    Chart => "chart"
    GanttBar => "gantt"
    GanttAxis => "gantt-axis"
    Stroke => "stroke"
    _ => ""
  }
}

///|
/// Style for chart/gantt/stroke cells: a self-contained SVG image plus the
/// marker and payload needed to rebuild the native shape on import.
fn drawio_special_style(s : Shape) -> String {
  let svg = drawio_shape_svg(s)
  let uri = "data:image/svg+xml;base64," + drawio_base64(@utf8.encode(svg))
  let b = StringBuilder(capacity=128 + uri.length() * 2)
  b.write_string(
    "shape=image;verticalLabelPosition=bottom;verticalAlign=top;imageAspect=0;aspect=fixed;image=",
  )
  b.write_string(drawio_escape_image(uri))
  b.write_string(";moondrawKind=")
  b.write_string(drawio_special_kind(s.kind))
  b.write_string(";")
  match s.kind {
    Chart | Stroke =>
      if s.data.length() > 0 {
        b.write_string("moondrawData=")
        for i = 0; i < s.data.length(); i = i + 1 {
          if i > 0 {
            b.write_string(",")
          }
          b.write_string(fmt(s.data[i]))
        }
        b.write_string(";")
      }
    GanttBar | GanttAxis => {
      b.write_string("moondrawStart=")
      b.write_string(fmt(s.start))
      b.write_string(";moondrawEnd=")
      b.write_string(fmt(s.end))
      b.write_string(";moondrawLane=")
      b.write_string(s.lane.to_string())
      b.write_string(";")
    }
    _ => ()
  }
  b.write_string("fillColor=")
  b.write_string(s.fill)
  b.write_string(";strokeColor=")
  b.write_string(s.stroke)
  b.write_string(";")
  if s.stroke_width > 0.0 && s.stroke_width == s.stroke_width {
    b.write_string("strokeWidth=")
    b.write_string(fmt(s.stroke_width))
    b.write_string(";")
  }
  if s.text_color.length() > 0 {
    b.write_string("fontColor=")
    b.write_string(s.text_color)
    b.write_string(";")
  }
  b.to_string()
}

///|
fn drawio_export_style(s : Shape) -> String {
  if drawio_special_kind(s.kind).length() > 0 {
    drawio_special_style(s)
  } else {
    drawio_style_for(s)
  }
}

///|
/// Export a scene as draw.io (mxGraph) XML. Diagram shapes, images, edges
/// (with waypoints), and chart/gantt/stroke SVG-image cells are kept.
pub fn scene_to_drawio(scene : Scene) -> String {
  let b = StringBuilder(capacity=1024)
  b.write_string("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n")
  b.write_string("<mxfile host=\"moondraw\" type=\"device\">\n")
  b.write_string("  <diagram id=\"moondraw\" name=\"Page-1\">\n")
  b.write_string(
    "    <mxGraphModel dx=\"0\" dy=\"0\" grid=\"1\" gridSize=\"8\" guides=\"1\" tooltips=\"1\" connect=\"1\" arrows=\"1\" fold=\"1\" page=\"1\" pageScale=\"1\" pageWidth=\"827\" pageHeight=\"1169\" math=\"0\" shadow=\"0\">\n",
  )
  b.write_string("      <root>\n")
  b.write_string("        <mxCell id=\"0\"/>\n")
  b.write_string("        <mxCell id=\"1\" parent=\"0\"/>\n")
  let exported : Array[Int32] = []
  let group_ids : Array[Int32] = []
  for s in scene.shapes {
    if drawio_exportable(s.kind) && s.group != 0 && !group_ids.contains(s.group) {
      group_ids.push(s.group)
    }
  }
  let group_bounds : Array[(Int32, Double, Double, Double, Double)] = []
  for gid in group_ids {
    let mut first = true
    let mut minx = 0.0
    let mut miny = 0.0
    let mut maxx = 0.0
    let mut maxy = 0.0
    for s in scene.shapes {
      if drawio_exportable(s.kind) && s.group == gid {
        if first {
          minx = s.x
          miny = s.y
          maxx = s.x + s.w
          maxy = s.y + s.h
          first = false
        } else {
          minx = mind(minx, s.x)
          miny = mind(miny, s.y)
          maxx = maxd(maxx, s.x + s.w)
          maxy = maxd(maxy, s.y + s.h)
        }
      }
    }
    let gw = maxd(maxx - minx, 1.0)
    let gh = maxd(maxy - miny, 1.0)
    group_bounds.push((gid, minx, miny, gw, gh))
    b.write_string("        <mxCell id=\"g")
    b.write_string(gid.to_string())
    b.write_string(
      "\" value=\"\" style=\"group\" vertex=\"1\" connectable=\"0\" parent=\"1\"><mxGeometry x=\"",
    )
    b.write_string(fmt(minx))
    b.write_string("\" y=\"")
    b.write_string(fmt(miny))
    b.write_string("\" width=\"")
    b.write_string(fmt(gw))
    b.write_string("\" height=\"")
    b.write_string(fmt(gh))
    b.write_string("\" as=\"geometry\"/></mxCell>\n")
  }
  for s in scene.shapes {
    if drawio_exportable(s.kind) {
      exported.push(s.id)
      let mut parent = "1"
      let mut sx = s.x
      let mut sy = s.y
      if s.group != 0 {
        for gb in group_bounds {
          if gb.0 == s.group {
            parent = "g" + s.group.to_string()
            sx = s.x - gb.1
            sy = s.y - gb.2
          }
        }
      }
      b.write_string("        <mxCell id=\"n")
      b.write_string(s.id.to_string())
      b.write_string("\" value=\"")
      b.write_string(xml_escape(s.text))
      b.write_string("\" style=\"")
      b.write_string(xml_escape(drawio_export_style(s)))
      b.write_string("\" vertex=\"1\" parent=\"")
      b.write_string(parent)
      b.write_string("\"><mxGeometry x=\"")
      b.write_string(fmt(sx))
      b.write_string("\" y=\"")
      b.write_string(fmt(sy))
      b.write_string("\" width=\"")
      b.write_string(fmt(s.w))
      b.write_string("\" height=\"")
      b.write_string(fmt(s.h))
      b.write_string("\" as=\"geometry\"/></mxCell>\n")
    }
  }
  for e in scene.edges {
    if exported.contains(e.from) && exported.contains(e.to) {
      let es = StringBuilder(capacity=128)
      let routing = edge_routing(e)
      if routing == "straight" {
        es.write_string("edgeStyle=none;")
      } else {
        es.write_string("edgeStyle=orthogonalEdgeStyle;")
      }
      es.write_string(
        "rounded=0;orthogonalLoop=1;jettySize=auto;html=1;strokeColor=",
      )
      es.write_string(edge_color(e))
      es.write_string(";strokeWidth=")
      es.write_string(fmt(edge_width(e)))
      es.write_string(";")
      if routing == "curve" {
        es.write_string("curved=1;")
      }
      if e.dashed {
        es.write_string("dashed=1;dashPattern=6 4;")
      }
      if e.arrow_end {
        es.write_string("endArrow=block;")
      } else {
        es.write_string("endArrow=none;")
      }
      if e.arrow_start {
        es.write_string("startArrow=block;")
      }
      match drawio_port_xy(e.from_port) {
        Some((px, py)) => {
          es.write_string("exitX=")
          es.write_string(fmt(px))
          es.write_string(";exitY=")
          es.write_string(fmt(py))
          es.write_string(";exitPerimeter=0;")
        }
        None => ()
      }
      match drawio_port_xy(e.to_port) {
        Some((px, py)) => {
          es.write_string("entryX=")
          es.write_string(fmt(px))
          es.write_string(";entryY=")
          es.write_string(fmt(py))
          es.write_string(";entryPerimeter=0;")
        }
        None => ()
      }
      b.write_string("        <mxCell id=\"e")
      b.write_string(e.id.to_string())
      b.write_string("\" value=\"")
      b.write_string(xml_escape(e.label))
      b.write_string("\" style=\"")
      b.write_string(xml_escape(es.to_string()))
      b.write_string("\" edge=\"1\" parent=\"1\" source=\"n")
      b.write_string(e.from.to_string())
      b.write_string("\" target=\"n")
      b.write_string(e.to.to_string())
      b.write_string("\">")
      if e.via.length() > 0 {
        b.write_string(
          "<mxGeometry relative=\"1\" as=\"geometry\"><Array as=\"points\">",
        )
        for p in e.via {
          b.write_string("<mxPoint x=\"")
          b.write_string(fmt(p.0))
          b.write_string("\" y=\"")
          b.write_string(fmt(p.1))
          b.write_string("\"/>")
        }
        b.write_string("</Array></mxGeometry></mxCell>\n")
      } else {
        b.write_string(
          "<mxGeometry relative=\"1\" as=\"geometry\"/></mxCell>\n",
        )
      }
    }
  }
  b.write_string("      </root>\n")
  b.write_string("    </mxGraphModel>\n")
  b.write_string("  </diagram>\n")
  b.write_string("</mxfile>\n")
  b.to_string()
}

///|
fn drawio_port_xy(port : String) -> (Double, Double)? {
  match port {
    "top" => Some((0.5, 0.0))
    "right" => Some((1.0, 0.5))
    "bottom" => Some((0.5, 1.0))
    "left" => Some((0.0, 0.5))
    _ => None
  }
}

///|
fn drawio_port_from_xy(xs : String, ys : String) -> String {
  match (parse_number(xs), parse_number(ys)) {
    (Some(x), Some(y)) =>
      if absd(x - 0.5) < 0.1 && y < 0.1 {
        "top"
      } else if x > 0.9 && absd(y - 0.5) < 0.1 {
        "right"
      } else if absd(x - 0.5) < 0.1 && y > 0.9 {
        "bottom"
      } else if x < 0.1 && absd(y - 0.5) < 0.1 {
        "left"
      } else {
        ""
      }
    _ => ""
  }
}

///|
fn drawio_escape_image(s : String) -> String {
  s.replace_all(old="%", new="%25").replace_all(old=";", new="%3B")
}

///|
fn drawio_unescape_image(s : String) -> String {
  s.replace_all(old="%3B", new=";").replace_all(old="%25", new="%")
}
