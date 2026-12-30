// Pure MoonBit vector PDF export.
//
// One page, vector shapes/edges and text (UTF-16BE hex with the standard
// STSong-Light CID font), no compression so the output is plain ASCII and
// easy to verify. Raster images are not embedded: an image shape becomes a
// labelled frame. Rotation and some exotic decorations are intentionally
// simplified.

///|
fn pdf_hex_digit(b : StringBuilder, n : Int32) -> Unit {
  match "0123456789ABCDEF".get_char(n) {
    Some(c) => b.write_char(c)
    None => ()
  }
}

///|
fn pdf_hex4(b : StringBuilder, v : Int32) -> Unit {
  pdf_hex_digit(b, v / 4096 % 16)
  pdf_hex_digit(b, v / 256 % 16)
  pdf_hex_digit(b, v / 16 % 16)
  pdf_hex_digit(b, v % 16)
}

///|
fn pdf_hex_text(s : String) -> String {
  let b = StringBuilder(capacity=32)
  for c in s.to_array() {
    let code = c.to_int()
    if code < 0x10000 {
      pdf_hex4(b, code)
    } else {
      let v = code - 0x10000
      pdf_hex4(b, 0xD800 + v / 1024)
      pdf_hex4(b, 0xDC00 + v % 1024)
    }
  }
  b.to_string()
}

