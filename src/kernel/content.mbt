// Builders for the three non-diagram content types.
//
// Each takes plain text (the same currency as the Mermaid and outline inputs)
// and produces ordinary Scene content, so editing, export and layout are
// shared with everything else.

// ---------------------------------------------------------------------------
// Chart: "bar" or "line" over a CSV-ish series
// ---------------------------------------------------------------------------

///|
/// A chart series parsed from `label,value[,value...]` text. `values` is the
/// first series (kept for single-series callers); `columns` holds every
/// series and `names` their labels (empty for a single series).
pub struct Series {
  labels : Array[String]
  values : Array[Double]
  names : Array[String]
  columns : Array[Array[Double]]
}

///|
fn split_by_char(line : String, sep : Char) -> Array[String] {
  let cs = line.to_array()
  let out : Array[String] = []
  let mut start = 0
  for i = 0; i < cs.length(); i = i + 1 {
    if cs[i] == sep {
      out.push(substr_range(line, start, i))
      start = i + 1
    }
  }
  out.push(substr_range(line, start, cs.length()))
  out
}

///|
/// Split one CSV-ish row. Commas win; a single `label: value` is legacy.
fn series_fields(line : String) -> Array[String] {
  let cs = line.to_array()
  let mut has_comma = false
  for c in cs {
    if c == ',' {
      has_comma = true
      break
    }
  }
  if has_comma {
    return split_by_char(line, ',')
  }
  let mut colon = -1
  for i = 0; i < cs.length(); i = i + 1 {
    if cs[i] == ':' {
      colon = i
      break
    }
  }
  if colon <= 0 {
    return [line]
  }
  [substr_range(line, 0, colon), substr_range(line, colon + 1, cs.length())]
}

///|
/// Parse `label,value` lines (also accepts `label: value`). Multi-column
/// input `label,v1,v2,...` produces a multi-series chart; an optional first
/// non-numeric row supplies the series names (`月份,营收,成本`).
pub fn parse_series(src : String) -> Series {
  let labels : Array[String] = []
  let columns : Array[Array[Double]] = []
  let mut names : Array[String] = []
  let mut saw_header = false
  for part in src.split("\n") {
    let line = part.to_owned().trim().to_owned()
    if line.length() == 0 || line.has_prefix("#") {
      continue
    }
    let fields = series_fields(line)
    if fields.length() < 2 {
      continue
    }
    let label = fields[0].trim().to_owned()
    if label.length() == 0 {
      continue
    }
    let vals : Array[Double] = []
    let mut numeric = true
    for j = 1; j < fields.length(); j = j + 1 {
      match parse_number(fields[j].trim().to_owned()) {
        Some(v) => vals.push(v)
        None => numeric = false
      }
    }
    if !numeric {
      if labels.length() == 0 && !saw_header {
        saw_header = true
        names = []
        for j = 1; j < fields.length(); j = j + 1 {
          let nm = fields[j].trim().to_owned()
          names.push(
            if nm.length() > 0 {
              nm
            } else {
              "系列 " + j.to_string()
            },
          )
        }
      }
      continue
    }
    if vals.length() > columns.length() {
      while columns.length() < vals.length() {
        let col : Array[Double] = []
        for k = 0; k < labels.length(); k = k + 1 {
          col.push(0.0)
        }
        columns.push(col)
      }
    }
    for j = 0; j < columns.length(); j = j + 1 {
      columns[j].push(if j < vals.length() { vals[j] } else { 0.0 })
    }
    labels.push(label)
  }
  let values : Array[Double] = if columns.length() > 0 {
    columns[0]
  } else {
    []
  }
  let multi = columns.length() > 1
  let final_names : Array[String] = []
  if multi {
    for j = 0; j < columns.length(); j = j + 1 {
      if j < names.length() && names[j].length() > 0 {
        final_names.push(names[j].replace_all(old="|", new="/"))
      } else {
        final_names.push("系列 " + (j + 1).to_string())
      }
    }
  }
  Series::{ labels, values, names: final_names, columns, }
}

