// Shapes / edge styles / templates / interop enhancements (0.19.0).

///|
test "triangle and star shapes round-trip and render" {
  let sc = new_scene()
  let t = add_shape(sc, Triangle, 10.0, 20.0, 100.0, 80.0, "警告")
  let st = add_shape(sc, Star, 200.0, 20.0, 100.0, 100.0, "星")
  assert_eq(kind_name(Triangle), "triangle")
  assert_eq(kind_name(Star), "star")
  assert_true(kind_from_name("triangle") is Triangle)
  assert_true(kind_from_name("star") is Star)
  assert_eq(triangle_points(t).length(), 3)
  assert_eq(star_points(st).length(), 10)
  // Point-in-shape: centre is inside, the top-left corner is outside.
  assert_true(hit_shape(t, center_x(t), center_y(t)))
  assert_false(hit_shape(t, t.x + 2.0, t.y + 2.0))
  assert_true(hit_shape(st, center_x(st), center_y(st)))
  let svg = scene_to_svg(sc)
  assert_true(svg.contains("<polygon"))
  assert_true(svg.contains("警告"))
  assert_true(svg.contains("星"))
  let pdf = scene_to_pdf(sc)
  assert_true(pdf.has_prefix("%PDF-1.4"))
  match parse_json_text(scene_to_json(sc)) {
    Some(v) => {
      let back = scene_from_json_val(v)
      assert_eq(back.shapes.length(), 2)
      assert_eq(kind_name(back.shapes[0].kind), "triangle")
      assert_eq(kind_name(back.shapes[1].kind), "star")
    }
    None => fail("expected triangle/star json to parse")
  }
}

///|
test "edge styles round-trip json, svg, pdf and clipboard" {
  let sc = new_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 100.0, 50.0, "A")
  let b = add_shape(sc, Rect, 300.0, 0.0, 100.0, 50.0, "B")
  let e = add_edge(sc, a.id, b.id, "go")
  e.set_stroke("#e2162a")
  e.set_dashed(true)
  e.set_arrows(true, false)
  assert_eq(edge_color(e), "#e2162a")
  let json = scene_to_json(sc)
  assert_true(json.contains("\"stroke\":\"#e2162a\""))
  assert_true(json.contains("\"dashed\":true"))
  assert_true(json.contains("\"arrowStart\":true"))
  assert_true(json.contains("\"arrowEnd\":false"))
  match parse_json_text(json) {
    Some(v) => {
      let back = scene_from_json_val(v)
      assert_eq(back.edges.length(), 1)
      let ee = back.edges[0]
      assert_eq(ee.stroke, "#e2162a")
      assert_true(ee.dashed)
      assert_true(ee.arrow_start)
      assert_false(ee.arrow_end)
    }
    None => fail("expected styled edge json to parse")
  }
  let svg = scene_to_svg(sc)
  assert_true(svg.contains("stroke=\"#e2162a\""))
  assert_true(svg.contains("stroke-dasharray=\"6 4\""))
  // Both arrow flags false/true produce exactly one arrow polygon.
  assert_true(svg.contains("<polygon fill=\"#e2162a\""))
  let pdf = scene_to_pdf(sc)
  assert_true(pdf.contains("/Filter [/ASCII85Decode /FlateDecode]"))
  assert_true(pdf_test_content(pdf).contains("[6 4] 0 d"))
  // Defaults are omitted from the serialised form.
  let sc_default = new_scene()
  let _ = add_shape(sc_default, Rect, 0.0, 0.0, 10.0, 10.0, "")
  let _ = add_shape(sc_default, Rect, 20.0, 0.0, 10.0, 10.0, "")
  let _ = add_edge(sc_default, 1, 2, "")
  let plain = scene_to_json(sc_default)
  assert_false(plain.contains("dashed"))
  assert_false(plain.contains("arrow"))
  assert_true(
    plain.contains("\"edges\":[{\"id\":3,\"from\":1,\"to\":2,\"label\":\"\"}]"),
  )
  // Clipboard copies the connector style.
  let cb = copy_selection(sc, [a.id, b.id])
  let sc2 = new_scene()
  let _ = paste_clipboard(sc2, cb, 10.0, 20.0)
  assert_eq(sc2.edges.length(), 1)
  assert_eq(sc2.edges[0].stroke, "#e2162a")
  assert_true(sc2.edges[0].dashed)
  assert_true(sc2.edges[0].arrow_start)
  assert_false(sc2.edges[0].arrow_end)
}

///|
test "drawio exports/imports triangle, star, edge styles and groups" {
  let sc = new_scene()
  let a = add_shape(sc, Rect, 10.0, 20.0, 100.0, 50.0, "A")
  a.set_group(3)
  let b = add_shape(sc, Triangle, 200.0, 120.0, 120.0, 80.0, "B")
  b.set_group(3)
  let _ = add_shape(sc, Star, 500.0, 0.0, 100.0, 100.0, "C")
  let e = add_edge(sc, a.id, b.id, "go")
  e.set_stroke("#00aa88")
  e.set_dashed(true)
  e.set_arrows(true, false)
  let xml = scene_to_drawio(sc)
  assert_true(xml.contains("id=\"g3\""))
  assert_true(xml.contains("style=\"group\""))
  assert_true(xml.contains("parent=\"g3\""))
  assert_true(xml.contains("dashed=1"))
  assert_true(xml.contains("endArrow=none"))
  assert_true(xml.contains("startArrow=block"))
  assert_true(xml.contains("triangle;"))
  assert_true(xml.contains("shape=star"))
  let back = parse_drawio(xml)
  assert_eq(back.shapes.length(), 3)
  let mut ga = 0
  let mut gb = 0
  for s in back.shapes {
    if s.text == "A" {
      assert_true(absd(s.x - 10.0) < 0.001)
      assert_true(absd(s.y - 20.0) < 0.001)
      ga = s.group
    }
    if s.text == "B" {
      assert_true(absd(s.x - 200.0) < 0.001)
      assert_true(absd(s.y - 120.0) < 0.001)
      assert_eq(kind_name(s.kind), "triangle")
      gb = s.group
    }
    if s.text == "C" {
      assert_eq(kind_name(s.kind), "star")
      assert_eq(s.group, 0)
    }
  }
  assert_true(ga > 0)
  assert_eq(ga, gb)
  assert_eq(back.edges.length(), 1)
  assert_eq(back.edges[0].stroke, "#00aa88")
  assert_true(back.edges[0].dashed)
  assert_true(back.edges[0].arrow_start)
  assert_false(back.edges[0].arrow_end)
}

