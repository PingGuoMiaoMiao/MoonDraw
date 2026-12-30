///|
/// An empty scene with a fresh id counter.
pub fn new_scene() -> Scene {
  Scene::{ shapes: [], edges: [], next_id: 1, }
}

///|
/// Default fill colour for a shape kind.
pub fn fill_for(kind : ShapeKind) -> String {
  match kind {
    Diamond
    | Ellipse
    | Parallelogram
    | Hexagon
    | Cylinder
    | Document
    | Circle
    | Triangle
    | Star => "#fafafa"
    _ => "#ffffff"
  }
}

///|
/// Default stroke colour for a shape kind.
pub fn stroke_for(kind : ShapeKind) -> String {
  match kind {
    Text => "#0070f3"
    _ => "#d4d4d4"
  }
}

///|
/// Append a shape, assigning the next id, and return it.
pub fn add_shape(
  scene : Scene,
  kind : ShapeKind,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  text : String,
) -> Shape {
  let s = Shape::{
    id: scene.next_id,
    kind,
    x,
    y,
    w,
    h,
    text,
    fill: fill_for(kind),
    stroke: stroke_for(kind),
    group: 0,
    data: [],
    start: 0.0,
    end: 0.0,
    lane: 0,
    angle: 0.0,
    stroke_width: 0.0,
    text_color: "",
  }
  scene.next_id = scene.next_id + 1
  scene.shapes.push(s)
  s
}

///|
/// Connect two shape ids with a directed edge; returns the new edge.
pub fn add_edge(
  scene : Scene,
  from : Int32,
  to : Int32,
  label : String,
) -> Edge {
  let e = Edge::{
    id: scene.next_id,
    from,
    to,
    label,
    via: [],
    stroke: "",
    dashed: false,
    arrow_start: false,
    arrow_end: true,
    stroke_width: 0.0,
    routing: "",
    from_port: "",
    to_port: "",
  }
  scene.next_id = scene.next_id + 1
  scene.edges.push(e)
  e
}

///|
/// Effective connector colour: the custom stroke when set, else default grey.
pub fn edge_color(e : Edge) -> String {
  if e.stroke.length() > 0 {
    e.stroke
  } else {
    "#a3a3a3"
  }
}

///|
/// Effective shape outline width (default 1.5).
pub fn shape_stroke_width(s : Shape) -> Double {
  if s.stroke_width > 0.0 {
    s.stroke_width
  } else {
    1.5
  }
}

///|
/// Effective shape text colour (default #171717, or #0070f3 for Text).
pub fn shape_text_color(s : Shape) -> String {
  if s.text_color.length() > 0 {
    s.text_color
  } else {
    match s.kind {
      Text => "#0070f3"
      _ => "#171717"
    }
  }
}

///|
/// Effective connector line width (default 1.6).
pub fn edge_width(e : Edge) -> Double {
  if e.stroke_width > 0.0 {
    e.stroke_width
  } else {
    1.6
  }
}

///|
/// Effective routing style: orthogonal unless set to straight/curve.
pub fn edge_routing(e : Edge) -> String {
  if e.routing.length() > 0 {
    e.routing
  } else {
    "orthogonal"
  }
}

///|
/// Look up a shape by id.
pub fn find_shape(scene : Scene, id : Int32) -> Shape? {
  for s in scene.shapes {
    if s.id == id {
      return Some(s)
    }
  }
  None
}

///|
/// Look up an edge by id.
pub fn find_edge(scene : Scene, id : Int32) -> Edge? {
  for e in scene.edges {
    if e.id == id {
      return Some(e)
    }
  }
  None
}

///|
/// Remove a shape and every edge incident to it.
pub fn remove_shape(scene : Scene, id : Int32) -> Unit {
  let shapes : Array[Shape] = []
  for s in scene.shapes {
    if s.id != id {
      shapes.push(s)
    }
  }
  scene.shapes = shapes
  let edges : Array[Edge] = []
  for e in scene.edges {
    if e.from != id && e.to != id {
      edges.push(e)
    }
  }
  scene.edges = edges
}

///|
/// Empty the scene and reset the id counter.
pub fn clear_scene(scene : Scene) -> Unit {
  scene.shapes = []
  scene.edges = []
  scene.next_id = 1
}

