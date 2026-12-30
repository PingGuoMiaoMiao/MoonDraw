///|
/// Shape kinds supported by the editor.
pub(all) enum ShapeKind {
  Rect
  Round
  Diamond
  Ellipse
  Text
  Parallelogram
  Hexagon
  Cylinder
  Document
  Circle
  /// Upright triangle (merge / warning shape).
  Triangle
  /// Five-pointed star badge.
  Star
  /// Raster/SVG image; `text` holds the URL or data URI.
  Image
  // --- non-diagram content; same Scene, different payload ---
  /// A chart (bar / line). `data` holds the series.
  Chart
  /// A freehand stroke. `points` holds the polyline.
  Stroke
  /// A gantt bar spanning `start`..`end` on a shared timeline.
  GanttBar
  /// A gantt time-axis tick: a hairline plus a label, at position `start`.
  GanttAxis
}

///|
/// A diagram node.
pub(all) struct Shape {
  mut id : Int32
  kind : ShapeKind
  mut x : Double
  mut y : Double
  mut w : Double
  mut h : Double
  mut text : String
  mut fill : String
  mut stroke : String
  mut group : Int32
  /// Chart series, stroke polyline, or empty. Interpreted by `kind`.
  mut data : Array[Double]
  /// Gantt start/end in abstract time units (0..100), unused otherwise.
  mut start : Double
  mut end : Double
  /// Gantt row (0-based), used to stack bars.
  mut lane : Int32
  /// Rotation in degrees, clockwise, about the shape centre. 0 = upright.
  mut angle : Double
  /// Outline width; 0 means the default 1.5.
  mut stroke_width : Double
  /// Text colour; empty means the default (#171717, or #0070f3 for Text).
  mut text_color : String
}

///|
/// A directed connector between two nodes. `via` holds optional user-placed
/// orthogonal waypoints (empty = automatic routing).
pub(all) struct Edge {
  mut id : Int32
  mut from : Int32
  mut to : Int32
  mut label : String
  mut via : Array[(Double, Double)]
  /// Optional custom stroke colour; empty means the default grey.
  mut stroke : String
  /// Dashed connector line.
  mut dashed : Bool
  /// Draw an arrow head at the source / target end.
  mut arrow_start : Bool
  mut arrow_end : Bool
  /// Line width; 0 means the default 1.6.
  mut stroke_width : Double
  /// Routing style: "" (orthogonal), "straight" or "curve".
  mut routing : String
  /// Fixed endpoint anchors: "" (auto) or top/right/bottom/left.
  mut from_port : String
  mut to_port : String
}

///|
/// The document.
pub(all) struct Scene {
  mut shapes : Array[Shape]
  mut edges : Array[Edge]
  mut next_id : Int32
}

///|
/// A camera: world -> screen is `world * zoom + cam`.
pub(all) struct View {
  cam_x : Double
  cam_y : Double
  zoom : Double
}
