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
  assert_true(pdf.contains("[6 4] 0 d"))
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
  assert_true(pdf.contains(" cm\n"))
  assert_true(pdf.contains("q\n"))
  assert_true(pdf.contains("Q\n"))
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
  assert_true(pdf.contains("/Subtype /Image"))
  assert_true(pdf.contains("/FlateDecode"))
  assert_true(
    pdf.contains(
      "/DecodeParms [null << /Predictor 15 /Colors 3 /BitsPerComponent 8 /Columns 1 >>]",
    ),
  )
  assert_true(pdf.contains("/DCTDecode"))
  assert_true(pdf.contains("/XObject << /Im0 7 0 R /Im1 8 0 R >>"))
  assert_true(pdf.contains("/Im0 Do"))
  assert_true(pdf.contains("/Im1 Do"))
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
