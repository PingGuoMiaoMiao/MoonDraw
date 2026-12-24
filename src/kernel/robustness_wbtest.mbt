// Robustness / property-style tests: Mermaid round-trips, JSON reader edge
// cases, and routing invariants over a small obstacle grid.

///|
test "mermaid round-trip: every supported shape and edge label" {
  let kinds : Array[ShapeKind] = [
    Rect,
    Round,
    Diamond,
    Ellipse,
    Circle,
    Parallelogram,
    Hexagon,
    Cylinder,
  ]
  let texts : Array[String] = [
    "开始(1)", "a]b|c", "判断?", "椭圆", "圆", "平行/四边", "六边",
    "圆柱",
  ]
  let labels : Array[String] = [
    "是", "否", "a,b", "下一步", "x/y", "-", "结束",
  ]
  let sc = new_scene()
  for i = 0; i < kinds.length(); i = i + 1 {
    let _ = add_shape(
      sc,
      kinds[i],
      i.to_double() * 200.0,
      0.0,
      140.0,
      60.0,
      texts[i],
    )
  }
  for i = 0; i + 1 < kinds.length(); i = i + 1 {
    let _ = add_edge(sc, i + 1, i + 2, labels[i])
  }
  let out = scene_to_mermaid(sc)
  let doc = parse_mermaid(out)
  assert_eq(doc.nodes.length(), kinds.length())
  for i = 0; i < kinds.length(); i = i + 1 {
    assert_eq(doc.nodes[i].key, "N" + (i + 1).to_string())
    assert_eq(doc.nodes[i].text, texts[i])
    assert_eq(kind_name(doc.nodes[i].kind), kind_name(kinds[i]))
  }
  assert_eq(doc.edges.length(), labels.length())
  for i = 0; i < labels.length(); i = i + 1 {
    assert_eq(doc.edges[i].from, "N" + (i + 1).to_string())
    assert_eq(doc.edges[i].to, "N" + (i + 2).to_string())
    assert_eq(doc.edges[i].label, labels[i])
  }
}

///|
test "mermaid export sanitises quotes, pipes and newlines" {
  let sc = new_scene()
  let _ = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "a\"b\nc")
  let _ = add_shape(sc, Round, 200.0, 0.0, 100.0, 60.0, "d")
  let _ = add_edge(sc, 1, 2, "x|y\nz")
  let out = scene_to_mermaid(sc)
  let doc = parse_mermaid(out)
  assert_eq(doc.nodes[0].text, "a'b c")
  assert_eq(doc.edges[0].label, "x'y z")
}

///|
test "mermaid parser tolerates CRLF, semicolons and comment lines" {
  let src = "flowchart LR\r\n\r\n%% comment\r\nA[开始] --> B(结束);\r\n B --- C\r\n C -.->|标签| A\r\n"
  let doc = parse_mermaid(src)
  assert_eq(dir_name(doc.direction), "LR")
  assert_eq(doc.nodes.length(), 3)
  assert_eq(doc.edges.length(), 3)
  assert_eq(doc.edges[0].from, "A")
  assert_eq(doc.edges[0].to, "B")
  assert_eq(doc.edges[2].label, "标签")
}

///|
test "json reader rejects malformed payloads" {
  let bad : Array[String] = [
    "", "{", "{\"a\":}", "{\"a\":1,}", "[1,2,]", "[1 2]", "\"unterminated", "tru",
    "nul", "{\"a\" 1}", "{\"a\":1} extra", "null null", "{\"a\":1 \"b\":2}",
  ]
  for s in bad {
    assert_true(parse_json_text(s) is None)
  }
}

///|
test "json reader handles escapes, unknown fields and max id" {
  let src =
    #|{"shapes":[{"id":7,"kind":"round","x":-1.5,"y":2.25,"w":10,"h":20,"text":"a\"b\\c\nd\te","fill":"#fff","stroke":"#000","extra":{"ignored":[true,false,null]}}],"edges":[{"id":9,"from":7,"to":7,"label":"x\\y\"z"}],"next_id":99}
  match parse_json_text(src) {
    Some(v) => {
      let sc = scene_from_json_val(v)
      assert_eq(sc.shapes.length(), 1)
      let s = sc.shapes[0]
      assert_eq(s.id, 7)
      assert_eq(s.text, "a\"b\\c\nd\te")
      assert_eq(s.x, -1.5)
      assert_eq(s.y, 2.25)
      assert_eq(kind_name(s.kind), "round")
      assert_eq(sc.edges.length(), 1)
      assert_eq(sc.edges[0].label, "x\\y\"z")
      // next_id is recomputed from max(id) + 1, not trusted from the file.
      assert_eq(sc.next_id, 10)
    }
    None => fail("expected escaped JSON to parse")
  }
}

