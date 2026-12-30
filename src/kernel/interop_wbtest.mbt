// Image shapes, draw.io XML interop and PDF export tests.

///|
test "image shape exports svg <image> and round-trips json" {
  let sc = new_scene()
  let _ = add_shape(
    sc,
    Image,
    10.0,
    20.0,
    120.0,
    80.0,
    "https://example.com/a.png?x=1&y=2",
  )
  assert_eq(kind_name(Image), "image")
  assert_true(kind_from_name("image") is Image)
  let svg = scene_to_svg(sc)
  assert_true(svg.contains("<image"))
  assert_true(svg.contains("href=\"https://example.com/a.png?x=1&amp;y=2\""))
  assert_false(svg.contains(">https://"))
  let json = scene_to_json(sc)
  match parse_json_text(json) {
    Some(v) => {
      let back = scene_from_json_val(v)
      assert_eq(back.shapes.length(), 1)
      assert_eq(kind_name(back.shapes[0].kind), "image")
      assert_eq(back.shapes[0].text, "https://example.com/a.png?x=1&y=2")
    }
    None => fail("expected image json to parse")
  }
}

///|
test "drawio export/import round-trips shapes, styles, edges and via" {
  let sc = new_scene()
  let a = add_shape(sc, Round, 10.0, 20.0, 120.0, 60.0, "开始 & <go>")
  a.restyle("#ffeeee", "#cc0000")
  let b = add_shape(sc, Diamond, 300.0, 120.0, 140.0, 80.0, "判断")
  let _ = add_shape(
    sc,
    Image,
    0.0,
    0.0,
    10.0,
    10.0,
    "data:image/png;base64,AAAA",
  )
  let e = add_edge(sc, a.id, b.id, "是")
  e.via.push((200.0, 50.0))
  e.via.push((240.0, 100.0))
  let xml = scene_to_drawio(sc)
  assert_true(xml.contains("<mxfile"))
  assert_true(xml.contains("value=\"开始 &amp; &lt;go&gt;\""))
  assert_true(xml.contains("fillColor=#ffeeee"))
  assert_true(xml.contains("<Array as=\"points\">"))
  assert_true(xml.contains("shape=image"))
  assert_true(xml.contains("data:image/png%3Bbase64,AAAA"))
  let back = parse_drawio(xml)
  assert_eq(back.shapes.length(), 3)
  assert_eq(kind_name(back.shapes[2].kind), "image")
  assert_eq(back.shapes[2].text, "data:image/png;base64,AAAA")
  assert_eq(back.shapes[0].text, "开始 & <go>")
  assert_eq(kind_name(back.shapes[0].kind), "round")
  assert_eq(back.shapes[0].fill, "#ffeeee")
  assert_eq(back.shapes[0].stroke, "#cc0000")
  assert_eq(back.shapes[0].x, 10.0)
  assert_eq(kind_name(back.shapes[1].kind), "diamond")
  assert_eq(back.edges.length(), 1)
  assert_eq(back.edges[0].label, "是")
  assert_eq(back.edges[0].via.length(), 2)
  assert_eq(back.edges[0].via[0], (200.0, 50.0))
  assert_eq(back.edges[0].via[1], (240.0, 100.0))
}

///|
test "drawio import reads HTML values and geometry" {
  let xml =
    #|<mxfile><diagram><mxGraphModel><root><mxCell id="0"/><mxCell id="1" parent="0"/><mxCell id="2" value="&lt;div&gt;开始&lt;/div&gt;" style="rounded=1;fillColor=#ffeeee;strokeColor=#cc0000;" vertex="1" parent="1"><mxGeometry x="10" y="20" width="120" height="60" as="geometry"/></mxCell><mxCell id="3" value="结束" style="ellipse;" vertex="1" parent="1"><mxGeometry x="200" y="20" width="100" height="60" as="geometry"/></mxCell><mxCell id="4" value="label" edge="1" parent="1" source="2" target="3"/></root></mxGraphModel></diagram></mxfile>
  let sc = parse_drawio(xml)
  assert_eq(sc.shapes.length(), 2)
  assert_eq(sc.shapes[0].text, "开始")
  assert_eq(kind_name(sc.shapes[0].kind), "round")
  assert_eq(sc.shapes[0].fill, "#ffeeee")
  assert_eq(sc.shapes[0].stroke, "#cc0000")
  assert_eq(sc.shapes[0].x, 10.0)
  assert_eq(sc.shapes[0].y, 20.0)
  assert_eq(kind_name(sc.shapes[1].kind), "ellipse")
  assert_eq(sc.edges.length(), 1)
  assert_eq(sc.edges[0].from, sc.shapes[0].id)
  assert_eq(sc.edges[0].to, sc.shapes[1].id)
  assert_eq(sc.edges[0].label, "label")
}

///|
test "pdf export is a structurally valid single-page document" {
  let sc = new_scene()
  let _ = add_shape(sc, Round, 0.0, 0.0, 120.0, 60.0, "开始")
  let _ = add_shape(sc, Diamond, 200.0, 0.0, 120.0, 60.0, "判断")
  let _ = add_edge(sc, 1, 2, "是")
  let pdf = scene_to_pdf(sc)
  assert_true(pdf.has_prefix("%PDF-1.4\n"))
  assert_true(pdf.has_suffix("%%EOF\n"))
  assert_true(pdf.contains("/Type /Page"))
  assert_true(pdf.contains("/MediaBox [0 0 "))
  assert_true(pdf.contains("/BaseFont /STSong-Light"))
  // UTF-16BE hex for 开始 (U+5F00 U+59CB).
  assert_true(pdf.contains("/Filter [/ASCII85Decode /FlateDecode]"))
  assert_true(pdf_test_content(pdf).contains("5F0059CB"))
  // The xref offset in startxref points at the xref table.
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