///|
test "mermaid linkStyle round-trips edge colour and dash" {
  let src =
    #|flowchart TD
    #|  A[开始] --> B[结束]
    #|  linkStyle 0 stroke:#e2162a,stroke-dasharray: 6 4
  let doc = parse_mermaid(src)
  assert_eq(doc.edges.length(), 1)
  assert_eq(doc.edges[0].stroke, "#e2162a")
  assert_true(doc.edges[0].dashed)
  let sc = scene_from_mermaid(doc)
  assert_eq(sc.edges.length(), 1)
  assert_eq(sc.edges[0].stroke, "#e2162a")
  assert_true(sc.edges[0].dashed)
  let out = scene_to_mermaid(sc)
  assert_true(out.contains("linkStyle 0 stroke:#e2162a,stroke-dasharray: 6 4"))
  let back = parse_mermaid(out)
  assert_eq(back.edges[0].stroke, "#e2162a")
  assert_true(back.edges[0].dashed)
}

///|
test "built-in templates add editable shapes and edges" {
  let sc = new_scene()
  let flow = add_template(sc, "flow", 10.0, 20.0)
  assert_eq(flow.length(), 5)
  assert_eq(sc.shapes.length(), 5)
  assert_eq(sc.edges.length(), 5)
  assert_eq(kind_name(sc.shapes[1].kind), "diamond")
  assert_true(sc.shapes[0].x >= 10.0 && sc.shapes[0].y >= 20.0)
  let org = add_template(sc, "org", 0.0, 0.0)
  assert_eq(org.length(), 5)
  let mind = add_template(sc, "mindmap", 0.0, 0.0)
  assert_eq(mind.length(), 5)
  let unknown = add_template(sc, "nope", 0.0, 0.0)
  assert_eq(unknown.length(), 0)
}

///|
test "pdf applies rotation matrices and quads" {
  let sc = new_scene()
  let s = add_shape(sc, Rect, 100.0, 100.0, 80.0, 40.0, "r")
  s.set_angle(30.0)
  let pdf = scene_to_pdf(sc)
  let text = pdf_test_content(pdf)
  assert_true(text.contains(" cm\n"))
  assert_true(text.contains("q\n"))
  assert_true(text.contains("Q\n"))
}

///|
test "pdf embeds jpeg and png data URIs as image XObjects" {
  let sc = new_scene()
  let _ = add_shape(
    sc,
    Image,
    10.0,
    20.0,
    40.0,
    40.0,
    "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==",
  )
  let _ = add_shape(
    sc,
    Image,
    80.0,
    20.0,
    60.0,
    40.0,
    "data:image/jpeg;base64,/9j/wAALCAACAAMBAREA/9k=",
  )
  let _ = add_shape(
    sc,
    Image,
    160.0,
    20.0,
    50.0,
    50.0,
    "data:image/svg+xml,%3Csvg%3E%3C/svg%3E",
  )
  let pdf = scene_to_pdf(sc)
  let content = pdf_test_content(pdf)
  assert_true(pdf.contains("/Subtype /Image"))
  assert_true(pdf.contains("/FlateDecode"))
  assert_true(pdf.contains("/DCTDecode"))
  assert_true(pdf.contains("/XObject << /Im0 7 0 R /Im1 8 0 R >>"))
  assert_true(content.contains("/Im0 Do"))
  assert_true(content.contains("/Im1 Do"))
  assert_true(pdf.contains("trailer\n<< /Size 9 /Root 1 0 R >>"))
  // startxref still points at the xref table after extra image objects.
  match pdf.find("startxref\n") {
    Some(i) => {
      let rest = pdf[i + 10:].trim().to_owned()
      let num = match rest.find("\n") {
        Some(k) => rest[:k].to_owned()
        None => rest
      }
      match parse_number(num) {
        Some(d) => {
          let off = d.to_int()
          assert_true(pdf[off:off + 4].to_owned() == "xref")
        }
        None => fail("startxref is not a number")
      }
    }
    None => fail("missing startxref")
  }
}

///|
fn pdf_test_a85_decode(s : String) -> Array[Int32] {
  let out : Array[Int32] = []
  let mut group : Array[Int32] = []
  let emit = (g : Array[Int32], count : Int32) => {
    let mut v = 0.0
    for d in g {
      v = v * 85.0 + d.to_double()
    }
    let mut rem = v
    let bytes : Array[Int32] = []
    for d in [16777216.0, 65536.0, 256.0, 1.0] {
      let q = (rem / d).floor().to_int()
      bytes.push(q)
      rem = rem - q.to_double() * d
    }
    for k = 0; k < count; k = k + 1 {
      out.push(bytes[k])
    }
  }
  for c in s.to_array() {
    if c == '~' {
      break
    }
    let v = c.to_int() - 33
    if v < 0 || v >= 85 {
      continue
    }
    group.push(v)
    if group.length() == 5 {
      emit(group, 4)
      group = []
    }
  }
  if group.length() >= 2 {
    let k = group.length()
    while group.length() < 5 {
      group.push(84)
    }
    emit(group, k - 1)
  }
  out
}

///|
fn pdf_test_content(pdf : String) -> String {
  let obj5 = match pdf.find("5 0 obj\n") {
    Some(p) => p
    None => return ""
  }
  let rest = pdf[obj5:]
  let s0 = match rest.find("stream\n") {
    Some(p) => p
    None => return ""
  }
  let start = obj5 + s0 + 7
  let after = pdf[start:]
  let e0 = match after.find("\nendstream") {
    Some(p) => p
    None => return ""
  }
  let enc = pdf[start:start + e0].to_owned()
  let bytes = pdf_test_a85_decode(enc)
  let raw = @zlib.decompress(pdf_bytes_of_ints(bytes)) catch { _ => return "" }
  let b = StringBuilder(capacity=raw.length())
  for byte in raw.to_array() {
    b.write_char(byte.to_char())
  }
  b.to_string()
}