///|
/// A small built-in flowchart shown by the editor on first load.
pub fn demo_scene() -> Scene {
  let sc = new_scene()
  let _ = add_shape(sc, Round, 120.0, 140.0, 150.0, 64.0, "开始")
  let _ = add_shape(sc, Diamond, 350.0, 118.0, 200.0, 110.0, "数据有效?")
  let _ = add_shape(sc, Rect, 640.0, 140.0, 160.0, 64.0, "处理数据")
  let _ = add_shape(sc, Ellipse, 380.0, 350.0, 150.0, 64.0, "结束")
  let _ = add_edge(sc, 1, 2, "")
  let _ = add_edge(sc, 2, 3, "是")
  let _ = add_edge(sc, 2, 4, "否")
  sc
}

///|
/// Bounding box of all shapes as (min_x, min_y, max_x, max_y).
pub fn scene_bounds(scene : Scene) -> (Double, Double, Double, Double) {
  if scene.shapes.length() == 0 {
    return (0.0, 0.0, 0.0, 0.0)
  }
  let first = scene.shapes[0]
  let mut min_x = first.x
  let mut min_y = first.y
  let mut max_x = first.x + first.w
  let mut max_y = first.y + first.h
  for s in scene.shapes {
    min_x = mind(min_x, s.x)
    min_y = mind(min_y, s.y)
    max_x = maxd(max_x, s.x + s.w)
    max_y = maxd(max_y, s.y + s.h)
  }
  (min_x, min_y, max_x, max_y)
}

///|
/// Escape backslash, double quote and newline for the hand-rolled JSON writer.
pub fn json_escape(s : String) -> String {
  s
  .replace_all(old="\\", new="\\\\")
  .replace_all(old="\"", new="\\\"")
  .replace_all(old="\n", new="\\n")
}

///|
/// Stable serialised name of a shape kind.
pub fn kind_name(k : ShapeKind) -> String {
  match k {
    Rect => "rect"
    Round => "round"
    Diamond => "diamond"
    Ellipse => "ellipse"
    Text => "text"
    Parallelogram => "parallelogram"
    Hexagon => "hexagon"
    Cylinder => "cylinder"
    Document => "document"
    Circle => "circle"
    Triangle => "triangle"
    Star => "star"
    Image => "image"
    Chart => "chart"
    Stroke => "stroke"
    GanttBar => "gantt"
    GanttAxis => "gantt-axis"
  }
}

///|
/// Inverse of `kind_name`; unknown names fall back to `Rect`.
pub fn kind_from_name(name : String) -> ShapeKind {
  if name == "round" {
    Round
  } else if name == "diamond" {
    Diamond
  } else if name == "ellipse" {
    Ellipse
  } else if name == "text" {
    Text
  } else if name == "parallelogram" {
    Parallelogram
  } else if name == "hexagon" {
    Hexagon
  } else if name == "cylinder" {
    Cylinder
  } else if name == "document" {
    Document
  } else if name == "circle" {
    Circle
  } else if name == "triangle" {
    Triangle
  } else if name == "star" {
    Star
  } else if name == "image" {
    Image
  } else if name == "chart" {
    Chart
  } else if name == "stroke" {
    Stroke
  } else if name == "gantt" {
    GanttBar
  } else if name == "gantt-axis" {
    GanttAxis
  } else {
    Rect
  }
}

