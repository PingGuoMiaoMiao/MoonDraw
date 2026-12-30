// Lightweight SVG data-URI renderer for PDF export.
//
// The kernel stays self-contained, so instead of rasterizing SVG this module
// interprets a useful subset of SVG XML directly into PDF vector operators:
// rect / circle / ellipse / line / polyline / polygon / path / text / image,
// basic fill/stroke/stroke-width attributes and inline styles, viewBox
// aspect-fit placement, translate/scale/rotate/matrix transforms (including
// <g>), linear/radial gradient shadings, clipPath clipping and embedded
// PNG/JPEG data-URI images. Filters and other unsupported elements are skipped.

///|
priv struct SvgState {
  a : Double
  b : Double
  c : Double
  d : Double
  e : Double
  f : Double
  mut fill : String
  mut stroke : String
  mut stroke_w : Double
}

///|
fn svg_identity() -> SvgState {
  SvgState::{
    a: 1.0,
    b: 0.0,
    c: 0.0,
    d: 1.0,
    e: 0.0,
    f: 0.0,
    fill: "#000000",
    stroke: "none",
    stroke_w: 1.0,
  }
}

///|
fn svg_tp(st : SvgState, x : Double, y : Double) -> (Double, Double) {
  (st.a * x + st.c * y + st.e, st.b * x + st.d * y + st.f)
}

///|
fn svg_mul(m : SvgState, n : SvgState) -> SvgState {
  SvgState::{
    a: m.a * n.a + m.c * n.b,
    b: m.b * n.a + m.d * n.b,
    c: m.a * n.c + m.c * n.d,
    d: m.b * n.c + m.d * n.d,
    e: m.a * n.e + m.c * n.f + m.e,
    f: m.b * n.e + m.d * n.f + m.f,
    fill: m.fill,
    stroke: m.stroke,
    stroke_w: m.stroke_w,
  }
}