///|
test "png decoder handles RGBA alpha masks and palette transparency" {
  let rgba_b64 = "iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAYAAAAAAAAAAAAADklEQVR4nGP4z8AAQg0AD3oDfgAAAAAAAAAASUVORAAAAAA="
  let rgba = pdf_base64_decode(rgba_b64)
  match pdf_png_decode(rgba) {
    Some((w, h, colors, pixels, mask)) => {
      assert_eq(w, 2)
      assert_eq(h, 1)
      assert_eq(colors, 3)
      assert_eq(pixels.length(), 6)
      assert_eq(pixels[0], 255)
      assert_eq(pixels[2], 0)
      assert_eq(pixels[3], 0)
      assert_eq(pixels[5], 255)
      assert_eq(mask.length(), 2)
      assert_eq(mask[0], 255)
      assert_eq(mask[1], 128)
    }
    None => fail("expected RGBA png to decode")
  }
  let pal_b64 = "iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAMAAAAAAAAAAAAABlBMVEX/AAAA/wAAAAAAAAAAAnRSTlP/QAAAAAAAAAALSURBVHicY2BgBAAABAACAAAAAAAAAABJRU5EAAAAAA=="
  let pal = pdf_base64_decode(pal_b64)
  match pdf_png_decode(pal) {
    Some((w, h, colors, pixels, mask)) => {
      assert_eq(w, 2)
      assert_eq(h, 1)
      assert_eq(colors, 3)
      assert_eq(pixels.length(), 6)
      assert_eq(pixels[0], 255)
      assert_eq(pixels[1], 0)
      assert_eq(pixels[2], 0)
      assert_eq(pixels[3], 0)
      assert_eq(pixels[4], 255)
      assert_eq(pixels[5], 0)
      assert_eq(mask.length(), 2)
      assert_eq(mask[0], 255)
      assert_eq(mask[1], 64)
    }
    None => fail("expected palette png to decode")
  }
  // An RGBA image becomes an image XObject plus an SMask object.
  let sc = new_scene()
  let _ = add_shape(
    sc,
    Image,
    0.0,
    0.0,
    10.0,
    10.0,
    "data:image/png;base64," + rgba_b64,
  )
  let pdf = scene_to_pdf(sc)
  assert_true(pdf.contains("/SMask 8 0 R"))
  assert_true(pdf.contains("/XObject << /Im0 7 0 R >>"))
  assert_true(pdf.contains("trailer\n<< /Size 9 /Root 1 0 R >>"))
  assert_true(pdf_test_content(pdf).contains("/Im0 Do"))
}

///|
test "edge routing, anchors and line width round-trip across formats" {
  let sc = new_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "A")
  let b = add_shape(sc, Rect, 300.0, 100.0, 100.0, 60.0, "B")
  let e = add_edge(sc, a.id, b.id, "curve")
  e.set_routing("curve")
  e.set_ports("right", "left")
  e.set_stroke_width(3.0)
  assert_eq(edge_routing(e), "curve")
  assert_eq(edge_width(e), 3.0)
  let json = scene_to_json(sc)
  assert_true(json.contains("\"routing\":\"curve\""))
  assert_true(json.contains("\"fromPort\":\"right\""))
  assert_true(json.contains("\"toPort\":\"left\""))
  assert_true(json.contains("\"strokeWidth\":3"))
  match parse_json_text(json) {
    Some(v) => {
      let back = scene_from_json_val(v)
      let be = back.edges[0]
      assert_eq(edge_routing(be), "curve")
      assert_eq(be.from_port, "right")
      assert_eq(be.to_port, "left")
      assert_eq(edge_width(be), 3.0)
    }
    None => fail("expected routed edge json to parse")
  }
  let pts = route_edge(sc, e)
  assert_eq(pts.length(), 17)
  assert_true(absd(pts[0].0 - 100.0) < 0.001)
  assert_true(absd(pts[0].1 - 30.0) < 0.001)
  assert_true(absd(pts[16].0 - 300.0) < 0.001)
  assert_true(absd(pts[16].1 - 130.0) < 0.001)
  let svg = scene_to_svg(sc)
  assert_true(svg.contains("<path"))
  assert_true(svg.contains("stroke-width=\"3\""))
  let pdf = scene_to_pdf(sc)
  assert_true(pdf_test_content(pdf).contains("3 w\n"))
  assert_true(pdf_test_content(pdf).contains(" c\n"))
  let xml = scene_to_drawio(sc)
  assert_true(xml.contains("curved=1"))
  assert_true(xml.contains("exitX=1"))
  assert_true(xml.contains("entryX=0"))
  assert_true(xml.contains("strokeWidth=3"))
  let back = parse_drawio(xml)
  assert_eq(back.edges.length(), 1)
  assert_eq(edge_routing(back.edges[0]), "curve")
  assert_eq(back.edges[0].from_port, "right")
  assert_eq(back.edges[0].to_port, "left")
  assert_eq(edge_width(back.edges[0]), 3.0)
  // Straight routing keeps only the two endpoint vertices.
  let sc2 = new_scene()
  let _ = add_shape(sc2, Rect, 0.0, 0.0, 60.0, 40.0, "")
  let _ = add_shape(sc2, Rect, 200.0, 120.0, 60.0, 40.0, "")
  let e2 = add_edge(sc2, 1, 2, "")
  e2.set_routing("straight")
  assert_eq(route_edge(sc2, e2).length(), 2)
  assert_true(scene_to_svg(sc2).contains("<polyline"))
}

///|
test "mermaid operator styles and linkStyle stroke-width round-trip" {
  let src =
    #|flowchart TD
    #|  A[开始] --> B[处理]
    #|  B -.-> C[检查]
    #|  C ==> D[完成]
    #|  D --- E[归档]
    #|  linkStyle 0 stroke-width: 3px
  let doc = parse_mermaid(src)
  assert_eq(doc.edges.length(), 4)
  assert_eq(doc.edges[0].stroke_width, 3.0)
  assert_false(doc.edges[0].dashed)
  assert_true(doc.edges[1].dashed)
  assert_true(doc.edges[1].arrow_end)
  assert_eq(doc.edges[2].stroke_width, 2.4)
  assert_false(doc.edges[3].arrow_end)
  let sc = scene_from_mermaid(doc)
  assert_eq(sc.edges.length(), 4)
  assert_eq(sc.edges[0].stroke_width, 3.0)
  assert_true(sc.edges[1].dashed)
  assert_eq(sc.edges[2].stroke_width, 2.4)
  assert_false(sc.edges[3].arrow_end)
  let out = scene_to_mermaid(sc)
  assert_true(out.contains("-.->"))
  assert_true(out.contains("==>"))
  assert_true(out.contains("---"))
  assert_true(out.contains("linkStyle 0 stroke-width:3"))
  let back = parse_mermaid(out)
  assert_eq(back.edges.length(), 4)
  assert_eq(back.edges[0].stroke_width, 3.0)
  assert_true(back.edges[1].dashed)
  assert_eq(back.edges[2].stroke_width, 2.4)
  assert_false(back.edges[3].arrow_end)
}