///|
/// Serialise the whole scene to the `.moondraw` JSON document.
pub fn scene_to_json(scene : Scene) -> String {
  let b = StringBuilder(capacity=2048)
  b.write_string("{\"shapes\":[")
  let mut first = true
  for s in scene.shapes {
    if !first {
      b.write_string(",")
    }
    first = false
    b.write_string("{\"id\":")
    b.write_string(s.id.to_string())
    b.write_string(",\"kind\":\"")
    b.write_string(kind_name(s.kind))
    b.write_string("\",\"x\":")
    b.write_string(s.x.to_string())
    b.write_string(",\"y\":")
    b.write_string(s.y.to_string())
    b.write_string(",\"w\":")
    b.write_string(s.w.to_string())
    b.write_string(",\"h\":")
    b.write_string(s.h.to_string())
    b.write_string(",\"text\":\"")
    b.write_string(json_escape(s.text))
    b.write_string("\",\"fill\":\"")
    b.write_string(s.fill)
    b.write_string("\",\"stroke\":\"")
    b.write_string(s.stroke)
    b.write_string("\"")
    if s.group != 0 {
      b.write_string(",\"group\":")
      b.write_string(s.group.to_string())
    }
    if s.data.length() > 0 {
      b.write_string(",\"data\":[")
      for i = 0; i < s.data.length(); i = i + 1 {
        if i > 0 {
          b.write_string(",")
        }
        b.write_string(s.data[i].to_string())
      }
      b.write_string("]")
    }
    if s.angle != 0.0 && s.angle == s.angle {
      b.write_string(",\"angle\":")
      b.write_string(s.angle.to_string())
    }
    if s.stroke_width > 0.0 && s.stroke_width == s.stroke_width {
      b.write_string(",\"strokeWidth\":")
      b.write_string(s.stroke_width.to_string())
    }
    if s.text_color.length() > 0 {
      b.write_string(",\"textColor\":\"")
      b.write_string(json_escape(s.text_color))
      b.write_string("\"")
    }
    if (s.start != 0.0 || s.end != 0.0) && s.start == s.start && s.end == s.end {
      b.write_string(",\"start\":")
      b.write_string(s.start.to_string())
      b.write_string(",\"end\":")
      b.write_string(s.end.to_string())
      b.write_string(",\"lane\":")
      b.write_string(s.lane.to_string())
    }
    b.write_string("}")
  }
  b.write_string("],\"edges\":[")
  first = true
  for e in scene.edges {
    if !first {
      b.write_string(",")
    }
    first = false
    b.write_string("{\"id\":")
    b.write_string(e.id.to_string())
    b.write_string(",\"from\":")
    b.write_string(e.from.to_string())
    b.write_string(",\"to\":")
    b.write_string(e.to.to_string())
    b.write_string(",\"label\":\"")
    b.write_string(json_escape(e.label))
    b.write_string("\"")
    if e.via.length() > 0 {
      b.write_string(",\"via\":[")
      for i = 0; i < e.via.length(); i = i + 1 {
        if i > 0 {
          b.write_string(",")
        }
        let p = e.via[i]
        b.write_string("[")
        b.write_string(p.0.to_string())
        b.write_string(",")
        b.write_string(p.1.to_string())
        b.write_string("]")
      }
      b.write_string("]")
    }
    if e.stroke.length() > 0 {
      b.write_string(",\"stroke\":\"")
      b.write_string(json_escape(e.stroke))
      b.write_string("\"")
    }
    if e.dashed {
      b.write_string(",\"dashed\":true")
    }
    if e.arrow_start {
      b.write_string(",\"arrowStart\":true")
    }
    if !e.arrow_end {
      b.write_string(",\"arrowEnd\":false")
    }
    if e.stroke_width > 0.0 && e.stroke_width == e.stroke_width {
      b.write_string(",\"strokeWidth\":")
      b.write_string(e.stroke_width.to_string())
    }
    if e.routing.length() > 0 {
      b.write_string(",\"routing\":\"")
      b.write_string(json_escape(e.routing))
      b.write_string("\"")
    }
    if e.from_port.length() > 0 {
      b.write_string(",\"fromPort\":\"")
      b.write_string(json_escape(e.from_port))
      b.write_string("\"")
    }
    if e.to_port.length() > 0 {
      b.write_string(",\"toPort\":\"")
      b.write_string(json_escape(e.to_port))
      b.write_string("\"")
    }
    b.write_string("}")
  }
  b.write_string("],\"next_id\":")
  b.write_string(scene.next_id.to_string())
  b.write_string("}")
  b.to_string()
}

// ---------------------------------------------------------------------------
// Minimal JSON reader for `.moondraw`
//
// The app package parses JSON through the JS FFI, which the native CLI cannot
// use. This is a self-contained recursive-descent reader for the subset the
// format uses: objects, arrays, strings, numbers, true/false/null. Unknown
// fields are skipped by the callers.
// ---------------------------------------------------------------------------

///|
pub(all) enum JVal {
  JNull
  JBool(Bool)
  JNum(Double)
  JStr(String)
  JArr(Array[JVal])
  JObj(Array[(String, JVal)])
}

///|
priv struct JParser {
  src : Array[Char]
  mut pos : Int32
}

///|
fn jp_skip_ws(p : JParser) -> Unit {
  while p.pos < p.src.length() {
    let c = p.src[p.pos]
    if c == ' ' || c == '\n' || c == '\r' || c == '\t' {
      p.pos = p.pos + 1
    } else {
      break
    }
  }
}

///|
fn jp_parse(p : JParser) -> JVal? {
  jp_skip_ws(p)
  if p.pos >= p.src.length() {
    return None
  }
  match p.src[p.pos] {
    '{' => jp_object(p)
    '[' => jp_array(p)
    '"' =>
      match jp_string(p) {
        Some(s) => Some(JStr(s))
        None => None
      }
    't' => if jp_lit(p, "true") { Some(JBool(true)) } else { None }
    'f' => if jp_lit(p, "false") { Some(JBool(false)) } else { None }
    'n' => if jp_lit(p, "null") { Some(JNull) } else { None }
    _ => jp_number(p)
  }
}

