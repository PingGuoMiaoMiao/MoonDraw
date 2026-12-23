// Mermaid export + parser extension round-trip tests.

///|
test "mermaid export: shapes, ids and labels" {
  let sc = new_scene()
  let _ = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "开始")
  let _ = add_shape(sc, Diamond, 0.0, 100.0, 100.0, 60.0, "判断")
  let _ = add_shape(sc, Round, 0.0, 200.0, 100.0, 60.0, "处理")
  let _ = add_shape(sc, Ellipse, 0.0, 300.0, 100.0, 60.0, "结束")
  let _ = add_edge(sc, 1, 2, "")
  let _ = add_edge(sc, 2, 3, "是")
  let out = scene_to_mermaid(sc)
  assert_true(out.has_prefix("flowchart TD\n"))
  assert_true(out.contains("N1[开始]"))
  assert_true(out.contains("N2{判断}"))
  assert_true(out.contains("N3(处理)"))
  assert_true(out.contains("N4((结束))"))
  assert_true(out.contains("N1 --> N2"))
  assert_true(out.contains("N2 -->|是| N3"))
  let doc = parse_mermaid(out)
  assert_eq(doc.nodes.length(), 4)
  assert_eq(doc.nodes[0].text, "开始")
  assert_eq(kind_name(doc.nodes[1].kind), "diamond")
  assert_eq(kind_name(doc.nodes[2].kind), "round")
  assert_eq(kind_name(doc.nodes[3].kind), "ellipse")
  assert_eq(doc.edges.length(), 2)
  assert_eq(doc.edges[1].label, "是")
}

///|
test "mermaid export: extended shapes round-trip" {
  let sc = new_scene()
  let _ = add_shape(sc, Parallelogram, 0.0, 0.0, 100.0, 60.0, "输入")
  let _ = add_shape(sc, Hexagon, 0.0, 100.0, 100.0, 60.0, "准备")
  let _ = add_shape(sc, Cylinder, 0.0, 200.0, 100.0, 60.0, "数据库")
  let _ = add_shape(sc, Circle, 0.0, 300.0, 100.0, 60.0, "圆")
  let _ = add_edge(sc, 1, 4, "完成")
  let out = scene_to_mermaid(sc)
  assert_true(out.contains("N1[/输入/]"))
  assert_true(out.contains("N2{{准备}}"))
  assert_true(out.contains("N3[(数据库)]"))
  assert_true(out.contains("N4(((圆)))"))
  let doc = parse_mermaid(out)
  assert_eq(doc.nodes.length(), 4)
  assert_eq(kind_name(doc.nodes[0].kind), "parallelogram")
  assert_eq(kind_name(doc.nodes[1].kind), "hexagon")
  assert_eq(kind_name(doc.nodes[2].kind), "cylinder")
  assert_eq(kind_name(doc.nodes[3].kind), "circle")
  assert_eq(doc.nodes[0].text, "输入")
  assert_eq(doc.nodes[2].text, "数据库")
  assert_eq(doc.nodes[3].text, "圆")
  assert_eq(doc.edges.length(), 1)
  assert_eq(doc.edges[0].label, "完成")
}

///|
test "mermaid export: direction header is explicit" {
  let sc = new_scene()
  let _ = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "A")
  let out = scene_to_mermaid_dir(sc, LeftRight)
  assert_true(out.has_prefix("flowchart LR\n"))
  let doc = parse_mermaid(out)
  assert_eq(dir_name(doc.direction), "LR")
}

///|
test "mermaid export: brackets and pipes in text are quoted" {
  let sc = new_scene()
  let _ = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "a]b|c")
  let out = scene_to_mermaid(sc)
  assert_true(out.contains("N1[\"a]b|c\"]"))
  let doc = parse_mermaid(out)
  assert_eq(doc.nodes.length(), 1)
  assert_eq(doc.nodes[0].text, "a]b|c")
}

///|
test "mermaid export: skips chart, stroke and gantt content" {
  let sc = new_scene()
  let _ = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "A")
  let _ = add_shape(sc, Chart, 0.0, 0.0, 100.0, 60.0, "bar|x")
  let _ = add_shape(sc, Stroke, 0.0, 0.0, 100.0, 60.0, "")
  let _ = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "B")
  let _ = add_edge(sc, 1, 2, "")
  let _ = add_edge(sc, 1, 3, "")
  let _ = add_edge(sc, 1, 4, "ok")
  let out = scene_to_mermaid(sc)
  assert_false(out.contains("N2"))
  assert_false(out.contains("N3"))
  assert_true(out.contains("N4[B]"))
  assert_true(out.contains("N1 -->|ok| N4"))
  let doc = parse_mermaid(out)
  assert_eq(doc.nodes.length(), 2)
  assert_eq(doc.edges.length(), 1)
  assert_eq(doc.edges[0].label, "ok")
}

///|
test "mermaid parse: quoted brackets and %% text" {
  let doc = parse_mermaid(
    "flowchart TD\n A[\"x]y\"] --> B[100%% done]\n %% comment line\n B --> C",
  )
  assert_eq(doc.nodes.length(), 3)
  assert_eq(doc.nodes[0].text, "x]y")
  assert_eq(doc.nodes[1].text, "100%% done")
  assert_eq(doc.edges.length(), 2)
}