///|
test "shape stroke width and text color round-trip across formats" {
  let sc = new_scene()
  let s = add_shape(sc, Rect, 10.0, 20.0, 120.0, 60.0, "Hello")
  s.set_border_width(3.0)
  s.set_text_color("#ff0000")
  let t = add_shape(sc, Text, 0.0, 0.0, 80.0, 30.0, "T")
  assert_eq(shape_stroke_width(s), 3.0)
  assert_eq(shape_text_color(s), "#ff0000")
  // Defaults: 1.5 outline; Text defaults to blue, other kinds to dark grey.
  assert_eq(shape_stroke_width(t), 1.5)
  assert_eq(shape_text_color(t), "#0070f3")
  t.set_text_color("#ff0000")
  let plain = add_shape(sc, Round, 0.0, 100.0, 80.0, 40.0, "P")
  assert_eq(shape_text_color(plain), "#171717")
  // Negative widths fall back to the default via the 0 sentinel.
  s.set_border_width(-4.0)
  assert_eq(s.stroke_width, 0.0)
  assert_eq(shape_stroke_width(s), 1.5)
  s.set_border_width(3.0)
  // JSON keeps the fields only when customised, and restores them.
  let json = scene_to_json(sc)
  assert_true(json.contains("\"strokeWidth\":3"))
  assert_true(json.contains("\"textColor\":\"#ff0000\""))
  match parse_json_text(json) {
    Some(v) => {
      let back = scene_from_json_val(v)
      assert_eq(back.shapes[0].stroke_width, 3.0)
      assert_eq(back.shapes[0].text_color, "#ff0000")
      assert_eq(shape_stroke_width(back.shapes[0]), 3.0)
      assert_eq(shape_text_color(back.shapes[0]), "#ff0000")
      assert_eq(back.shapes[2].stroke_width, 0.0)
      assert_eq(back.shapes[2].text_color, "")
    }
    None => fail("expected styled shape json to parse")
  }
  // SVG: custom outline width and text fill.
  let svg = scene_to_svg(sc)
  assert_true(svg.contains("stroke-width=\"3\""))
  assert_true(svg.contains("fill=\"#ff0000\""))
  // PDF content stream: 3 w outline and red text fill.
  let pdf = scene_to_pdf(sc)
  let content = pdf_test_content(pdf)
  assert_true(content.contains("3 w\n"))
  assert_true(content.contains("1 0 0 rg\n"))
  // draw.io: style carries strokeWidth and fontColor, importer parses both.
  let xml = scene_to_drawio(sc)
  assert_true(xml.contains("strokeWidth=3"))
  assert_true(xml.contains("fontColor=#ff0000"))
  let dx = parse_drawio(xml)
  assert_eq(dx.shapes[0].stroke_width, 3.0)
  assert_eq(dx.shapes[0].text_color, "#ff0000")
  assert_eq(dx.shapes[1].text_color, "#ff0000")
  // Clipboard copies the style fields.
  let cb = copy_selection(sc, [s.id])
  let sc2 = new_scene()
  let _ = paste_clipboard(sc2, cb, 5.0, 5.0)
  assert_eq(sc2.shapes[0].stroke_width, 3.0)
  assert_eq(sc2.shapes[0].text_color, "#ff0000")
}

///|
test "mermaid node stroke-width and color round-trip" {
  let src =
    #|flowchart TD
    #|  classDef hot fill:#ffeeee,stroke:#cc0000,stroke-width:3px,color:#ff0000
    #|  A[开始] --> B[结束]
    #|  class A hot
    #|  style B fill:#eef,stroke:#00f,stroke-width: 2,color:#00aa00
  let doc = parse_mermaid(src)
  let sc = scene_from_mermaid(doc)
  assert_eq(sc.shapes.length(), 2)
  assert_eq(sc.shapes[0].stroke_width, 3.0)
  assert_eq(sc.shapes[0].text_color, "#ff0000")
  assert_eq(sc.shapes[1].stroke_width, 2.0)
  assert_eq(sc.shapes[1].text_color, "#00aa00")
  let out = scene_to_mermaid(sc)
  assert_true(
    out.contains(
      "style N1 fill:#ffeeee,stroke:#cc0000,stroke-width:3,color:#ff0000",
    ),
  )
  assert_true(
    out.contains("style N2 fill:#eef,stroke:#00f,stroke-width:2,color:#00aa00"),
  )
  let back = parse_mermaid(out)
  let sc2 = scene_from_mermaid(back)
  assert_eq(sc2.shapes[0].stroke_width, 3.0)
  assert_eq(sc2.shapes[0].text_color, "#ff0000")
  assert_eq(sc2.shapes[1].stroke_width, 2.0)
  assert_eq(sc2.shapes[1].text_color, "#00aa00")
}