///|
fn jp_lit(p : JParser, lit : String) -> Bool {
  let cs = lit.to_array()
  if p.pos + cs.length() > p.src.length() {
    return false
  }
  for i = 0; i < cs.length(); i = i + 1 {
    if p.src[p.pos + i] != cs[i] {
      return false
    }
  }
  p.pos = p.pos + cs.length()
  true
}

///|
fn jp_string(p : JParser) -> String? {
  if p.pos >= p.src.length() || p.src[p.pos] != '"' {
    return None
  }
  p.pos = p.pos + 1
  let b = StringBuilder(capacity=32)
  while p.pos < p.src.length() {
    let c = p.src[p.pos]
    if c == '"' {
      p.pos = p.pos + 1
      return Some(b.to_string())
    }
    if c == '\\' {
      p.pos = p.pos + 1
      if p.pos >= p.src.length() {
        return None
      }
      match p.src[p.pos] {
        'n' => b.write_char('\n')
        't' => b.write_char('\t')
        'r' => b.write_char('\r')
        '"' => b.write_char('"')
        '\\' => b.write_char('\\')
        '/' => b.write_char('/')
        _ => ()
      }
      p.pos = p.pos + 1
    } else {
      b.write_char(c)
      p.pos = p.pos + 1
    }
  }
  None
}

///|
/// Characters allowed inside a JSON number.
fn is_num_char(c : Char) -> Bool {
  if c == '-' || c == '+' || c == '.' || c == 'e' || c == 'E' {
    return true
  }
  c.to_int() >= '0'.to_int() && c.to_int() <= '9'.to_int()
}

///|
fn jp_number(p : JParser) -> JVal? {
  let start = p.pos
  while p.pos < p.src.length() && is_num_char(p.src[p.pos]) {
    p.pos = p.pos + 1
  }
  if p.pos == start {
    return None
  }
  let text = {
    let b = StringBuilder(capacity=16)
    for i = start; i < p.pos; i = i + 1 {
      b.write_char(p.src[i])
    }
    b.to_string()
  }
  match parse_number(text) {
    Some(v) => Some(JNum(v))
    None => None
  }
}

///|
fn jp_array(p : JParser) -> JVal? {
  p.pos = p.pos + 1
  let out : Array[JVal] = []
  jp_skip_ws(p)
  if p.pos < p.src.length() && p.src[p.pos] == ']' {
    p.pos = p.pos + 1
    return Some(JArr(out))
  }
  while p.pos < p.src.length() {
    match jp_parse(p) {
      Some(v) => out.push(v)
      None => return None
    }
    jp_skip_ws(p)
    if p.pos >= p.src.length() {
      return None
    }
    if p.src[p.pos] == ',' {
      p.pos = p.pos + 1
    } else if p.src[p.pos] == ']' {
      p.pos = p.pos + 1
      return Some(JArr(out))
    } else {
      return None
    }
  }
  None
}

///|
fn jp_object(p : JParser) -> JVal? {
  p.pos = p.pos + 1
  let out : Array[(String, JVal)] = []
  jp_skip_ws(p)
  if p.pos < p.src.length() && p.src[p.pos] == '}' {
    p.pos = p.pos + 1
    return Some(JObj(out))
  }
  while p.pos < p.src.length() {
    jp_skip_ws(p)
    let key = match jp_string(p) {
      Some(k) => k
      None => return None
    }
    jp_skip_ws(p)
    if p.pos >= p.src.length() || p.src[p.pos] != ':' {
      return None
    }
    p.pos = p.pos + 1
    let v = match jp_parse(p) {
      Some(v) => v
      None => return None
    }
    out.push((key, v))
    jp_skip_ws(p)
    if p.pos >= p.src.length() {
      return None
    }
    if p.src[p.pos] == ',' {
      p.pos = p.pos + 1
    } else if p.src[p.pos] == '}' {
      p.pos = p.pos + 1
      return Some(JObj(out))
    } else {
      return None
    }
  }
  None
}

///|
/// Parse a `.moondraw` string without any FFI dependency.
pub fn parse_json_text(src : String) -> JVal? {
  let p = JParser::{ src: src.to_array(), pos: 0, }
  let v = jp_parse(p)
  jp_skip_ws(p)
  if p.pos != p.src.length() {
    return None
  }
  v
}

