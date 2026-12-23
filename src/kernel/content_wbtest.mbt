// Tests for the three non-diagram content builders.

///|
test "parse a numeric series" {
  let s = parse_series("一月,12\n二月,30\n三月:18")
  assert_eq(s.labels.length(), 3)
  assert_eq(s.values.length(), 3)
  assert_eq(s.labels[0], "一月")
  assert_eq(s.values[1], 30.0)
  assert_eq(s.values[2], 18.0)
}

///|
test "series skips bad lines and comments" {
  let s = parse_series("# 注释\n\n坏行\n好,5\n")
  assert_eq(s.values.length(), 1)
  assert_eq(s.values[0], 5.0)
}

///|
test "number parser handles signs and decimals" {
  assert_eq(parse_number("42"), Some(42.0))
  assert_eq(parse_number("-3.5"), Some(-3.5))
  assert_eq(parse_number("+0.25"), Some(0.25))
  assert_eq(parse_number("abc"), None)
  assert_eq(parse_number("1.2.3"), None)
}

///|
test "chart shape carries the series" {
  let sc = new_scene()
  let s = parse_series("a,10\nb,20")
  let chart = add_chart(sc, s, "bar", 0.0, 0.0, 300.0, 180.0)
  assert_eq(chart.data.length(), 2)
  assert_eq(chart_max(chart), 20.0)
  let labels = chart_labels(chart)
  assert_eq(labels.length(), 2)
  assert_eq(labels[1], "b")
  assert_eq(kind_name(chart.kind), "chart")
}

///|
test "a stroke keeps its polyline and bounding box" {
  let sc = new_scene()
  let pts = [10.0, 10.0, 40.0, 60.0, 80.0, 20.0]
  let st = add_stroke(sc, pts, "#e2162a")
  assert_true(st.data.length() >= 6)
  assert_eq(st.x, 10.0)
  assert_eq(st.y, 10.0)
  assert_eq(st.w, 70.0)
  assert_eq(st.h, 50.0)
  assert_eq(kind_name(st.kind), "stroke")
  assert_eq(st.stroke, "#e2162a")
}

///|
test "gantt tasks parse and lay out as bars" {
  let tasks = parse_gantt("设计,0,3\n开发,3,5\n测试,8,2")
  assert_eq(tasks.length(), 3)
  assert_eq(tasks[0].name, "设计")
  assert_eq(tasks[1].start, 3.0)
  assert_eq(tasks[2].duration, 2.0)
  let sc = new_scene()
  add_gantt(sc, tasks, 0.0, 0.0, 400.0)
  // one label + one bar per task, plus the time axis ticks
  assert_true(sc.shapes.length() >= 6)
  let mut bars = 0
  for s in sc.shapes {
    match s.kind {
      GanttBar => bars = bars + 1
      _ => ()
    }
  }
  assert_eq(bars, 3)
}

///|
test "gantt bars are proportional to the timeline" {
  let tasks = parse_gantt("a,0,5\nb,5,5")
  let sc = new_scene()
  add_gantt(sc, tasks, 0.0, 0.0, 100.0)
  let widths : Array[Double] = []
  for s in sc.shapes {
    match s.kind {
      GanttBar => widths.push(s.w)
      _ => ()
    }
  }
  assert_eq(widths.length(), 2)
  assert_true(absd(widths[0] - widths[1]) < 0.001)
  assert_true(widths[0] > 40.0 && widths[0] < 60.0)
}

///|
test "artboard is the largest rectangle" {
  let sc = new_scene()
  let art = add_artboard(sc, "A4", 794.0, 1123.0)
  let _ = add_shape(sc, Rect, 40.0, 40.0, 100.0, 60.0, "small")
  match artboard_bounds(sc) {
    Some(b) => {
      assert_eq(b.0, art.x)
      assert_eq(b.2, art.x + 794.0)
    }
    None => fail("expected artboard")
  }
}

///|
test "no artboard yields none" {
  let sc = new_scene()
  assert_true(artboard_bounds(sc) is None)
}