///|
test "png decoder handles Adam7 interlaced RGBA and palette" {
  let rgba_b64 = "iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAYAAAGzCI4dAAAAiElEQVR4nBWMAREAMQjDkIIUpExKpSAFKTjpwt1+/fS6RITuyNyy+KJCnmtK/FwTJVfJIqeuGIqhIIeMDPmF3OTe2yz5ldzk3pMUC7Eg96Q5LIYFueeIlDPlSvmlLLjhgTdv8OR8cj35PVlwwwPvu0FjaAyNoTHADQ+8fYPFsBgWw2KAGx544Q8DB5bCH+OzpAAAAABJRU5ErkJggg=="
  let rgba = pdf_base64_decode(rgba_b64)
  match pdf_png_decode(rgba) {
    Some((w, h, colors, pixels, mask)) => {
      assert_eq(w, 8)
      assert_eq(h, 8)
      assert_eq(colors, 3)
      assert_eq(pixels.length(), 8 * 8 * 3)
      // pixel (1,0) = (32, 0, 128)
      assert_eq(pixels[3], 32)
      assert_eq(pixels[4], 0)
      assert_eq(pixels[5], 128)
      // pixel (7,7) = (224, 224, 128)
      let last = (7 * 8 + 7) * 3
      assert_eq(pixels[last], 224)
      assert_eq(pixels[last + 1], 224)
      assert_eq(pixels[last + 2], 128)
      // alpha: (0,0) transparent, everything else opaque
      assert_eq(mask.length(), 64)
      assert_eq(mask[0], 0)
      assert_eq(mask[1], 255)
      assert_eq(mask[63], 255)
    }
    None => fail("expected Adam7 RGBA png to decode")
  }
  let pal_b64 = "iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAMAAAGE1n4vAAAAGFBMVEUA/wAe6w881x5awy14rzyWm0u0h1rSc2l9K/21AAAACHRSTlP/yJZkUDwoCpIn9ZoAAAAzSURBVHicLcm5DcBADASx2UdS/x07OGcECJSClzWLi7ugzHHKMKeQOZHOHjLyI/eTF+kHIBsA4RRM+a4AAAAASUVORK5CYII="
  let pal = pdf_base64_decode(pal_b64)
  match pdf_png_decode(pal) {
    Some((w, h, colors, pixels, mask)) => {
      assert_eq(w, 8)
      assert_eq(h, 8)
      assert_eq(colors, 3)
      assert_eq(pixels.length(), 8 * 8 * 3)
      // palette index 0 -> (0,255,0), alpha 255
      assert_eq(pixels[0], 0)
      assert_eq(pixels[1], 255)
      assert_eq(pixels[2], 0)
      assert_eq(mask[0], 255)
      // pixel (1,0): index 1 -> (30,235,15), alpha 200
      assert_eq(pixels[3], 30)
      assert_eq(pixels[4], 235)
      assert_eq(pixels[5], 15)
      assert_eq(mask[1], 200)
      // pixel (7,7): index (7+21)%8 = 4 -> (120,175,60), alpha 80
      let last = 7 * 8 + 7
      assert_eq(pixels[last * 3], 120)
      assert_eq(pixels[last * 3 + 1], 175)
      assert_eq(pixels[last * 3 + 2], 60)
      assert_eq(mask[last], 80)
    }
    None => fail("expected Adam7 palette png to decode")
  }
  let sc = new_scene()
  let _ = add_shape(
    sc,
    Image,
    0.0,
    0.0,
    10.0,
    10.0,
    "data:image/png;base64," + rgba_b64,
  )
  let pdf = scene_to_pdf(sc)
  assert_true(pdf.contains("/XObject << /Im0 7 0 R >>"))
  assert_true(pdf.contains("/SMask 8 0 R"))
  assert_true(pdf_test_content(pdf).contains("/Im0 Do"))
}

///|
test "drawio exports and round-trips chart, gantt and stroke as SVG image cells" {
  let sc = new_scene()
  let chart = add_shape(
    sc,
    Chart,
    10.0,
    20.0,
    200.0,
    120.0,
    "bar|一月|二月",
  )
  chart.set_data([12.0, 30.0])
  let bar = add_shape(sc, GanttBar, 10.0, 200.0, 80.0, 22.0, "")
  bar.set_span(2.0, 7.0, 1)
  bar.restyle("#ebf5ff", "#0070f3")
  let axis = add_shape(sc, GanttAxis, 100.0, 240.0, 1.0, 10.0, "5")
  axis.set_span(5.0, 0.0, 0)
  let stroke = add_stroke(sc, [0.0, 0.0, 40.0, 20.0, 80.0, 0.0], "#e2162a")
  let xml = scene_to_drawio(sc)
  assert_true(xml.contains("shape=image"))
  assert_true(xml.contains("moondrawKind=chart"))
  assert_true(xml.contains("moondrawKind=gantt;"))
  assert_true(xml.contains("moondrawKind=gantt-axis"))
  assert_true(xml.contains("moondrawKind=stroke"))
  assert_true(xml.contains("moondrawData=12,30"))
  let back = parse_drawio(xml)
  assert_eq(back.shapes.length(), 4)
  match back.shapes[0].kind {
    Chart => ()
    _ => fail("expected chart to round-trip")
  }
  assert_eq(back.shapes[0].text, "bar|一月|二月")
  assert_eq(back.shapes[0].data.length(), 2)
  assert_true(absd(back.shapes[0].data[1] - 30.0) < 0.001)
  match back.shapes[1].kind {
    GanttBar => ()
    _ => fail("expected gantt bar to round-trip")
  }
  assert_eq(back.shapes[1].start, 2.0)
  assert_eq(back.shapes[1].end, 7.0)
  assert_eq(back.shapes[1].lane, 1)
  assert_eq(back.shapes[1].fill, "#ebf5ff")
  match back.shapes[2].kind {
    GanttAxis => ()
    _ => fail("expected gantt axis to round-trip")
  }
  assert_eq(back.shapes[2].start, 5.0)
  assert_eq(back.shapes[2].text, "5")
  match back.shapes[3].kind {
    Stroke => ()
    _ => fail("expected stroke to round-trip")
  }
  assert_eq(back.shapes[3].data.length(), stroke.data.length())
}

