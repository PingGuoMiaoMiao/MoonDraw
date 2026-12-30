///|
/// Escape `&`, `<`, `>` and the double quote for XML text and attributes.
pub fn xml_escape(s : String) -> String {
  s
  .replace_all(old="&", new="&amp;")
  .replace_all(old="<", new="&lt;")
  .replace_all(old=">", new="&gt;")
  .replace_all(old="\"", new="&quot;")
}

///|
/// Format a Double as an SVG coordinate string.
pub fn fmt(d : Double) -> String {
  d.to_string()
}

///|
/// Rough text width: 0.58 em per character (the kernel has no font metrics).
pub fn text_width_approx(s : String, size : Double) -> Double {
  size * 0.58 * s.length().to_double()
}

///|
/// Draw an SVG triangular arrow head whose tip is `(tx, ty)`.
fn svg_arrow(
  b : StringBuilder,
  fx : Double,
  fy : Double,
  tx : Double,
  ty : Double,
  color : String,
) -> Unit {
  let dx = tx - fx
  let dy = ty - fy
  let len = sqrt_d(dx * dx + dy * dy)
  if len <= 0.01 {
    return
  }
  let ux = dx / len
  let uy = dy / len
  let size = 9.0
  let bx = tx - ux * size
  let by = ty - uy * size
  let px = -uy * size * 0.45
  let py = ux * size * 0.45
  b.write_string("<polygon fill=\"")
  b.write_string(color)
  b.write_string("\" points=\"")
  b.write_string(fmt(tx))
  b.write_string(",")
  b.write_string(fmt(ty))
  b.write_string(" ")
  b.write_string(fmt(bx + px))
  b.write_string(",")
  b.write_string(fmt(by + py))
  b.write_string(" ")
  b.write_string(fmt(bx - px))
  b.write_string(",")
  b.write_string(fmt(by - py))
  b.write_string("\"/>")
}

///| Render the document as SVG, cropped to `box` (world coordinates) with the