///|
test "new kinds survive a JSON round-trip" {
  let sc = new_scene()
  let s = parse_series("a,1\nb,2")
  let _ = add_chart(sc, s, "line", 0.0, 0.0, 200.0, 120.0)
  let tasks = parse_gantt("x,0,2")
  add_gantt(sc, tasks, 0.0, 200.0, 300.0)
  let _ = add_artboard(sc, "frame", 400.0, 300.0)
  let json = scene_to_json(sc)
  // the kernel only serialises; parsing lives in the app package
  assert_true(json.contains("\"kind\":\"chart\""))
  assert_true(json.contains("\"kind\":\"gantt\""))
  assert_true(json.contains("\"kind\":\"rect\""))
}

///|
test "whiteboard strokes parse from text" {
  let src = "# 注释\n20,20 40,60 60,20\n\n10,10 50,50"
  let strokes = parse_strokes(src)
  assert_eq(strokes.length(), 2)
  assert_eq(strokes[0].length(), 6)
  assert_eq(strokes[1].length(), 4)
  assert_eq(strokes[0][2], 40.0)
}

///|
test "strokes shorter than two points are dropped" {
  let strokes = parse_strokes("10,10")
  assert_eq(strokes.length(), 0)
}

///|
test "scene from strokes keeps one shape per stroke" {
  let strokes = parse_strokes("10,10 50,50\n100,100 200,150")
  let sc = scene_from_strokes(strokes, "#e2162a")
  assert_eq(sc.shapes.length(), 2)
  for s in sc.shapes {
    assert_eq(kind_name(s.kind), "stroke")
    assert_eq(s.stroke, "#e2162a")
  }
}

///|
test "payload fields survive serialisation" {
  let sc = new_scene()
  let s = parse_series("a,1\nb,2\nc,3")
  let _ = add_chart(sc, s, "line", 0.0, 0.0, 200.0, 120.0)
  let tasks = parse_gantt("x,0,2")
  add_gantt(sc, tasks, 0.0, 200.0, 300.0)
  let json = scene_to_json(sc)
  assert_true(json.contains("\"data\":[1,2,3]"))
  assert_true(json.contains("\"start\":0"))
  assert_true(json.contains("\"lane\":0"))
}

///|
test "chaikin smoothing keeps endpoints and multiplies points" {
  let src = [0.0, 0.0, 10.0, 10.0, 20.0, 0.0]
  let out = smooth_points(src, 1)
  // 3 points -> 2 + (n-1)*2 = 6 points
  assert_eq(out.length(), 12)
  assert_eq(out[0], 0.0)
  assert_eq(out[1], 0.0)
  assert_eq(out[out.length() - 2], 20.0)
  assert_eq(out[out.length() - 1], 0.0)
}

///|
test "smoothing a straight line keeps it straight" {
  let src = [0.0, 0.0, 10.0, 0.0, 20.0, 0.0, 30.0, 0.0]
  let out = smooth_points(src, 2)
  let mut i = 1
  while i < out.length() {
    assert_true(absd(out[i]) < 0.001)
    i = i + 2
  }
}

///|
test "short strokes are returned untouched" {
  let src = [0.0, 0.0, 5.0, 5.0]
  assert_eq(smooth_points(src, 3).length(), 4)
  assert_eq(smooth_points(src, 0).length(), 0 + src.length())
}

///|
test "strokes in the scene are smoothed" {
  let sc = new_scene()
  let raw = [0.0, 0.0, 10.0, 20.0, 20.0, 0.0]
  let st = add_stroke(sc, raw, "#171717")
  // two smoothing passes over 3 points -> more than the raw 6 numbers
  assert_true(st.data.length() > 6)
}

///|
test "gantt gets a time axis" {
  let tasks = parse_gantt("a,0,5\nb,5,10")
  let sc = new_scene()
  add_gantt(sc, tasks, 0.0, 0.0, 300.0)
  let mut axes = 0
  for s in sc.shapes {
    match s.kind {
      GanttAxis => axes = axes + 1
      _ => ()
    }
  }
  assert_true(axes >= 3)
}