///|
test "scene json round-trip keeps special text and chart payloads" {
  let sc = new_scene()
  let s = add_shape(sc, Round, 0.0, 0.0, 100.0, 60.0, "a\"b\\c\nd")
  s.set_group(3)
  s.set_angle(45.0)
  let series = parse_series("k,A,B\nx,1,2\ny,3,4")
  let chart = add_chart(sc, series, "bar", 0.0, 100.0, 200.0, 120.0)
  let edge = add_edge(sc, s.id, chart.id, "l\"x\\y\nz")
  edge.via.push((12.5, 34.5))
  let json = scene_to_json(sc)
  match parse_json_text(json) {
    Some(v) => {
      let back = scene_from_json_val(v)
      assert_eq(back.shapes.length(), 2)
      assert_eq(back.shapes[0].text, "a\"b\\c\nd")
      assert_eq(back.shapes[0].group, 3)
      assert_eq(back.shapes[0].angle, 45.0)
      assert_eq(back.shapes[1].data.length(), 4)
      assert_true(back.shapes[1].text.contains("||A|B"))
      assert_eq(back.edges.length(), 1)
      assert_eq(back.edges[0].label, "l\"x\\y\nz")
      assert_eq(back.edges[0].via.length(), 1)
      assert_eq(back.edges[0].via[0], (12.5, 34.5))
      assert_eq(back.next_id, 4)
    }
    None => fail("expected round-trip JSON to parse")
  }
}

///|
test "json reader handles large decimal values" {
  let src =
    #|{"shapes":[{"id":1,"kind":"rect","x":-1234567.89,"y":9876543.21,"w":0.5,"h":0.25}],"edges":[]}
  match parse_json_text(src) {
    Some(v) => {
      let sc = scene_from_json_val(v)
      assert_eq(sc.shapes[0].x, -1234567.89)
      assert_eq(sc.shapes[0].y, 9876543.21)
      assert_eq(sc.shapes[0].w, 0.5)
      assert_true(parse_json_text("1e3") is None)
    }
    None => fail("expected large decimals to parse")
  }
}

///|
fn on_border_of(s : Shape, p : (Double, Double)) -> Bool {
  absd(p.0 - s.x) < 0.01 ||
  absd(p.0 - (s.x + s.w)) < 0.01 ||
  absd(p.1 - s.y) < 0.01 ||
  absd(p.1 - (s.y + s.h)) < 0.01
}

///|
test "routing invariants hold across an obstacle grid" {
  let sc = new_scene()
  let shapes : Array[Shape] = []
  for row = 0; row < 3; row = row + 1 {
    for col = 0; col < 2; col = col + 1 {
      shapes.push(
        add_shape(
          sc,
          Rect,
          col.to_double() * 260.0,
          row.to_double() * 140.0,
          120.0,
          60.0,
          row.to_string() + "," + col.to_string(),
        ),
      )
    }
  }
  for i = 0; i < shapes.length(); i = i + 1 {
    for j = i + 1; j < shapes.length(); j = j + 1 {
      let a = shapes[i]
      let b = shapes[j]
      let pts = route_avoiding(sc, a, b)
      assert_true(pts.length() >= 2)
      assert_true(on_border_of(a, pts[0]))
      assert_true(on_border_of(b, pts[pts.length() - 1]))
      for k = 0; k + 1 < pts.length(); k = k + 1 {
        let p = pts[k]
        let q = pts[k + 1]
        assert_true(absd(p.0 - q.0) < 0.001 || absd(p.1 - q.1) < 0.001)
        assert_true(absd(p.0 - q.0) > 0.001 || absd(p.1 - q.1) > 0.001)
      }
      for other in sc.shapes {
        if other.id != a.id && other.id != b.id {
          assert_false(polyline_hits(pts, other))
        }
      }
    }
  }
}
