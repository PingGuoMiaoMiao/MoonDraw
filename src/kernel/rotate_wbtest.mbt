// Rotation: field, normalisation, hit testing and handle placement.

///|
test "angle defaults to zero and survives normalisation" {
  let sc = new_scene()
  let s = add_shape(sc, Rect, 0.0, 0.0, 100.0, 50.0, "a")
  assert_eq(s.angle, 0.0)
  s.set_angle(370.0)
  assert_true(absd(s.angle - 10.0) < 0.001)
  s.set_angle(-30.0)
  assert_true(absd(s.angle - 330.0) < 0.001)
  s.rotate_by(60.0)
  assert_true(absd(s.angle - 30.0) < 0.001)
}

///|
test "rotating a point by 90 degrees maps centre-relative axes" {
  // (10,0) around (0,0), clockwise on screen -> (0,10)
  let p = rotate_point(10.0, 0.0, 0.0, 0.0, 90.0)
  assert_true(absd(p.0) < 0.001)
  assert_true(absd(p.1 - 10.0) < 0.001)
  // full turn is identity
  let q = rotate_point(3.0, 4.0, 0.0, 0.0, 360.0)
  assert_true(absd(q.0 - 3.0) < 0.001)
  assert_true(absd(q.1 - 4.0) < 0.001)
}

///|
test "hit testing follows the rotation" {
  let sc = new_scene()
  // tall box: 20 wide, 200 high
  let s = add_shape(sc, Rect, 0.0, 0.0, 20.0, 200.0, "tall")
  let cx = center_x(s)
  let cy = center_y(s)
  // a point far to the right of the centre is outside an upright box
  assert_false(hit_shape(s, cx + 90.0, cy))
  // rotate 90 degrees: the box now extends horizontally, so it hits
  s.set_angle(90.0)
  assert_true(hit_shape(s, cx + 90.0, cy))
  // and the point that used to be inside (above centre) is now outside
  assert_false(hit_shape(s, cx, cy - 90.0))
}

///|
test "handles rotate with the shape" {
  let sc = new_scene()
  let s = add_shape(sc, Rect, 0.0, 0.0, 100.0, 100.0, "sq")
  let tl = handle_pos(s, 0)
  assert_true(absd(tl.0 - 0.0) < 0.001)
  assert_true(absd(tl.1 - 0.0) < 0.001)
  s.set_angle(90.0)
  let tl2 = handle_pos(s, 0)
  // rotating the top-left corner 90 degrees about the centre moves it to the
  // top-right of the bounding box
  assert_true(absd(tl2.0 - 100.0) < 0.001)
  assert_true(absd(tl2.1 - 0.0) < 0.001)
}

///|
test "angle serialises only when non-zero" {
  let sc = new_scene()
  let s = add_shape(sc, Rect, 0.0, 0.0, 10.0, 10.0, "x")
  let plain = scene_to_json(sc)
  assert_false(plain.contains("angle"))
  s.set_angle(45.0)
  let rotated = scene_to_json(sc)
  assert_true(rotated.contains("\"angle\":45"))
}

///|
test "angle round-trips through the kernel reader" {
  let sc = new_scene()
  let s = add_shape(sc, Round, 5.0, 5.0, 80.0, 40.0, "节点")
  s.set_angle(30.0)
  match parse_json_text(scene_to_json(sc)) {
    Some(v) => {
      let back = scene_from_json_val(v)
      assert_true(absd(back.shapes[0].angle - 30.0) < 0.001)
    }
    None => fail("expected parse")
  }
}

///|
test "diamond hit testing still works when rotated" {
  let sc = new_scene()
  let d = add_shape(sc, Diamond, 0.0, 0.0, 100.0, 100.0, "d")
  let cx = center_x(d)
  let cy = center_y(d)
  assert_true(hit_shape(d, cx, cy))
  d.set_angle(45.0)
  // centre is always inside regardless of rotation
  assert_true(hit_shape(d, cx, cy))
}

///|
test "rotated shapes are wrapped in an SVG transform group" {
  let sc = new_scene()
  let s = add_shape(sc, Rect, 100.0, 100.0, 80.0, 40.0, "r")
  let plain = scene_to_svg(sc)
  assert_false(plain.contains("rotate("))
  s.set_angle(30.0)
  let rotated = scene_to_svg(sc)
  assert_true(rotated.contains("rotate(30"))
  assert_true(rotated.contains("</g>"))
  // the centre used for rotation is the shape centre
  assert_true(rotated.contains("140"))
  assert_true(rotated.contains("120"))
}

///|
test "upright shapes get no transform group" {
  let sc = new_scene()
  let _ = add_shape(sc, Rect, 0.0, 0.0, 50.0, 50.0, "a")
  let _ = add_shape(sc, Round, 100.0, 0.0, 50.0, 50.0, "b")
  assert_false(scene_to_svg(sc).contains("rotate("))
}
