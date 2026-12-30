// Obstacle-aware routing tests.

///|
fn mk_scene() -> Scene {
  new_scene()
}

///|
test "a clear route is left untouched" {
  let sc = mk_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "a")
  let b = add_shape(sc, Rect, 400.0, 0.0, 100.0, 60.0, "b")
  let pts = route_avoiding(sc, a, b)
  let base = route(a, b)
  assert_eq(pts.length(), base.length())
  assert_eq(pts[0].0, base[0].0)
  assert_eq(pts[3].0, base[3].0)
}

///|
test "an obstacle on the straight path forces a detour" {
  let sc = mk_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 80.0, 50.0, "a")
  let b = add_shape(sc, Rect, 400.0, 0.0, 80.0, 50.0, "b")
  // sits right between them, on the same row
  let blocker = add_shape(sc, Rect, 200.0, 0.0, 100.0, 50.0, "blocker")
  let base = route(a, b)
  assert_true(polyline_hits(base, blocker))
  let pts = route_avoiding(sc, a, b)
  assert_false(polyline_hits(pts, blocker))
  // still an orthogonal path with the same endpoints
  assert_eq(pts.length(), 4)
  for i = 0; i + 1 < pts.length(); i = i + 1 {
    let p = pts[i]
    let q = pts[i + 1]
    assert_true(absd(p.0 - q.0) < 0.001 || absd(p.1 - q.1) < 0.001)
  }
}

///|
test "detour clears every blocker, not just the first" {
  let sc = mk_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 80.0, 50.0, "a")
  let b = add_shape(sc, Rect, 600.0, 0.0, 80.0, 50.0, "b")
  let b1 = add_shape(sc, Rect, 200.0, 0.0, 80.0, 50.0, "b1")
  let b2 = add_shape(sc, Rect, 400.0, 0.0, 80.0, 50.0, "b2")
  let pts = route_avoiding(sc, a, b)
  assert_false(polyline_hits(pts, b1))
  assert_false(polyline_hits(pts, b2))
}

///|
test "vertical neighbours detour through the sides" {
  let sc = mk_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 80.0, 50.0, "a")
  let b = add_shape(sc, Rect, 0.0, 300.0, 80.0, 50.0, "b")
  let blocker = add_shape(sc, Rect, 0.0, 150.0, 80.0, 50.0, "blocker")
  let pts = route_avoiding(sc, a, b)
  assert_false(polyline_hits(pts, blocker))
  assert_eq(pts.length(), 4)
}

///|
test "terminals never count as obstacles for their own edge" {
  let sc = mk_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "a")
  let b = add_shape(sc, Rect, 120.0, 0.0, 100.0, 60.0, "b")
  // adjacent shapes: the base route brushes both boxes but must not detour
  let pts = route_avoiding(sc, a, b)
  assert_eq(pts.length(), 4)
}

///|
test "touching boxes do not trigger a detour" {
  let sc = mk_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "a")
  let b = add_shape(sc, Rect, 300.0, 0.0, 100.0, 60.0, "b")
  // sits exactly on the edge line but far above it
  let _ = add_shape(sc, Rect, 180.0, -200.0, 100.0, 60.0, "above")
  let pts = route_avoiding(sc, a, b)
  let base = route(a, b)
  assert_eq(pts[1].1, base[1].1)
}

///|
test "a blocked preferred corridor falls back to the clear side" {
  let sc = new_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 80.0, 50.0, "a")
  let b = add_shape(sc, Rect, 600.0, 0.0, 80.0, 50.0, "b")
  let blocker = add_shape(sc, Rect, 200.0, 0.0, 80.0, 50.0, "blocker")
  // Sits on the old "above" corridor (y = -24) but not on the base path.
  let top_block = add_shape(sc, Rect, 100.0, -45.0, 300.0, 20.0, "top")
  let pts = route_avoiding(sc, a, b)
  assert_false(polyline_hits(pts, blocker))
  assert_false(polyline_hits(pts, top_block))
  for i = 0; i + 1 < pts.length(); i = i + 1 {
    let p = pts[i]
    let q = pts[i + 1]
    assert_true(absd(p.0 - q.0) < 0.001 || absd(p.1 - q.1) < 0.001)
  }
}