///|
test "tick count stays readable" {
  assert_eq(choose_tick_count(1.0), 2)
  assert_true(choose_tick_count(14.0) >= 2 && choose_tick_count(14.0) <= 8)
  assert_true(choose_tick_count(100.0) <= 8)
}

///|
test "JSON reader parses the moondraw subset" {
  let src = "{\"shapes\":[{\"id\":1,\"kind\":\"round\",\"x\":10,\"y\":20,\"w\":30,\"h\":40,\"text\":\"hi\",\"fill\":\"#fff\",\"stroke\":\"#000\"}],\"edges\":[],\"next_id\":2}"
  match parse_json_text(src) {
    Some(v) => {
      let sc = scene_from_json_val(v)
      assert_eq(sc.shapes.length(), 1)
      assert_eq(sc.shapes[0].x, 10.0)
      assert_eq(sc.shapes[0].text, "hi")
      assert_eq(kind_name(sc.shapes[0].kind), "round")
      assert_eq(sc.next_id, 2)
    }
    None => fail("expected parsed json")
  }
}

///|
test "JSON reader rejects malformed input" {
  assert_true(parse_json_text("{") is None)
  assert_true(parse_json_text("not json") is None)
  assert_true(parse_json_text("{\"a\":}") is None)
  assert_true(parse_json_text("") is None)
}

///|
test "JSON reader round-trips a built scene" {
  let sc = new_scene()
  let _ = add_shape(sc, Round, 5.0, 6.0, 70.0, 40.0, "节点")
  let s2 = add_shape(sc, Diamond, 200.0, 6.0, 80.0, 50.0, "判断")
  let _ = add_edge(sc, 1, s2.id, "是")
  let json = scene_to_json(sc)
  match parse_json_text(json) {
    Some(v) => {
      let back = scene_from_json_val(v)
      assert_eq(back.shapes.length(), 2)
      assert_eq(back.edges.length(), 1)
      assert_eq(back.shapes[0].text, "节点")
      assert_eq(back.edges[0].label, "是")
    }
    None => fail("expected round-trip")
  }
}

///|
test "payload fields survive the kernel reader" {
  let sc = new_scene()
  let series = parse_series("a,1\nb,2")
  let _ = add_chart(sc, series, "bar", 0.0, 0.0, 200.0, 100.0)
  let json = scene_to_json(sc)
  match parse_json_text(json) {
    Some(v) => {
      let back = scene_from_json_val(v)
      assert_eq(back.shapes[0].data.length(), 2)
      assert_eq(back.shapes[0].data[1], 2.0)
    }
    None => fail("expected payload round-trip")
  }
}

///|
test "chart ticks use a nice step" {
  let t1 = chart_ticks(42.0)
  assert_true(t1.length() >= 3)
  // 42 with target 5 -> step 10 -> 10, 20, 30, 40
  assert_true(absd(t1[0] - 10.0) < 0.001)
  assert_true(absd(t1[3] - 40.0) < 0.001)
  // labels are whole numbers
  assert_eq(tick_label(t1[0]), "10")
  assert_eq(tick_label(t1[3]), "40")
}

///|
test "ticks stay sane for small and large maxima" {
  let small = chart_ticks(3.0)
  assert_true(small.length() >= 2)
  assert_true(small[0] > 0.0 && small[0] <= 3.0)
  let large = chart_ticks(1000.0)
  assert_true(large.length() >= 3)
  assert_true(large.length() <= 12)
  for v in large {
    assert_true(v > 0.0)
  }
}

///|
test "zero or negative maxima produce no ticks" {
  assert_eq(chart_ticks(0.0).length(), 0)
  assert_eq(chart_ticks(-5.0).length(), 0)
}

///|
test "bar chart svg carries gridlines and axis labels" {
  let sc = new_scene()
  let series = parse_series("a,10\nb,42\nc,25")
  let _ = add_chart(sc, series, "bar", 0.0, 0.0, 300.0, 200.0)
  let svg = scene_to_svg(sc)
  assert_true(svg.contains("<line"))
  assert_true(svg.contains(">20</text>") || svg.contains(">20<"))
}

