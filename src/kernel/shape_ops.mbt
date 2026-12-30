// Mutators for shape/edge fields. Kept in the kernel so the data types stay
// mutable only through named operations, and so the kernel owns the semantics
// of "moving", "resizing" and "relabelling".

///|
/// Set a shape's outline width; 0 restores the default 1.5.
pub fn Shape::set_border_width(self : Shape, width : Double) -> Unit {
  self.stroke_width = if width < 0.0 || width != width { 0.0 } else { width }
}

///|
/// Set a shape's text colour; empty restores the default.
pub fn Shape::set_text_color(self : Shape, color : String) -> Unit {
  self.text_color = color
}

///|
/// Move a shape to the given top-left position.
pub fn Shape::place(self : Shape, x : Double, y : Double) -> Unit {
  self.x = x
  self.y = y
}

///|
/// Resize a shape to the given width and height.
pub fn Shape::resize_to(self : Shape, w : Double, h : Double) -> Unit {
  self.w = w
  self.h = h
}

///|
/// Replace a shape's label text.
pub fn Shape::set_text(self : Shape, text : String) -> Unit {
  self.text = text
}

///|
/// Set both the fill and the stroke colour.
pub fn Shape::restyle(self : Shape, fill : String, stroke : String) -> Unit {
  self.fill = fill
  self.stroke = stroke
}

///|
/// Give a shape a new id (used when pasting copies).
pub fn Shape::reassign_id(self : Shape, id : Int32) -> Unit {
  self.id = id
}

///|
/// Replace an edge label.
pub fn Edge::set_label(self : Edge, label : String) -> Unit {
  self.label = label
}

///|
/// Give an edge a new id.
pub fn Edge::reassign_id(self : Edge, id : Int32) -> Unit {
  self.id = id
}

///|
/// Change the two endpoints of an edge (used by endpoint dragging).
pub fn Edge::reconnect(self : Edge, from : Int32, to : Int32) -> Unit {
  self.from = from
  self.to = to
}

///|
/// Set a custom stroke colour; empty restores the default grey.
pub fn Edge::set_stroke(self : Edge, color : String) -> Unit {
  self.stroke = color
}

///|
/// Toggle a dashed connector line.
pub fn Edge::set_dashed(self : Edge, dashed : Bool) -> Unit {
  self.dashed = dashed
}

///|
/// Choose which ends of the edge carry an arrow head.
pub fn Edge::set_arrows(self : Edge, start : Bool, end_ : Bool) -> Unit {
  self.arrow_start = start
  self.arrow_end = end_
}

///|
/// Set the connector line width; 0 restores the default 1.6.
pub fn Edge::set_stroke_width(self : Edge, width : Double) -> Unit {
  self.stroke_width = if width < 0.0 || width != width { 0.0 } else { width }
}

///|
/// Set the routing style (empty = orthogonal).
pub fn Edge::set_routing(self : Edge, routing : String) -> Unit {
  self.routing = routing
}

///|
/// Set fixed endpoint anchors (empty = automatic side).
pub fn Edge::set_ports(
  self : Edge,
  from_port : String,
  to_port : String,
) -> Unit {
  self.from_port = from_port
  self.to_port = to_port
}

///|
/// Assign the shape to a group (0 = ungrouped).
pub fn Shape::set_group(self : Shape, group : Int32) -> Unit {
  self.group = group
}

///|
/// Replace the shape's numeric payload (chart values, stroke points).
pub fn Shape::set_data(self : Shape, data : Array[Double]) -> Unit {
  self.data = data
}

///|
/// Set a gantt bar's start, end and lane.
pub fn Shape::set_span(
  self : Shape,
  start : Double,
  end_ : Double,
  lane : Int32,
) -> Unit {
  self.start = start
  self.end = end_
  self.lane = lane
}

///|
/// Set the rotation in degrees, normalised to [0, 360).
pub fn Shape::set_angle(self : Shape, degrees : Double) -> Unit {
  let mut a = degrees
  while a < 0.0 {
    a = a + 360.0
  }
  while a >= 360.0 {
    a = a - 360.0
  }
  self.angle = a
}

///|
/// Rotate by a delta and normalise.
pub fn Shape::rotate_by(self : Shape, delta : Double) -> Unit {
  self.set_angle(self.angle + delta)
}
