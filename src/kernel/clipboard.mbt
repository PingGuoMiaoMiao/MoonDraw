// Copy / duplicate helpers.
//
// Kept in the kernel so the behaviour is testable without a DOM: the editor
// only has to hold the resulting shapes in its clipboard.

///|
/// Shapes and edges captured by copy / duplicate.
pub struct Clipboard {
  shapes : Array[Shape]
  edges : Array[Edge]
}

///|
/// A fresh, empty clipboard.
pub fn empty_clipboard() -> Clipboard {
  Clipboard::{ shapes: [], edges: [], }
}

///|
/// Number of shapes currently on the clipboard.
pub fn clipboard_len(cb : Clipboard) -> Int32 {
  cb.shapes.length()
}

///|
/// Deep-copy the given shapes plus any edge whose both ends are also copied.
///
/// The copies keep their own ids (they are not inserted anywhere yet); the
/// caller reassigns ids when pasting.
pub fn copy_selection(scene : Scene, ids : Array[Int32]) -> Clipboard {
  let shapes : Array[Shape] = []
  let edges : Array[Edge] = []
  for id in ids {
    match find_shape(scene, id) {
      Some(s) =>
        shapes.push(Shape::{
          id: s.id,
          kind: s.kind,
          x: s.x,
          y: s.y,
          w: s.w,
          h: s.h,
          text: s.text,
          fill: s.fill,
          stroke: s.stroke,
          group: s.group,
          data: s.data.copy(),
          start: s.start,
          end: s.end,
          lane: s.lane,
          angle: s.angle,
          stroke_width: s.stroke_width,
          text_color: s.text_color,
        })
      None => ()
    }
  }
  for e in scene.edges {
    if ids.contains(e.from) && ids.contains(e.to) {
      let via_copy : Array[(Double, Double)] = []
      for p in e.via {
        via_copy.push(p)
      }
      edges.push(Edge::{
        id: e.id,
        from: e.from,
        to: e.to,
        label: e.label,
        via: via_copy,
        stroke: e.stroke,
        dashed: e.dashed,
        arrow_start: e.arrow_start,
        arrow_end: e.arrow_end,
        stroke_width: e.stroke_width,
        routing: e.routing,
        from_port: e.from_port,
        to_port: e.to_port,
      })
    }
  }
  Clipboard::{ shapes, edges, }
}

///| Paste a clipboard into `scene` at an offset, returning the new shape ids.

///|
/// Groups are remapped so a copied group stays internally grouped.
pub fn paste_clipboard(
  scene : Scene,
  cb : Clipboard,
  dx : Double,
  dy : Double,
) -> Array[Int32] {
  let id_map : Array[(Int32, Int32)] = []
  let group_map : Array[(Int32, Int32)] = []
  let new_ids : Array[Int32] = []
  for s in cb.shapes {
    let kind = s.kind
    let ns = add_shape(scene, kind, s.x + dx, s.y + dy, s.w, s.h, s.text)
    ns.restyle(s.fill, s.stroke)
    for v in s.data {
      ns.data.push(v)
    }
    if s.start != 0.0 || s.end != 0.0 {
      ns.set_span(s.start, s.end, s.lane)
    }
    if s.angle != 0.0 {
      ns.set_angle(s.angle)
    }
    if s.stroke_width > 0.0 {
      ns.set_border_width(s.stroke_width)
    }
    if s.text_color.length() > 0 {
      ns.set_text_color(s.text_color)
    }
    if s.group != 0 {
      // first copy of this group gets a fresh id
      let mut mapped = 0
      for gm in group_map {
        if gm.0 == s.group {
          mapped = gm.1
        }
      }
      if mapped == 0 {
        mapped = max_group_id(scene) + group_map.length() + 1
        group_map.push((s.group, mapped))
      }
      ns.set_group(mapped)
    }
    id_map.push((s.id, ns.id))
    new_ids.push(ns.id)
  }
  for e in cb.edges {
    let mut from = -1
    let mut to = -1
    for m in id_map {
      if m.0 == e.from {
        from = m.1
      }
      if m.0 == e.to {
        to = m.1
      }
    }
    if from >= 0 && to >= 0 {
      let ne = add_edge(scene, from, to, e.label)
      ne.set_stroke(e.stroke)
      ne.set_dashed(e.dashed)
      ne.set_arrows(e.arrow_start, e.arrow_end)
      ne.set_stroke_width(e.stroke_width)
      ne.set_routing(e.routing)
      ne.set_ports(e.from_port, e.to_port)
      for p in e.via {
        ne.via.push((p.0 + dx, p.1 + dy))
      }
    }
  }
  new_ids
}

///|
/// Move every given shape by a delta (used by arrow-key nudging).
pub fn nudge_shapes(
  scene : Scene,
  ids : Array[Int32],
  dx : Double,
  dy : Double,
) -> Unit {
  for id in ids {
    match find_shape(scene, id) {
      Some(s) => {
        s.x = s.x + dx
        s.y = s.y + dy
      }
      None => ()
    }
  }
}

///|
/// Largest group id currently in use, or 0 when nothing is grouped.
fn max_group_id(scene : Scene) -> Int32 {
  let mut m = 0
  for s in scene.shapes {
    if s.group > m {
      m = s.group
    }
  }
  m
}