///|
/// given padding.
pub fn scene_to_svg_in(
  scene : Scene,
  box : (Double, Double, Double, Double),
  pad : Double,
) -> String {
  let min_x = box.0 - pad
  let min_y = box.1 - pad
  let max_x = box.2 + pad
  let max_y = box.3 + pad
  let vw = maxd(max_x - min_x, 1.0)
  let vh = maxd(max_y - min_y, 1.0)
  let b = StringBuilder(capacity=4096)
  b.write_string("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"")
  b.write_string(vw.to_int().to_string())
  b.write_string("\" height=\"")
  b.write_string(vh.to_int().to_string())
  b.write_string("\" viewBox=\"")
  b.write_string(fmt(min_x))
  b.write_string(" ")
  b.write_string(fmt(min_y))
  b.write_string(" ")
  b.write_string(fmt(vw))
  b.write_string(" ")
  b.write_string(fmt(vh))
  b.write_string("\">")
  b.write_string("<rect x=\"")
  b.write_string(fmt(min_x))
  b.write_string("\" y=\"")
  b.write_string(fmt(min_y))
  b.write_string("\" width=\"")
  b.write_string(fmt(vw))
  b.write_string("\" height=\"")
  b.write_string(fmt(vh))
  b.write_string("\" fill=\"#ffffff\"/>")
  for e in scene.edges {
    let pts = route_edge(scene, e)
    if pts.length() >= 2 {
      let ec = edge_color(e)
      if edge_routing(e) == "curve" {
        let last_pt = pts[pts.length() - 1]
        let (c1, c2) = edge_curve_controls(e, pts[0], last_pt)
        b.write_string("<path fill=\"none\" stroke=\"")
        b.write_string(ec)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(edge_width(e)))
        b.write_string("\"")
        if e.dashed {
          b.write_string(" stroke-dasharray=\"6 4\"")
        }
        b.write_string(" d=\"M ")
        b.write_string(fmt(pts[0].0))
        b.write_string(" ")
        b.write_string(fmt(pts[0].1))
        b.write_string(" C ")
        b.write_string(fmt(c1.0))
        b.write_string(" ")
        b.write_string(fmt(c1.1))
        b.write_string(" ")
        b.write_string(fmt(c2.0))
        b.write_string(" ")
        b.write_string(fmt(c2.1))
        b.write_string(" ")
        b.write_string(fmt(last_pt.0))
        b.write_string(" ")
        b.write_string(fmt(last_pt.1))
        b.write_string("\"/>")
      } else {
        b.write_string("<polyline fill=\"none\" stroke=\"")
        b.write_string(ec)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(edge_width(e)))
        b.write_string("\"")
        if e.dashed {
          b.write_string(" stroke-dasharray=\"6 4\"")
        }
        b.write_string(" points=\"")
        for p in pts {
          b.write_string(fmt(p.0))
          b.write_string(",")
          b.write_string(fmt(p.1))
          b.write_string(" ")
        }
        b.write_string("\"/>")
      }
      let last = pts[pts.length() - 1]
      let prev = pts[pts.length() - 2]
      if e.arrow_end {
        svg_arrow(b, prev.0, prev.1, last.0, last.1, ec)
      }
      if e.arrow_start {
        svg_arrow(b, pts[1].0, pts[1].1, pts[0].0, pts[0].1, ec)
      }
      if e.label.length() > 0 {
        let (lx, ly) = if e.via.length() > 0 ||
          edge_routing(e) != "orthogonal" ||
          pts.length() < 3 {
          path_midpoint(pts)
        } else {
          let mid = pts[1]
          let mid2 = pts[2]
          ((mid.0 + mid2.0) * 0.5, (mid.1 + mid2.1) * 0.5)
        }
        let tw = text_width_approx(e.label, 12.0) + 14.0
        b.write_string("<rect x=\"")
        b.write_string(fmt(lx - tw * 0.5))
        b.write_string("\" y=\"")
        b.write_string(fmt(ly - 10.0))
        b.write_string("\" width=\"")
        b.write_string(fmt(tw))
        b.write_string("\" height=\"20\" rx=\"6\" fill=\"#ffffff\"/>")
        b.write_string("<text x=\"")
        b.write_string(fmt(lx))
        b.write_string("\" y=\"")
        b.write_string(fmt(ly))
        b.write_string(
          "\" text-anchor=\"middle\" dominant-baseline=\"central\" font-family=\"sans-serif\" font-size=\"12\" fill=\"#475569\">",
        )
        b.write_string(xml_escape(e.label))
        b.write_string("</text>")
      }
    }
  }
  for s in scene.shapes {
    if s.angle != 0.0 && s.angle == s.angle {
      b.write_string("<g transform=\"rotate(")
      b.write_string(fmt(s.angle))
      b.write_string(" ")
      b.write_string(fmt(center_x(s)))
      b.write_string(" ")
      b.write_string(fmt(center_y(s)))
      b.write_string(")\">")
    }
    match s.kind {
      Round => {
        b.write_string("<rect x=\"")
        b.write_string(fmt(s.x))
        b.write_string("\" y=\"")
        b.write_string(fmt(s.y))
        b.write_string("\" width=\"")
        b.write_string(fmt(s.w))
        b.write_string("\" height=\"")
        b.write_string(fmt(s.h))
        b.write_string("\" rx=\"9\" fill=\"")
        b.write_string(s.fill)
        b.write_string("\" stroke=\"")
        b.write_string(s.stroke)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(shape_stroke_width(s)))
        b.write_string("\"/>")
      }
      Diamond => {
        let cx = center_x(s)
        let cy = center_y(s)
        b.write_string("<polygon points=\"")
        b.write_string(fmt(cx))
        b.write_string(",")
        b.write_string(fmt(s.y))
        b.write_string(" ")
        b.write_string(fmt(s.x + s.w))
        b.write_string(",")
        b.write_string(fmt(cy))
        b.write_string(" ")
        b.write_string(fmt(cx))
        b.write_string(",")
        b.write_string(fmt(s.y + s.h))
        b.write_string(" ")
        b.write_string(fmt(s.x))
        b.write_string(",")
        b.write_string(fmt(cy))
        b.write_string("\" fill=\"")
        b.write_string(s.fill)
        b.write_string("\" stroke=\"")
        b.write_string(s.stroke)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(shape_stroke_width(s)))
        b.write_string("\"/>")
      }
      Ellipse => {
        b.write_string("<ellipse cx=\"")
        b.write_string(fmt(center_x(s)))
        b.write_string("\" cy=\"")
        b.write_string(fmt(center_y(s)))
        b.write_string("\" rx=\"")
        b.write_string(fmt(s.w * 0.5))
        b.write_string("\" ry=\"")
        b.write_string(fmt(s.h * 0.5))
        b.write_string("\" fill=\"")
        b.write_string(s.fill)
        b.write_string("\" stroke=\"")
        b.write_string(s.stroke)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(shape_stroke_width(s)))
        b.write_string("\"/>")
      }
      Circle => {
        let r = mind(s.w, s.h) * 0.5
        b.write_string("<circle cx=\"")
        b.write_string(fmt(center_x(s)))
        b.write_string("\" cy=\"")
        b.write_string(fmt(center_y(s)))
        b.write_string("\" r=\"")
        b.write_string(fmt(r))
        b.write_string("\" fill=\"")
        b.write_string(s.fill)
        b.write_string("\" stroke=\"")
        b.write_string(s.stroke)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(shape_stroke_width(s)))
        b.write_string("\"/>")
      }
      Triangle | Star => {
        let pts = match s.kind {
          Triangle => triangle_points(s)
          _ => star_points(s)
        }
        b.write_string("<polygon points=\"")
        for pt in pts {
          b.write_string(fmt(pt.0))
          b.write_string(",")
          b.write_string(fmt(pt.1))
          b.write_string(" ")
        }
        b.write_string("\" fill=\"")
        b.write_string(s.fill)
        b.write_string("\" stroke=\"")
        b.write_string(s.stroke)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(shape_stroke_width(s)))
        b.write_string("\"/>")
      }
      Parallelogram => {
        let k = s.w * 0.18
        b.write_string("<polygon points=\"")
        b.write_string(fmt(s.x + k))
        b.write_string(",")
        b.write_string(fmt(s.y))
        b.write_string(" ")
        b.write_string(fmt(s.x + s.w))
        b.write_string(",")
        b.write_string(fmt(s.y))
        b.write_string(" ")
        b.write_string(fmt(s.x + s.w - k))
        b.write_string(",")
        b.write_string(fmt(s.y + s.h))
        b.write_string(" ")
        b.write_string(fmt(s.x))
        b.write_string(",")
        b.write_string(fmt(s.y + s.h))
        b.write_string("\" fill=\"")
        b.write_string(s.fill)
        b.write_string("\" stroke=\"")
        b.write_string(s.stroke)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(shape_stroke_width(s)))
        b.write_string("\"/>")
      }
      Hexagon => {
        let q = s.w * 0.25
        let cyy = center_y(s)
        let pts = [
          (s.x + q, s.y),
          (s.x + s.w - q, s.y),
          (s.x + s.w, cyy),
          (s.x + s.w - q, s.y + s.h),
          (s.x + q, s.y + s.h),
          (s.x, cyy),
        ]
        b.write_string("<polygon points=\"")
        for pt in pts {
          b.write_string(fmt(pt.0))
          b.write_string(",")
          b.write_string(fmt(pt.1))
          b.write_string(" ")
        }
        b.write_string("\" fill=\"")
        b.write_string(s.fill)
        b.write_string("\" stroke=\"")
        b.write_string(s.stroke)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(shape_stroke_width(s)))
        b.write_string("\"/>")
      }
      Document => {
        let f = mind(s.w, s.h) * 0.22
        b.write_string("<path d=\"M ")
        b.write_string(fmt(s.x))
        b.write_string(" ")
        b.write_string(fmt(s.y))
        b.write_string(" L ")
        b.write_string(fmt(s.x + s.w - f))
        b.write_string(" ")
        b.write_string(fmt(s.y))
        b.write_string(" L ")
        b.write_string(fmt(s.x + s.w))
        b.write_string(" ")
        b.write_string(fmt(s.y + f))
        b.write_string(" L ")
        b.write_string(fmt(s.x + s.w))
        b.write_string(" ")
        b.write_string(fmt(s.y + s.h))
        b.write_string(" L ")
        b.write_string(fmt(s.x))
        b.write_string(" ")
        b.write_string(fmt(s.y + s.h))
        b.write_string(" Z\" fill=\"")
        b.write_string(s.fill)
        b.write_string("\" stroke=\"")
        b.write_string(s.stroke)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(shape_stroke_width(s)))
        b.write_string("\"/>")
      }
      Cylinder => {
        let ry = mind(s.h * 0.18, s.w * 0.2)
        b.write_string("<rect x=\"")
        b.write_string(fmt(s.x))
        b.write_string("\" y=\"")
        b.write_string(fmt(s.y + ry))
        b.write_string("\" width=\"")
        b.write_string(fmt(s.w))
        b.write_string("\" height=\"")
        b.write_string(fmt(maxd(s.h - ry * 2.0, 1.0)))
        b.write_string("\" fill=\"")
        b.write_string(s.fill)
        b.write_string("\" stroke=\"")
        b.write_string(s.stroke)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(shape_stroke_width(s)))
        b.write_string("\"/>")
        b.write_string("<ellipse cx=\"")
        b.write_string(fmt(center_x(s)))
        b.write_string("\" cy=\"")
        b.write_string(fmt(s.y + ry))
        b.write_string("\" rx=\"")
        b.write_string(fmt(s.w * 0.5))
        b.write_string("\" ry=\"")
        b.write_string(fmt(ry))
        b.write_string("\" fill=\"")
        b.write_string(s.fill)
        b.write_string("\" stroke=\"")
        b.write_string(s.stroke)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(shape_stroke_width(s)))
        b.write_string("\"/>")
      }
      Chart => {
        let n = s.data.length()
        let maxv = chart_max(s)
        let baseline = s.y + s.h
        let labels = chart_labels(s)
        let names = chart_series_names(s)
        let multi = names.length() > 0
        let plot_h = if multi { s.h * 0.78 } else { s.h * 0.92 }
        b.write_string("<rect x=\"")
        b.write_string(fmt(s.x))
        b.write_string("\" y=\"")
        b.write_string(fmt(s.y))
        b.write_string("\" width=\"")
        b.write_string(fmt(s.w))
        b.write_string("\" height=\"")
        b.write_string(fmt(s.h))
        b.write_string(
          "\" fill=\"#ffffff\" stroke=\"#eaeaea\" stroke-width=\"1\"/>",
        )
        // Y axis: a few horizontal gridlines with numeric labels on the left.
        if n > 0 && maxv > 0.0 {
          for gv in chart_ticks(maxv) {
            let frac = gv / maxv
            let gy = if multi {
              baseline - frac * plot_h
            } else {
              baseline - frac * s.h * 0.92
            }
            b.write_string("<line x1=\"")
            b.write_string(fmt(s.x))
            b.write_string("\" y1=\"")
            b.write_string(fmt(gy))
            b.write_string("\" x2=\"")
            b.write_string(fmt(s.x + s.w))
            b.write_string("\" y2=\"")
            b.write_string(fmt(gy))
            b.write_string("\" stroke=\"#f0f0f0\" stroke-width=\"1\"/>")
            b.write_string("<text x=\"")
            b.write_string(fmt(s.x - 6.0))
            b.write_string("\" y=\"")
            b.write_string(fmt(gy + 3.0))
            b.write_string(
              "\" text-anchor=\"end\" font-family=\"sans-serif\" font-size=\"9\" fill=\"#a3a3a3\">",
            )
            b.write_string(tick_label(gv))
            b.write_string("</text>")
          }
        }
        if n > 0 {
          if chart_type(s) == "line" {
            if !multi {
              b.write_string("<polyline fill=\"none\" stroke=\"")
              b.write_string(s.stroke)
              b.write_string("\" stroke-width=\"2\" points=\"")
              for i = 0; i < n; i = i + 1 {
                let px = if n == 1 {
                  s.x
                } else {
                  s.x + s.w * i.to_double() / (n - 1).to_double()
                }
                let py = baseline - s.data[i] / maxv * s.h * 0.92
                b.write_string(fmt(px))
                b.write_string(",")
                b.write_string(fmt(py))
                b.write_string(" ")
              }
              b.write_string("\"/>")
              for i = 0; i < n; i = i + 1 {
                let px2 = if n == 1 {
                  s.x
                } else {
                  s.x + s.w * i.to_double() / (n - 1).to_double()
                }
                let py2 = baseline - s.data[i] / maxv * s.h * 0.92
                b.write_string("<text x=\"")
                b.write_string(fmt(px2))
                b.write_string("\" y=\"")
                b.write_string(fmt(py2 - 6.0))
                b.write_string(
                  "\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"10\" fill=\"#737373\">",
                )
                b.write_string(fmt(s.data[i]))
                b.write_string("</text>")
              }
            } else {
              let nl = labels.length()
              for ser = 0; ser < names.length(); ser = ser + 1 {
                let color = chart_color(ser)
                b.write_string("<polyline fill=\"none\" stroke=\"")
                b.write_string(color)
                b.write_string("\" stroke-width=\"2\" points=\"")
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
                  b.write_string(fmt(px))
                  b.write_string(",")
                  b.write_string(fmt(py))
                  b.write_string(" ")
                }
                b.write_string("\"/>")
                for i = 0; i < nl; i = i + 1 {
                  let px2 = if nl == 1 {
                    s.x
                  } else {
                    s.x + s.w * i.to_double() / (nl - 1).to_double()
                  }
                  let v = if ser * nl + i < s.data.length() {
                    s.data[ser * nl + i]
                  } else {
                    0.0
                  }
                  let py2 = baseline - v / maxv * plot_h
                  b.write_string("<circle cx=\"")
                  b.write_string(fmt(px2))
                  b.write_string("\" cy=\"")
                  b.write_string(fmt(py2))
                  b.write_string("\" r=\"2.5\" fill=\"")
                  b.write_string(color)
                  b.write_string("\"/>")
                }
              }
              for i = 0; i < nl; i = i + 1 {
                let cx2 = if nl == 1 {
                  s.x + s.w * 0.5
                } else {
                  s.x + s.w * i.to_double() / (nl - 1).to_double()
                }
                b.write_string("<text x=\"")
                b.write_string(fmt(cx2))
                b.write_string("\" y=\"")
                b.write_string(fmt(baseline + 14.0))
                b.write_string(
                  "\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"10\" fill=\"#8f8f8f\">",
                )
                b.write_string(xml_escape(labels[i]))
                b.write_string("</text>")
              }
            }
          } else if !multi {
            let slot = s.w / n.to_double()
            let bw = maxd(slot * 0.62, 2.0)
            for i = 0; i < n; i = i + 1 {
              let bh = s.data[i] / maxv * s.h * 0.92
              let bx = s.x + slot * i.to_double() + (slot - bw) * 0.5
              b.write_string("<rect x=\"")
              b.write_string(fmt(bx))
              b.write_string("\" y=\"")
              b.write_string(fmt(baseline - bh))
              b.write_string("\" width=\"")
              b.write_string(fmt(bw))
              b.write_string("\" height=\"")
              b.write_string(fmt(bh))
              b.write_string("\" fill=\"")
              b.write_string(s.fill)
              b.write_string("\"/>")
              // value on top of the bar
              b.write_string("<text x=\"")
              b.write_string(fmt(bx + bw * 0.5))
              b.write_string("\" y=\"")
              b.write_string(fmt(baseline - bh - 5.0))
              b.write_string(
                "\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"10\" fill=\"#737373\">",
              )
              b.write_string(fmt(s.data[i]))
              b.write_string("</text>")
            }
            // category labels under the axis
            for i = 0; i < labels.length() && i < n; i = i + 1 {
              let cx2 = s.x + slot * i.to_double() + slot * 0.5
              b.write_string("<text x=\"")
              b.write_string(fmt(cx2))
              b.write_string("\" y=\"")
              b.write_string(fmt(baseline + 14.0))
              b.write_string(
                "\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"10\" fill=\"#8f8f8f\">",
              )
              b.write_string(xml_escape(labels[i]))
              b.write_string("</text>")
            }
          } else {
            let nl = labels.length()
            let ns = names.length()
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
                b.write_string("<rect x=\"")
                b.write_string(fmt(bx))
                b.write_string("\" y=\"")
                b.write_string(fmt(baseline - bh))
                b.write_string("\" width=\"")
                b.write_string(fmt(bw))
                b.write_string("\" height=\"")
                b.write_string(fmt(bh))
                b.write_string("\" fill=\"")
                b.write_string(chart_color(ser))
                b.write_string("\"/>")
              }
            }
            for i = 0; i < nl; i = i + 1 {
              let cx2 = s.x + slot * i.to_double() + slot * 0.5
              b.write_string("<text x=\"")
              b.write_string(fmt(cx2))
              b.write_string("\" y=\"")
              b.write_string(fmt(baseline + 14.0))
              b.write_string(
                "\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"11\" fill=\"#8f8f8f\">",
              )
              b.write_string(xml_escape(labels[i]))
              b.write_string("</text>")
            }
          }
          if multi {
            let mut lx = s.x + 8.0
            let ly = s.y + 13.0
            for ser = 0; ser < names.length(); ser = ser + 1 {
              let color = chart_color(ser)
              b.write_string("<rect x=\"")
              b.write_string(fmt(lx))
              b.write_string("\" y=\"")
              b.write_string(fmt(ly - 4.0))
              b.write_string("\" width=\"9\" height=\"9\" rx=\"2\" fill=\"")
              b.write_string(color)
              b.write_string("\"/>")
              b.write_string("<text x=\"")
              b.write_string(fmt(lx + 13.0))
              b.write_string("\" y=\"")
              b.write_string(fmt(ly + 4.0))
              b.write_string(
                "\" font-family=\"sans-serif\" font-size=\"10\" fill=\"#475569\">",
              )
              b.write_string(xml_escape(names[ser]))
              b.write_string("</text>")
              lx = lx + 13.0 + text_width_approx(names[ser], 10.0) + 14.0
            }
          }
        }
      }
      Stroke => {
        let n = s.data.length()
        if n >= 4 {
          b.write_string("<polyline fill=\"none\" stroke=\"")
          b.write_string(s.stroke)
          b.write_string("\" stroke-width=\"2\" points=\"")
          let mut i = 0
          while i + 1 < n {
            b.write_string(fmt(s.data[i]))
            b.write_string(",")
            b.write_string(fmt(s.data[i + 1]))
            b.write_string(" ")
            i = i + 2
          }
          b.write_string("\"/>")
        }
      }
      GanttAxis => {
        b.write_string("<line x1=\"")
        b.write_string(fmt(s.x))
        b.write_string("\" y1=\"")
        b.write_string(fmt(s.y))
        b.write_string("\" x2=\"")
        b.write_string(fmt(s.x))
        b.write_string("\" y2=\"")
        b.write_string(fmt(s.y + s.h))
        b.write_string("\" stroke=\"#d4d4d4\" stroke-width=\"1\"/>")
        b.write_string("<text x=\"")
        b.write_string(fmt(s.x))
        b.write_string("\" y=\"")
        b.write_string(fmt(s.y + s.h + 9.0))
        b.write_string(
          "\" text-anchor=\"middle\" font-family=\"sans-serif\" font-size=\"10\" fill=\"#8f8f8f\">",
        )
        b.write_string(xml_escape(s.text))
        b.write_string("</text>")
      }
      GanttBar => {
        b.write_string("<rect x=\"")
        b.write_string(fmt(s.x))
        b.write_string("\" y=\"")
        b.write_string(fmt(s.y))
        b.write_string("\" width=\"")
        b.write_string(fmt(s.w))
        b.write_string("\" height=\"")
        b.write_string(fmt(s.h))
        b.write_string("\" rx=\"4\" fill=\"")
        b.write_string(s.fill)
        b.write_string("\" stroke=\"")
        b.write_string(s.stroke)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(shape_stroke_width(s)))
        b.write_string("\"/>")
      }
      Image => {
        b.write_string("<image x=\"")
        b.write_string(fmt(s.x))
        b.write_string("\" y=\"")
        b.write_string(fmt(s.y))
        b.write_string("\" width=\"")
        b.write_string(fmt(s.w))
        b.write_string("\" height=\"")
        b.write_string(fmt(s.h))
        b.write_string("\" href=\"")
        b.write_string(xml_escape(s.text))
        b.write_string("\" preserveAspectRatio=\"xMidYMid meet\"/>")
      }
      Text => ()
      _ => {
        b.write_string("<rect x=\"")
        b.write_string(fmt(s.x))
        b.write_string("\" y=\"")
        b.write_string(fmt(s.y))
        b.write_string("\" width=\"")
        b.write_string(fmt(s.w))
        b.write_string("\" height=\"")
        b.write_string(fmt(s.h))
        b.write_string("\" fill=\"")
        b.write_string(s.fill)
        b.write_string("\" stroke=\"")
        b.write_string(s.stroke)
        b.write_string("\" stroke-width=\"")
        b.write_string(fmt(shape_stroke_width(s)))
        b.write_string("\"/>")
      }
    }
    let draws_own_text = match s.kind {
      GanttAxis => true
      GanttBar => true
      Stroke => true
      Chart => true
      Image => true
      _ => false
    }
    if s.text.length() > 0 && !draws_own_text {
      b.write_string("<text x=\"")
      b.write_string(fmt(center_x(s)))
      b.write_string("\" y=\"")
      b.write_string(fmt(center_y(s)))
      b.write_string(
        "\" text-anchor=\"middle\" dominant-baseline=\"central\" font-family=\"'Microsoft YaHei', 'PingFang SC', sans-serif\" font-size=\"13\" fill=\"",
      )
      b.write_string(shape_text_color(s))
      b.write_string("\">")
      b.write_string(xml_escape(s.text))
      b.write_string("</text>")
    }
    if s.angle != 0.0 && s.angle == s.angle {
      b.write_string("</g>")
    }
  }
  b.write_string("</svg>")
  b.to_string()
}