///|
test "custom curve control points drive SVG, PDF and geometry" {
  let sc = new_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "A")
  let b = add_shape(sc, Rect, 300.0, 200.0, 100.0, 60.0, "B")
  let e = add_edge(sc, a.id, b.id, "")
  e.set_routing("curve")
  e.via.push((150.0, 0.0))
  e.via.push((250.0, 260.0))
  let pts = route_edge(sc, e)
  assert_eq(pts.length(), 17)
  let first = pts[0]
  let last = pts[16]
  let (c1, c2) = edge_curve_controls(e, first, last)
  assert_eq(c1, (150.0, 0.0))
  assert_eq(c2, (250.0, 260.0))
  let mid_x = (first.0 + 3.0 * c1.0 + 3.0 * c2.0 + last.0) / 8.0
  let mid_y = (first.1 + 3.0 * c1.1 + 3.0 * c2.1 + last.1) / 8.0
  assert_true(absd(pts[8].0 - mid_x) < 0.001)
  assert_true(absd(pts[8].1 - mid_y) < 0.001)
  let svg = scene_to_svg(sc)
  assert_true(svg.contains("<path"))
  assert_true(svg.contains(" C 150 0 250 260"))
  let pdf = scene_to_pdf(sc)
  assert_true(pdf_test_content(pdf).contains(" c\n"))
  // One handle acts as a quadratic control converted to a cubic.
  let e2 = add_edge(sc, a.id, b.id, "")
  e2.set_routing("curve")
  e2.via.push((200.0, 0.0))
  let (q1, q2) = edge_curve_controls(e2, (0.0, 0.0), (300.0, 0.0))
  assert_true(absd(q1.0 - 133.33333333333331) < 0.01)
  assert_true(absd(q2.0 - 233.33333333333331) < 0.01)
  let json = scene_to_json(sc)
  match parse_json_text(json) {
    Some(v) => {
      let back = scene_from_json_val(v)
      assert_eq(back.edges[0].via.length(), 2)
      assert_eq(back.edges[0].routing, "curve")
    }
    None => fail("expected curve json to parse")
  }
}

///|
test "pinch_view keeps world anchor and clamps zoom" {
  let v = View::{ cam_x: 90.0, cam_y: 70.0, zoom: 1.0, }
  let n = pinch_view(v, 20.0, 10.0, 2.0, 220.0, 210.0)
  assert_eq(n.zoom, 2.0)
  assert_true(absd(n.cam_x - (220.0 - 110.0 * 2.0)) < 0.001)
  assert_true(absd(n.cam_y - (210.0 - 130.0 * 2.0)) < 0.001)
  let z = pinch_view(v, 0.0, 0.0, 10.0, 0.0, 0.0)
  assert_eq(z.zoom, 3.0)
  let z2 = pinch_view(v, 0.0, 0.0, 0.01, 0.0, 0.0)
  assert_eq(z2.zoom, 0.25)
  let p = pinch_view(v, 15.0, -5.0, 1.0, 100.0, 100.0)
  assert_eq(p.zoom, 1.0)
  assert_true(absd(p.cam_x - (v.cam_x + 15.0)) < 0.001)
  assert_true(absd(p.cam_y - (v.cam_y - 5.0)) < 0.001)
}

///|
test "mermaid imports sequence, state and class diagrams" {
  let seq_src =
    #|sequenceDiagram
    #|  participant A as 客户端
    #|  participant B as 服务端
    #|  A->>B: 请求
    #|  B-->>A: 响应
  let seq = parse_mermaid(seq_src)
  assert_eq(seq.nodes.length(), 2)
  assert_eq(seq.nodes[0].key, "A")
  assert_eq(seq.nodes[0].text, "客户端")
  assert_eq(seq.edges.length(), 2)
  assert_eq(seq.edges[0].label, "请求")
  assert_false(seq.edges[0].dashed)
  assert_true(seq.edges[1].dashed)
  let sc = scene_from_mermaid(seq)
  assert_eq(sc.shapes.length(), 2)
  assert_eq(sc.edges.length(), 2)
  assert_eq(sc.edges[0].label, "请求")
  let state_src =
    #|stateDiagram-v2
    #|  [*] --> Still
    #|  Still --> Moving : go
    #|  Moving --> [*]
  let state = parse_mermaid(state_src)
  assert_eq(state.nodes.length(), 4)
  assert_eq(state.edges.length(), 3)
  assert_eq(state.edges[1].label, "go")
  let sc2 = scene_from_mermaid(state)
  assert_eq(sc2.shapes.length(), 4)
  match sc2.shapes[0].kind {
    Circle => ()
    _ => fail("expected start state to be a circle")
  }
  assert_eq(sc2.shapes[0].text, "开始")
  let cls_src =
    #|classDiagram
    #|  class Animal
    #|  class Duck
    #|  Animal <|-- Duck : extends
    #|  Animal "1" --> "many" Duck : has
  let cls = parse_mermaid(cls_src)
  assert_eq(cls.nodes.length(), 2)
  assert_eq(cls.edges.length(), 2)
  assert_eq(cls.edges[0].from, "Duck")
  assert_eq(cls.edges[0].to, "Animal")
  assert_eq(cls.edges[0].label, "extends")
  assert_eq(cls.edges[1].label, "has")
}

///|
test "pdf embeds svg data uris as vector operators" {
  let sc = new_scene()
  let svg =
    #|<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 10 10'><rect width='10' height='10' fill='#ff0000'/><circle cx='5' cy='5' r='2' fill='none' stroke='rgb(0,128,255)' stroke-width='1'/><path d='M 0 0 C 2 0 4 2 5 5' fill='none' stroke='black'/></svg>
  let enc = svg
    .replace_all(old="#", new="%23")
    .replace_all(old="<", new="%3C")
    .replace_all(old=">", new="%3E")
    .replace_all(old=" ", new="%20")
  let _ = add_shape(
    sc,
    Image,
    0.0,
    0.0,
    100.0,
    100.0,
    "data:image/svg+xml," + enc,
  )
  let pdf = scene_to_pdf(sc)
  let content = pdf_test_content(pdf)
  assert_true(content.contains("1 0 0 rg"))
  assert_true(content.contains("0 0.5019607843137255 1 RG"))
  assert_true(content.contains("0 0 0 RG"))
  assert_true(content.contains(" c\n"))
  assert_false(content.contains("/Im0"))
  // Base64 SVG with a group transform is decoded and transformed too.
  let sc2 = new_scene()
  let svg2 = "<svg width='10' height='10'><g transform='translate(5 0)'><rect width='2' height='2' fill='#0000ff'/></g></svg>"
  let b64 = drawio_base64(@utf8.encode(svg2))
  let _ = add_shape(
    sc2,
    Image,
    0.0,
    0.0,
    10.0,
    10.0,
    "data:image/svg+xml;base64," + b64,
  )
  let content2 = pdf_test_content(scene_to_pdf(sc2))
  assert_true(content2.contains("0 0 1 rg"))
  assert_true(content2.contains("29 34 m\n"))
}

///|
test "base64 and data uri helpers for remote images" {
  let b = @utf8.encode("hello")
  assert_eq(base64_encode(b), "aGVsbG8=")
  assert_eq(image_data_uri("image/png", b), "data:image/png;base64,aGVsbG8=")
  assert_true(is_remote_image_url("https://example.com/a.png"))
  assert_true(is_remote_image_url("HTTP://example.com/a.png"))
  assert_false(is_remote_image_url("data:image/png;base64,AAAA"))
}

