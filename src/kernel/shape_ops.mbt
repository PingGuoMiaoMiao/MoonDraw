// Mutators for shape/edge fields. Kept in the kernel so the data types stay
// mutable only through named operations, and so the kernel owns the semantics
// of "moving", "resizing" and "relabelling".

///|
pub fn Shape::place(self : Shape, x : Double, y : Double) -> Unit {
  self.x = x
  self.y = y
}

///|
pub fn Shape::resize_to(self : Shape, w : Double, h : Double) -> Unit {
  self.w = w
  self.h = h
}

///|
pub fn Shape::set_text(self : Shape, text : String) -> Unit {
  self.text = text
}

///|
pub fn Shape::restyle(self : Shape, fill : String, stroke : String) -> Unit {
  self.fill = fill
  self.stroke = stroke
}

///|
pub fn Shape::reassign_id(self : Shape, id : Int32) -> Unit {
  self.id = id
}

///|
pub fn Edge::set_label(self : Edge, label : String) -> Unit {
  self.label = label
}

///|
pub fn Edge::reassign_id(self : Edge, id : Int32) -> Unit {
  self.id = id
}

///|
pub fn Shape::set_group(self : Shape, group : Int32) -> Unit {
  self.group = group
}

///|
pub fn Shape::set_data(self : Shape, data : Array[Double]) -> Unit {
  self.data = data
}

///|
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