///|
test "gantt dependency column parses and becomes edges" {
  let tasks = parse_gantt(
    "设计,0,3\n开发,3,5,设计\n测试,8,2,开发;设计",
  )
  assert_eq(tasks.length(), 3)
  assert_eq(tasks[0].deps.length(), 0)
  assert_eq(tasks[1].deps.length(), 1)
  assert_eq(tasks[1].deps[0], "设计")
  assert_eq(tasks[2].deps.length(), 2)
  let sc = new_scene()
  add_gantt(sc, tasks, 0.0, 0.0, 400.0)
  assert_eq(sc.edges.length(), 3)
  for e in sc.edges {
    match (find_shape(sc, e.from), find_shape(sc, e.to)) {
      (Some(a), Some(b)) => {
        assert_eq(kind_name(a.kind), "gantt")
        assert_eq(kind_name(b.kind), "gantt")
      }
      _ => fail("gantt edge references a missing bar")
    }
  }
  let svg = scene_to_svg(sc)
  assert_true(svg.contains("<polyline"))
}

///|
test "multi-series chart parses header and encodes series-major" {
  let s = parse_series(
    "月份,营收,成本\n一月,12,8\n二月,30,20\n三月,18,14",
  )
  assert_eq(s.labels.length(), 3)
  assert_eq(s.names.length(), 2)
  assert_eq(s.names[0], "营收")
  assert_eq(s.values.length(), 3)
  assert_eq(s.values[1], 30.0)
  assert_eq(s.columns.length(), 2)
  assert_eq(s.columns[1][2], 14.0)
  let sc = new_scene()
  let chart = add_chart(sc, s, "bar", 0.0, 0.0, 300.0, 200.0)
  assert_eq(chart.data.length(), 6)
  assert_eq(chart.data[0], 12.0)
  assert_eq(chart.data[3], 8.0)
  assert_eq(chart_type(chart), "bar")
  assert_eq(chart_labels(chart).length(), 3)
  assert_eq(chart_series_names(chart).length(), 2)
  assert_eq(chart_series_count(chart), 2)
  assert_eq(chart_value(chart, 1, 2), 14.0)
  assert_eq(chart_max(chart), 30.0)
  assert_true(chart.text.contains("||营收|成本"))
  let csv = chart_to_csv(chart)
  assert_true(csv.contains("标签,营收,成本"))
  let back = parse_series(csv)
  assert_eq(back.labels.length(), 3)
  assert_eq(back.columns.length(), 2)
  assert_eq(back.columns[1][1], 20.0)
}

///|
test "multi-series chart without header gets default names and svg legend" {
  let s = parse_series("a,1,5\nb,2,6")
  assert_eq(s.names.length(), 2)
  assert_eq(s.names[0], "系列 1")
  let sc = new_scene()
  let _ = add_chart(sc, s, "line", 0.0, 0.0, 300.0, 200.0)
  let svg = scene_to_svg(sc)
  assert_true(svg.contains("<polyline"))
  assert_true(svg.contains("系列 1"))
  assert_true(svg.contains(chart_color(0)))
  assert_true(svg.contains(chart_color(1)))
  let sc2 = new_scene()
  let _ = add_chart(sc2, s, "bar", 0.0, 0.0, 300.0, 200.0)
  let svg2 = scene_to_svg(sc2)
  assert_true(svg2.contains(chart_color(1)))
  assert_true(svg2.contains("系列 2"))
}

///|
test "chart_to_csv emits editable text without a trailing newline" {
  let sc = new_scene()
  let s = parse_series("a,10\nb,20")
  let chart = add_chart(sc, s, "bar", 0.0, 0.0, 200.0, 100.0)
  assert_eq(chart_to_csv(chart), "a,10\nb,20")
  let sc2 = new_scene()
  let s2 = parse_series("k,x,y\na,1,2\nb,3,4")
  let chart2 = add_chart(sc2, s2, "line", 0.0, 0.0, 200.0, 100.0)
  assert_eq(chart_to_csv(chart2), "标签,x,y\na,1,2\nb,3,4")
}