///|
test "grid fallback clears corridors blocked on both sides" {
  let sc = new_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 80.0, 50.0, "a")
  let b = add_shape(sc, Rect, 600.0, 0.0, 80.0, 50.0, "b")
  let blocker = add_shape(sc, Rect, 200.0, 0.0, 100.0, 50.0, "blocker")
  let top_wall = add_shape(sc, Rect, -100.0, -40.0, 900.0, 12.0, "top")
  let bottom_wall = add_shape(sc, Rect, -100.0, 70.0, 900.0, 12.0, "bottom")
  let pts = route_avoiding(sc, a, b)
  assert_false(polyline_hits(pts, blocker))
  assert_false(polyline_hits(pts, top_wall))
  assert_false(polyline_hits(pts, bottom_wall))
  assert_true(pts.length() >= 4)
  for i = 0; i + 1 < pts.length(); i = i + 1 {
    let p = pts[i]
    let q = pts[i + 1]
    assert_true(absd(p.0 - q.0) < 0.001 || absd(p.1 - q.1) < 0.001)
  }
  // Endpoints stay on the terminal borders.
  let start = pts[0]
  let last = pts[pts.length() - 1]
  assert_true(
    absd(start.0 - a.x) < 0.001 ||
    absd(start.0 - (a.x + a.w)) < 0.001 ||
    absd(start.1 - a.y) < 0.001 ||
    absd(start.1 - (a.y + a.h)) < 0.001,
  )
  assert_true(
    absd(last.0 - b.x) < 0.001 ||
    absd(last.0 - (b.x + b.w)) < 0.001 ||
    absd(last.1 - b.y) < 0.001 ||
    absd(last.1 - (b.y + b.h)) < 0.001,
  )
}

///|
test "vertical grid fallback also clears walls on both sides" {
  let sc = new_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 80.0, 50.0, "a")
  let b = add_shape(sc, Rect, 0.0, 600.0, 80.0, 50.0, "b")
  let blocker = add_shape(sc, Rect, 0.0, 200.0, 80.0, 100.0, "blocker")
  let left_wall = add_shape(sc, Rect, -40.0, -100.0, 12.0, 900.0, "left")
  let right_wall = add_shape(sc, Rect, 110.0, -100.0, 12.0, 900.0, "right")
  let pts = route_avoiding(sc, a, b)
  assert_false(polyline_hits(pts, blocker))
  assert_false(polyline_hits(pts, left_wall))
  assert_false(polyline_hits(pts, right_wall))
  for i = 0; i + 1 < pts.length(); i = i + 1 {
    let p = pts[i]
    let q = pts[i + 1]
    assert_true(absd(p.0 - q.0) < 0.001 || absd(p.1 - q.1) < 0.001)
  }
}

///|
test "parallel edges fan out along terminal borders" {
  let sc = new_scene()
  let _ = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "a")
  let _ = add_shape(sc, Rect, 400.0, 0.0, 100.0, 60.0, "b")
  let e1 = add_edge(sc, 1, 2, "")
  let e2 = add_edge(sc, 1, 2, "")
  let e3 = add_edge(sc, 2, 1, "")
  let r1 = route_edge(sc, e1)
  let r2 = route_edge(sc, e2)
  let r3 = route_edge(sc, e3)
  assert_eq(r1.length(), 4)
  assert_eq(r2.length(), 4)
  assert_eq(r3.length(), 4)
  assert_true(absd(r1[0].1 - r2[0].1) > 1.0)
  assert_true(absd(r2[0].1 - r3[0].1) > 1.0)
  assert_true(absd(r1[0].1 - r3[0].1) > 1.0)
  assert_true(absd(r2[0].1 - 30.0) < 0.01)
  for r in [r1, r2, r3] {
    assert_true(absd(r[0].0 - 100.0) < 0.01 || absd(r[0].0 - 400.0) < 0.01)
    assert_true(r[0].1 >= 0.0 && r[0].1 <= 60.0)
    assert_true(r[3].1 >= 0.0 && r[3].1 <= 60.0)
    for i = 0; i + 1 < r.length(); i = i + 1 {
      assert_true(
        absd(r[i].0 - r[i + 1].0) < 0.001 || absd(r[i].1 - r[i + 1].1) < 0.001,
      )
    }
  }
}