///|
fn substr_range(s : String, start : Int32, end_ : Int32) -> String {
  let cs = s.to_array()
  let b = StringBuilder(capacity=32)
  let mut i = start
  while i < end_ && i < cs.length() {
    b.write_char(cs[i])
    i = i + 1
  }
  b.to_string()
}

///|
/// Minimal float parser: optional sign, digits, one dot.
pub fn parse_number(s : String) -> Double? {
  let cs = s.to_array()
  if cs.length() == 0 {
    return None
  }
  let mut i = 0
  let mut sign = 1.0
  if cs[0] == '-' {
    sign = -1.0
    i = 1
  } else if cs[0] == '+' {
    i = 1
  }
  let mut int_part = 0.0
  let mut any = false
  while i < cs.length() &&
        cs[i].to_int() >= '0'.to_int() &&
        cs[i].to_int() <= '9'.to_int() {
    int_part = int_part * 10.0 + (cs[i].to_int() - '0'.to_int()).to_double()
    i = i + 1
    any = true
  }
  let mut frac = 0.0
  let mut scale = 1.0
  if i < cs.length() && cs[i] == '.' {
    i = i + 1
    while i < cs.length() &&
          cs[i].to_int() >= '0'.to_int() &&
          cs[i].to_int() <= '9'.to_int() {
      frac = frac * 10.0 + (cs[i].to_int() - '0'.to_int()).to_double()
      scale = scale * 10.0
      i = i + 1
      any = true
    }
  }
  if !any || i != cs.length() {
    return None
  }
  Some(sign * (int_part + frac / scale))
}

///|
/// Replace a chart shape's payload from a parsed series.
///
/// Layout: `text = "<type>|label...|"`, plus `"|name...|"` after an empty
/// segment for multi-series charts (`<type>|labels||names`). `data` is
/// series-major (all labels of series 0, then series 1, ...); a single-series
/// chart therefore keeps its original flat layout.
pub fn chart_apply_series(shape : Shape, s : Series, kind : String) -> Unit {
  shape.data.clear()
  let multi = s.columns.length() > 1
  if multi {
    for col in s.columns {
      for v in col {
        shape.data.push(v)
      }
    }
  } else {
    for v in s.values {
      shape.data.push(v)
    }
  }
  let b = StringBuilder(capacity=64)
  b.write_string(kind)
  for label in s.labels {
    b.write_string("|")
    b.write_string(label.replace_all(old="|", new="/"))
  }
  if multi {
    b.write_string("||")
    for i = 0; i < s.columns.length(); i = i + 1 {
      if i > 0 {
        b.write_string("|")
      }
      if i < s.names.length() && s.names[i].length() > 0 {
        b.write_string(s.names[i].replace_all(old="|", new="/"))
      } else {
        b.write_string("系列 " + (i + 1).to_string())
      }
    }
  }
  shape.set_text(b.to_string())
}

