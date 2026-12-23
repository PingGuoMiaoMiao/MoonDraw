// Camera math shared by the kernel and every front end. Pure functions.

///|
/// World x to screen x under the camera (zoom + pan).
pub fn sx(v : View, wx : Double) -> Double {
  wx * v.zoom + v.cam_x
}

///|
/// World y to screen y under the camera.
pub fn sy(v : View, wy : Double) -> Double {
  wy * v.zoom + v.cam_y
}

///|
/// Screen x back to world x (inverse of `sx`).
pub fn wx_of(v : View, x : Double) -> Double {
  (x - v.cam_x) / v.zoom
}

///|
/// Screen y back to world y (inverse of `sy`).
pub fn wy_of(v : View, y : Double) -> Double {
  (y - v.cam_y) / v.zoom
}