///|
fn svg_num_list(s : String) -> Array[Double] {
  let out : Array[Double] = []
  for part in s.replace_all(old=",", new=" ").split(" ") {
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
fn svg_transform(st : SvgState, spec : String) -> SvgState {
  let cs = spec.to_array()
  let n = cs.length()
  let mut cur = st
  let mut i = 0
  while i < n {
    while i < n &&
          (cs[i] == ' ' || cs[i] == ',' || cs[i] == '\t' || cs[i] == '\n') {
      i = i + 1
    }
    if i >= n {
      break
    }
    let start = i
    while i < n &&
          ((cs[i] >= 'a' && cs[i] <= 'z') || (cs[i] >= 'A' && cs[i] <= 'Z')) {
      i = i + 1
    }
    let name = svg_slice(cs, start, i).to_lower()
    while i < n && cs[i] != '(' {
      i = i + 1
    }
    if i >= n {
      break
    }
    let pstart = i + 1
    while i < n && cs[i] != ')' {
      i = i + 1
    }
    let inner = svg_slice(cs, pstart, i)
    if i < n {
      i = i + 1
    }
    let vals = svg_num_list(inner)
    if name == "translate" && vals.length() >= 1 {
      let tx = vals[0]
      let ty = if vals.length() >= 2 { vals[1] } else { 0.0 }
      let m = SvgState::{
        a: 1.0,
        b: 0.0,
        c: 0.0,
        d: 1.0,
        e: tx,
        f: ty,
        fill: cur.fill,
        stroke: cur.stroke,
        stroke_w: cur.stroke_w,
      }
      cur = svg_mul(cur, m)
    } else if name == "scale" && vals.length() >= 1 {
      let sx = vals[0]
      let sy = if vals.length() >= 2 { vals[1] } else { sx }
      let m = SvgState::{
        a: sx,
        b: 0.0,
        c: 0.0,
        d: sy,
        e: 0.0,
        f: 0.0,
        fill: cur.fill,
        stroke: cur.stroke,
        stroke_w: cur.stroke_w,
      }
      cur = svg_mul(cur, m)
    } else if name == "matrix" && vals.length() >= 6 {
      let m = SvgState::{
        a: vals[0],
        b: vals[1],
        c: vals[2],
        d: vals[3],
        e: vals[4],
        f: vals[5],
        fill: cur.fill,
        stroke: cur.stroke,
        stroke_w: cur.stroke_w,
      }
      cur = svg_mul(cur, m)
    } else if name == "rotate" && vals.length() >= 1 {
      let rad = vals[0] * 3.141592653589793 / 180.0
      let co = @math.cos(rad)
      let si = @math.sin(rad)
      let rot = SvgState::{
        a: co,
        b: si,
        c: 0.0 - si,
        d: co,
        e: 0.0,
        f: 0.0,
        fill: cur.fill,
        stroke: cur.stroke,
        stroke_w: cur.stroke_w,
      }
      if vals.length() >= 3 {
        let cx = vals[1]
        let cy = vals[2]
        let t1 = SvgState::{
          a: 1.0,
          b: 0.0,
          c: 0.0,
          d: 1.0,
          e: cx,
          f: cy,
          fill: cur.fill,
          stroke: cur.stroke,
          stroke_w: cur.stroke_w,
        }
        let t2 = SvgState::{
          a: 1.0,
          b: 0.0,
          c: 0.0,
          d: 1.0,
          e: 0.0 - cx,
          f: 0.0 - cy,
          fill: cur.fill,
          stroke: cur.stroke,
          stroke_w: cur.stroke_w,
        }
        cur = svg_mul(cur, svg_mul(t1, svg_mul(rot, t2)))
      } else {
        cur = svg_mul(cur, rot)
      }
    }
  }
  cur
}

///|
fn svg_slice(cs : Array[Char], start : Int32, stop : Int32) -> String {
  let b = StringBuilder(capacity=32)
  let mut i = start
  while i < stop && i < cs.length() {
    b.write_char(cs[i])
    i = i + 1
  }
  b.to_string()
}

///|
fn svg_hex_val(c : Char) -> Int32 {
  let v = c.to_int()
  if v >= '0'.to_int() && v <= '9'.to_int() {
    v - '0'.to_int()
  } else if v >= 'a'.to_int() && v <= 'f'.to_int() {
    v - 'a'.to_int() + 10
  } else if v >= 'A'.to_int() && v <= 'F'.to_int() {
    v - 'A'.to_int() + 10
  } else {
    -1
  }
}

///|
fn svg_hex_rgb(r : Int32, g : Int32, b : Int32) -> String {
  let digits = "0123456789abcdef".to_array()
  let s = StringBuilder(capacity=7)
  s.write_char('#')
  let vals = [r, g, b]
  for v in vals {
    let c = if v < 0 { 0 } else if v > 255 { 255 } else { v }
    s.write_char(digits[c / 16])
    s.write_char(digits[c % 16])
  }
  s.to_string()
}

///|
/// Parse an SVG colour into `#rrggbb`, or "none"; `None` means unrecognised.
fn svg_color(s : String) -> String? {
  let t = s.trim().to_lower().to_owned()
  if t.length() == 0 || t == "none" || t == "transparent" {
    return Some("none")
  }
  if t[0] == '#' {
    let cs = t.to_array()
    if cs.length() == 7 {
      let r = svg_hex_val(cs[1]) * 16 + svg_hex_val(cs[2])
      let g = svg_hex_val(cs[3]) * 16 + svg_hex_val(cs[4])
      let b = svg_hex_val(cs[5]) * 16 + svg_hex_val(cs[6])
      if r >= 0 && g >= 0 && b >= 0 {
        return Some(svg_hex_rgb(r, g, b))
      }
    } else if cs.length() == 4 {
      let r = svg_hex_val(cs[1])
      let g = svg_hex_val(cs[2])
      let b = svg_hex_val(cs[3])
      if r >= 0 && g >= 0 && b >= 0 {
        return Some(svg_hex_rgb(r * 17, g * 17, b * 17))
      }
    }
    return None
  }
  if t.has_prefix("rgb(") && t.has_suffix(")") {
    let inner = t[4:t.length() - 1].to_owned()
    let parts = inner.replace_all(old=",", new=" ").split(" ").collect()
    let vals : Array[Int32] = []
    for p in parts {
      let x = p.to_owned().trim().to_owned()
      if x.length() > 0 {
        let pct = x.has_suffix("%")
        let num_s = if pct { x[:x.length() - 1].to_owned() } else { x }
        match parse_number(num_s) {
          Some(v) =>
            if pct {
              vals.push((v * 255.0 / 100.0).round().to_int())
            } else {
              vals.push(v.round().to_int())
            }
          None => ()
        }
      }
    }
    if vals.length() >= 3 {
      return Some(svg_hex_rgb(vals[0], vals[1], vals[2]))
    }
    return None
  }
  let named = match t {
    "black" => "#000000"
    "white" => "#ffffff"
    "red" => "#ff0000"
    "green" => "#008000"
    "lime" => "#00ff00"
    "blue" => "#0000ff"
    "yellow" => "#ffff00"
    "orange" => "#ffa500"
    "purple" => "#800080"
    "pink" => "#ffc0cb"
    "gray" | "grey" => "#808080"
    "silver" => "#c0c0c0"
    "navy" => "#000080"
    "teal" => "#008080"
    "aqua" | "cyan" => "#00ffff"
    "fuchsia" | "magenta" => "#ff00ff"
    "maroon" => "#800000"
    "olive" => "#808000"
    "brown" => "#a52a2a"
    _ => ""
  }
  if named.length() > 0 {
    Some(named)
  } else {
    None
  }
}

///|
fn svg_style_prop(style : String, key : String) -> String {
  let prefix = key + ":"
  for part in style.split(";") {
    let p = part.to_owned().trim().to_owned()
    if p.has_prefix(prefix) {
      return p[prefix.length():].trim().to_owned()
    }
  }
  ""
}

///|
fn svg_attr_val(attrs : Array[(String, String)], key : String) -> String {
  let style = attr_get(attrs, "style")
  let from_style = if style.length() > 0 {
    svg_style_prop(style, key)
  } else {
    ""
  }
  if from_style.length() > 0 {
    from_style
  } else {
    attr_get(attrs, key)
  }
}

///|
fn svg_num(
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
fn svg_apply_state(
  base : SvgState,
  attrs : Array[(String, String)],
) -> SvgState {
  let mut st = base
  let tf = attr_get(attrs, "transform")
  if tf.length() > 0 {
    st = svg_transform(st, tf)
  }
  let fill_v = svg_attr_val(attrs, "fill")
  if fill_v.length() > 0 {
    let tv = fill_v.trim().to_owned()
    if tv.to_lower().has_prefix("url(") {
      st.fill = tv
    } else {
      match svg_color(fill_v) {
        Some(h) => st.fill = h
        None => ()
      }
    }
  }
  let stroke_v = svg_attr_val(attrs, "stroke")
  if stroke_v.length() > 0 {
    let tv = stroke_v.trim().to_owned()
    if tv.to_lower().has_prefix("url(") {
      st.stroke = tv
    } else {
      match svg_color(stroke_v) {
        Some(h) => st.stroke = h
        None => ()
      }
    }
  }
  let sw_v = svg_attr_val(attrs, "stroke-width")
  if sw_v.length() > 0 {
    match parse_number(sw_v) {
      Some(w) => if w >= 0.0 { st.stroke_w = w }
      None => ()
    }
  }
  st
}

///|
fn svg_apply_stroke_style(b : StringBuilder, st : SvgState) -> Unit {
  let det = absd(st.a * st.d - st.b * st.c)
  let sc = sqrt_d(det)
  let w = if st.stroke_w > 0.0 {
    maxd(st.stroke_w * (if sc > 0.0 { sc } else { 1.0 }), 0.1)
  } else {
    0.0
  }
  if w > 0.0 {
    b.write_string(fmt(w))
    b.write_string(" w\n")
  }
}

///|
fn svg_paint_built(
  b : StringBuilder,
  path : String,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  st : SvgState,
  fill : String,
  stroke : String,
  bbox : (Double, Double, Double, Double),
  gradients : Map[String, SvgGradient],
  shadings : Array[(String, String)],
) -> Unit {
  let fill_grad = svg_resolve_gradient(fill, gradients)
  let stroke_grad = svg_resolve_gradient(stroke, gradients)
  match fill_grad {
    Some(g) => {
      let stops = svg_norm_stops(g)
      if stops.length() >= 2 {
        let body = svg_shading_body(g, stops, st, bbox, bounds, page_h)
        if body.length() > 0 {
          let idx = shadings.length()
          let name = "/Sh" + idx.to_string()
          shadings.push((name, body))
          b.write_string(path)
          b.write_string("q\nW n\n")
          b.write_string(name)
          b.write_string(" sh\nQ\n")
          if stroke != "none" && stroke.length() > 0 {
            let sc = match stroke_grad {
              Some(sg) => svg_first_stop_color(sg)
              None =>
                if stroke.to_lower().has_prefix("url(") {
                  "none"
                } else {
                  stroke
                }
            }
            if sc != "none" && sc.length() > 0 {
              b.write_string(path)
              pdf_set_stroke(b, sc)
              svg_apply_stroke_style(b, st)
              b.write_string("S\n")
            }
          }
          return
        }
      }
    }
    None => ()
  }
  let fill_c = if fill.to_lower().has_prefix("url(") {
    match fill_grad {
      Some(g) => svg_first_stop_color(g)
      None => "none"
    }
  } else if fill.length() == 0 || fill == "none" {
    "none"
  } else {
    fill
  }
  let stroke_c = if stroke.to_lower().has_prefix("url(") {
    match stroke_grad {
      Some(g) => svg_first_stop_color(g)
      None => "none"
    }
  } else if stroke.length() == 0 || stroke == "none" {
    "none"
  } else {
    stroke
  }
  if path.length() > 0 {
    b.write_string(path)
  }
  if fill_c != "none" && fill_c.length() > 0 {
    pdf_set_fill(b, fill_c)
  }
  if stroke_c != "none" && stroke_c.length() > 0 {
    pdf_set_stroke(b, stroke_c)
    svg_apply_stroke_style(b, st)
  }
  pdf_paint(b, fill_c, stroke_c)
}

///|
fn svg_pts_bbox(
  pts : Array[(Double, Double)],
) -> (Double, Double, Double, Double) {
  if pts.length() == 0 {
    return (0.0, 0.0, 1.0, 1.0)
  }
  let mut x0 = pts[0].0
  let mut y0 = pts[0].1
  let mut x1 = pts[0].0
  let mut y1 = pts[0].1
  for i = 1; i < pts.length(); i = i + 1 {
    x0 = mind(x0, pts[i].0)
    y0 = mind(y0, pts[i].1)
    x1 = maxd(x1, pts[i].0)
    y1 = maxd(y1, pts[i].1)
  }
  (x0, y0, x1, y1)
}

///|
fn svg_poly_path(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  st : SvgState,
  pts : Array[(Double, Double)],
  close : Bool,
  fill : String,
  gradients : Map[String, SvgGradient],
  shadings : Array[(String, String)],
) -> Unit {
  if pts.length() < 2 {
    return
  }
  let pb = StringBuilder(capacity=64)
  let p0 = svg_tp(st, pts[0].0, pts[0].1)
  pdf_m(pb, bounds, page_h, p0.0, p0.1)
  for i = 1; i < pts.length(); i = i + 1 {
    let p = svg_tp(st, pts[i].0, pts[i].1)
    pdf_l(pb, bounds, page_h, p.0, p.1)
  }
  if close {
    pb.write_string("h\n")
  }
  svg_paint_built(
    b,
    pb.to_string(),
    bounds,
    page_h,
    st,
    fill,
    st.stroke,
    svg_pts_bbox(pts),
    gradients,
    shadings,
  )
}

///|
fn svg_draw_rect(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  st : SvgState,
  attrs : Array[(String, String)],
  gradients : Map[String, SvgGradient],
  shadings : Array[(String, String)],
) -> Unit {
  let x = svg_num(attrs, "x", 0.0)
  let y = svg_num(attrs, "y", 0.0)
  let w = svg_num(attrs, "width", 0.0)
  let h = svg_num(attrs, "height", 0.0)
  if w <= 0.0 || h <= 0.0 {
    return
  }
  let rx = svg_num(attrs, "rx", 0.0)
  let ry = svg_num(attrs, "ry", 0.0)
  let r = if rx > 0.0 && ry > 0.0 {
    mind(rx, ry)
  } else if rx > 0.0 {
    rx
  } else {
    ry
  }
  let bbox = (x, y, x + w, y + h)
  if r > 0.0 && st.b == 0.0 && st.c == 0.0 {
    let p = svg_tp(st, x, y)
    let sx = absd(st.a)
    let sy = absd(st.d)
    let pb = StringBuilder(capacity=64)
    pdf_round_rect(
      pb,
      bounds,
      page_h,
      p.0,
      p.1,
      w * sx,
      h * sy,
      r * mind(sx, sy),
    )
    svg_paint_built(
      b,
      pb.to_string(),
      bounds,
      page_h,
      st,
      st.fill,
      st.stroke,
      bbox,
      gradients,
      shadings,
    )
  } else {
    svg_poly_path(
      b,
      bounds,
      page_h,
      st,
      [(x, y), (x + w, y), (x + w, y + h), (x, y + h)],
      true,
      st.fill,
      gradients,
      shadings,
    )
  }
}

///|
fn svg_draw_ellipse(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  st : SvgState,
  cx : Double,
  cy : Double,
  rx : Double,
  ry : Double,
  gradients : Map[String, SvgGradient],
  shadings : Array[(String, String)],
) -> Unit {
  if rx <= 0.0 || ry <= 0.0 {
    return
  }
  let bbox = (cx - rx, cy - ry, cx + rx, cy + ry)
  if st.b == 0.0 && st.c == 0.0 {
    let p = svg_tp(st, cx, cy)
    let pb = StringBuilder(capacity=128)
    pdf_ellipse(pb, bounds, page_h, p.0, p.1, rx * absd(st.a), ry * absd(st.d))
    svg_paint_built(
      b,
      pb.to_string(),
      bounds,
      page_h,
      st,
      st.fill,
      st.stroke,
      bbox,
      gradients,
      shadings,
    )
  } else {
    let pts : Array[(Double, Double)] = []
    let steps = 36
    for i = 0; i < steps; i = i + 1 {
      let ang = i.to_double() * 2.0 * 3.141592653589793 / steps.to_double()
      pts.push((cx + @math.cos(ang) * rx, cy + @math.sin(ang) * ry))
    }
    svg_poly_path(
      b,
      bounds,
      page_h,
      st,
      pts,
      true,
      st.fill,
      gradients,
      shadings,
    )
  }
}

///|
fn svg_parse_points(s : String) -> Array[(Double, Double)] {
  let nums = svg_num_list(s)
  let pts : Array[(Double, Double)] = []
  let mut i = 0
  while i + 1 < nums.length() {
    pts.push((nums[i], nums[i + 1]))
    i = i + 2
  }
  pts
}

///|
fn svg_skip_ws(cs : Array[Char], i : Int32) -> Int32 {
  let mut j = i
  while j < cs.length() &&
        (
          cs[j] == ' ' ||
          cs[j] == ',' ||
          cs[j] == '\t' ||
          cs[j] == '\n' ||
          cs[j] == '\r'
        ) {
    j = j + 1
  }
  j
}

///|
fn svg_path_number(cs : Array[Char], start : Int32) -> (Double, Int32)? {
  let mut i = svg_skip_ws(cs, start)
  let n = cs.length()
  if i >= n {
    return None
  }
  let begin = i
  if cs[i] == '+' || cs[i] == '-' {
    i = i + 1
  }
  let mut digits = 0
  while i < n && cs[i] >= '0' && cs[i] <= '9' {
    i = i + 1
    digits = digits + 1
  }
  if i < n && cs[i] == '.' {
    i = i + 1
    while i < n && cs[i] >= '0' && cs[i] <= '9' {
      i = i + 1
      digits = digits + 1
    }
  }
  if digits == 0 {
    return None
  }
  if i < n && (cs[i] == 'e' || cs[i] == 'E') {
    let save = i
    i = i + 1
    if i < n && (cs[i] == '+' || cs[i] == '-') {
      i = i + 1
    }
    let mut ed = 0
    while i < n && cs[i] >= '0' && cs[i] <= '9' {
      i = i + 1
      ed = ed + 1
    }
    if ed == 0 {
      i = save
    }
  }
  match parse_number(svg_slice(cs, begin, i)) {
    Some(v) => Some((v, i))
    None => None
  }
}

///|
fn svg_path_is_cmd(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
}

///|
fn svg_build_path(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  st : SvgState,
  d : String,
) -> (Bool, (Double, Double, Double, Double)) {
  let bb : Array[Double] = [
    1000000000.0, 1000000000.0, -1000000000.0, -1000000000.0,
  ]
  let cs = d.to_array()
  let n = cs.length()
  let mut i = 0
  let mut cmd : Char = ' '
  let mut cur_x = 0.0
  let mut cur_y = 0.0
  let mut sub_x = 0.0
  let mut sub_y = 0.0
  let mut last_cmd : Char = ' '
  let mut last_c2_x = 0.0
  let mut last_c2_y = 0.0
  let mut last_q_x = 0.0
  let mut last_q_y = 0.0
  let mut started = false
  let mut drew = false
  let mut steps = 0
  while i < n && steps < 20000 {
    steps = steps + 1
    i = svg_skip_ws(cs, i)
    if i >= n {
      break
    }
    if svg_path_is_cmd(cs[i]) {
      cmd = cs[i]
      i = i + 1
      if cmd == 'Z' || cmd == 'z' {
        if started {
          b.write_string("h\n")
          drew = true
        }
        cur_x = sub_x
        cur_y = sub_y
        last_cmd = cmd
        continue
      }
    }
    let rel = cmd >= 'a' && cmd <= 'z'
    let uc = if rel { (cmd.to_int() - 32).unsafe_to_char() } else { cmd }
    if uc == 'M' {
      match svg_path_number(cs, i) {
        Some((nx, ni)) =>
          match svg_path_number(cs, ni) {
            Some((ny, nj)) => {
              let x = if rel { cur_x + nx } else { nx }
              let y = if rel { cur_y + ny } else { ny }
              svg_box_add(bb, x, y)
              let p = svg_tp(st, x, y)
              pdf_m(b, bounds, page_h, p.0, p.1)
              cur_x = x
              cur_y = y
              sub_x = x
              sub_y = y
              started = true
              drew = true
              i = nj
              cmd = if rel { 'l' } else { 'L' }
              last_cmd = 'M'
            }
            None => break
          }
        None => break
      }
    } else if uc == 'L' {
      match svg_path_number(cs, i) {
        Some((nx, ni)) =>
          match svg_path_number(cs, ni) {
            Some((ny, nj)) => {
              let x = if rel { cur_x + nx } else { nx }
              let y = if rel { cur_y + ny } else { ny }
              svg_box_add(bb, x, y)
              let p = svg_tp(st, x, y)
              pdf_l(b, bounds, page_h, p.0, p.1)
              cur_x = x
              cur_y = y
              i = nj
              last_cmd = cmd
              drew = true
            }
            None => break
          }
        None => break
      }
    } else if uc == 'H' {
      match svg_path_number(cs, i) {
        Some((nx, ni)) => {
          let x = if rel { cur_x + nx } else { nx }
          svg_box_add(bb, x, cur_y)
          let p = svg_tp(st, x, cur_y)
          pdf_l(b, bounds, page_h, p.0, p.1)
          cur_x = x
          i = ni
          last_cmd = cmd
          drew = true
        }
        None => break
      }
    } else if uc == 'V' {
      match svg_path_number(cs, i) {
        Some((ny, ni)) => {
          let y = if rel { cur_y + ny } else { ny }
          svg_box_add(bb, cur_x, y)
          let p = svg_tp(st, cur_x, y)
          pdf_l(b, bounds, page_h, p.0, p.1)
          cur_y = y
          i = ni
          last_cmd = cmd
          drew = true
        }
        None => break
      }
    } else if uc == 'C' || uc == 'S' {
      let mut ok = true
      let nums : Array[Double] = []
      let count = if uc == 'C' { 6 } else { 4 }
      let mut j = i
      for _k = 0; _k < count; _k = _k + 1 {
        match svg_path_number(cs, j) {
          Some((v, nj)) => {
            nums.push(v)
            j = nj
          }
          None => {
            ok = false
            break
          }
        }
      }
      if !ok {
        break
      }
      let (x1, y1) = if uc == 'C' {
        let vx = if rel { cur_x + nums[0] } else { nums[0] }
        let vy = if rel { cur_y + nums[1] } else { nums[1] }
        (vx, vy)
      } else if last_cmd == 'C' ||
        last_cmd == 'c' ||
        last_cmd == 'S' ||
        last_cmd == 's' {
        (2.0 * cur_x - last_c2_x, 2.0 * cur_y - last_c2_y)
      } else {
        (cur_x, cur_y)
      }
      let base = if uc == 'C' { 2 } else { 0 }
      let c2x = if rel { cur_x + nums[base] } else { nums[base] }
      let c2y = if rel { cur_y + nums[base + 1] } else { nums[base + 1] }
      let ex = if rel { cur_x + nums[base + 2] } else { nums[base + 2] }
      let ey = if rel { cur_y + nums[base + 3] } else { nums[base + 3] }
      svg_box_add(bb, x1, y1)
      svg_box_add(bb, c2x, c2y)
      svg_box_add(bb, ex, ey)
      let p1 = svg_tp(st, x1, y1)
      let p2 = svg_tp(st, c2x, c2y)
      let p3 = svg_tp(st, ex, ey)
      pdf_c(b, bounds, page_h, p1.0, p1.1, p2.0, p2.1, p3.0, p3.1)
      last_c2_x = c2x
      last_c2_y = c2y
      cur_x = ex
      cur_y = ey
      i = j
      last_cmd = cmd
      drew = true
    } else if uc == 'Q' || uc == 'T' {
      let mut ok = true
      let nums : Array[Double] = []
      let count = if uc == 'Q' { 4 } else { 2 }
      let mut j = i
      for _k = 0; _k < count; _k = _k + 1 {
        match svg_path_number(cs, j) {
          Some((v, nj)) => {
            nums.push(v)
            j = nj
          }
          None => {
            ok = false
            break
          }
        }
      }
      if !ok {
        break
      }
      let (qx, qy) = if uc == 'Q' {
        let vx = if rel { cur_x + nums[0] } else { nums[0] }
        let vy = if rel { cur_y + nums[1] } else { nums[1] }
        (vx, vy)
      } else if last_cmd == 'Q' ||
        last_cmd == 'q' ||
        last_cmd == 'T' ||
        last_cmd == 't' {
        (2.0 * cur_x - last_q_x, 2.0 * cur_y - last_q_y)
      } else {
        (cur_x, cur_y)
      }
      let base = if uc == 'Q' { 2 } else { 0 }
      let ex = if rel { cur_x + nums[base] } else { nums[base] }
      let ey = if rel { cur_y + nums[base + 1] } else { nums[base + 1] }
      let c1x = cur_x + (qx - cur_x) * 2.0 / 3.0
      let c1y = cur_y + (qy - cur_y) * 2.0 / 3.0
      let c2x = ex + (qx - ex) * 2.0 / 3.0
      let c2y = ey + (qy - ey) * 2.0 / 3.0
      svg_box_add(bb, qx, qy)
      svg_box_add(bb, ex, ey)
      let p1 = svg_tp(st, c1x, c1y)
      let p2 = svg_tp(st, c2x, c2y)
      let p3 = svg_tp(st, ex, ey)
      pdf_c(b, bounds, page_h, p1.0, p1.1, p2.0, p2.1, p3.0, p3.1)
      last_q_x = qx
      last_q_y = qy
      cur_x = ex
      cur_y = ey
      i = j
      last_cmd = cmd
      drew = true
    } else if uc == 'A' {
      let mut ok = true
      let nums : Array[Double] = []
      let mut j = i
      for _k = 0; _k < 7; _k = _k + 1 {
        match svg_path_number(cs, j) {
          Some((v, nj)) => {
            nums.push(v)
            j = nj
          }
          None => {
            ok = false
            break
          }
        }
      }
      if !ok {
        break
      }
      let ex = if rel { cur_x + nums[5] } else { nums[5] }
      let ey = if rel { cur_y + nums[6] } else { nums[6] }
      svg_box_add(bb, ex, ey)
      let p = svg_tp(st, ex, ey)
      pdf_l(b, bounds, page_h, p.0, p.1)
      cur_x = ex
      cur_y = ey
      i = j
      last_cmd = cmd
      drew = true
    } else {
      break
    }
  }
  if drew {
    let bbox = if bb[0] > bb[2] {
      (0.0, 0.0, 1.0, 1.0)
    } else {
      (bb[0], bb[1], bb[2], bb[3])
    }
    (true, bbox)
  } else {
    (false, (0.0, 0.0, 1.0, 1.0))
  }
}

///|
fn svg_draw_path(
  out : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  st : SvgState,
  d : String,
  gradients : Map[String, SvgGradient],
  shadings : Array[(String, String)],
) -> Unit {
  let b = StringBuilder(capacity=128)
  let (drew, bbox) = svg_build_path(b, bounds, page_h, st, d)
  if drew {
    svg_paint_built(
      out,
      b.to_string(),
      bounds,
      page_h,
      st,
      st.fill,
      st.stroke,
      bbox,
      gradients,
      shadings,
    )
  }
}

///|
fn svg_tag_attrs(raw : String) -> (String, Array[(String, String)], Bool) {
  let mut body = raw.trim().to_owned()
  let self_close = body.has_suffix("/")
  if self_close {
    body = body[:body.length() - 1].trim().to_owned()
  }
  let cs = body.to_array()
  let mut i = 0
  while i < cs.length() && cs[i] != ' ' && cs[i] != '\t' && cs[i] != '\n' {
    i = i + 1
  }
  let name = svg_slice(cs, 0, i).to_lower()
  let attrs = if body.length() > 0 { drawio_attrs(body) } else { [] }
  (name, attrs, self_close)
}

///|
fn svg_viewbox_state(s : Shape, attrs : Array[(String, String)]) -> SvgState {
  let vb = attr_get(attrs, "viewBox")
  let mut vbx = 0.0
  let mut vby = 0.0
  let mut vbw = 300.0
  let mut vbh = 150.0
  if vb.length() > 0 {
    let vals = svg_num_list(vb)
    if vals.length() >= 4 {
      vbx = vals[0]
      vby = vals[1]
      vbw = maxd(vals[2], 0.001)
      vbh = maxd(vals[3], 0.001)
    }
  } else {
    let w = svg_num(attrs, "width", 300.0)
    let h = svg_num(attrs, "height", 150.0)
    vbw = maxd(w, 0.001)
    vbh = maxd(h, 0.001)
  }
  let scale = mind(s.w / vbw, s.h / vbh)
  let ox = s.x + (s.w - vbw * scale) * 0.5 - vbx * scale
  let oy = s.y + (s.h - vbh * scale) * 0.5 - vby * scale
  let base = svg_identity()
  let st = SvgState::{
    a: scale,
    b: 0.0,
    c: 0.0,
    d: scale,
    e: ox,
    f: oy,
    fill: base.fill,
    stroke: base.stroke,
    stroke_w: base.stroke_w,
  }
  svg_apply_state(st, attrs)
}

///|
/// Decode an `data:image/svg+xml` URI (base64 or percent-encoded).
fn pdf_svg_from_data_uri(uri : String) -> String? {
  let lower = uri.to_lower()
  if !lower.has_prefix("data:image/svg+xml") {
    return None
  }
  match uri.find(";base64,") {
    Some(p) => {
      let decoded = pdf_base64_decode(uri[p + 8:].trim().to_owned())
      let arr : Array[Byte] = []
      for v in decoded {
        arr.push(v.to_byte())
      }
      Some(@utf8.decode_lossy(Bytes::from_array(arr)))
    }
    None =>
      match uri.find(",") {
        Some(p) => {
          let payload = uri[p + 1:].to_owned()
          let cs = payload.to_array()
          let bytes : Array[Byte] = []
          let mut i = 0
          while i < cs.length() {
            if cs[i] == '%' &&
              i + 2 < cs.length() &&
              svg_hex_val(cs[i + 1]) >= 0 &&
              svg_hex_val(cs[i + 2]) >= 0 {
              let v = svg_hex_val(cs[i + 1]) * 16 + svg_hex_val(cs[i + 2])
              bytes.push(v.to_byte())
              i = i + 3
            } else {
              let sb = StringBuilder(capacity=2)
              sb.write_char(cs[i])
              let enc = @utf8.encode(sb.to_string())
              for b in enc.to_array() {
                bytes.push(b)
              }
              i = i + 1
            }
          }
          Some(@utf8.decode_lossy(Bytes::from_array(bytes)))
        }
        None => None
      }
  }
}

///|
/// Draw an SVG data-URI image shape as PDF vector operators (including
/// gradients, clip paths and embedded PNG/JPEG images).
/// Returns true when at least one element was drawn.
fn pdf_draw_svg_data_uri(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  s : Shape,
  images : Array[PdfImage],
  shadings : Array[(String, String)],
) -> Bool {
  let svg = match pdf_svg_from_data_uri(s.text) {
    Some(v) => v
    None => return false
  }
  let gradients = svg_parse_gradients(svg)
  let clips = svg_parse_clips(svg)
  let cs = svg.to_array()
  let n = cs.length()
  let stack : Array[SvgState] = [svg_identity()]
  let clip_stack : Array[Bool] = [false]
  let mut i = 0
  let mut saw_svg = false
  let mut in_defs = false
  let mut in_clip = false
  let mut drew = false
  while i < n {
    if cs[i] != '<' {
      i = i + 1
      continue
    }
    if i + 3 < n && cs[i + 1] == '!' && cs[i + 2] == '-' && cs[i + 3] == '-' {
      let mut j = i + 4
      while j + 2 < n && !(cs[j] == '-' && cs[j + 1] == '-' && cs[j + 2] == '>') {
        j = j + 1
      }
      i = if j + 2 < n { j + 3 } else { n }
      continue
    }
    if i + 1 < n && (cs[i + 1] == '?' || cs[i + 1] == '!') {
      let mut j = i + 1
      while j < n && cs[j] != '>' {
        j = j + 1
      }
      i = if j < n { j + 1 } else { n }
      continue
    }
    let mut j = i + 1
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
    let raw = svg_slice(cs, i + 1, j).trim().to_owned()
    let next_i = j + 1
    if raw.length() == 0 {
      i = next_i
      continue
    }
    if raw.has_prefix("/") {
      let name = raw[1:].trim().to_lower().to_owned()
      if name == "g" && stack.length() > 1 && !in_defs && !in_clip {
        let _ = stack.pop()
        let opened = match clip_stack.pop() {
          Some(v) => v
          None => false
        }
        if opened {
          b.write_string("Q\n")
        }
      } else if name == "defs" {
        in_defs = false
      } else if name == "clippath" {
        in_clip = false
      }
      i = next_i
      continue
    }
    let (name, attrs, self_close) = svg_tag_attrs(raw)
    if name == "defs" {
      if !self_close {
        in_defs = true
      }
      i = next_i
      continue
    }
    if name == "clippath" {
      if !self_close {
        in_clip = true
      }
      i = next_i
      continue
    }
    if in_defs || in_clip {
      i = next_i
      continue
    }
    let base = stack[stack.length() - 1]
    if name == "svg" {
      let root = svg_viewbox_state(s, attrs)
      stack[0] = root
      saw_svg = true
      i = next_i
      continue
    }
    if name == "g" {
      let st = svg_apply_state(base, attrs)
      let mut opened = false
      let cp = svg_attr_val(attrs, "clip-path")
      if cp.length() > 0 {
        opened = svg_apply_clip(b, bounds, page_h, st, cp, clips)
      }
      if !self_close {
        stack.push(st)
        clip_stack.push(opened)
      } else if opened {
        b.write_string("Q\n")
      }
      i = next_i
      continue
    }
    let st = svg_apply_state(base, attrs)
    let mut elem_clipped = false
    let cp = svg_attr_val(attrs, "clip-path")
    if cp.length() > 0 {
      elem_clipped = svg_apply_clip(b, bounds, page_h, st, cp, clips)
    }
    if name == "rect" {
      svg_draw_rect(b, bounds, page_h, st, attrs, gradients, shadings)
      drew = true
    } else if name == "circle" {
      let r = svg_num(attrs, "r", 0.0)
      svg_draw_ellipse(
        b,
        bounds,
        page_h,
        st,
        svg_num(attrs, "cx", 0.0),
        svg_num(attrs, "cy", 0.0),
        r,
        r,
        gradients,
        shadings,
      )
      drew = true
    } else if name == "ellipse" {
      svg_draw_ellipse(
        b,
        bounds,
        page_h,
        st,
        svg_num(attrs, "cx", 0.0),
        svg_num(attrs, "cy", 0.0),
        svg_num(attrs, "rx", 0.0),
        svg_num(attrs, "ry", 0.0),
        gradients,
        shadings,
      )
      drew = true
    } else if name == "line" {
      let x1 = svg_num(attrs, "x1", 0.0)
      let y1 = svg_num(attrs, "y1", 0.0)
      let x2 = svg_num(attrs, "x2", 0.0)
      let y2 = svg_num(attrs, "y2", 0.0)
      svg_poly_path(
        b,
        bounds,
        page_h,
        st,
        [(x1, y1), (x2, y2)],
        false,
        "none",
        gradients,
        shadings,
      )
      drew = true
    } else if name == "polyline" {
      let pts = svg_parse_points(attr_get(attrs, "points"))
      svg_poly_path(
        b,
        bounds,
        page_h,
        st,
        pts,
        false,
        st.fill,
        gradients,
        shadings,
      )
      drew = true
    } else if name == "polygon" {
      let pts = svg_parse_points(attr_get(attrs, "points"))
      svg_poly_path(
        b,
        bounds,
        page_h,
        st,
        pts,
        true,
        st.fill,
        gradients,
        shadings,
      )
      drew = true
    } else if name == "path" {
      svg_draw_path(
        b,
        bounds,
        page_h,
        st,
        attr_get(attrs, "d"),
        gradients,
        shadings,
      )
      drew = true
    } else if name == "image" {
      let href = svg_image_href(attrs)
      match pdf_find_svg_image(images, s.id, href) {
        Some(img) => {
          let iw = svg_num(attrs, "width", img.width.to_double())
          let ih = svg_num(attrs, "height", img.height.to_double())
          if iw > 0.0 && ih > 0.0 {
            let ix = svg_num(attrs, "x", 0.0)
            let iy = svg_num(attrs, "y", 0.0)
            let bl = svg_tp(st, ix, iy + ih)
            let br = svg_tp(st, ix + iw, iy + ih)
            let tl = svg_tp(st, ix, iy)
            let qbl = pdf_pt(bounds, page_h, bl.0, bl.1)
            let qbr = pdf_pt(bounds, page_h, br.0, br.1)
            let qtl = pdf_pt(bounds, page_h, tl.0, tl.1)
            let ux = qbr.0 - qbl.0
            let uy = qbr.1 - qbl.1
            let vx = qtl.0 - qbl.0
            let vy = qtl.1 - qbl.1
            b.write_string("q\n")
            b.write_string(fmt(ux))
            b.write_string(" ")
            b.write_string(fmt(uy))
            b.write_string(" ")
            b.write_string(fmt(vx))
            b.write_string(" ")
            b.write_string(fmt(vy))
            b.write_string(" ")
            b.write_string(fmt(qbl.0))
            b.write_string(" ")
            b.write_string(fmt(qbl.1))
            b.write_string(" cm\n/Im")
            b.write_string(img.index.to_string())
            b.write_string(" Do\nQ\n")
            drew = true
          }
        }
        None => ()
      }
    } else if name == "text" && !self_close {
      let tail = svg[next_i:].to_owned()
      match tail.find("</text>") {
        Some(p) => {
          let inner = tail[:p].to_owned()
          let text = StringBuilder(capacity=32)
          let ics = inner.to_array()
          let mut k = 0
          while k < ics.length() {
            if ics[k] == '<' {
              while k < ics.length() && ics[k] != '>' {
                k = k + 1
              }
              k = k + 1
            } else {
              text.write_char(ics[k])
              k = k + 1
            }
          }
          let txt = xml_unescape(text.to_string()).trim().to_owned()
          let text_fill = if st.fill.to_lower().has_prefix("url(") {
            match svg_resolve_gradient(st.fill, gradients) {
              Some(g) => svg_first_stop_color(g)
              None => "#000000"
            }
          } else {
            st.fill
          }
          if txt.length() > 0 && text_fill != "none" {
            let x = svg_num(attrs, "x", 0.0)
            let y = svg_num(attrs, "y", 0.0)
            let fs = svg_num(attrs, "font-size", 12.0)
            let p = svg_tp(st, x, y)
            let det = absd(st.a * st.d - st.b * st.c)
            let sc = if sqrt_d(det) > 0.0 { sqrt_d(det) } else { 1.0 }
            pdf_text(
              b,
              bounds,
              page_h,
              p.0,
              p.1,
              txt,
              maxd(fs * sc, 1.0),
              text_fill,
              false,
            )
            drew = true
          }
          if elem_clipped {
            b.write_string("Q\n")
          }
          i = next_i + p + 7
          continue
        }
        None => ()
      }
    }
    if elem_clipped {
      b.write_string("Q\n")
    }
    i = next_i
  }
  saw_svg && drew
}

// ---------------------------------------------------------------------------
// Gradients (linear / radial, multi-stop PDF shadings)
// ---------------------------------------------------------------------------

///|
priv struct SvgGradient {
  radial : Bool
  user_space : Bool
  x1 : Double
  y1 : Double
  x2 : Double
  y2 : Double
  cx : Double
  cy : Double
  r : Double
  stops : Array[(Double, String)]
}

///|
fn svg_grad_value(s : String, default : Double) -> Double {
  let t = s.trim().to_owned()
  if t.length() == 0 {
    return default
  }
  let pct = t.has_suffix("%")
  let body = if pct { t[:t.length() - 1].to_owned() } else { t }
  match parse_number(body) {
    Some(v) => if pct { v / 100.0 } else { v }
    None => default
  }
}

///|
fn svg_grad_offset(s : String) -> Double {
  let v = svg_grad_value(s, 0.0)
  if v < 0.0 {
    0.0
  } else if v > 1.0 {
    1.0
  } else {
    v
  }
}

///|
fn svg_parse_gradients(svg : String) -> Map[String, SvgGradient] {
  let map : Map[String, SvgGradient] = Map([])
  let cs = svg.to_array()
  let n = cs.length()
  let mut i = 0
  let mut cur_id = ""
  let mut cur_grad : SvgGradient? = None
  while i < n {
    if cs[i] != '<' {
      i = i + 1
      continue
    }
    if i + 3 < n && cs[i + 1] == '!' && cs[i + 2] == '-' && cs[i + 3] == '-' {
      let mut j = i + 4
      while j + 2 < n && !(cs[j] == '-' && cs[j + 1] == '-' && cs[j + 2] == '>') {
        j = j + 1
      }
      i = if j + 2 < n { j + 3 } else { n }
      continue
    }
    if i + 1 < n && (cs[i + 1] == '?' || cs[i + 1] == '!') {
      let mut j = i + 1
      while j < n && cs[j] != '>' {
        j = j + 1
      }
      i = if j < n { j + 1 } else { n }
      continue
    }
    let mut j = i + 1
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
    let raw = svg_slice(cs, i + 1, j).trim().to_owned()
    let next_i = j + 1
    if raw.length() == 0 {
      i = next_i
      continue
    }
    if raw.has_prefix("/") {
      let name = raw[1:].trim().to_lower().to_owned()
      if (name == "lineargradient" || name == "radialgradient") &&
        cur_id.length() > 0 {
        match cur_grad {
          Some(g) => {
            map[cur_id] = g
            cur_id = ""
            cur_grad = None
          }
          None => ()
        }
      }
      i = next_i
      continue
    }
    let (name, attrs, self_close) = svg_tag_attrs(raw)
    if name == "lineargradient" || name == "radialgradient" {
      let id = attr_get(attrs, "id")
      if id.length() > 0 {
        let radial = name == "radialgradient"
        let units = attr_get(attrs, "gradientUnits").to_lower()
        let user_space = units.contains("userspaceonuse")
        let g = SvgGradient::{
          radial,
          user_space,
          x1: svg_grad_value(attr_get(attrs, "x1"), 0.0),
          y1: svg_grad_value(attr_get(attrs, "y1"), 0.0),
          x2: svg_grad_value(attr_get(attrs, "x2"), 1.0),
          y2: svg_grad_value(attr_get(attrs, "y2"), 0.0),
          cx: svg_grad_value(attr_get(attrs, "cx"), 0.5),
          cy: svg_grad_value(attr_get(attrs, "cy"), 0.5),
          r: svg_grad_value(attr_get(attrs, "r"), 0.5),
          stops: [],
        }
        if self_close {
          map[id] = g
        } else {
          cur_id = id
          cur_grad = Some(g)
        }
      }
    } else if name == "stop" {
      match cur_grad {
        Some(g) => {
          let off = svg_grad_offset(attr_get(attrs, "offset"))
          let cv = svg_attr_val(attrs, "stop-color")
          let hex = match svg_color(cv) {
            Some(h) => if h == "none" { "#000000" } else { h }
            None => "#000000"
          }
          g.stops.push((off, hex))
        }
        None => ()
      }
    }
    i = next_i
  }
  if cur_id.length() > 0 {
    match cur_grad {
      Some(g) => map[cur_id] = g
      None => ()
    }
  }
  map
}

///|
fn svg_resolve_gradient(
  paint : String,
  gradients : Map[String, SvgGradient],
) -> SvgGradient? {
  let t = paint.trim().to_owned()
  if !t.to_lower().has_prefix("url(") {
    return None
  }
  match t.find("#") {
    Some(h) =>
      match t.find(")") {
        Some(e) => {
          let mut id = t[h + 1:e].trim().to_owned()
          if id.length() >= 2 && (id.has_prefix("'") || id.has_prefix("\"")) {
            id = id[1:id.length() - 1].trim().to_owned()
          }
          gradients.get(id)
        }
        None => None
      }
    None => None
  }
}

///|
fn svg_norm_stops(g : SvgGradient) -> Array[(Double, String)] {
  let out : Array[(Double, String)] = []
  let n = g.stops.length()
  if n == 0 {
    return out
  }
  let arr : Array[(Double, String)] = []
  for s in g.stops {
    arr.push(s)
  }
  for i = 1; i < arr.length(); i = i + 1 {
    let key = arr[i]
    let mut j = i - 1
    while j >= 0 && arr[j].0 > key.0 {
      arr[j + 1] = arr[j]
      j = j - 1
    }
    arr[j + 1] = key
  }
  for i = 0; i < arr.length(); i = i + 1 {
    let o = if arr[i].0 < 0.0 {
      0.0
    } else if arr[i].0 > 1.0 {
      1.0
    } else {
      arr[i].0
    }
    if i == 0 {
      out.push((0.0, arr[i].1))
    } else if i < arr.length() - 1 {
      if o > out[out.length() - 1].0 + 0.001 && o < 0.999 {
        out.push((o, arr[i].1))
      }
    }
  }
  let final_color = arr[arr.length() - 1].1
  if out[out.length() - 1].0 < 0.999 {
    out.push((1.0, final_color))
  } else {
    out[out.length() - 1] = (1.0, final_color)
  }
  if out.length() == 1 {
    out.push((1.0, final_color))
  }
  out
}

///|
fn svg_first_stop_color(g : SvgGradient) -> String {
  let stops = svg_norm_stops(g)
  if stops.length() > 0 {
    stops[0].1
  } else {
    "#000000"
  }
}

///|
fn svg_rgb_text(hex : String) -> String {
  let c = pdf_color(hex)
  fmt(c.0) + " " + fmt(c.1) + " " + fmt(c.2)
}

///|
fn svg_fn2(c0 : String, c1 : String) -> String {
  "<< /FunctionType 2 /Domain [0 1] /C0 [" +
  svg_rgb_text(c0) +
  "] /C1 [" +
  svg_rgb_text(c1) +
  "] /N 1 >>"
}

///|
fn svg_shading_body(
  g : SvgGradient,
  stops : Array[(Double, String)],
  st : SvgState,
  bbox : (Double, Double, Double, Double),
  bounds : (Double, Double, Double, Double),
  page_h : Double,
) -> String {
  let bw = bbox.2 - bbox.0
  let bh = bbox.3 - bbox.1
  let bw = if bw > 0.0001 { bw } else { 1.0 }
  let bh = if bh > 0.0001 { bh } else { 1.0 }
  let det = absd(st.a * st.d - st.b * st.c)
  let sc = sqrt_d(det)
  let sc = if sc > 0.0 { sc } else { 1.0 }
  let coords = if !g.radial {
    let lx1 = if g.user_space { g.x1 } else { bbox.0 + g.x1 * bw }
    let ly1 = if g.user_space { g.y1 } else { bbox.1 + g.y1 * bh }
    let lx2 = if g.user_space { g.x2 } else { bbox.0 + g.x2 * bw }
    let ly2 = if g.user_space { g.y2 } else { bbox.1 + g.y2 * bh }
    let p1 = svg_tp(st, lx1, ly1)
    let p2 = svg_tp(st, lx2, ly2)
    let q1 = pdf_pt(bounds, page_h, p1.0, p1.1)
    let q2 = pdf_pt(bounds, page_h, p2.0, p2.1)
    fmt(q1.0) + " " + fmt(q1.1) + " " + fmt(q2.0) + " " + fmt(q2.1)
  } else {
    let lx = if g.user_space { g.cx } else { bbox.0 + g.cx * bw }
    let ly = if g.user_space { g.cy } else { bbox.1 + g.cy * bh }
    let p1 = svg_tp(st, lx, ly)
    let q1 = pdf_pt(bounds, page_h, p1.0, p1.1)
    let radius = if g.r > 0.0 {
      g.r * (if g.user_space { 1.0 } else { mind(bw, bh) }) * sc
    } else {
      maxd(bw, bh) * sc * 0.5
    }
    fmt(q1.0) +
    " " +
    fmt(q1.1) +
    " 0 " +
    fmt(q1.0) +
    " " +
    fmt(q1.1) +
    " " +
    fmt(maxd(radius, 0.01))
  }
  let fn_s = StringBuilder(capacity=256)
  if stops.length() == 2 {
    fn_s.write_string(svg_fn2(stops[0].1, stops[1].1))
  } else {
    fn_s.write_string("<< /FunctionType 3 /Domain [0 1] /Functions [")
    for i = 0; i + 1 < stops.length(); i = i + 1 {
      if i > 0 {
        fn_s.write_string(" ")
      }
      fn_s.write_string(svg_fn2(stops[i].1, stops[i + 1].1))
    }
    fn_s.write_string("] /Bounds [")
    for i = 1; i + 1 < stops.length(); i = i + 1 {
      if i > 1 {
        fn_s.write_string(" ")
      }
      fn_s.write_string(fmt(stops[i].0))
    }
    fn_s.write_string("] /Encode [")
    for i = 0; i + 1 < stops.length(); i = i + 1 {
      if i > 0 {
        fn_s.write_string(" ")
      }
      fn_s.write_string("0 1")
    }
    fn_s.write_string("] >>")
  }
  let b = StringBuilder(capacity=384)
  b.write_string("<< /ShadingType ")
  b.write_string(if g.radial { "3" } else { "2" })
  b.write_string(" /ColorSpace /DeviceRGB /Coords [")
  b.write_string(coords)
  b.write_string("] /Function ")
  b.write_string(fn_s.to_string())
  b.write_string(" /Extend [true true] >>")
  b.to_string()
}

///|
fn svg_box_add(bb : Array[Double], x : Double, y : Double) -> Unit {
  if x < bb[0] {
    bb[0] = x
  }
  if y < bb[1] {
    bb[1] = y
  }
  if x > bb[2] {
    bb[2] = x
  }
  if y > bb[3] {
    bb[3] = y
  }
}

// ---------------------------------------------------------------------------
// Clipping paths and embedded raster images inside SVG data URIs
// ---------------------------------------------------------------------------

///|
priv struct SvgClip {
  transform : String
  inner : String
}

///|
fn svg_image_href(attrs : Array[(String, String)]) -> String {
  let href = attr_get(attrs, "href")
  if href.length() > 0 {
    href
  } else {
    attr_get(attrs, "xlink:href")
  }
}

///|
fn pdf_svg_image_refs(svg : String) -> Array[String] {
  let refs : Array[String] = []
  let cs = svg.to_array()
  let n = cs.length()
  let mut i = 0
  while i < n {
    if cs[i] != '<' {
      i = i + 1
      continue
    }
    if i + 3 < n && cs[i + 1] == '!' && cs[i + 2] == '-' && cs[i + 3] == '-' {
      let mut j = i + 4
      while j + 2 < n && !(cs[j] == '-' && cs[j + 1] == '-' && cs[j + 2] == '>') {
        j = j + 1
      }
      i = if j + 2 < n { j + 3 } else { n }
      continue
    }
    if i + 1 < n && (cs[i + 1] == '?' || cs[i + 1] == '!') {
      let mut j = i + 1
      while j < n && cs[j] != '>' {
        j = j + 1
      }
      i = if j < n { j + 1 } else { n }
      continue
    }
    let mut j = i + 1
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
    let raw = svg_slice(cs, i + 1, j).trim().to_owned()
    let next_i = j + 1
    if raw.length() > 0 && !raw.has_prefix("/") {
      let (name, attrs, _) = svg_tag_attrs(raw)
      if name == "image" {
        let href = svg_image_href(attrs)
        let lower = href.to_lower()
        if href.contains(";base64,") &&
          (
            lower.has_prefix("data:image/png") ||
            lower.has_prefix("data:image/jpeg") ||
            lower.has_prefix("data:image/jpg")
          ) {
          let mut seen = false
          for r in refs {
            if r == href {
              seen = true
            }
          }
          if !seen {
            refs.push(href)
          }
        }
      }
    }
    i = next_i
  }
  refs
}

///|
fn svg_find_close_tag(
  cs : Array[Char],
  start : Int32,
  tag : String,
) -> (Int32, Int32)? {
  let n = cs.length()
  let mut i = start
  while i < n {
    if cs[i] == '<' && i + 1 < n && cs[i + 1] == '/' {
      let mut k = i + 2
      while k < n &&
            (cs[k] == ' ' || cs[k] == '\t' || cs[k] == '\n' || cs[k] == '\r') {
        k = k + 1
      }
      let name_start = k
      while k < n &&
            cs[k] != '>' &&
            cs[k] != ' ' &&
            cs[k] != '\t' &&
            cs[k] != '\n' &&
            cs[k] != '\r' {
        k = k + 1
      }
      let name = svg_slice(cs, name_start, k).to_lower()
      while k < n && cs[k] != '>' {
        k = k + 1
      }
      if name == tag {
        return Some((i, if k < n { k + 1 } else { n }))
      }
      i = if k < n { k + 1 } else { n }
    } else {
      i = i + 1
    }
  }
  None
}

///|
fn svg_url_ref_id(v : String) -> String {
  let t = v.trim().to_owned()
  if !t.to_lower().has_prefix("url(") {
    return ""
  }
  match t.find("#") {
    Some(h) =>
      match t.find(")") {
        Some(e) =>
          if e > h + 1 {
            let mut id = t[h + 1:e].trim().to_owned()
            if id.length() >= 2 && (id.has_prefix("'") || id.has_prefix("\"")) {
              id = id[1:id.length() - 1].trim().to_owned()
            }
            id
          } else {
            ""
          }
        None => ""
      }
    None => ""
  }
}

///|
fn svg_parse_clips(svg : String) -> Map[String, SvgClip] {
  let map : Map[String, SvgClip] = Map([])
  let cs = svg.to_array()
  let n = cs.length()
  let mut i = 0
  while i < n {
    if cs[i] != '<' {
      i = i + 1
      continue
    }
    if i + 3 < n && cs[i + 1] == '!' && cs[i + 2] == '-' && cs[i + 3] == '-' {
      let mut j = i + 4
      while j + 2 < n && !(cs[j] == '-' && cs[j + 1] == '-' && cs[j + 2] == '>') {
        j = j + 1
      }
      i = if j + 2 < n { j + 3 } else { n }
      continue
    }
    if i + 1 < n && (cs[i + 1] == '?' || cs[i + 1] == '!') {
      let mut j = i + 1
      while j < n && cs[j] != '>' {
        j = j + 1
      }
      i = if j < n { j + 1 } else { n }
      continue
    }
    let mut j = i + 1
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
    let raw = svg_slice(cs, i + 1, j).trim().to_owned()
    let next_i = j + 1
    if raw.length() == 0 || raw.has_prefix("/") {
      i = next_i
      continue
    }
    let (name, attrs, self_close) = svg_tag_attrs(raw)
    if name == "clippath" && !self_close {
      let id = attr_get(attrs, "id")
      let tf = attr_get(attrs, "transform")
      match svg_find_close_tag(cs, next_i, "clippath") {
        Some((inner_end, after_end)) => {
          if id.length() > 0 {
            map[id] = SvgClip::{
              transform: tf,
              inner: svg_slice(cs, next_i, inner_end),
            }
          }
          i = after_end
          continue
        }
        None => ()
      }
    }
    i = next_i
  }
  map
}

///|
fn svg_emit_clip_poly(
  pb : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  st : SvgState,
  pts : Array[(Double, Double)],
  close : Bool,
) -> Unit {
  if pts.length() < 2 {
    return
  }
  let p0 = svg_tp(st, pts[0].0, pts[0].1)
  pdf_m(pb, bounds, page_h, p0.0, p0.1)
  for i = 1; i < pts.length(); i = i + 1 {
    let p = svg_tp(st, pts[i].0, pts[i].1)
    pdf_l(pb, bounds, page_h, p.0, p.1)
  }
  if close {
    pb.write_string("h\n")
  }
}

///|
fn svg_emit_clip_shape(
  pb : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  name : String,
  attrs : Array[(String, String)],
  base_st : SvgState,
) -> Bool {
  let st = svg_apply_state(base_st, attrs)
  if name == "rect" {
    let x = svg_num(attrs, "x", 0.0)
    let y = svg_num(attrs, "y", 0.0)
    let w = svg_num(attrs, "width", 0.0)
    let h = svg_num(attrs, "height", 0.0)
    if w <= 0.0 || h <= 0.0 {
      return false
    }
    let rx = svg_num(attrs, "rx", 0.0)
    let ry = svg_num(attrs, "ry", 0.0)
    let r = if rx > 0.0 && ry > 0.0 {
      mind(rx, ry)
    } else if rx > 0.0 {
      rx
    } else {
      ry
    }
    if r > 0.0 && st.b == 0.0 && st.c == 0.0 {
      let p = svg_tp(st, x, y)
      let sx = absd(st.a)
      let sy = absd(st.d)
      pdf_round_rect(
        pb,
        bounds,
        page_h,
        p.0,
        p.1,
        w * sx,
        h * sy,
        r * mind(sx, sy),
      )
    } else {
      svg_emit_clip_poly(
        pb,
        bounds,
        page_h,
        st,
        [(x, y), (x + w, y), (x + w, y + h), (x, y + h)],
        true,
      )
    }
    return true
  }
  if name == "circle" || name == "ellipse" {
    let cx = svg_num(attrs, "cx", 0.0)
    let cy = svg_num(attrs, "cy", 0.0)
    let rx = if name == "circle" {
      svg_num(attrs, "r", 0.0)
    } else {
      svg_num(attrs, "rx", 0.0)
    }
    let ry = if name == "circle" {
      svg_num(attrs, "r", 0.0)
    } else {
      svg_num(attrs, "ry", 0.0)
    }
    if rx <= 0.0 || ry <= 0.0 {
      return false
    }
    if st.b == 0.0 && st.c == 0.0 {
      let p = svg_tp(st, cx, cy)
      pdf_ellipse(
        pb,
        bounds,
        page_h,
        p.0,
        p.1,
        rx * absd(st.a),
        ry * absd(st.d),
      )
    } else {
      let pts : Array[(Double, Double)] = []
      let steps = 36
      for i = 0; i < steps; i = i + 1 {
        let ang = i.to_double() * 2.0 * 3.141592653589793 / steps.to_double()
        pts.push((cx + @math.cos(ang) * rx, cy + @math.sin(ang) * ry))
      }
      svg_emit_clip_poly(pb, bounds, page_h, st, pts, true)
    }
    return true
  }
  if name == "polygon" || name == "polyline" {
    let pts = svg_parse_points(attr_get(attrs, "points"))
    if pts.length() < 2 {
      return false
    }
    svg_emit_clip_poly(pb, bounds, page_h, st, pts, true)
    return true
  }
  if name == "path" {
    let (drew, _) = svg_build_path(pb, bounds, page_h, st, attr_get(attrs, "d"))
    return drew
  }
  false
}

///|
fn svg_apply_clip(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  base_st : SvgState,
  clip_attr : String,
  clips : Map[String, SvgClip],
) -> Bool {
  let id = svg_url_ref_id(clip_attr)
  if id.length() == 0 {
    return false
  }
  match clips.get(id) {
    Some(clip) => {
      let cst = if clip.transform.length() > 0 {
        svg_transform(base_st, clip.transform)
      } else {
        base_st
      }
      let pb = StringBuilder(capacity=128)
      let cs = clip.inner.to_array()
      let n = cs.length()
      let mut i = 0
      while i < n {
        if cs[i] != '<' {
          i = i + 1
          continue
        }
        if i + 3 < n && cs[i + 1] == '!' && cs[i + 2] == '-' && cs[i + 3] == '-' {
          let mut j = i + 4
          while j + 2 < n &&
                !(cs[j] == '-' && cs[j + 1] == '-' && cs[j + 2] == '>') {
            j = j + 1
          }
          i = if j + 2 < n { j + 3 } else { n }
          continue
        }
        if i + 1 < n && (cs[i + 1] == '?' || cs[i + 1] == '!') {
          let mut j = i + 1
          while j < n && cs[j] != '>' {
            j = j + 1
          }
          i = if j < n { j + 1 } else { n }
          continue
        }
        let mut j = i + 1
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
        let raw = svg_slice(cs, i + 1, j).trim().to_owned()
        let next_i = j + 1
        if raw.length() > 0 && !raw.has_prefix("/") {
          let (name, attrs, _) = svg_tag_attrs(raw)
          let _ = svg_emit_clip_shape(pb, bounds, page_h, name, attrs, cst)
        }
        i = next_i
      }
      let path = pb.to_string()
      if path.length() > 0 {
        b.write_string("q\n")
        b.write_string(path)
        b.write_string("W n\n")
        true
      } else {
        false
      }
    }
    None => false
  }
}