///|
/// Bar or line chart as one Chart shape sized `w` x `h` at (x, y).
pub fn add_chart(
  scene : Scene,
  s : Series,
  kind : String,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> Shape {
  let shape = add_shape(scene, Chart, x, y, w, h, kind)
  chart_apply_series(shape, s, kind)
  shape
}

///|
/// Labels of a chart shape, decoded from its text payload. Stops at the
/// empty separator that starts the optional series-name list.
pub fn chart_labels(s : Shape) -> Array[String] {
  let out : Array[String] = []
  let mut first = true
  for part in s.text.split("|") {
    if first {
      first = false
      continue
    }
    let p = part.to_owned()
    if p.length() == 0 {
      break
    }
    out.push(p)
  }
  out
}

///|
/// Series names of a multi-series chart; empty for a single-series chart.
pub fn chart_series_names(s : Shape) -> Array[String] {
  let out : Array[String] = []
  let mut first = true
  let mut in_names = false
  for part in s.text.split("|") {
    if first {
      first = false
      continue
    }
    let p = part.to_owned()
    if !in_names {
      if p.length() == 0 {
        in_names = true
      }
    } else {
      out.push(p)
    }
  }
  out
}

///|
/// Number of series in a chart shape (1 for legacy single-series charts).
pub fn chart_series_count(s : Shape) -> Int32 {
  let names = chart_series_names(s)
  if names.length() > 0 {
    names.length()
  } else {
    1
  }
}

///|
/// Value of `label` in `series` (series-major indexing; 0 for out of range).
pub fn chart_value(s : Shape, series : Int32, label : Int32) -> Double {
  let names = chart_series_names(s)
  let idx = if names.length() > 0 {
    let n = chart_labels(s).length()
    series * n + label
  } else {
    label
  }
  if series >= 0 && label >= 0 && idx >= 0 && idx < s.data.length() {
    s.data[idx]
  } else {
    0.0
  }
}

///|
/// Stable colour for series `index` (shared by SVG and canvas renderers).
pub fn chart_color(index : Int32) -> String {
  let palette = [
    "#0070f3", "#e2162a", "#16a34a", "#d97706", "#7c3aed", "#0891b2", "#db2777",
    "#65a30d",
  ]
  if index < 0 {
    palette[0]
  } else {
    palette[index % palette.length()]
  }
}

///|
/// Render a chart shape back to editable CSV text: `label,v` lines for a
/// single series; a header row plus `label,v1,v2,...` for multi-series.
pub fn chart_to_csv(s : Shape) -> String {
  let labels = chart_labels(s)
  let names = chart_series_names(s)
  let ns = if names.length() > 0 { names.length() } else { 1 }
  let b = StringBuilder(capacity=128)
  let mut first_line = true
  if names.length() > 0 {
    b.write_string("标签")
    for nm in names {
      b.write_string(",")
      b.write_string(nm)
    }
    first_line = false
  }
  for i = 0; i < labels.length(); i = i + 1 {
    if !first_line {
      b.write_string("\n")
    }
    first_line = false
    b.write_string(labels[i])
    for j = 0; j < ns; j = j + 1 {
      let idx = if names.length() > 0 { j * labels.length() + i } else { i }
      b.write_string(",")
      if idx >= 0 && idx < s.data.length() {
        b.write_string(s.data[idx].to_string())
      } else {
        b.write_string("0")
      }
    }
  }
  b.to_string()
}

///|
/// The chart type stored in the first text segment ("bar" or "line").
pub fn chart_type(s : Shape) -> String {
  for part in s.text.split("|") {
    return part.to_owned()
  }
  "bar"
}

///|
/// Largest value in a chart shape (at least 1.0).
pub fn chart_max(s : Shape) -> Double {
  let mut m = 1.0
  for v in s.data {
    if v > m {
      m = v
    }
  }
  m
}

// ---------------------------------------------------------------------------
// Whiteboard: freehand strokes
// ---------------------------------------------------------------------------

///|
/// A stroke is a flat [x0, y0, x1, y1, ...] polyline stored in `data`.
pub fn add_stroke(
  scene : Scene,
  points : Array[Double],
  stroke : String,
) -> Shape {
  let mut min_x = 0.0
  let mut min_y = 0.0
  let mut max_x = 0.0
  let mut max_y = 0.0
  let mut first = true
  let mut i = 0
  while i + 1 < points.length() {
    let px = points[i]
    let py = points[i + 1]
    if first {
      min_x = px
      min_y = py
      max_x = px
      max_y = py
      first = false
    } else {
      min_x = mind(min_x, px)
      min_y = mind(min_y, py)
      max_x = maxd(max_x, px)
      max_y = maxd(max_y, py)
    }
    i = i + 2
  }
  let shape = add_shape(
    scene,
    Stroke,
    min_x,
    min_y,
    maxd(max_x - min_x, 1.0),
    maxd(max_y - min_y, 1.0),
    "",
  )
  shape.restyle("#ffffff", stroke)
  // smooth once so hand-drawn input stops looking like a zigzag
  let smoothed = smooth_points(points, 2)
  for v in smoothed {
    shape.data.push(v)
  }
  shape
}

// ---------------------------------------------------------------------------
// Gantt: bars on a shared timeline
// ---------------------------------------------------------------------------

///|
/// A gantt task: text, start, duration (in abstract units), and prerequisite
/// task names (optional 4th CSV column, `;`-separated).
pub struct GanttTask {
  name : String
  start : Double
  duration : Double
  deps : Array[String]
}

///|
/// Parse `task,start,duration[,dep;dep]` lines.
pub fn parse_gantt(src : String) -> Array[GanttTask] {
  let out : Array[GanttTask] = []
  for part in src.split("\n") {
    let line = part.to_owned().trim().to_owned()
    if line.length() == 0 || line.has_prefix("#") {
      continue
    }
    let cs = line.to_array()
    let cuts : Array[Int32] = []
    for i = 0; i < cs.length(); i = i + 1 {
      if cs[i] == ',' {
        cuts.push(i)
      }
    }
    if cuts.length() < 2 {
      continue
    }
    let name = substr_range(line, 0, cuts[0]).trim().to_owned()
    let st = parse_number(substr_range(line, cuts[0] + 1, cuts[1]))
    let du = if cuts.length() >= 3 {
      parse_number(substr_range(line, cuts[1] + 1, cuts[2]))
    } else {
      parse_number(substr_range(line, cuts[1] + 1, cs.length()))
    }
    let deps : Array[String] = []
    if cuts.length() >= 3 {
      let raw_deps = substr_range(line, cuts[2] + 1, cs.length())
        .trim()
        .to_owned()
      for part in raw_deps.split(";") {
        let dep = part.to_owned().trim().to_owned()
        if dep.length() > 0 {
          deps.push(dep)
        }
      }
    }
    match (st, du) {
      (Some(s), Some(d)) =>
        if name.length() > 0 && d > 0.0 {
          out.push(GanttTask::{ name, start: s, duration: d, deps, })
        }
      _ => ()
    }
  }
  out
}

///|
/// Lay the tasks out as rows; one bar per task, plus a label shape.
pub fn add_gantt(
  scene : Scene,
  tasks : Array[GanttTask],
  x : Double,
  y : Double,
  width : Double,
) -> Unit {
  let row_h = 38.0
  let bar_h = 22.0
  let label_w = 96.0
  let mut total = 0.0
  for t in tasks {
    let e = t.start + t.duration
    if e > total {
      total = e
    }
  }
  if total <= 0.0 {
    total = 1.0
  }
  // Time axis: a hairline per tick plus a numeric label, drawn under the bars.
  let ticks = choose_tick_count(total)
  let axis_y = y + tasks.length().to_double() * row_h + 6.0
  for k = 0; k <= ticks; k = k + 1 {
    let unit = total * k.to_double() / ticks.to_double()
    let tx = x + label_w + unit / total * width
    let tick = add_shape(
      scene,
      GanttAxis,
      tx,
      axis_y,
      1.0,
      10.0,
      unit.to_int().to_string(),
    )
    tick.start = unit
    tick.restyle("#d4d4d4", "#d4d4d4")
  }
  let bar_ids : Array[Int32] = []
  for i = 0; i < tasks.length(); i = i + 1 {
    let t = tasks[i]
    let ty = y + i.to_double() * row_h
    // task name on the left
    let _ = add_shape(scene, Text, x, ty, label_w, bar_h, t.name)
    // the bar itself
    let bx = x + label_w + t.start / total * width
    let bw = maxd(t.duration / total * width, 4.0)
    let bar = add_shape(scene, GanttBar, bx, ty, bw, bar_h, "")
    bar.start = t.start
    bar.end = t.start + t.duration
    bar.lane = i
    bar.restyle("#ebf5ff", "#0070f3")
    bar_ids.push(bar.id)
  }
  // Dependency arrows: prerequisite bar -> dependent bar (one per listed name).
  for i = 0; i < tasks.length(); i = i + 1 {
    for dep in tasks[i].deps {
      for j = 0; j < tasks.length(); j = j + 1 {
        if j != i && tasks[j].name == dep {
          let _ = add_edge(scene, bar_ids[j], bar_ids[i], "")
        }
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Poster: a fixed-size artboard with defined export bounds
// ---------------------------------------------------------------------------

///| Create an artboard frame of the given print size (in points) at 1 units/px.

///|
/// The frame is stored as a plain rectangle so it can be moved like anything.
pub fn add_artboard(
  scene : Scene,
  label : String,
  width : Double,
  height : Double,
) -> Shape {
  let frame = add_shape(scene, Rect, 0.0, 0.0, width, height, label)
  frame.restyle("#ffffff", "#d4d4d4")
  frame
}

///|
/// Bounding box of the artboard frame: the largest plain rectangle.
pub fn artboard_bounds(scene : Scene) -> (Double, Double, Double, Double)? {
  let mut best : Shape? = None
  for s in scene.shapes {
    match s.kind {
      Rect =>
        match best {
          None => best = Some(s)
          Some(b) => if s.w * s.h > b.w * b.h { best = Some(s) }
        }
      _ => ()
    }
  }
  match best {
    Some(b) => Some((b.x, b.y, b.x + b.w, b.y + b.h))
    None => None
  }
}

///| Parse a whiteboard file: one stroke per line, x,y x,y x,y.

///|
/// Lines starting with # are comments.
pub fn parse_strokes(src : String) -> Array[Array[Double]] {
  let out : Array[Array[Double]] = []
  for part in src.split("\n") {
    let line = part.to_owned().trim().to_owned()
    if line.length() == 0 || line.has_prefix("#") {
      continue
    }
    let pts : Array[Double] = []
    for pair in line.split(" ") {
      let tok = pair.to_owned().trim().to_owned()
      if tok.length() == 0 {
        continue
      }
      let cs = tok.to_array()
      let mut comma = -1
      for i = 0; i < cs.length(); i = i + 1 {
        if cs[i] == ',' {
          comma = i
          break
        }
      }
      if comma <= 0 {
        continue
      }
      let xs = substr_range(tok, 0, comma)
      let ys = substr_range(tok, comma + 1, cs.length())
      match (parse_number(xs), parse_number(ys)) {
        (Some(x), Some(y)) => {
          pts.push(x)
          pts.push(y)
        }
        _ => ()
      }
    }
    if pts.length() >= 4 {
      out.push(pts)
    }
  }
  out
}

///|
/// Build a whiteboard scene from parsed strokes.
pub fn scene_from_strokes(
  strokes : Array[Array[Double]],
  color : String,
) -> Scene {
  let sc = new_scene()
  for s in strokes {
    let _ = add_stroke(sc, s, color)
  }
  sc
}

///|
/// Pick a tick count that yields a readable axis: 4..8 ticks.
fn choose_tick_count(total : Double) -> Int32 {
  let ideal = total / 5.0
  let step = if ideal <= 1.0 {
    1
  } else if ideal <= 2.0 {
    2
  } else if ideal <= 5.0 {
    5
  } else if ideal <= 10.0 {
    10
  } else {
    20
  }
  let n = (total / step.to_double()).ceil().to_int()
  if n < 2 {
    2
  } else if n > 8 {
    8
  } else {
    n
  }
}

///| Chaikin corner cutting: smooths a polyline while keeping the endpoints.

///|
/// One iteration roughly halves the corner angles; two is visually enough.
pub fn smooth_points(
  points : Array[Double],
  iterations : Int32,
) -> Array[Double] {
  if points.length() < 6 || iterations <= 0 {
    return points
  }
  let mut cur = points
  for pass = 0; pass < iterations; pass = pass + 1 {
    let n = cur.length() / 2
    let out : Array[Double] = []
    out.push(cur[0])
    out.push(cur[1])
    let mut i = 0
    while i + 1 < n {
      let x0 = cur[i * 2]
      let y0 = cur[i * 2 + 1]
      let x1 = cur[i * 2 + 2]
      let y1 = cur[i * 2 + 3]
      // 0.75/0.25 then 0.25/0.75, the classic two-quarter points
      out.push(x0 * 0.75 + x1 * 0.25)
      out.push(y0 * 0.75 + y1 * 0.25)
      out.push(x0 * 0.25 + x1 * 0.75)
      out.push(y0 * 0.25 + y1 * 0.75)
      i = i + 1
    }
    out.push(cur[(n - 1) * 2])
    out.push(cur[(n - 1) * 2 + 1])
    cur = out
  }
  cur
}
