// Lightweight SVG data-URI renderer for PDF export.
//
// The kernel stays self-contained, so instead of rasterizing SVG this module
// interprets a useful subset of SVG XML directly into PDF vector operators:
// rect / circle / ellipse / line / polyline / polygon / path / text, basic
// fill/stroke/stroke-width attributes and inline styles, viewBox aspect-fit
// placement, and translate/scale/rotate/matrix transforms (including <g>).
// Unsupported elements (gradients, filters, images, ...) are skipped.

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
    match svg_color(fill_v) {
      Some(h) => st.fill = h
      None => ()
    }
  }
  let stroke_v = svg_attr_val(attrs, "stroke")
  if stroke_v.length() > 0 {
    match svg_color(stroke_v) {
      Some(h) => st.stroke = h
      None => ()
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
fn svg_emit_paint(
  b : StringBuilder,
  st : SvgState,
  fill : String,
  stroke : String,
) -> Unit {
  if fill != "none" && fill.length() > 0 {
    pdf_set_fill(b, fill)
  }
  if stroke != "none" && stroke.length() > 0 {
    pdf_set_stroke(b, stroke)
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
  pdf_paint(b, fill, stroke)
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
) -> Unit {
  if pts.length() < 2 {
    return
  }
  let p0 = svg_tp(st, pts[0].0, pts[0].1)
  pdf_m(b, bounds, page_h, p0.0, p0.1)
  for i = 1; i < pts.length(); i = i + 1 {
    let p = svg_tp(st, pts[i].0, pts[i].1)
    pdf_l(b, bounds, page_h, p.0, p.1)
  }
  if close {
    b.write_string("h\n")
  }
  svg_emit_paint(b, st, fill, st.stroke)
}

///|
fn svg_draw_rect(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  st : SvgState,
  attrs : Array[(String, String)],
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
  if r > 0.0 && st.b == 0.0 && st.c == 0.0 {
    let p = svg_tp(st, x, y)
    let sx = absd(st.a)
    let sy = absd(st.d)
    pdf_round_rect(
      b,
      bounds,
      page_h,
      p.0,
      p.1,
      w * sx,
      h * sy,
      r * mind(sx, sy),
    )
    svg_emit_paint(b, st, st.fill, st.stroke)
  } else {
    svg_poly_path(
      b,
      bounds,
      page_h,
      st,
      [(x, y), (x + w, y), (x + w, y + h), (x, y + h)],
      true,
      st.fill,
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
) -> Unit {
  if rx <= 0.0 || ry <= 0.0 {
    return
  }
  if st.b == 0.0 && st.c == 0.0 {
    let p = svg_tp(st, cx, cy)
    pdf_ellipse(b, bounds, page_h, p.0, p.1, rx * absd(st.a), ry * absd(st.d))
    svg_emit_paint(b, st, st.fill, st.stroke)
  } else {
    let pts : Array[(Double, Double)] = []
    let steps = 36
    for i = 0; i < steps; i = i + 1 {
      let ang = i.to_double() * 2.0 * 3.141592653589793 / steps.to_double()
      pts.push((cx + @math.cos(ang) * rx, cy + @math.sin(ang) * ry))
    }
    svg_poly_path(b, bounds, page_h, st, pts, true, st.fill)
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
fn svg_draw_path(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  st : SvgState,
  d : String,
) -> Unit {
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
    svg_emit_paint(b, st, st.fill, st.stroke)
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
/// Draw an SVG data-URI image shape as PDF vector operators.
/// Returns true when at least one element was drawn.
fn pdf_draw_svg_data_uri(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  s : Shape,
) -> Bool {
  let svg = match pdf_svg_from_data_uri(s.text) {
    Some(v) => v
    None => return false
  }
  let cs = svg.to_array()
  let n = cs.length()
  let stack : Array[SvgState] = [svg_identity()]
  let mut i = 0
  let mut saw_svg = false
  let mut in_defs = false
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
      if name == "g" && stack.length() > 1 && !in_defs {
        let _ = stack.pop()
      } else if name == "defs" {
        in_defs = false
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
    if in_defs {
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
      if !self_close {
        stack.push(st)
      }
      i = next_i
      continue
    }
    let st = svg_apply_state(base, attrs)
    if name == "rect" {
      svg_draw_rect(b, bounds, page_h, st, attrs)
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
      )
      drew = true
    } else if name == "line" {
      let x1 = svg_num(attrs, "x1", 0.0)
      let y1 = svg_num(attrs, "y1", 0.0)
      let x2 = svg_num(attrs, "x2", 0.0)
      let y2 = svg_num(attrs, "y2", 0.0)
      svg_poly_path(b, bounds, page_h, st, [(x1, y1), (x2, y2)], false, "none")
      drew = true
    } else if name == "polyline" {
      let pts = svg_parse_points(attr_get(attrs, "points"))
      svg_poly_path(b, bounds, page_h, st, pts, false, st.fill)
      drew = true
    } else if name == "polygon" {
      let pts = svg_parse_points(attr_get(attrs, "points"))
      svg_poly_path(b, bounds, page_h, st, pts, true, st.fill)
      drew = true
    } else if name == "path" {
      svg_draw_path(b, bounds, page_h, st, attr_get(attrs, "d"))
      drew = true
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
          if txt.length() > 0 && st.fill != "none" {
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
              st.fill,
              false,
            )
            drew = true
          }
          i = next_i + p + 7
          continue
        }
        None => ()
      }
    }
    i = next_i
  }
  saw_svg && drew
}