///|
test "mermaid imports er, gitgraph and pie diagrams" {
  let er_src =
    #|erDiagram
    #|  CUSTOMER ||--o{ ORDER : places
    #|  CUSTOMER {
    #|    string name
    #|  }
    #|  ORDER ||--|{ LINE-ITEM : contains
  let er = parse_mermaid(er_src)
  assert_eq(er.nodes.length(), 3)
  assert_eq(er.edges.length(), 2)
  assert_eq(er.edges[0].from, "CUSTOMER")
  assert_eq(er.edges[0].to, "ORDER")
  assert_eq(er.edges[0].label, "places")
  assert_false(er.edges[0].arrow_end)
  assert_eq(er.edges[1].label, "contains")
  let sc_er = scene_from_mermaid(er)
  assert_eq(sc_er.shapes.length(), 3)
  assert_eq(sc_er.edges.length(), 2)
  let git_src =
    #|gitGraph
    #|  commit id: "init"
    #|  branch develop
    #|  checkout develop
    #|  commit id: "feat"
    #|  checkout main
    #|  merge develop
  let git = parse_mermaid(git_src)
  assert_eq(git.nodes.length(), 3)
  assert_eq(git.edges.length(), 3)
  assert_eq(git.nodes[0].text, "init")
  assert_eq(git.nodes[1].text, "feat")
  assert_eq(git.nodes[2].text, "merge develop")
  let sc_git = scene_from_mermaid(git)
  assert_eq(sc_git.shapes.length(), 3)
  assert_eq(sc_git.edges.length(), 3)
  let pie_src =
    #|pie title 宠物
    #|  "Dogs" : 386
    #|  "Cats" : 85
    #|  "Rats" : 15
  let pie = parse_mermaid(pie_src)
  assert_eq(pie.nodes.length(), 2)
  assert_eq(pie.nodes[0].text, "宠物")
  assert_eq(pie.nodes[1].text, "bar|Dogs|Cats|Rats")
  assert_eq(pie.nodes[1].data.length(), 3)
  let sc_pie = scene_from_mermaid(pie)
  assert_eq(sc_pie.shapes.length(), 2)
  match sc_pie.shapes[1].kind {
    Chart => ()
    _ => fail("expected pie to map to a chart shape")
  }
  assert_eq(sc_pie.shapes[1].data.length(), 3)
  assert_eq(sc_pie.shapes[1].data[0], 386.0)
}

///|
test "grid router supports corridor centerlines and 64 obstacles" {
  let sc = new_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 60.0, 40.0, "A")
  let b = add_shape(sc, Rect, 400.0, 0.0, 60.0, 40.0, "B")
  // A blocker plus 60 extra obstacles spread in a row below.
  let blocker = add_shape(sc, Rect, 180.0, 5.0, 40.0, 30.0, "")
  let _ = blocker
  for i = 0; i < 60; i = i + 1 {
    let _ = add_shape(sc, Rect, 20.0 + i.to_double() * 7.0, 200.0, 4.0, 4.0, "")
  }
  let empty_avoid : Array[(Double, Double, Double, Double)] = []
  match route_on_grid_with(sc, a, b, empty_avoid) {
    Some(pts) => {
      assert_true(pts.length() >= 2)
      // Path must not cut through the blocker or the extra obstacles.
      for s in sc.shapes {
        if s.id != a.id && s.id != b.id {
          assert_false(polyline_hits(pts, s))
        }
      }
    }
    None => fail("expected grid route with corridor centerlines")
  }
}

///|
test "pdf renders svg linear and radial gradients as shading resources" {
  let sc = new_scene()
  let svg =
    #|<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 10 10'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0%' stop-color='#ff0000'/><stop offset='100%' stop-color='#0000ff'/></linearGradient></defs><rect width='10' height='10' fill='url(#g)' stroke='black'/></svg>
  let enc = svg
    .replace_all(old="#", new="%23")
    .replace_all(old="<", new="%3C")
    .replace_all(old=">", new="%3E")
    .replace_all(old=" ", new="%20")
  let _ = add_shape(
    sc,
    Image,
    0.0,
    0.0,
    100.0,
    100.0,
    "data:image/svg+xml," + enc,
  )
  let pdf = scene_to_pdf(sc)
  let content = pdf_test_content(pdf)
  assert_true(pdf.contains("/Shading << /Sh0 7 0 R >>"))
  assert_true(content.contains("/Sh0 sh"))
  assert_true(content.contains("W n\n"))
  assert_true(pdf.contains("/ShadingType 2"))
  assert_true(pdf.contains("/FunctionType 2"))
  assert_true(pdf.contains("1 0 0"))
  assert_true(pdf.contains("0 0 1"))
  // Stroke is replayed after the gradient fill via clip + sh.
  assert_true(content.contains("0 0 0 RG"))
  let sc2 = new_scene()
  let svg2 =
    #|<svg width='10' height='10'><defs><radialGradient id='r'><stop offset='0' stop-color='#ffffff'/><stop offset='0.5' stop-color='#ff0000'/><stop offset='1' stop-color='#0000ff'/></radialGradient></defs><circle cx='5' cy='5' r='4' fill='url(#r)'/></svg>
  let b64 = drawio_base64(@utf8.encode(svg2))
  let _ = add_shape(
    sc2,
    Image,
    0.0,
    0.0,
    10.0,
    10.0,
    "data:image/svg+xml;base64," + b64,
  )
  let pdf2 = scene_to_pdf(sc2)
  assert_true(pdf2.contains("/ShadingType 3"))
  assert_true(pdf2.contains("/FunctionType 3"))
  assert_true(pdf2.contains("/Bounds [0.5]"))
  assert_true(pdf_test_content(pdf2).contains("/Sh0 sh"))
}