///|
test "edge waypoints produce an orthogonal path through the point" {
  let sc = new_scene()
  let _ = add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "a")
  let _ = add_shape(sc, Rect, 400.0, 200.0, 100.0, 60.0, "b")
  let e = add_edge(sc, 1, 2, "")
  e.via.push((230.0, 140.0))
  let pts = route_edge(sc, e)
  assert_true(pts.length() >= 3)
  let mut best = 1.0e9
  for i = 0; i + 1 < pts.length(); i = i + 1 {
    let p = pts[i]
    let q = pts[i + 1]
    assert_true(absd(p.0 - q.0) < 0.001 || absd(p.1 - q.1) < 0.001)
    let d = seg_dist2(230.0, 140.0, p.0, p.1, q.0, q.1)
    if d < best {
      best = d
    }
  }
  assert_true(best < 0.01)
  let start = pts[0]
  let last = pts[pts.length() - 1]
  assert_true(
    absd(start.0) < 0.01 ||
    absd(start.0 - 100.0) < 0.01 ||
    absd(start.1) < 0.01 ||
    absd(start.1 - 60.0) < 0.01,
  )
  assert_true(
    absd(last.0 - 400.0) < 0.01 ||
    absd(last.0 - 500.0) < 0.01 ||
    absd(last.1 - 200.0) < 0.01 ||
    absd(last.1 - 260.0) < 0.01,
  )
}

///|
test "congestion aware routing avoids overlapping edge trunks" {
  let sc = new_scene()
  let a = add_shape(sc, Rect, 0.0, 0.0, 80.0, 50.0, "A")
  let b = add_shape(sc, Rect, 400.0, 0.0, 80.0, 50.0, "B")
  let c = add_shape(sc, Rect, 0.0, 200.0, 80.0, 50.0, "C")
  let d = add_shape(sc, Rect, 400.0, 200.0, 80.0, 50.0, "D")
  let other = route(c, b)
  let avoid : Array[(Double, Double, Double, Double)] = []
  for i = 0; i + 1 < other.length(); i = i + 1 {
    let p = other[i]
    let q = other[i + 1]
    avoid.push((p.0, p.1, q.0, q.1))
  }
  let plain = route(a, d)
  assert_true(path_congestion(plain, avoid) > 0.0)
  let routed = route_avoiding_with(sc, a, d, avoid)
  assert_true(routed.length() >= 2)
  assert_true(path_congestion(routed, avoid) < path_congestion(plain, avoid))
  assert_false(polyline_hits(routed, b))
  assert_false(polyline_hits(routed, c))
}

///|
test "route_edge spreads overlapping branches using congestion penalty" {
  let sc = new_scene()
  let _ = add_shape(sc, Rect, 0.0, 0.0, 80.0, 50.0, "A")
  let _ = add_shape(sc, Rect, 400.0, 0.0, 80.0, 50.0, "B")
  let _ = add_shape(sc, Rect, 400.0, 120.0, 80.0, 50.0, "C")
  let e1 = add_edge(sc, 1, 2, "")
  let e2 = add_edge(sc, 1, 3, "")
  let r1 = route_edge(sc, e1)
  let r2 = route_edge(sc, e2)
  let a1 : Array[(Double, Double, Double, Double)] = []
  for i = 0; i + 1 < r1.length(); i = i + 1 {
    a1.push((r1[i].0, r1[i].1, r1[i + 1].0, r1[i + 1].1))
  }
  let a2 : Array[(Double, Double, Double, Double)] = []
  for i = 0; i + 1 < r2.length(); i = i + 1 {
    a2.push((r2[i].0, r2[i].1, r2[i + 1].0, r2[i + 1].1))
  }
  assert_true(r1.length() >= 2)
  assert_true(r2.length() >= 2)
  assert_true(path_congestion(r1, a2) == 0.0)
  assert_true(path_congestion(r2, a1) == 0.0)
  assert_true(absd(r1[1].1 - 25.0) > 1.0)
  assert_true(absd(r2[1].1 - 25.0) > 1.0)
}
