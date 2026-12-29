// Built-in diagram templates inserted from the editor's insert menu.
//
// Templates are plain scene fragments: adding one inserts ordinary shapes and
// edges with fresh ids, fully editable afterwards.

///|
/// Insert a built-in template (`flow`, `org` or `mindmap`) at `(ox, oy)` and
/// return the new shape ids (empty for an unknown template name).
pub fn add_template(
  scene : Scene,
  name : String,
  ox : Double,
  oy : Double,
) -> Array[Int32] {
  let ids : Array[Int32] = []
  if name == "flow" {
    let s1 = add_shape(scene, Round, ox + 240.0, oy, 140.0, 56.0, "开始")
    let s2 = add_shape(
      scene,
      Diamond,
      ox + 230.0,
      oy + 110.0,
      160.0,
      84.0,
      "条件判断",
    )
    let s3 = add_shape(scene, Rect, ox, oy + 250.0, 140.0, 56.0, "处理 A")
    let s4 = add_shape(
      scene,
      Rect,
      ox + 460.0,
      oy + 250.0,
      140.0,
      56.0,
      "处理 B",
    )
    let s5 = add_shape(
      scene,
      Round,
      ox + 240.0,
      oy + 360.0,
      140.0,
      56.0,
      "结束",
    )
    for s in [s1, s2, s3, s4, s5] {
      ids.push(s.id)
    }
    let _ = add_edge(scene, s1.id, s2.id, "")
    let _ = add_edge(scene, s2.id, s3.id, "是")
    let _ = add_edge(scene, s2.id, s4.id, "否")
    let _ = add_edge(scene, s3.id, s5.id, "")
    let _ = add_edge(scene, s4.id, s5.id, "")
  } else if name == "org" {
    let root = add_shape(scene, Round, ox + 240.0, oy, 140.0, 56.0, "负责人")
    let rd = add_shape(
      scene,
      Rect,
      ox + 80.0,
      oy + 130.0,
      140.0,
      56.0,
      "研发部",
    )
    let ds = add_shape(
      scene,
      Rect,
      ox + 400.0,
      oy + 130.0,
      140.0,
      56.0,
      "设计部",
    )
    let be = add_shape(scene, Rect, ox, oy + 260.0, 140.0, 56.0, "后端组")
    let fe = add_shape(
      scene,
      Rect,
      ox + 180.0,
      oy + 260.0,
      140.0,
      56.0,
      "前端组",
    )
    for s in [root, rd, ds, be, fe] {
      ids.push(s.id)
    }
    let _ = add_edge(scene, root.id, rd.id, "")
    let _ = add_edge(scene, root.id, ds.id, "")
    let _ = add_edge(scene, rd.id, be.id, "")
    let _ = add_edge(scene, rd.id, fe.id, "")
  } else if name == "mindmap" {
    let center = add_shape(
      scene,
      Round,
      ox + 240.0,
      oy + 150.0,
      150.0,
      64.0,
      "中心主题",
    )
    let b1 = add_shape(scene, Ellipse, ox, oy + 60.0, 130.0, 52.0, "分支 1")
    let b2 = add_shape(
      scene,
      Ellipse,
      ox + 500.0,
      oy + 60.0,
      130.0,
      52.0,
      "分支 2",
    )
    let b3 = add_shape(scene, Ellipse, ox, oy + 250.0, 130.0, 52.0, "分支 3")
    let b4 = add_shape(
      scene,
      Ellipse,
      ox + 500.0,
      oy + 250.0,
      130.0,
      52.0,
      "分支 4",
    )
    for s in [center, b1, b2, b3, b4] {
      ids.push(s.id)
    }
    let _ = add_edge(scene, center.id, b1.id, "")
    let _ = add_edge(scene, center.id, b2.id, "")
    let _ = add_edge(scene, center.id, b3.id, "")
    let _ = add_edge(scene, center.id, b4.id, "")
  }
  ids
}
