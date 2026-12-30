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

///|
/// Camera after a two-finger gesture: the world point under the old midpoint
/// `(cx - dx, cy - dy)` stays under the new midpoint `(cx, cy)` while zoom
/// scales by `scale` (clamped to [0.25, 3.0]).
pub fn pinch_view(
  v : View,
  dx : Double,
  dy : Double,
  scale : Double,
  cx : Double,
  cy : Double,
) -> View {
  let old_cx = cx - dx
  let old_cy = cy - dy
  let wx = (old_cx - v.cam_x) / v.zoom
  let wy = (old_cy - v.cam_y) / v.zoom
  let s = if scale > 0.0 && scale == scale { scale } else { 1.0 }
  let mut nz = v.zoom * s
  if nz < 0.25 {
    nz = 0.25
  }
  if nz > 3.0 {
    nz = 3.0
  }
  View::{ cam_x: cx - wx * nz, cam_y: cy - wy * nz, zoom: nz, }
}
