// Copy / paste / nudge behaviour.

///|
/// Build a small scene: two connected shapes plus one loose shape.
fn cb_scene() -> Scene {
  let sc = new_scene()
  let a = add_shape(sc, Round, 10.0, 10.0, 80.0, 40.0, "A")
  let b = add_shape(sc, Rect, 200.0, 10.0, 80.0, 40.0, "B")
  let _ = add_shape(sc, Ellipse, 10.0, 120.0, 60.0, 60.0, "C")
  let _ = add_edge(sc, a.id, b.id, "e")
  sc
}

///|
test "copy takes the shapes and only internal edges" {
  let sc = cb_scene()
  let cb = copy_selection(sc, [1, 2])
  assert_eq(clipboard_len(cb), 2)
  // the edge 1->2 has both ends copied, so it comes along
  assert_eq(cb.edges.length(), 1)
  // copying a single node drops the edge
  let cb2 = copy_selection(sc, [1])
  assert_eq(cb2.shapes.length(), 1)
  assert_eq(cb2.edges.length(), 0)
}

///|
test "copy is deep: editing the original does not touch the clipboard" {
  let sc = cb_scene()
  let cb = copy_selection(sc, [1])
  let orig = find_shape(sc, 1).unwrap()
  orig.set_text("changed")
  orig.set_angle(45.0)
  assert_eq(cb.shapes[0].text, "A")
  assert_eq(cb.shapes[0].angle, 0.0)
}

///|
test "paste creates new ids and applies the offset" {
  let sc = cb_scene()
  let before = sc.shapes.length()
  let cb = copy_selection(sc, [1, 2])
  let ids = paste_clipboard(sc, cb, 20.0, 30.0)
  assert_eq(ids.length(), 2)
  assert_eq(sc.shapes.length(), before + 2)
  // new ids must all differ from the originals
  assert_true(!ids.contains(1))
  assert_true(!ids.contains(2))
  let pasted = find_shape(sc, ids[0]).unwrap()
  assert_eq(pasted.text, "A")
  assert_eq(pasted.x, 30.0)
  assert_eq(pasted.y, 40.0)
}

///|
test "paste carries the internal edge with remapped endpoints" {
  let sc = cb_scene()
  let edges_before = sc.edges.length()
  let cb = copy_selection(sc, [1, 2])
  let ids = paste_clipboard(sc, cb, 0.0, 100.0)
  assert_eq(sc.edges.length(), edges_before + 1)
  let new_edge = sc.edges[sc.edges.length() - 1]
  assert_true(ids.contains(new_edge.from))
  assert_true(ids.contains(new_edge.to))
  assert_eq(new_edge.label, "e")
}

///|
test "pasting twice yields independent copies" {
  let sc = cb_scene()
  let cb = copy_selection(sc, [1])
  let first = paste_clipboard(sc, cb, 10.0, 0.0)
  let second = paste_clipboard(sc, cb, 20.0, 0.0)
  assert_true(first[0] != second[0])
  let a = find_shape(sc, first[0]).unwrap()
  let b = find_shape(sc, second[0]).unwrap()
  a.set_text("only-first")
  assert_eq(b.text, "A")
}

///|
test "copying a group keeps the copies grouped under a fresh id" {
  let sc = new_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 50.0, 50.0, "a")
  let b = add_shape(sc, Rect, 100.0, 0.0, 50.0, 50.0, "b")
  a.set_group(7)
  b.set_group(7)
  let cb = copy_selection(sc, [a.id, b.id])
  let ids = paste_clipboard(sc, cb, 0.0, 200.0)
  let na = find_shape(sc, ids[0]).unwrap()
  let nb = find_shape(sc, ids[1]).unwrap()
  // both copies share one group id, and it is not the original 7
  assert_true(na.group == nb.group)
  assert_true(na.group != 7)
  assert_true(na.group > 0)
}

///|
test "payload fields survive a copy" {
  let sc = new_scene()
  let series = parse_series("a,3\nb,7")
  let chart = add_chart(sc, series, "bar", 0.0, 0.0, 200.0, 100.0)
  let cb = copy_selection(sc, [chart.id])
  let ids = paste_clipboard(sc, cb, 0.0, 50.0)
  let copy = find_shape(sc, ids[0]).unwrap()
  assert_eq(copy.data.length(), 2)
  assert_eq(copy.data[1], 7.0)
  assert_eq(chart_type(copy), "bar")
}

///|
test "nudge moves exactly the given shapes" {
  let sc = cb_scene()
  nudge_shapes(sc, [1], 5.0, -3.0)
  let a = find_shape(sc, 1).unwrap()
  let b = find_shape(sc, 2).unwrap()
  assert_eq(a.x, 15.0)
  assert_eq(a.y, 7.0)
  // untouched
  assert_eq(b.x, 200.0)
  assert_eq(b.y, 10.0)
}

///|
test "nudging several shapes keeps their relative layout" {
  let sc = cb_scene()
  let x1 = find_shape(sc, 1).unwrap().x
  let x2 = find_shape(sc, 2).unwrap().x
  nudge_shapes(sc, [1, 2], 10.0, 0.0)
  let d1 = find_shape(sc, 1).unwrap().x - x1
  let d2 = find_shape(sc, 2).unwrap().x - x2
  assert_eq(d1, 10.0)
  assert_eq(d2, 10.0)
}

///|
test "copying an unknown id yields an empty clipboard" {
  let sc = cb_scene()
  let cb = copy_selection(sc, [999])
  assert_eq(clipboard_len(cb), 0)
  assert_eq(cb.edges.length(), 0)
}