///|
fn jobj_get(o : JVal, key : String) -> JVal? {
  match o {
    JObj(fields) => {
      let mut found : JVal? = None
      for f in fields {
        if f.0 == key && found is None {
          found = Some(f.1)
        }
      }
      found
    }
    _ => None
  }
}

///|
fn jnum(v : JVal?) -> Double {
  match v {
    Some(JNum(n)) => n
    _ => 0.0
  }
}

///|
fn jstr(v : JVal?) -> String {
  match v {
    Some(JStr(s)) => s
    _ => ""
  }
}

///|
fn jbool(v : JVal?, default : Bool) -> Bool {
  match v {
    Some(JBool(b)) => b
    _ => default
  }
}

///|
/// Build a Scene from parsed `.moondraw` JSON (kernel-only, no FFI).
pub fn scene_from_json_val(root : JVal) -> Scene {
  let sc = new_scene()
  let mut max_id = 0
  match jobj_get(root, "shapes") {
    Some(JArr(shapes)) =>
      for sv in shapes {
        let kind = kind_from_name(jstr(jobj_get(sv, "kind")))
        let s = add_shape(
          sc,
          kind,
          jnum(jobj_get(sv, "x")),
          jnum(jobj_get(sv, "y")),
          jnum(jobj_get(sv, "w")),
          jnum(jobj_get(sv, "h")),
          jstr(jobj_get(sv, "text")),
        )
        let id = jnum(jobj_get(sv, "id")).to_int()
        s.reassign_id(id)
        let fill = jstr(jobj_get(sv, "fill"))
        let stroke = jstr(jobj_get(sv, "stroke"))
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
        let g = jnum(jobj_get(sv, "group")).to_int()
        if g > 0 {
          s.set_group(g)
        }
        match jobj_get(sv, "data") {
          Some(JArr(d)) => {
            let pts : Array[Double] = []
            for dv in d {
              pts.push(jnum(Some(dv)))
            }
            s.set_data(pts)
          }
          _ => ()
        }
        let ang = jnum(jobj_get(sv, "angle"))
        if ang != 0.0 && ang == ang {
          s.set_angle(ang)
        }
        let ssw = jnum(jobj_get(sv, "strokeWidth"))
        if ssw > 0.0 && ssw == ssw {
          s.set_border_width(ssw)
        }
        let stc = jstr(jobj_get(sv, "textColor"))
        if stc.length() > 0 {
          s.set_text_color(stc)
        }
        let st = jnum(jobj_get(sv, "start"))
        let en = jnum(jobj_get(sv, "end"))
        if st != 0.0 || en != 0.0 {
          s.set_span(st, en, jnum(jobj_get(sv, "lane")).to_int())
        }
        if id > max_id {
          max_id = id
        }
      }
    _ => ()
  }
  match jobj_get(root, "edges") {
    Some(JArr(edges)) =>
      for ev in edges {
        let e = add_edge(
          sc,
          jnum(jobj_get(ev, "from")).to_int(),
          jnum(jobj_get(ev, "to")).to_int(),
          jstr(jobj_get(ev, "label")),
        )
        let id = jnum(jobj_get(ev, "id")).to_int()
        e.reassign_id(id)
        match jobj_get(ev, "via") {
          Some(JArr(vs)) =>
            for vv in vs {
              match vv {
                JArr(pair) =>
                  if pair.length() >= 2 {
                    e.via.push((jnum(Some(pair[0])), jnum(Some(pair[1]))))
                  }
                _ => ()
              }
            }
          _ => ()
        }
        let estroke = jstr(jobj_get(ev, "stroke"))
        if estroke.length() > 0 {
          e.set_stroke(estroke)
        }
        if jbool(jobj_get(ev, "dashed"), false) {
          e.set_dashed(true)
        }
        e.set_arrows(
          jbool(jobj_get(ev, "arrowStart"), false),
          jbool(jobj_get(ev, "arrowEnd"), true),
        )
        let esw = jnum(jobj_get(ev, "strokeWidth"))
        if esw > 0.0 && esw == esw {
          e.set_stroke_width(esw)
        }
        let erouting = jstr(jobj_get(ev, "routing"))
        if erouting.length() > 0 {
          e.set_routing(erouting)
        }
        let efp = jstr(jobj_get(ev, "fromPort"))
        let etp = jstr(jobj_get(ev, "toPort"))
        if efp.length() > 0 || etp.length() > 0 {
          e.set_ports(efp, etp)
        }
        if id > max_id {
          max_id = id
        }
      }
    _ => ()
  }
  sc.next_id = max_id + 1
  sc
}