///|
test "mermaid imports timeline, mindmap and quadrant diagrams" {
  let tl_src =
    #|timeline
    #|  title History
    #|  2002 : LinkedIn
    #|  2004 : Facebook : Google
  let tl = parse_mermaid(tl_src)
  assert_eq(tl.nodes.length(), 6)
  assert_eq(tl.edges.length(), 4)
  assert_eq(tl.nodes[0].text, "2002")
  assert_eq(tl.nodes[1].text, "LinkedIn")
  assert_eq(tl.nodes[3].text, "Facebook")
  assert_eq(tl.nodes[4].text, "Google")
  let sc_tl = scene_from_mermaid(tl)
  assert_eq(sc_tl.shapes.length(), 6)
  assert_eq(sc_tl.edges.length(), 4)
  let mm_src =
    #|mindmap
    #|  root((mindmap))
    #|    Origins
    #|      Long history
    #|    Research
  let mm = parse_mermaid(mm_src)
  assert_eq(mm.nodes.length(), 4)
  assert_eq(mm.edges.length(), 3)
  assert_eq(mm.nodes[0].text, "mindmap")
  match mm.nodes[0].kind {
    Circle => ()
    _ => fail("expected mindmap root to be a circle")
  }
  assert_eq(mm.nodes[1].text, "Origins")
  assert_eq(mm.nodes[2].text, "Long history")
  let sc_mm = scene_from_mermaid(mm)
  assert_eq(sc_mm.shapes.length(), 4)
  assert_eq(sc_mm.edges.length(), 3)
  let q_src =
    #|quadrantChart
    #|  title Reach
    #|  x-axis Low --> High
    #|  y-axis Low --> High
    #|  quadrant-1 Expand
    #|  quadrant-2 Promote
    #|  Campaign A: [0.3, 0.6]
  let q = parse_mermaid(q_src)
  assert_eq(q.nodes.length(), 6)
  assert_eq(q.edges.length(), 0)
  assert_eq(q.nodes[0].text, "Reach")
  assert_eq(q.nodes[3].text, "quadrant-1: Expand")
  assert_eq(q.nodes[5].text, "Campaign A (0.3, 0.6)")
  let sc_q = scene_from_mermaid(q)
  assert_eq(sc_q.shapes.length(), 6)
}

///|
test "mermaid imports journey, sankey and xychart diagrams" {
  let journey_src =
    #|journey
    #|  title My day
    #|  section Work
    #|    Make tea: 5: Me
    #|    Write code: 4: Me, Cat
    #|  section Home
    #|    Rest: 3
  let j = parse_mermaid(journey_src)
  assert_eq(j.nodes.length(), 6)
  assert_eq(j.edges.length(), 4)
  assert_eq(j.nodes[0].text, "Work")
  assert_eq(j.nodes[1].text, "Make tea (5) · Me")
  assert_eq(j.nodes[1].data.length(), 1)
  assert_eq(j.nodes[1].data[0], 5.0)
  assert_eq(j.nodes[2].text, "Write code (4) · Me, Cat")
  assert_eq(j.nodes[3].text, "Home")
  assert_eq(j.nodes[4].text, "Rest (3)")
  assert_eq(j.nodes[5].text, "My day")
  let sc_j = scene_from_mermaid(j)
  assert_eq(sc_j.shapes.length(), 6)
  assert_eq(sc_j.edges.length(), 4)
  let sankey_src =
    #|sankey-beta
    #|A,B,10
    #|"B", "C", 20
    #|A,C,5
  let sk = parse_mermaid(sankey_src)
  assert_eq(sk.nodes.length(), 3)
  assert_eq(sk.edges.length(), 3)
  assert_eq(sk.nodes[0].text, "A")
  assert_eq(sk.nodes[1].text, "B")
  assert_eq(sk.nodes[2].text, "C")
  assert_eq(sk.edges[0].label, "10")
  assert_eq(sk.edges[1].label, "20")
  let xy_src =
    #|xychart-beta
    #|  title "Sales"
    #|  x-axis [jan, feb, mar]
    #|  y-axis "Revenue" 4000 --> 11000
    #|  bar [5000, 6000, 7500]
    #|  line [4000, 6500, 8000]
  let xy = parse_mermaid(xy_src)
  assert_eq(xy.nodes.length(), 3)
  assert_eq(xy.nodes[0].text, "Sales")
  assert_eq(xy.nodes[1].text, "bar|jan|feb|mar")
  assert_eq(xy.nodes[1].data.length(), 3)
  assert_eq(xy.nodes[1].data[2], 7500.0)
  assert_eq(xy.nodes[2].text, "line|jan|feb|mar")
  assert_eq(xy.nodes[2].data[1], 6500.0)
  match xy.nodes[1].kind {
    Chart => ()
    _ => fail("expected xychart bar to map to a chart shape")
  }
  let sc_xy = scene_from_mermaid(xy)
  assert_eq(sc_xy.shapes.length(), 3)
}

///|
test "pdf renders svg clip paths and embedded raster images" {
  let png = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
  let svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 10 10'><defs><clipPath id='c'><rect x='1' y='1' width='5' height='8'/></clipPath></defs><rect width='10' height='10' fill='#ff0000' clip-path='url(#c)'/><g clip-path='url(#c)'><circle cx='5' cy='5' r='4' fill='#00ff00'/></g><image href='" +
    png +
    "' x='2' y='2' width='6' height='6'/></svg>"
  let b64 = drawio_base64(@utf8.encode(svg))
  let sc = new_scene()
  let _ = add_shape(
    sc,
    Image,
    0.0,
    0.0,
    100.0,
    100.0,
    "data:image/svg+xml;base64," + b64,
  )
  let pdf = scene_to_pdf(sc)
  let content = pdf_test_content(pdf)
  assert_true(pdf.contains("/XObject << /Im0 "))
  assert_true(content.contains("/Im0 Do"))
  assert_true(content.split("W n").collect().length() >= 3)
  assert_true(content.contains("Q\n"))
  let sc2 = new_scene()
  let svg_none = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 10 10'><image href='" +
    png +
    "' x='0' y='0' width='10' height='10'/><rect x='2' y='2' width='4' height='4' fill='#00ff00'/></svg>"
  let b642 = drawio_base64(@utf8.encode(svg_none))
  let _ = add_shape(
    sc2,
    Image,
    0.0,
    0.0,
    100.0,
    100.0,
    "data:image/svg+xml;base64," + b642,
  )
  let pdf2 = scene_to_pdf(sc2)
  assert_true(pdf2.contains("/XObject << /Im0 "))
  assert_true(pdf_test_content(pdf2).contains("/Im0 Do"))
}