///|
/// Whole-document export (kept for compatibility with the unit tests).
///
/// Minimal headless pipeline without any FFI or DOM:
///
/// ```mbt check
/// test {
///   let doc = @kernel.parse_mermaid("flowchart TD\n A[开始] --> B[结束]")
///   let sc = @kernel.scene_from_mermaid(doc)
///   let svg = @kernel.scene_to_svg(sc)
///   assert_true(svg.contains("<svg"))
///   assert_true(svg.contains("开始"))
///   assert_true(svg.contains("结束"))
/// }
/// ```
pub fn scene_to_svg(scene : Scene) -> String {
  let b = scene_bounds(scene)
  let box = if b.2 - b.0 < 1.0 || b.3 - b.1 < 1.0 {
    (0.0, 0.0, 800.0, 600.0)
  } else {
    b
  }
  scene_to_svg_in(scene, box, 48.0)
}

///|
/// Choose a "nice" step (1, 2, 5 x 10^n) so gridline labels are whole numbers.
fn nice_step(span : Double, target : Int32) -> Double {
  if span <= 0.0 || target <= 0 {
    return 1.0
  }
  let raw = span / target.to_double()
  let mag = pow10(floor_log10(raw))
  let norm = raw / mag
  // Prefer the smallest nice step that is not less than the raw one, so the
  // axis keeps roughly 	arget lines instead of collapsing to two.
  let step = if norm <= 1.0 {
    1.0
  } else if norm <= 2.0 {
    2.0
  } else if norm <= 2.5 {
    2.5
  } else if norm <= 5.0 {
    5.0
  } else {
    10.0
  }
  step * mag
}