///|
fn pdf_hex_nibble(c : Char) -> Int32 {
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
fn pdf_color(hex : String) -> (Double, Double, Double) {
  let t = hex.trim().to_owned()
  let cs = t.to_array()
  if cs.length() == 7 && cs[0] == '#' {
    let a = pdf_hex_nibble(cs[1])
    let b = pdf_hex_nibble(cs[2])
    let c = pdf_hex_nibble(cs[3])
    let d = pdf_hex_nibble(cs[4])
    let e = pdf_hex_nibble(cs[5])
    let f = pdf_hex_nibble(cs[6])
    if a >= 0 && b >= 0 && c >= 0 && d >= 0 && e >= 0 && f >= 0 {
      return (
        (a * 16 + b).to_double() / 255.0,
        (c * 16 + d).to_double() / 255.0,
        (e * 16 + f).to_double() / 255.0,
      )
    }
  }
  (0.1, 0.1, 0.1)
}

///|
fn pdf_set_fill(b : StringBuilder, color : String) -> Unit {
  if color.to_lower() != "none" && color.length() > 0 {
    let c = pdf_color(color)
    b.write_string(fmt(c.0))
    b.write_string(" ")
    b.write_string(fmt(c.1))
    b.write_string(" ")
    b.write_string(fmt(c.2))
    b.write_string(" rg\n")
  }
}

///|
fn pdf_set_stroke(b : StringBuilder, color : String) -> Unit {
  if color.to_lower() != "none" && color.length() > 0 {
    let c = pdf_color(color)
    b.write_string(fmt(c.0))
    b.write_string(" ")
    b.write_string(fmt(c.1))
    b.write_string(" ")
    b.write_string(fmt(c.2))
    b.write_string(" RG\n")
  }
}

///|
fn pdf_paint(b : StringBuilder, fill : String, stroke : String) -> Unit {
  let has_fill = fill.to_lower() != "none" && fill.length() > 0
  let has_stroke = stroke.to_lower() != "none" && stroke.length() > 0
  if has_fill && has_stroke {
    b.write_string("B\n")
  } else if has_fill {
    b.write_string("f\n")
  } else if has_stroke {
    b.write_string("S\n")
  } else {
    b.write_string("n\n")
  }
}

///|
fn pdf_pt(
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  x : Double,
  y : Double,
) -> (Double, Double) {
  (x - bounds.0 + 24.0, page_h - (y - bounds.1 + 24.0))
}

///|
fn pdf_m(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  x : Double,
  y : Double,
) -> Unit {
  let p = pdf_pt(bounds, page_h, x, y)
  b.write_string(fmt(p.0))
  b.write_string(" ")
  b.write_string(fmt(p.1))
  b.write_string(" m\n")
}

///|
fn pdf_l(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  x : Double,
  y : Double,
) -> Unit {
  let p = pdf_pt(bounds, page_h, x, y)
  b.write_string(fmt(p.0))
  b.write_string(" ")
  b.write_string(fmt(p.1))
  b.write_string(" l\n")
}

///|
fn pdf_c(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  x3 : Double,
  y3 : Double,
) -> Unit {
  let p1 = pdf_pt(bounds, page_h, x1, y1)
  let p2 = pdf_pt(bounds, page_h, x2, y2)
  let p3 = pdf_pt(bounds, page_h, x3, y3)
  b.write_string(fmt(p1.0))
  b.write_string(" ")
  b.write_string(fmt(p1.1))
  b.write_string(" ")
  b.write_string(fmt(p2.0))
  b.write_string(" ")
  b.write_string(fmt(p2.1))
  b.write_string(" ")
  b.write_string(fmt(p3.0))
  b.write_string(" ")
  b.write_string(fmt(p3.1))
  b.write_string(" c\n")
}

///|
fn pdf_polygon(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  pts : Array[(Double, Double)],
) -> Unit {
  if pts.length() == 0 {
    return
  }
  pdf_m(b, bounds, page_h, pts[0].0, pts[0].1)
  for i = 1; i < pts.length(); i = i + 1 {
    pdf_l(b, bounds, page_h, pts[i].0, pts[i].1)
  }
  b.write_string("h\n")
}

///|
fn pdf_rect(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> Unit {
  pdf_polygon(b, bounds, page_h, [
    (x, y),
    (x + w, y),
    (x + w, y + h),
    (x, y + h),
  ])
}

///|
fn pdf_round_rect(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  r : Double,
) -> Unit {
  let r = mind(r, mind(w, h) * 0.5)
  let k = r * 0.5522847
  pdf_m(b, bounds, page_h, x + r, y)
  pdf_l(b, bounds, page_h, x + w - r, y)
  pdf_c(b, bounds, page_h, x + w - r + k, y, x + w, y + r - k, x + w, y + r)
  pdf_l(b, bounds, page_h, x + w, y + h - r)
  pdf_c(
    b,
    bounds,
    page_h,
    x + w,
    y + h - r + k,
    x + w - r + k,
    y + h,
    x + w - r,
    y + h,
  )
  pdf_l(b, bounds, page_h, x + r, y + h)
  pdf_c(b, bounds, page_h, x + r - k, y + h, x, y + h - r + k, x, y + h - r)
  pdf_l(b, bounds, page_h, x, y + r)
  pdf_c(b, bounds, page_h, x, y + r - k, x + r - k, y, x + r, y)
  b.write_string("h\n")
}

///|
fn pdf_ellipse(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  cx : Double,
  cy : Double,
  rx : Double,
  ry : Double,
) -> Unit {
  let k = 0.5522847
  pdf_m(b, bounds, page_h, cx + rx, cy)
  pdf_c(
    b,
    bounds,
    page_h,
    cx + rx,
    cy + ry * k,
    cx + rx * k,
    cy + ry,
    cx,
    cy + ry,
  )
  pdf_c(
    b,
    bounds,
    page_h,
    cx - rx * k,
    cy + ry,
    cx - rx,
    cy + ry * k,
    cx - rx,
    cy,
  )
  pdf_c(
    b,
    bounds,
    page_h,
    cx - rx,
    cy - ry * k,
    cx - rx * k,
    cy - ry,
    cx,
    cy - ry,
  )
  pdf_c(
    b,
    bounds,
    page_h,
    cx + rx * k,
    cy - ry,
    cx + rx,
    cy - ry * k,
    cx + rx,
    cy,
  )
  b.write_string("h\n")
}

///|
fn pdf_text(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  x : Double,
  y : Double,
  text : String,
  size : Double,
  color : String,
  centered : Bool,
) -> Unit {
  if text.length() == 0 {
    return
  }
  let w = text_width_approx(text, size)
  let tx = if centered { x - w * 0.5 } else { x }
  let p = pdf_pt(bounds, page_h, tx, y + size * 0.35)
  pdf_set_fill(b, color)
  b.write_string("BT\n/F2 ")
  b.write_string(fmt(size))
  b.write_string(" Tf\n1 0 0 1 ")
  b.write_string(fmt(p.0))
  b.write_string(" ")
  b.write_string(fmt(p.1))
  b.write_string(" Tm\n<")
  b.write_string(pdf_hex_text(text))
  b.write_string("> Tj\nET\n")
}

///|
fn pdf_draw_chart(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  s : Shape,
) -> Unit {
  pdf_set_fill(b, "#ffffff")
  pdf_set_stroke(b, "#eaeaea")
  b.write_string("1 w\n")
  pdf_rect(b, bounds, page_h, s.x, s.y, s.w, s.h)
  pdf_paint(b, "#ffffff", "#eaeaea")
  let maxv = chart_max(s)
  let baseline = s.y + s.h
  let plot_h = s.h * 0.92
  let labels = chart_labels(s)
  let names = chart_series_names(s)
  if names.length() > 0 {
    let nl = labels.length()
    let ns = names.length()
    if chart_type(s) == "line" {
      for ser = 0; ser < ns; ser = ser + 1 {
        let color = chart_color(ser)
        pdf_set_stroke(b, color)
        b.write_string("2 w\n")
        let mut first = true
        for i = 0; i < nl; i = i + 1 {
          let px = if nl == 1 {
            s.x
          } else {
            s.x + s.w * i.to_double() / (nl - 1).to_double()
          }
          let v = if ser * nl + i < s.data.length() {
            s.data[ser * nl + i]
          } else {
            0.0
          }
          let py = baseline - v / maxv * plot_h
          if first {
            pdf_m(b, bounds, page_h, px, py)
            first = false
          } else {
            pdf_l(b, bounds, page_h, px, py)
          }
        }
        b.write_string("S\n")
      }
    } else if nl > 0 {
      let slot = s.w / nl.to_double()
      let group = slot * 0.74
      let bw = maxd(group / ns.to_double(), 1.5)
      for i = 0; i < nl; i = i + 1 {
        for ser = 0; ser < ns; ser = ser + 1 {
          let v = if ser * nl + i < s.data.length() {
            s.data[ser * nl + i]
          } else {
            0.0
          }
          let bh = v / maxv * plot_h
          let bx = s.x +
            slot * i.to_double() +
            (slot - group) * 0.5 +
            bw * ser.to_double()
          let color = chart_color(ser)
          pdf_set_fill(b, color)
          pdf_set_stroke(b, color)
          pdf_rect(b, bounds, page_h, bx, baseline - bh, bw, bh)
          pdf_paint(b, color, "none")
        }
      }
    }
  } else if s.data.length() > 0 {
    if chart_type(s) == "line" {
      pdf_set_stroke(b, s.stroke)
      b.write_string("2 w\n")
      for i = 0; i < s.data.length(); i = i + 1 {
        let px = if s.data.length() == 1 {
          s.x
        } else {
          s.x + s.w * i.to_double() / (s.data.length() - 1).to_double()
        }
        let py = baseline - s.data[i] / maxv * plot_h
        if i == 0 {
          pdf_m(b, bounds, page_h, px, py)
        } else {
          pdf_l(b, bounds, page_h, px, py)
        }
      }
      b.write_string("S\n")
    } else {
      let slot = s.w / s.data.length().to_double()
      let bw = maxd(slot * 0.62, 2.0)
      pdf_set_fill(b, s.fill)
      for i = 0; i < s.data.length(); i = i + 1 {
        let bh = s.data[i] / maxv * plot_h
        let bx = s.x + slot * i.to_double() + (slot - bw) * 0.5
        pdf_rect(b, bounds, page_h, bx, baseline - bh, bw, bh)
        pdf_paint(b, s.fill, "none")
      }
    }
  }
}

///|
fn pdf_arrow(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  fx : Double,
  fy : Double,
  tx : Double,
  ty : Double,
  color : String,
) -> Unit {
  let dx = tx - fx
  let dy = ty - fy
  let len = sqrt_d(dx * dx + dy * dy)
  if len > 0.01 {
    let ux = dx / len
    let uy = dy / len
    let size = 9.0
    let bx = tx - ux * size
    let by = ty - uy * size
    let px = -uy * size * 0.45
    let py = ux * size * 0.45
    pdf_set_fill(b, color)
    pdf_polygon(b, bounds, page_h, [
      (tx, ty),
      (bx + px, by + py),
      (bx - px, by - py),
    ])
    pdf_paint(b, color, "none")
  }
}

///|
fn pdf_draw_shape_body(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  s : Shape,
  images : Array[PdfImage],
  shadings : Array[(String, String)],
) -> Unit {
  let stroke = if s.stroke.length() > 0 { s.stroke } else { "#d4d4d4" }
  let fill = if s.fill.length() > 0 { s.fill } else { "#ffffff" }
  b.write_string(fmt(shape_stroke_width(s)))
  b.write_string(" w\n")
  match s.kind {
    Chart => {
      pdf_draw_chart(b, bounds, page_h, s)
      return
    }
    Stroke => {
      pdf_set_stroke(b, stroke)
      b.write_string("2 w\n")
      let n = s.data.length()
      if n >= 4 {
        let mut i = 0
        let mut first = true
        while i + 1 < n {
          if first {
            pdf_m(b, bounds, page_h, s.data[i], s.data[i + 1])
            first = false
          } else {
            pdf_l(b, bounds, page_h, s.data[i], s.data[i + 1])
          }
          i = i + 2
        }
        b.write_string("S\n")
      }
      return
    }
    GanttAxis => {
      pdf_set_stroke(b, "#d4d4d4")
      b.write_string("1 w\n")
      pdf_m(b, bounds, page_h, s.x, s.y)
      pdf_l(b, bounds, page_h, s.x, s.y + s.h)
      b.write_string("S\n")
      pdf_text(
        b,
        bounds,
        page_h,
        s.x,
        s.y + s.h + 9.0,
        s.text,
        9.0,
        "#8f8f8f",
        true,
      )
      return
    }
    GanttBar => {
      pdf_set_fill(b, fill)
      pdf_set_stroke(b, stroke)
      pdf_round_rect(b, bounds, page_h, s.x, s.y, s.w, s.h, 4.0)
      pdf_paint(b, fill, stroke)
      return
    }
    Image => {
      match pdf_find_image(images, s.id) {
        Some(img) => {
          let p = pdf_pt(bounds, page_h, s.x, s.y + s.h)
          b.write_string("q\n")
          b.write_string(fmt(s.w))
          b.write_string(" 0 0 ")
          b.write_string(fmt(s.h))
          b.write_string(" ")
          b.write_string(fmt(p.0))
          b.write_string(" ")
          b.write_string(fmt(p.1))
          b.write_string(" cm\n/Im")
          b.write_string(img.index.to_string())
          b.write_string(" Do\nQ\n")
          return
        }
        None => ()
      }
      if pdf_draw_svg_data_uri(b, bounds, page_h, s, images, shadings) {
        return
      }
      pdf_set_fill(b, "#fafafa")
      pdf_set_stroke(b, "#d4d4d4")
      b.write_string("1 w\n")
      pdf_rect(b, bounds, page_h, s.x, s.y, s.w, s.h)
      pdf_paint(b, "#fafafa", "#d4d4d4")
      pdf_text(
        b,
        bounds,
        page_h,
        center_x(s),
        center_y(s),
        "image",
        10.0,
        "#8f8f8f",
        true,
      )
      return
    }
    Text => ()
    Round => {
      pdf_set_fill(b, fill)
      pdf_set_stroke(b, stroke)
      pdf_round_rect(b, bounds, page_h, s.x, s.y, s.w, s.h, 9.0)
      pdf_paint(b, fill, stroke)
    }
    Diamond => {
      pdf_set_fill(b, fill)
      pdf_set_stroke(b, stroke)
      pdf_polygon(b, bounds, page_h, [
        (center_x(s), s.y),
        (s.x + s.w, center_y(s)),
        (center_x(s), s.y + s.h),
        (s.x, center_y(s)),
      ])
      pdf_paint(b, fill, stroke)
    }
    Ellipse => {
      pdf_set_fill(b, fill)
      pdf_set_stroke(b, stroke)
      pdf_ellipse(
        b,
        bounds,
        page_h,
        center_x(s),
        center_y(s),
        s.w * 0.5,
        s.h * 0.5,
      )
      pdf_paint(b, fill, stroke)
    }
    Circle => {
      let r = mind(s.w, s.h) * 0.5
      pdf_set_fill(b, fill)
      pdf_set_stroke(b, stroke)
      pdf_ellipse(b, bounds, page_h, center_x(s), center_y(s), r, r)
      pdf_paint(b, fill, stroke)
    }
    Parallelogram => {
      let k = s.w * 0.18
      pdf_set_fill(b, fill)
      pdf_set_stroke(b, stroke)
      pdf_polygon(b, bounds, page_h, [
        (s.x + k, s.y),
        (s.x + s.w, s.y),
        (s.x + s.w - k, s.y + s.h),
        (s.x, s.y + s.h),
      ])
      pdf_paint(b, fill, stroke)
    }
    Hexagon => {
      let k = s.w * 0.18
      pdf_set_fill(b, fill)
      pdf_set_stroke(b, stroke)
      pdf_polygon(b, bounds, page_h, [
        (s.x + k, s.y),
        (s.x + s.w - k, s.y),
        (s.x + s.w, center_y(s)),
        (s.x + s.w - k, s.y + s.h),
        (s.x + k, s.y + s.h),
        (s.x, center_y(s)),
      ])
      pdf_paint(b, fill, stroke)
    }
    Triangle => {
      pdf_set_fill(b, fill)
      pdf_set_stroke(b, stroke)
      pdf_polygon(b, bounds, page_h, triangle_points(s))
      pdf_paint(b, fill, stroke)
    }
    Star => {
      pdf_set_fill(b, fill)
      pdf_set_stroke(b, stroke)
      pdf_polygon(b, bounds, page_h, star_points(s))
      pdf_paint(b, fill, stroke)
    }
    Cylinder => {
      let ry = mind(s.h * 0.16, s.w * 0.2)
      pdf_set_fill(b, fill)
      pdf_set_stroke(b, stroke)
      pdf_rect(b, bounds, page_h, s.x, s.y + ry, s.w, s.h - ry)
      pdf_paint(b, fill, stroke)
      pdf_ellipse(b, bounds, page_h, center_x(s), s.y + ry, s.w * 0.5, ry)
      pdf_paint(b, fill, stroke)
    }
    _ => {
      pdf_set_fill(b, fill)
      pdf_set_stroke(b, stroke)
      pdf_rect(b, bounds, page_h, s.x, s.y, s.w, s.h)
      pdf_paint(b, fill, stroke)
    }
  }
  if s.text.length() > 0 {
    let color = shape_text_color(s)
    pdf_text(
      b,
      bounds,
      page_h,
      center_x(s),
      center_y(s),
      s.text,
      12.0,
      color,
      true,
    )
  }
}

///|
/// Draw a shape, wrapping rotated shapes in a PDF rotation matrix so text and
/// geometry turn together (matching SVG/Canvas).
fn pdf_draw_shape(
  b : StringBuilder,
  bounds : (Double, Double, Double, Double),
  page_h : Double,
  s : Shape,
  images : Array[PdfImage],
  shadings : Array[(String, String)],
) -> Unit {
  let rotated = s.angle != 0.0 && s.angle == s.angle
  if rotated {
    let cp = pdf_pt(bounds, page_h, center_x(s), center_y(s))
    let rad = s.angle * 3.141592653589793 / 180.0
    let c = @math.cos(rad)
    let sn = @math.sin(rad)
    let e = cp.0 - c * cp.0 - sn * cp.1
    let f = cp.1 + sn * cp.0 - c * cp.1
    b.write_string("q\n")
    b.write_string(fmt(c))
    b.write_string(" ")
    b.write_string(fmt(0.0 - sn))
    b.write_string(" ")
    b.write_string(fmt(sn))
    b.write_string(" ")
    b.write_string(fmt(c))
    b.write_string(" ")
    b.write_string(fmt(e))
    b.write_string(" ")
    b.write_string(fmt(f))
    b.write_string(" cm\n")
  }
  pdf_draw_shape_body(b, bounds, page_h, s, images, shadings)
  if rotated {
    b.write_string("Q\n")
  }
}

///|
/// Export the whole scene as a single-page vector PDF.
pub fn scene_to_pdf(scene : Scene) -> String {
  let raw_bounds = scene_bounds(scene)
  let has_shapes = scene.shapes.length() > 0
  let bounds = if !has_shapes ||
    raw_bounds.2 - raw_bounds.0 < 1.0 ||
    raw_bounds.3 - raw_bounds.1 < 1.0 {
    (0.0, 0.0, 800.0, 600.0)
  } else {
    raw_bounds
  }
  let page_w = bounds.2 - bounds.0 + 48.0
  let page_h = bounds.3 - bounds.1 + 48.0
  let images : Array[PdfImage] = []
  let shadings : Array[(String, String)] = []
  for s in scene.shapes {
    match s.kind {
      Image =>
        match pdf_svg_from_data_uri(s.text) {
          Some(svg) =>
            for href in pdf_svg_image_refs(svg) {
              match pdf_extract_image(href, s.id, images.length(), href) {
                Some(img) => images.push(img)
                None => ()
              }
            }
          None =>
            match pdf_extract_image(s.text, s.id, images.length(), "") {
              Some(img) => images.push(img)
              None => ()
            }
        }
      _ => ()
    }
  }
  let mut next_obj_id : Int32 = 7
  for img in images {
    img.obj_id = next_obj_id
    next_obj_id = next_obj_id + 1
    if img.mask.length() > 0 {
      img.mask_obj_id = next_obj_id
      next_obj_id = next_obj_id + 1
    }
  }
  let stream = StringBuilder(capacity=2048)
  // Page background.
  pdf_set_fill(stream, "#ffffff")
  pdf_rect(
    stream,
    bounds,
    page_h,
    bounds.0 - 24.0,
    bounds.1 - 24.0,
    page_w,
    page_h,
  )
  pdf_paint(stream, "#ffffff", "none")
  // Edges first, then shapes, matching SVG/Canvas z-order.
  for e in scene.edges {
    let pts = route_edge(scene, e)
    if pts.length() >= 2 {
      let ec = edge_color(e)
      pdf_set_stroke(stream, ec)
      stream.write_string(fmt(edge_width(e)))
      stream.write_string(" w\n")
      if e.dashed {
        stream.write_string("[6 4] 0 d\n")
      } else {
        stream.write_string("[] 0 d\n")
      }
      if edge_routing(e) == "curve" {
        let last_pt = pts[pts.length() - 1]
        let (c1, c2) = edge_curve_controls(e, pts[0], last_pt)
        pdf_m(stream, bounds, page_h, pts[0].0, pts[0].1)
        pdf_c(
          stream,
          bounds,
          page_h,
          c1.0,
          c1.1,
          c2.0,
          c2.1,
          last_pt.0,
          last_pt.1,
        )
      } else {
        pdf_m(stream, bounds, page_h, pts[0].0, pts[0].1)
        for i = 1; i < pts.length(); i = i + 1 {
          pdf_l(stream, bounds, page_h, pts[i].0, pts[i].1)
        }
      }
      stream.write_string("S\n")
      let last = pts[pts.length() - 1]
      let prev = pts[pts.length() - 2]
      if e.arrow_end {
        pdf_arrow(stream, bounds, page_h, prev.0, prev.1, last.0, last.1, ec)
      }
      if e.arrow_start {
        pdf_arrow(
          stream,
          bounds,
          page_h,
          pts[1].0,
          pts[1].1,
          pts[0].0,
          pts[0].1,
          ec,
        )
      }
      stream.write_string("[] 0 d\n")
      if e.label.length() > 0 {
        let (mx, my) = if e.via.length() > 0 ||
          edge_routing(e) != "orthogonal" ||
          pts.length() < 3 {
          path_midpoint(pts)
        } else {
          let mid = pts[1]
          let mid2 = pts[2]
          ((mid.0 + mid2.0) * 0.5, (mid.1 + mid2.1) * 0.5)
        }
        pdf_text(stream, bounds, page_h, mx, my, e.label, 9.0, "#475569", true)
      }
    }
  }
  for s in scene.shapes {
    pdf_draw_shape(stream, bounds, page_h, s, images, shadings)
  }
  let content = stream.to_string()
  let content_compressed = @zlib.compress(@utf8.encode(content))
  let content_encoded = pdf_ascii85(pdf_ints_from_bytes(content_compressed))
  let out = StringBuilder(capacity=content.length() / 2 + 1024)
  out.write_string("%PDF-1.4\n")
  let offsets : Array[Int32] = []
  let add_obj = (num : Int32, body : String) => {
    offsets.push(out.to_string().length())
    out.write_string(num.to_string())
    out.write_string(" 0 obj\n")
    out.write_string(body)
    out.write_string("\nendobj\n")
  }
  let media = "[" +
    fmt(0.0) +
    " " +
    fmt(0.0) +
    " " +
    fmt(page_w) +
    " " +
    fmt(page_h) +
    "]"
  add_obj(1, "<< /Type /Catalog /Pages 2 0 R >>")
  add_obj(2, "<< /Type /Pages /Kids [3 0 R] /Count 1 >>")
  let shading_base = next_obj_id
  next_obj_id = next_obj_id + shadings.length()
  let xobj_b = StringBuilder(capacity=64)
  if images.length() > 0 {
    xobj_b.write_string(" /XObject <<")
    for img in images {
      xobj_b.write_string(" /Im")
      xobj_b.write_string(img.index.to_string())
      xobj_b.write_string(" ")
      xobj_b.write_string(img.obj_id.to_string())
      xobj_b.write_string(" 0 R")
    }
    xobj_b.write_string(" >>")
  }
  let shading_b = StringBuilder(capacity=64)
  if shadings.length() > 0 {
    shading_b.write_string(" /Shading <<")
    for i = 0; i < shadings.length(); i = i + 1 {
      shading_b.write_string(" /Sh")
      shading_b.write_string(i.to_string())
      shading_b.write_string(" ")
      shading_b.write_string((shading_base + i).to_string())
      shading_b.write_string(" 0 R")
    }
    shading_b.write_string(" >>")
  }
  let resources = "<< /Font << /F2 4 0 R >>" +
    xobj_b.to_string() +
    shading_b.to_string() +
    " >>"
  add_obj(
    3,
    "<< /Type /Page /Parent 2 0 R /MediaBox " +
    media +
    " /Resources " +
    resources +
    " /Contents 5 0 R >>",
  )
  add_obj(
    4, "<< /Type /Font /Subtype /Type0 /BaseFont /STSong-Light /Encoding /UniGB-UCS2-H /DescendantFonts [6 0 R] >>",
  )
  add_obj(
    5,
    "<< /Filter [/ASCII85Decode /FlateDecode] /Length " +
    content_encoded.length().to_string() +
    " >>\nstream\n" +
    content_encoded +
    "\nendstream",
  )
  add_obj(
    6, "<< /Type /Font /Subtype /CIDFontType0 /BaseFont /STSong-Light /CIDSystemInfo << /Registry (Adobe) /Ordering (GB1) /Supplement 2 >> >>",
  )
  for img in images {
    add_obj(img.obj_id, pdf_image_object(img))
    if img.mask.length() > 0 {
      add_obj(img.mask_obj_id, pdf_image_mask_object(img))
    }
  }
  for i = 0; i < shadings.length(); i = i + 1 {
    add_obj(shading_base + i, shadings[i].1)
  }
  let obj_count : Int32 = next_obj_id - 1
  let xref_pos = out.to_string().length()
  out.write_string("xref\n0 ")
  out.write_string((obj_count + 1).to_string())
  out.write_string("\n")
  out.write_string("0000000000 65535 f \n")
  for off in offsets {
    let s = off.to_string()
    let pad = if s.length() < 10 { 10 - s.length() } else { 0 }
    for i = 0; i < pad; i = i + 1 {
      out.write_string("0")
    }
    out.write_string(s)
    out.write_string(" 00000 n \n")
  }
  out.write_string("trailer\n<< /Size ")
  out.write_string((obj_count + 1).to_string())
  out.write_string(" /Root 1 0 R >>\nstartxref\n")
  out.write_string(xref_pos.to_string())
  out.write_string("\n%%EOF\n")
  out.to_string()
}

// ---------------------------------------------------------------------------
// Embedded images (JPEG via DCTDecode, PNG RGB/gray via FlateDecode predictor)
// ---------------------------------------------------------------------------

///|
priv struct PdfImage {
  shape_id : Int32
  key : String
  index : Int32
  width : Int32
  height : Int32
  colors : Int32
  is_jpeg : Bool
  data : Array[Int32]
  mask : Array[Int32]
  mut obj_id : Int32
  mut mask_obj_id : Int32
}

///|
fn pdf_find_image(images : Array[PdfImage], shape_id : Int32) -> PdfImage? {
  for img in images {
    if img.shape_id == shape_id && img.key.length() == 0 {
      return Some(img)
    }
  }
  None
}

///|
fn pdf_find_svg_image(
  images : Array[PdfImage],
  shape_id : Int32,
  key : String,
) -> PdfImage? {
  for img in images {
    if img.shape_id == shape_id && img.key == key {
      return Some(img)
    }
  }
  None
}

///|
fn pdf_b64_val(c : Char) -> Int32 {
  let v = c.to_int()
  if v >= 'A'.to_int() && v <= 'Z'.to_int() {
    v - 'A'.to_int()
  } else if v >= 'a'.to_int() && v <= 'z'.to_int() {
    v - 'a'.to_int() + 26
  } else if v >= '0'.to_int() && v <= '9'.to_int() {
    v - '0'.to_int() + 52
  } else if c == '+' {
    62
  } else if c == '/' {
    63
  } else {
    -1
  }
}

///|
fn pdf_base64_decode(s : String) -> Array[Int32] {
  let out : Array[Int32] = []
  let mut buf = 0
  let mut bits = 0
  for c in s.to_array() {
    if c == '=' {
      continue
    }
    let v = pdf_b64_val(c)
    if v < 0 {
      continue
    }
    buf = buf * 64 + v
    bits = bits + 6
    while bits >= 8 {
      bits = bits - 8
      let mut div = 1
      for i = 0; i < bits; i = i + 1 {
        div = div * 2
      }
      out.push(buf / div)
      buf = buf % div
    }
  }
  out
}

///|
fn pdf_a85_char(d : Int32) -> Char? {
  let table = "!\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuv"
  table.get_char(d)
}

///|
fn pdf_ascii85(data : Array[Int32]) -> String {
  let b = StringBuilder(capacity=data.length() + data.length() / 4 + 8)
  let n = data.length()
  let mut i = 0
  while i < n {
    let remain = n - i
    let count = if remain >= 4 { 4 } else { remain }
    let mut v = 0.0
    for k = 0; k < 4; k = k + 1 {
      let byte = if k < count { data[i + k].to_double() } else { 0.0 }
      v = v * 256.0 + byte
    }
    let mut rem = v
    let divs = [52200625.0, 614125.0, 7225.0, 85.0, 1.0]
    let digits : Array[Int32] = []
    for d in divs {
      let q = (rem / d).floor().to_int()
      digits.push(q)
      rem = rem - q.to_double() * d
    }
    let out_len = if count == 4 { 5 } else { count + 1 }
    for k = 0; k < out_len; k = k + 1 {
      match pdf_a85_char(digits[k]) {
        Some(c) => b.write_char(c)
        None => ()
      }
    }
    i = i + 4
  }
  b.write_string("~>")
  b.to_string()
}

///|
fn pdf_jpeg_info(data : Array[Int32]) -> (Int32, Int32, Int32)? {
  let n = data.length()
  if n < 4 || data[0] != 0xFF || data[1] != 0xD8 {
    return None
  }
  let mut i = 2
  while i + 1 < n {
    if data[i] != 0xFF {
      i = i + 1
      continue
    }
    while i < n && data[i] == 0xFF {
      i = i + 1
    }
    if i >= n {
      break
    }
    let marker = data[i]
    i = i + 1
    if marker == 0xD8 || marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7) {
      continue
    }
    if marker == 0xD9 || marker == 0xDA {
      break
    }
    if i + 1 >= n {
      break
    }
    let seg_len = data[i] * 256 + data[i + 1]
    if seg_len < 2 {
      break
    }
    let is_sof = (marker >= 0xC0 && marker <= 0xC3) ||
      (marker >= 0xC5 && marker <= 0xC7) ||
      (marker >= 0xC9 && marker <= 0xCB) ||
      (marker >= 0xCD && marker <= 0xCF)
    if is_sof {
      if i + 7 < n {
        let h = data[i + 3] * 256 + data[i + 4]
        let w = data[i + 5] * 256 + data[i + 6]
        let comps = data[i + 7]
        if w > 0 && h > 0 && (comps == 1 || comps == 3) {
          return Some((w, h, comps))
        }
      }
      return None
    }
    i = i + seg_len
  }
  None
}

///|
fn pdf_png_tag_is(data : Array[Int32], pos : Int32, tag : String) -> Bool {
  let cs = tag.to_array()
  if pos + cs.length() > data.length() {
    return false
  }
  for k = 0; k < cs.length(); k = k + 1 {
    if data[pos + k] != cs[k].to_int() {
      return false
    }
  }
  true
}

///|
fn pdf_extract_image(
  s : String,
  shape_id : Int32,
  index : Int32,
  key : String,
) -> PdfImage? {
  let marker_pos = match s.find(";base64,") {
    Some(p) => p
    None => return None
  }
  let header = s[:marker_pos].to_lower()
  let payload = s[marker_pos + 8:].trim().to_owned()
  let bytes = pdf_base64_decode(payload)
  if header == "data:image/jpeg" || header == "data:image/jpg" {
    match pdf_jpeg_info(bytes) {
      Some((w, h, comps)) =>
        Some(PdfImage::{
          shape_id,
          key,
          index,
          width: w,
          height: h,
          colors: comps,
          is_jpeg: true,
          data: bytes,
          mask: [],
          obj_id: 0,
          mask_obj_id: 0,
        })
      None => None
    }
  } else if header == "data:image/png" {
    match pdf_png_decode(bytes) {
      Some((w, h, cols, pixels, mask)) =>
        Some(PdfImage::{
          shape_id,
          key,
          index,
          width: w,
          height: h,
          colors: cols,
          is_jpeg: false,
          data: pixels,
          mask,
          obj_id: 0,
          mask_obj_id: 0,
        })
      None => None
    }
  } else {
    None
  }
}

///|
fn pdf_image_object(img : PdfImage) -> String {
  let b = StringBuilder(capacity=256)
  b.write_string("<< /Type /XObject /Subtype /Image /Width ")
  b.write_string(img.width.to_string())
  b.write_string(" /Height ")
  b.write_string(img.height.to_string())
  b.write_string(" /ColorSpace ")
  if img.colors == 1 {
    b.write_string("/DeviceGray")
  } else if img.colors == 3 {
    b.write_string("/DeviceRGB")
  } else {
    b.write_string("/DeviceCMYK")
  }
  b.write_string(" /BitsPerComponent 8")
  let encoded = if img.is_jpeg {
    b.write_string(" /Filter [/ASCII85Decode /DCTDecode]")
    pdf_ascii85(img.data)
  } else {
    b.write_string(" /Filter [/ASCII85Decode /FlateDecode]")
    let comp = @zlib.compress(pdf_bytes_of_ints(img.data))
    pdf_ascii85(pdf_ints_from_bytes(comp))
  }
  if img.mask.length() > 0 {
    b.write_string(" /SMask ")
    b.write_string(img.mask_obj_id.to_string())
    b.write_string(" 0 R")
  }
  b.write_string(" /Length ")
  b.write_string(encoded.length().to_string())
  b.write_string(" >>\nstream\n")
  b.write_string(encoded)
  b.write_string("\nendstream")
  b.to_string()
}

///|
fn pdf_image_mask_object(img : PdfImage) -> String {
  let comp = @zlib.compress(pdf_bytes_of_ints(img.mask))
  let encoded = pdf_ascii85(pdf_ints_from_bytes(comp))
  let b = StringBuilder(capacity=encoded.length() + 160)
  b.write_string("<< /Type /XObject /Subtype /Image /Width ")
  b.write_string(img.width.to_string())
  b.write_string(" /Height ")
  b.write_string(img.height.to_string())
  b.write_string(
    " /ColorSpace /DeviceGray /BitsPerComponent 8 /Filter [/ASCII85Decode /FlateDecode] /Length ",
  )
  b.write_string(encoded.length().to_string())
  b.write_string(" >>\nstream\n")
  b.write_string(encoded)
  b.write_string("\nendstream")
  b.to_string()
}

///|
fn pdf_ints_from_bytes(bytes : Bytes) -> Array[Int32] {
  let out : Array[Int32] = []
  for b in bytes.to_array() {
    out.push(b.to_int())
  }
  out
}

///|
fn pdf_bytes_of_ints(data : Array[Int32]) -> Bytes {
  let arr : Array[Byte] = []
  for v in data {
    arr.push(v.to_byte())
  }
  Bytes::from_array(arr)
}

///|
priv struct PngChunks {
  width : Int32
  height : Int32
  bit_depth : Int32
  color_type : Int32
  interlace : Int32
  palette : Array[Int32]
  trns : Array[Int32]
  idat : Array[Int32]
}

///|
fn pdf_png_parse(data : Array[Int32]) -> PngChunks? {
  let n = data.length()
  if n < 33 ||
    data[0] != 0x89 ||
    data[1] != 0x50 ||
    data[2] != 0x4E ||
    data[3] != 0x47 ||
    data[4] != 0x0D ||
    data[5] != 0x0A ||
    data[6] != 0x1A ||
    data[7] != 0x0A {
    return None
  }
  let mut i = 8
  let mut w : Int32 = 0
  let mut h : Int32 = 0
  let mut bit_depth : Int32 = 0
  let mut color_type : Int32 = 0
  let mut interlace : Int32 = 0
  let mut has_ihdr = false
  let palette : Array[Int32] = []
  let trns : Array[Int32] = []
  let idat : Array[Int32] = []
  while i + 8 <= n {
    let len = (data[i].to_double() * 16777216.0 +
    data[i + 1].to_double() * 65536.0 +
    data[i + 2].to_double() * 256.0 +
    data[i + 3].to_double()).to_int()
    let tag_pos = i + 4
    if len < 0 || tag_pos + len + 4 > n {
      break
    }
    if pdf_png_tag_is(data, tag_pos, "IHDR") && len >= 13 {
      let mut wd = 0.0
      let mut hd = 0.0
      for k = 0; k < 4; k = k + 1 {
        wd = wd * 256.0 + data[tag_pos + 4 + k].to_double()
        hd = hd * 256.0 + data[tag_pos + 8 + k].to_double()
      }
      w = wd.to_int()
      h = hd.to_int()
      bit_depth = data[tag_pos + 12]
      color_type = data[tag_pos + 13]
      interlace = data[tag_pos + 16]
      has_ihdr = true
    } else if pdf_png_tag_is(data, tag_pos, "PLTE") {
      for k = 0; k < len; k = k + 1 {
        palette.push(data[tag_pos + 4 + k])
      }
    } else if pdf_png_tag_is(data, tag_pos, "tRNS") {
      for k = 0; k < len; k = k + 1 {
        trns.push(data[tag_pos + 4 + k])
      }
    } else if pdf_png_tag_is(data, tag_pos, "IDAT") {
      for k = 0; k < len; k = k + 1 {
        idat.push(data[tag_pos + 4 + k])
      }
    } else if pdf_png_tag_is(data, tag_pos, "IEND") {
      break
    }
    i = tag_pos + 4 + len + 4
  }
  if !has_ihdr || w <= 0 || h <= 0 || idat.length() == 0 {
    return None
  }
  Some(PngChunks::{
    width: w,
    height: h,
    bit_depth,
    color_type,
    interlace,
    palette,
    trns,
    idat,
  })
}

///|
fn pdf_pow2(n : Int32) -> Int32 {
  let mut r : Int32 = 1
  let mut i : Int32 = 0
  while i < n {
    r = r * 2
    i = i + 1
  }
  r
}

///|
fn pdf_paeth(a : Int32, b : Int32, c : Int32) -> Int32 {
  let p = a + b - c
  let pa = if p >= a { p - a } else { a - p }
  let pb = if p >= b { p - b } else { b - p }
  let pc = if p >= c { p - c } else { c - p }
  if pa <= pb && pa <= pc {
    a
  } else if pb <= pc {
    b
  } else {
    c
  }
}

///|
fn pdf_png_unfilter(
  raw : Array[Int32],
  offset : Int32,
  row_bytes : Int32,
  height : Int32,
  bpp : Int32,
) -> (Array[Int32], Int32)? {
  let stride = row_bytes + 1
  if height < 0 || offset < 0 || offset + stride * height > raw.length() {
    return None
  }
  let pixels : Array[Int32] = []
  let mut row = 0
  while row < height {
    let base = offset + row * stride
    let filter = raw[base]
    let src = base + 1
    let prev = (row - 1) * row_bytes
    let dst = row * row_bytes
    let mut x = 0
    while x < row_bytes {
      let byte = raw[src + x]
      let a = if x >= bpp { pixels[dst + x - bpp] } else { 0 }
      let b = if row > 0 { pixels[prev + x] } else { 0 }
      let cc = if row > 0 && x >= bpp { pixels[prev + x - bpp] } else { 0 }
      let v = if filter == 0 {
        byte
      } else if filter == 1 {
        (byte + a) % 256
      } else if filter == 2 {
        (byte + b) % 256
      } else if filter == 3 {
        (byte + (a + b) / 2) % 256
      } else if filter == 4 {
        (byte + pdf_paeth(a, b, cc)) % 256
      } else {
        return None
      }
      pixels.push(v)
      x = x + 1
    }
    row = row + 1
  }
  Some((pixels, offset + stride * height))
}

///|
fn pdf_png_sample(
  pixels : Array[Int32],
  row_start : Int32,
  col : Int32,
  sample : Int32,
  bd : Int32,
  samples : Int32,
) -> Int32 {
  if bd == 8 {
    pixels[row_start + col * samples + sample]
  } else if bd == 16 {
    pixels[row_start + (col * samples + sample) * 2]
  } else {
    let bit = col * bd
    let byte = pixels[row_start + bit / 8]
    let shift = 8 - bd - bit % 8
    byte / pdf_pow2(shift) % pdf_pow2(bd)
  }
}

///|
fn pdf_png_store(
  rgb : Array[Int32],
  alpha : Array[Int32],
  dst : Int32,
  c : PngChunks,
  ct : Int32,
  bd : Int32,
  samples : Int32,
  pixels : Array[Int32],
  row_start : Int32,
  col : Int32,
) -> Unit {
  let rgb_i = dst * (if ct == 0 || ct == 4 { 1 } else { 3 })
  if ct == 0 {
    let raw = pdf_png_sample(pixels, row_start, col, 0, bd, samples)
    rgb[rgb_i] = if bd == 8 || bd == 16 {
      raw
    } else {
      raw * 255 / (pdf_pow2(bd) - 1)
    }
  } else if ct == 2 {
    rgb[rgb_i] = pdf_png_sample(pixels, row_start, col, 0, bd, samples)
    rgb[rgb_i + 1] = pdf_png_sample(pixels, row_start, col, 1, bd, samples)
    rgb[rgb_i + 2] = pdf_png_sample(pixels, row_start, col, 2, bd, samples)
  } else if ct == 3 {
    let idx = pdf_png_sample(pixels, row_start, col, 0, bd, samples)
    let po = idx * 3
    if po >= 0 && po + 2 < c.palette.length() {
      rgb[rgb_i] = c.palette[po]
      rgb[rgb_i + 1] = c.palette[po + 1]
      rgb[rgb_i + 2] = c.palette[po + 2]
    } else {
      rgb[rgb_i] = 0
      rgb[rgb_i + 1] = 0
      rgb[rgb_i + 2] = 0
    }
    if c.trns.length() > 0 {
      alpha[dst] = if idx >= 0 && idx < c.trns.length() {
        c.trns[idx]
      } else {
        255
      }
    }
  } else if ct == 4 {
    rgb[rgb_i] = pdf_png_sample(pixels, row_start, col, 0, bd, samples)
    alpha[dst] = pdf_png_sample(pixels, row_start, col, 1, bd, samples)
  } else {
    rgb[rgb_i] = pdf_png_sample(pixels, row_start, col, 0, bd, samples)
    rgb[rgb_i + 1] = pdf_png_sample(pixels, row_start, col, 1, bd, samples)
    rgb[rgb_i + 2] = pdf_png_sample(pixels, row_start, col, 2, bd, samples)
    alpha[dst] = pdf_png_sample(pixels, row_start, col, 3, bd, samples)
  }
}

///|
/// Decode a PNG data URI payload into 8-bit gray/RGB samples plus an optional
/// alpha mask. Supports non-interlaced and Adam7-interlaced PNGs with color
/// types 0/2/3/4/6 (8-bit and common sub-byte palettes/grayscale; 16-bit
/// reduced to the high byte).
fn pdf_png_decode(
  data : Array[Int32],
) -> (Int32, Int32, Int32, Array[Int32], Array[Int32])? {
  let c = match pdf_png_parse(data) {
    Some(c) => c
    None => return None
  }
  let ct = c.color_type
  let bd = c.bit_depth
  let ok_combo = match ct {
    0 => bd == 1 || bd == 2 || bd == 4 || bd == 8 || bd == 16
    2 => bd == 8 || bd == 16
    3 => bd == 1 || bd == 2 || bd == 4 || bd == 8
    4 => bd == 8 || bd == 16
    6 => bd == 8 || bd == 16
    _ => false
  }
  if !ok_combo || (c.interlace != 0 && c.interlace != 1) {
    return None
  }
  let samples : Int32 = if ct == 0 || ct == 3 {
    1
  } else if ct == 4 {
    2
  } else if ct == 2 {
    3
  } else {
    4
  }
  let bits_per_pixel = samples * bd
  let bpp = (bits_per_pixel + 7) / 8
  let xs : Array[Int32] = if c.interlace == 1 {
    [0, 4, 0, 2, 0, 1, 0]
  } else {
    [0]
  }
  let ys : Array[Int32] = if c.interlace == 1 {
    [0, 0, 4, 0, 2, 0, 1]
  } else {
    [0]
  }
  let xst : Array[Int32] = if c.interlace == 1 {
    [8, 8, 4, 4, 2, 2, 1]
  } else {
    [1]
  }
  let yst : Array[Int32] = if c.interlace == 1 {
    [8, 8, 8, 4, 4, 2, 2]
  } else {
    [1]
  }
  let npasses = xs.length()
  let mut expected : Int32 = 0
  for p = 0; p < npasses; p = p + 1 {
    let pw = if c.width > xs[p] {
      (c.width - xs[p] + xst[p] - 1) / xst[p]
    } else {
      0
    }
    let ph = if c.height > ys[p] {
      (c.height - ys[p] + yst[p] - 1) / yst[p]
    } else {
      0
    }
    if pw > 0 && ph > 0 {
      let row_bytes = (pw * bits_per_pixel + 7) / 8
      expected = expected + (row_bytes + 1) * ph
    }
  }
  if expected <= 0 {
    return None
  }
  let inflated = @zlib.decompress(
    pdf_bytes_of_ints(c.idat),
    max_output_bytes=expected + 1024,
  ) catch {
    _ => return None
  }
  if inflated.length() < expected {
    return None
  }
  let raw = pdf_ints_from_bytes(inflated)
  let count = c.width * c.height
  let out_comp : Int32 = if ct == 0 || ct == 4 { 1 } else { 3 }
  let rgb : Array[Int32] = []
  for i = 0; i < count * out_comp; i = i + 1 {
    rgb.push(0)
  }
  let alpha : Array[Int32] = []
  let need_alpha = (ct == 3 && c.trns.length() > 0) || ct == 4 || ct == 6
  if need_alpha {
    for i = 0; i < count; i = i + 1 {
      alpha.push(0)
    }
  }
  let mut off : Int32 = 0
  for p = 0; p < npasses; p = p + 1 {
    let pw = if c.width > xs[p] {
      (c.width - xs[p] + xst[p] - 1) / xst[p]
    } else {
      0
    }
    let ph = if c.height > ys[p] {
      (c.height - ys[p] + yst[p] - 1) / yst[p]
    } else {
      0
    }
    if pw <= 0 || ph <= 0 {
      continue
    }
    let row_bytes = (pw * bits_per_pixel + 7) / 8
    let unf = match pdf_png_unfilter(raw, off, row_bytes, ph, bpp) {
      Some(u) => u
      None => return None
    }
    let pixels = unf.0
    off = unf.1
    let mut row = 0
    while row < ph {
      let row_start = row * row_bytes
      let mut col = 0
      while col < pw {
        let dst = (ys[p] + row * yst[p]) * c.width + (xs[p] + col * xst[p])
        pdf_png_store(
          rgb, alpha, dst, c, ct, bd, samples, pixels, row_start, col,
        )
        col = col + 1
      }
      row = row + 1
    }
  }
  let mut has_alpha = need_alpha
  if has_alpha {
    let mut all_opaque = true
    for a in alpha {
      if a != 255 {
        all_opaque = false
      }
    }
    if all_opaque {
      has_alpha = false
    }
  }
  let colors : Int32 = if ct == 0 || ct == 4 { 1 } else { 3 }
  Some((c.width, c.height, colors, rgb, if has_alpha { alpha } else { [] }))
}