///|
fn pow10(exp : Int32) -> Double {
  let mut v = 1.0
  let mut i = 0
  if exp >= 0 {
    while i < exp {
      v = v * 10.0
      i = i + 1
    }
  } else {
    while i > exp {
      v = v / 10.0
      i = i - 1
    }
  }
  v
}

///|
fn floor_log10(x : Double) -> Int32 {
  if x <= 0.0 {
    return 0
  }
  let mut e = 0
  let mut v = x
  while v >= 10.0 {
    v = v / 10.0
    e = e + 1
  }
  while v < 1.0 {
    v = v * 10.0
    e = e - 1
  }
  e
}

///|
/// Gridline values from `step` up to `maxv`, inclusive of the top when it lands.
pub fn chart_ticks(maxv : Double) -> Array[Double] {
  let out : Array[Double] = []
  if maxv <= 0.0 {
    return out
  }
  let step = nice_step(maxv, 5)
  if step <= 0.0 {
    return out
  }
  let mut v = step
  let mut n_ticks = 0
  while v <= maxv + step * 0.001 && n_ticks < 12 {
    out.push(v)
    v = v + step
    n_ticks = n_ticks + 1
  }
  out
}

///|
/// Gridline label: whole numbers stay whole, no stray decimals.
fn tick_label(v : Double) -> String {
  let r = v.round()
  if absd(v - r) < 0.001 {
    r.to_int().to_string()
  } else {
    (v * 10.0).round().to_int().to_string()
  }
}
