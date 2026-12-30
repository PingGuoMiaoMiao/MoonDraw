///|
/// Absolute value of a Double.
pub fn absd(x : Double) -> Double {
  if x < 0.0 {
    -x
  } else {
    x
  }
}

///|
/// Smaller of two Doubles.
pub fn mind(a : Double, b : Double) -> Double {
  if a < b {
    a
  } else {
    b
  }
}

///|
/// Larger of two Doubles.
pub fn maxd(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

///|
/// Newton iteration, keeps the core free of math imports.
pub fn sqrt_d(x : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  let mut r = if x < 1.0 { 1.0 } else { x }
  for i = 0; i < 28; i = i + 1 {
    r = (r + x / r) * 0.5
  }
  r
}

///|
/// Horizontal centre of a shape in world coordinates.
pub fn center_x(s : Shape) -> Double {
  s.x + s.w * 0.5
}

///|
/// Vertical centre of a shape in world coordinates.
pub fn center_y(s : Shape) -> Double {
  s.y + s.h * 0.5
}

///|
/// Rotate a point about a centre by `degrees` (clockwise, screen coordinates).
pub fn rotate_point(
  px : Double,
  py : Double,
  cx : Double,
  cy : Double,
  degrees : Double,
) -> (Double, Double) {
  if degrees == 0.0 {
    return (px, py)
  }
  let r = degrees * 3.141592653589793 / 180.0
  let c = @math.cos(r)
  let s = @math.sin(r)
  let dx = px - cx
  let dy = py - cy
  (cx + dx * c - dy * s, cy + dx * s + dy * c)
}

///|
/// Map a world point into the shape's unrotated local frame.
pub fn to_local(s : Shape, x : Double, y : Double) -> (Double, Double) {
  if s.angle == 0.0 {
    (x, y)
  } else {
    rotate_point(x, y, center_x(s), center_y(s), 0.0 - s.angle)
  }
}

///|
/// World-space vertices of an upright triangle shape.
pub fn triangle_points(s : Shape) -> Array[(Double, Double)] {
  [(center_x(s), s.y), (s.x + s.w, s.y + s.h), (s.x, s.y + s.h)]
}

///|
/// World-space vertices of a five-pointed star inscribed in the shape box.
pub fn star_points(s : Shape) -> Array[(Double, Double)] {
  let cx = center_x(s)
  let cy = center_y(s)
  let rx = s.w * 0.5
  let ry = s.h * 0.5
  let pts : Array[(Double, Double)] = []
  let pi = 3.141592653589793
  for i = 0; i < 10; i = i + 1 {
    let angle = 0.0 - pi * 0.5 + i.to_double() * pi / 5.0
    let scale = if i % 2 == 0 { 1.0 } else { 0.42 }
    pts.push(
      (cx + @math.cos(angle) * rx * scale, cy + @math.sin(angle) * ry * scale),
    )
  }
  pts
}

///|
/// Ray-casting point-in-polygon test in world coordinates.
fn point_in_polygon(
  pts : Array[(Double, Double)],
  px : Double,
  py : Double,
) -> Bool {
  let n = pts.length()
  if n < 3 {
    return false
  }
  let mut inside = false
  let mut j = n - 1
  for i = 0; i < n; i = i + 1 {
    let xi = pts[i].0
    let yi = pts[i].1
    let xj = pts[j].0
    let yj = pts[j].1
    if (yi > py) != (yj > py) && px < (xj - xi) * (py - yi) / (yj - yi) + xi {
      inside = !inside
    }
    j = i
  }
  inside
}

///|
/// Point-in-shape test in world coordinates (rotation-aware).
pub fn hit_shape(s : Shape, x : Double, y : Double) -> Bool {
  // Undo the rotation first: everything below works on the upright box.
  let p = to_local(s, x, y)
  let x = p.0
  let y = p.1
  let cx = center_x(s)
  let cy = center_y(s)
  let hw = maxd(s.w * 0.5, 1.0)
  let hh = maxd(s.h * 0.5, 1.0)
  match s.kind {
    Diamond => {
      let dx = absd(x - cx) / hw
      let dy = absd(y - cy) / hh
      dx + dy <= 1.12
    }
    Ellipse => {
      let dx = (x - cx) / hw
      let dy = (y - cy) / hh
      dx * dx + dy * dy <= 1.12
    }
    Triangle => point_in_polygon(triangle_points(s), x, y)
    Star => point_in_polygon(star_points(s), x, y)
    _ => x >= s.x && x <= s.x + s.w && y >= s.y && y <= s.y + s.h
  }
}

///| Corner handle position (0 TL, 1 TR, 2 BL, 3 BR) in world coordinates,

///|
/// rotated with the shape so the handles stay on its corners.
pub fn handle_pos(s : Shape, i : Int32) -> (Double, Double) {
  let p = handle_pos_local(s, i)
  rotate_point(p.0, p.1, center_x(s), center_y(s), s.angle)
}

///|
/// Unrotated corner handle position.
fn handle_pos_local(s : Shape, i : Int32) -> (Double, Double) {
  let left = s.x
  let right = s.x + s.w
  let top = s.y
  let bottom = s.y + s.h
  match i {
    0 => (left, top)
    1 => (right, top)
    2 => (left, bottom)
    _ => (right, bottom)
  }
}

///|
/// Orthogonal connector route between two shapes, in world coordinates.
pub fn route(a : Shape, b : Shape) -> Array[(Double, Double)] {
  let acx = center_x(a)
  let acy = center_y(a)
  let bcx = center_x(b)
  let bcy = center_y(b)
  let dx = bcx - acx
  let dy = bcy - acy
  if absd(dx) >= absd(dy) {
    let sx = if dx >= 0.0 { a.x + a.w } else { a.x }
    let ex = if dx >= 0.0 { b.x } else { b.x + b.w }
    if absd(acy - bcy) < 0.001 {
      // Keep four distinct vertices even when the shapes are horizontally
      // aligned: label placement and arrow drawing read pts[1]/pts[2].
      let x1 = sx + (ex - sx) * 0.34
      let x2 = sx + (ex - sx) * 0.66
      [(sx, acy), (x1, acy), (x2, bcy), (ex, bcy)]
    } else {
      let mx = (sx + ex) * 0.5
      [(sx, acy), (mx, acy), (mx, bcy), (ex, bcy)]
    }
  } else {
    let sy = if dy >= 0.0 { a.y + a.h } else { a.y }
    let ey = if dy >= 0.0 { b.y } else { b.y + b.h }
    if absd(acx - bcx) < 0.001 {
      let y1 = sy + (ey - sy) * 0.34
      let y2 = sy + (ey - sy) * 0.66
      [(acx, sy), (acx, y1), (bcx, y2), (bcx, ey)]
    } else {
      let my = (sy + ey) * 0.5
      [(acx, sy), (acx, my), (bcx, my), (bcx, ey)]
    }
  }
}

// ---------------------------------------------------------------------------
// Obstacle-aware routing
//
// The plain `route` above connects two shapes with a 3-segment orthogonal path.
// It ignores everything in between, so a cross-layer edge can cut straight
// through an unrelated node. draw.io solves this with libavoid; this is a
// deliberately small substitute: detect the first obstacle on the straight
// segment and detour around it with one extra jog.
// ---------------------------------------------------------------------------

///| Does an axis-aligned box strictly overlap the open segment a->b?

///|
/// Rectangles that merely touch the endpoints are ignored.
fn segment_hits_box(
  ax : Double,
  ay : Double,
  bx : Double,
  by : Double,
  box : Shape,
) -> Bool {
  segment_hits_box_pad(ax, ay, bx, by, box, 6.0)
}

///|
/// Same test with an explicit clearance: terminals use 0 so a route may leave
/// their border, ordinary obstacles keep the 6px halo.
fn segment_hits_box_pad(
  ax : Double,
  ay : Double,
  bx : Double,
  by : Double,
  box : Shape,
  pad : Double,
) -> Bool {
  let lx = box.x - pad
  let ty = box.y - pad
  let rx = box.x + box.w + pad
  let by2 = box.y + box.h + pad
  let min_x = mind(ax, bx)
  let max_x = maxd(ax, bx)
  let min_y = mind(ay, by)
  let max_y = maxd(ay, by)
  // No overlap of the bounding boxes means no intersection.
  if max_x < lx || min_x > rx || max_y < ty || min_y > by2 {
    return false
  }
  // The segment must actually pass *through* the box interior, not merely
  // share a bounding-box corner (degenerate zero-length segments included).
  let seg_is_horizontal = absd(ay - by) < 0.001
  let seg_is_vertical = absd(ax - bx) < 0.001
  if seg_is_horizontal {
    return ay > ty && ay < by2 && max_x > lx && min_x < rx
  }
  if seg_is_vertical {
    return ax > lx && ax < rx && max_y > ty && min_y < by2
  }
  // Diagonal (shouldn't happen for orthogonal routes, but stay correct).
  let cx = clampd((min_x + max_x) * 0.5, lx + 0.5, rx - 0.5)
  let cy = clampd((min_y + max_y) * 0.5, ty + 0.5, by2 - 0.5)
  cx > lx && cx < rx && cy > ty && cy < by2
}

///|
/// True when any interior point of the polyline falls inside `box`.
fn polyline_hits(pts : Array[(Double, Double)], box : Shape) -> Bool {
  for i = 0; i + 1 < pts.length(); i = i + 1 {
    let a = pts[i]
    let b = pts[i + 1]
    if segment_hits_box(a.0, a.1, b.0, b.1, box) {
      return true
    }
  }
  false
}

///|
/// True when no shape other than the two terminals is crossed by `pts`.
fn path_clear(
  scene : Scene,
  pts : Array[(Double, Double)],
  a : Shape,
  b : Shape,
) -> Bool {
  for s in scene.shapes {
    if s.id != a.id && s.id != b.id && polyline_hits(pts, s) {
      return false
    }
  }
  true
}

///|
/// Four side midpoints of a shape, in world coordinates.
fn shape_ports(s : Shape) -> Array[(Double, Double)] {
  [
    (s.x, center_y(s)),
    (s.x + s.w, center_y(s)),
    (center_x(s), s.y),
    (center_x(s), s.y + s.h),
  ]
}

///|
/// Insertion sort + dedupe (0.5px) for the sparse routing grid.
fn sorted_unique(vals : Array[Double]) -> Array[Double] {
  let a : Array[Double] = []
  for v in vals {
    a.push(v)
  }
  for i = 1; i < a.length(); i = i + 1 {
    let key = a[i]
    let mut j = i - 1
    while j >= 0 && a[j] > key {
      a[j + 1] = a[j]
      j = j - 1
    }
    a[j + 1] = key
  }
  let out : Array[Double] = []
  for v in a {
    if out.length() == 0 || absd(v - out[out.length() - 1]) > 0.5 {
      out.push(v)
    }
  }
  out
}

///|
fn coord_index(xs : Array[Double], v : Double) -> Int32 {
  for i = 0; i < xs.length(); i = i + 1 {
    if absd(xs[i] - v) < 0.05 {
      return i
    }
  }
  -1
}

///|
fn grid_point_blocked(
  scene : Scene,
  a : Shape,
  b : Shape,
  x : Double,
  y : Double,
) -> Bool {
  for s in scene.shapes {
    let pad = if s.id == a.id || s.id == b.id { 0.0 } else { 6.0 }
    if x > s.x - pad &&
      x < s.x + s.w + pad &&
      y > s.y - pad &&
      y < s.y + s.h + pad {
      return true
    }
  }
  false
}

///|
fn grid_segment_clear(
  scene : Scene,
  ax : Double,
  ay : Double,
  bx : Double,
  by : Double,
  a : Shape,
  b : Shape,
) -> Bool {
  for s in scene.shapes {
    let pad = if s.id == a.id || s.id == b.id { 0.0 } else { 6.0 }
    if segment_hits_box_pad(ax, ay, bx, by, s, pad) {
      return false
    }
  }
  true
}

///|
fn route_heap_push(
  states : Array[Int32],
  ds : Array[Double],
  state : Int32,
  d : Double,
) -> Unit {
  states.push(state)
  ds.push(d)
  let mut i = states.length() - 1
  while i > 0 {
    let p = (i - 1) / 2
    if ds[i] < ds[p] {
      let ts = states[i]
      states[i] = states[p]
      states[p] = ts
      let td = ds[i]
      ds[i] = ds[p]
      ds[p] = td
      i = p
    } else {
      break
    }
  }
}

///|
fn route_heap_pop(states : Array[Int32], ds : Array[Double]) -> (Int32, Double) {
  let top_s = states[0]
  let top_d = ds[0]
  let last_s = states.pop().unwrap()
  let last_d = ds.pop().unwrap()
  if states.length() > 0 {
    states[0] = last_s
    ds[0] = last_d
    let mut i = 0
    let n = states.length()
    while true {
      let l = i * 2 + 1
      let r = i * 2 + 2
      let mut m = i
      if l < n && ds[l] < ds[m] {
        m = l
      }
      if r < n && ds[r] < ds[m] {
        m = r
      }
      if m != i {
        let ts = states[i]
        states[i] = states[m]
        states[m] = ts
        let td = ds[i]
        ds[i] = ds[m]
        ds[m] = td
        i = m
      } else {
        break
      }
    }
  }
  (top_s, top_d)
}

///|
/// Add corridor centerlines between adjacent grid coordinates.
fn route_with_midpoints(vals : Array[Double]) -> Array[Double] {
  let out : Array[Double] = []
  for i = 0; i < vals.length(); i = i + 1 {
    out.push(vals[i])
    if i + 1 < vals.length() && absd(vals[i + 1] - vals[i]) > 2.0 {
      out.push((vals[i] + vals[i + 1]) * 0.5)
    }
  }
  out
}

///|
/// Congestion penalty between two axis-aligned routed segments. Overlapping
/// collinear runs are penalized most (plus a length-proportional term), and
/// proper perpendicular crossings are penalized so multi-edge routes spread
/// apart instead of sharing trunks.
fn seg_congestion_pair(
  ax : Double,
  ay : Double,
  bx : Double,
  by : Double,
  cx : Double,
  cy : Double,
  dx : Double,
  dy : Double,
) -> Double {
  let ah = absd(ay - by) < 0.001
  let av = absd(ax - bx) < 0.001
  let ch = absd(cy - dy) < 0.001
  let cv = absd(cx - dx) < 0.001
  if ah && ch {
    if absd(ay - cy) > 1.0 {
      return 0.0
    }
    let lo = maxd(mind(ax, bx), mind(cx, dx))
    let hi = mind(maxd(ax, bx), maxd(cx, dx))
    if hi - lo > 1.0 {
      return 80.0 + (hi - lo) * 2.0
    }
    return 0.0
  }
  if av && cv {
    if absd(ax - cx) > 1.0 {
      return 0.0
    }
    let lo = maxd(mind(ay, by), mind(cy, dy))
    let hi = mind(maxd(ay, by), maxd(cy, dy))
    if hi - lo > 1.0 {
      return 80.0 + (hi - lo) * 2.0
    }
    return 0.0
  }
  if ah && cv {
    let hlo = mind(ax, bx)
    let hhi = maxd(ax, bx)
    let vlo = mind(cy, dy)
    let vhi = maxd(cy, dy)
    if cx > hlo + 0.5 && cx < hhi - 0.5 && ay > vlo + 0.5 && ay < vhi - 0.5 {
      return 55.0
    }
    return 0.0
  }
  if av && ch {
    let vlo = mind(ay, by)
    let vhi = maxd(ay, by)
    let hlo = mind(cx, dx)
    let hhi = maxd(cx, dx)
    if ax > hlo + 0.5 && ax < hhi - 0.5 && cy > vlo + 0.5 && cy < vhi - 0.5 {
      return 55.0
    }
    return 0.0
  }
  0.0
}

///|
fn seg_congestion(
  ax : Double,
  ay : Double,
  bx : Double,
  by : Double,
  avoid : Array[(Double, Double, Double, Double)],
) -> Double {
  let mut p = 0.0
  for s in avoid {
    p = p + seg_congestion_pair(ax, ay, bx, by, s.0, s.1, s.2, s.3)
  }
  p
}

///|
fn path_congestion(
  pts : Array[(Double, Double)],
  avoid : Array[(Double, Double, Double, Double)],
) -> Double {
  if avoid.length() == 0 {
    return 0.0
  }
  let mut p = 0.0
  for i = 0; i + 1 < pts.length(); i = i + 1 {
    let a = pts[i]
    let b = pts[i + 1]
    p = p + seg_congestion(a.0, a.1, b.0, b.1, avoid)
  }
  p
}

///|
fn path_length(pts : Array[(Double, Double)]) -> Double {
  let mut total = 0.0
  for i = 0; i + 1 < pts.length(); i = i + 1 {
    total = total +
      absd(pts[i + 1].0 - pts[i].0) +
      absd(pts[i + 1].1 - pts[i].1)
  }
  total
}

///|
/// Relax one grid edge in the Dijkstra search (cost = length + bend penalty).///|
/// Relax one grid edge in the Dijkstra search (cost = length + bend penalty).
fn grid_relax(
  cur : Int32,
  dir : Int32,
  nnode : Int32,
  ndir : Int32,
  cost : Double,
  dist : Array[Double],
  prev : Array[Int32],
  visited : Array[Bool],
  node_ok : Array[Bool],
  heap_s : Array[Int32],
  heap_d : Array[Double],
) -> Unit {
  if !node_ok[nnode] {
    return
  }
  let ns = nnode * 2 + ndir
  if visited[ns] {
    return
  }
  let bend = if dir == ndir { 0.0 } else { 18.0 }
  let cand = dist[cur] + cost + bend
  if cand < dist[ns] {
    dist[ns] = cand
    prev[ns] = cur
    route_heap_push(heap_s, heap_d, ns, cand)
  }
}

///|
/// Drop duplicate and collinear points from an orthogonal polyline.
fn compress_ortho(pts : Array[(Double, Double)]) -> Array[(Double, Double)] {
  let cleaned : Array[(Double, Double)] = []
  for p in pts {
    if cleaned.length() == 0 {
      cleaned.push(p)
    } else {
      let last = cleaned[cleaned.length() - 1]
      if absd(p.0 - last.0) > 0.001 || absd(p.1 - last.1) > 0.001 {
        cleaned.push(p)
      }
    }
  }
  let out : Array[(Double, Double)] = []
  for p in cleaned {
    if out.length() >= 2 {
      let a = out[out.length() - 2]
      let b = out[out.length() - 1]
      let same_x = absd(a.0 - b.0) < 0.001 && absd(b.0 - p.0) < 0.001
      let same_y = absd(a.1 - b.1) < 0.001 && absd(b.1 - p.1) < 0.001
      if same_x || same_y {
        out[out.length() - 1] = p
      } else {
        out.push(p)
      }
    } else {
      out.push(p)
    }
  }
  out
}

///|
/// Sparse orthogonal grid search over obstacle boundaries + terminal ports.
/// Returns None when there are too many obstacles/lines or no path exists.
fn route_on_grid_with(
  scene : Scene,
  a : Shape,
  b : Shape,
  avoid : Array[(Double, Double, Double, Double)],
) -> Array[(Double, Double)]? {
  let obstacles : Array[Shape] = []
  for s in scene.shapes {
    if s.id != a.id && s.id != b.id {
      obstacles.push(s)
    }
  }
  if obstacles.length() > 64 {
    return None
  }
  let margin = 8.0
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  for p in shape_ports(a) {
    xs.push(p.0)
    ys.push(p.1)
  }
  for p in shape_ports(b) {
    xs.push(p.0)
    ys.push(p.1)
  }
  for s in obstacles {
    xs.push(s.x - margin)
    xs.push(s.x + s.w + margin)
    ys.push(s.y - margin)
    ys.push(s.y + s.h + margin)
  }
  let gx_base = sorted_unique(xs)
  let gy_base = sorted_unique(ys)
  let gx_mid = route_with_midpoints(gx_base)
  let gy_mid = route_with_midpoints(gy_base)
  let use_mid = gx_mid.length() * gy_mid.length() <= 16384
  let gx = if use_mid { gx_mid } else { gx_base }
  let gy = if use_mid { gy_mid } else { gy_base }
  let nx = gx.length()
  let ny = gy.length()
  if nx <= 0 || ny <= 0 || nx * ny > 16384 {
    return None
  }
  let nnodes = nx * ny
  let node_ok : Array[Bool] = []
  for j = 0; j < ny; j = j + 1 {
    for i = 0; i < nx; i = i + 1 {
      node_ok.push(!grid_point_blocked(scene, a, b, gx[i], gy[j]))
    }
  }
  let base = route(a, b)
  let pref_start = base[0]
  let nstates = nnodes * 2
  let dist : Array[Double] = []
  let prev : Array[Int32] = []
  let visited : Array[Bool] = []
  for k = 0; k < nstates; k = k + 1 {
    dist.push(999999999999.0)
    prev.push(-1)
    visited.push(false)
  }
  let heap_s : Array[Int32] = []
  let heap_d : Array[Double] = []
  let mut has_start = false
  for p in shape_ports(a) {
    let ix = coord_index(gx, p.0)
    let iy = coord_index(gy, p.1)
    if ix >= 0 && iy >= 0 {
      let node = iy * nx + ix
      if node_ok[node] {
        has_start = true
        let penalty = if absd(p.0 - pref_start.0) < 0.01 &&
          absd(p.1 - pref_start.1) < 0.01 {
          0.0
        } else {
          12.0
        }
        dist[node * 2] = penalty
        dist[node * 2 + 1] = penalty
        route_heap_push(heap_s, heap_d, node * 2, penalty)
        route_heap_push(heap_s, heap_d, node * 2 + 1, penalty)
      }
    }
  }
  let goal_nodes : Array[Int32] = []
  for p in shape_ports(b) {
    let ix = coord_index(gx, p.0)
    let iy = coord_index(gy, p.1)
    if ix >= 0 && iy >= 0 {
      let node = iy * nx + ix
      if node_ok[node] {
        goal_nodes.push(node)
      }
    }
  }
  if !has_start || goal_nodes.length() == 0 {
    return None
  }
  let mut goal_state = -1
  while heap_s.length() > 0 {
    let (cur, cd) = route_heap_pop(heap_s, heap_d)
    if visited[cur] || cd > dist[cur] + 0.000001 {
      continue
    }
    visited[cur] = true
    let node = cur / 2
    let dir = cur % 2
    let mut is_goal = false
    for g in goal_nodes {
      if g == node {
        is_goal = true
      }
    }
    if is_goal {
      goal_state = cur
      break
    }
    let iy = node / nx
    let ix = node % nx
    let px = gx[ix]
    let py = gy[iy]
    if ix > 0 {
      if grid_segment_clear(scene, px, py, gx[ix - 1], py, a, b) {
        grid_relax(
          cur,
          dir,
          node - 1,
          0,
          px - gx[ix - 1] + seg_congestion(px, py, gx[ix - 1], py, avoid),
          dist,
          prev,
          visited,
          node_ok,
          heap_s,
          heap_d,
        )
      }
    }
    if ix + 1 < nx {
      if grid_segment_clear(scene, px, py, gx[ix + 1], py, a, b) {
        grid_relax(
          cur,
          dir,
          node + 1,
          0,
          gx[ix + 1] - px + seg_congestion(px, py, gx[ix + 1], py, avoid),
          dist,
          prev,
          visited,
          node_ok,
          heap_s,
          heap_d,
        )
      }
    }
    if iy > 0 {
      if grid_segment_clear(scene, px, py, px, gy[iy - 1], a, b) {
        grid_relax(
          cur,
          dir,
          node - nx,
          1,
          py - gy[iy - 1] + seg_congestion(px, py, px, gy[iy - 1], avoid),
          dist,
          prev,
          visited,
          node_ok,
          heap_s,
          heap_d,
        )
      }
    }
    if iy + 1 < ny {
      if grid_segment_clear(scene, px, py, px, gy[iy + 1], a, b) {
        grid_relax(
          cur,
          dir,
          node + nx,
          1,
          gy[iy + 1] - py + seg_congestion(px, py, px, gy[iy + 1], avoid),
          dist,
          prev,
          visited,
          node_ok,
          heap_s,
          heap_d,
        )
      }
    }
  }
  if goal_state < 0 {
    return None
  }
  let nodes_rev : Array[Int32] = []
  let mut s = goal_state
  while s >= 0 {
    nodes_rev.push(s / 2)
    s = prev[s]
  }
  let pts : Array[(Double, Double)] = []
  let mut idx = nodes_rev.length() - 1
  while idx >= 0 {
    let node = nodes_rev[idx]
    let iy = node / nx
    let ix = node % nx
    pts.push((gx[ix], gy[iy]))
    idx = idx - 1
  }
  if pts.length() == 0 {
    return None
  }
  Some(compress_ortho(pts))
}

///|
/// Route a -> b while avoiding unrelated shapes.
///
/// Strategy, cheapest first:
/// 1. the plain orthogonal route, if it is clear;
/// 2. one of the two simple detour corridors (above/below or left/right),
///    preferring the closer one but falling back to the other if the preferred
///    corridor hits another shape;
/// 3. a sparse orthogonal grid search (obstacle boundaries + terminal ports,
///    Dijkstra with length + bend + congestion cost) when the simple corridors
///    are blocked or crowded;
/// 4. the plain route (accept the crossing rather than lose the edge).
pub fn route_avoiding(
  scene : Scene,
  a : Shape,
  b : Shape,
) -> Array[(Double, Double)] {
  let avoid : Array[(Double, Double, Double, Double)] = []
  route_avoiding_with(scene, a, b, avoid)
}

///|
/// Congestion-aware obstacle routing. `avoid` holds axis-aligned segments from
/// other edges; overlapping trunks and crossings add a cost so parallel routes
/// spread apart, bounded by the same grid search limits as obstacle routing.
fn route_avoiding_with(
  scene : Scene,
  a : Shape,
  b : Shape,
  avoid : Array[(Double, Double, Double, Double)],
) -> Array[(Double, Double)] {
  let base = route(a, b)
  let blockers : Array[Shape] = []
  for s in scene.shapes {
    if s.id == a.id || s.id == b.id {
      continue
    }
    if polyline_hits(base, s) {
      blockers.push(s)
    }
  }
  let base_pen = path_congestion(base, avoid)
  if blockers.length() == 0 && base_pen <= 0.0 {
    return base
  }
  let acx = center_x(a)
  let bcx = center_x(b)
  let horizontal = absd(bcx - acx) >= absd(center_y(b) - center_y(a))
  let mut fallback : Array[(Double, Double)] = base
  let mut best : Array[(Double, Double)] = base
  let mut best_cost = 999999999999.0
  let mut best_pen = 999999999999.0
  let mut has_best = false
  if blockers.length() == 0 {
    best = base
    best_cost = path_length(base) + base_pen
    best_pen = base_pen
    has_best = true
  }
  if horizontal {
    let mut top = mind(a.y, b.y)
    let mut bottom = maxd(a.y + a.h, b.y + b.h)
    for s in blockers {
      top = mind(top, s.y)
      bottom = maxd(bottom, s.y + s.h)
    }
    let above = top - 24.0
    let below = bottom + 24.0
    let mid_y = (center_y(a) + center_y(b)) * 0.5
    let p_above : Array[(Double, Double)] = [
      (acx, a.y),
      (acx, above),
      (bcx, above),
      (bcx, b.y),
    ]
    let p_below : Array[(Double, Double)] = [
      (acx, a.y + a.h),
      (acx, below),
      (bcx, below),
      (bcx, b.y + b.h),
    ]
    let prefer_above = absd(above - mid_y) <= absd(below - mid_y)
    let first = if prefer_above { p_above } else { p_below }
    let second = if prefer_above { p_below } else { p_above }
    fallback = first
    for cand in [first, second] {
      if path_clear(scene, cand, a, b) {
        let pen = path_congestion(cand, avoid)
        let cost = path_length(cand) + pen
        if !has_best || cost + 0.001 < best_cost {
          best = cand
          best_cost = cost
          best_pen = pen
          has_best = true
        }
      }
    }
  } else {
    let mut left = mind(a.x, b.x)
    let mut right = maxd(a.x + a.w, b.x + b.w)
    for s in blockers {
      left = mind(left, s.x)
      right = maxd(right, s.x + s.w)
    }
    let far_left = left - 24.0
    let far_right = right + 24.0
    let mid_x = (center_x(a) + center_x(b)) * 0.5
    let p_left : Array[(Double, Double)] = [
      (a.x, center_y(a)),
      (far_left, center_y(a)),
      (far_left, center_y(b)),
      (b.x, center_y(b)),
    ]
    let p_right : Array[(Double, Double)] = [
      (a.x + a.w, center_y(a)),
      (far_right, center_y(a)),
      (far_right, center_y(b)),
      (b.x + b.w, center_y(b)),
    ]
    let use_left = absd(far_left - mid_x) <= absd(far_right - mid_x)
    let first = if use_left { p_left } else { p_right }
    let second = if use_left { p_right } else { p_left }
    fallback = first
    for cand in [first, second] {
      if path_clear(scene, cand, a, b) {
        let pen = path_congestion(cand, avoid)
        let cost = path_length(cand) + pen
        if !has_best || cost + 0.001 < best_cost {
          best = cand
          best_cost = cost
          best_pen = pen
          has_best = true
        }
      }
    }
  }
  if has_best && best_pen <= 0.0 {
    return best
  }
  match route_on_grid_with(scene, a, b, avoid) {
    Some(pts) => {
      let pen = path_congestion(pts, avoid)
      let cost = path_length(pts) + pen
      if !has_best || cost + 0.001 < best_cost {
        return pts
      }
    }
    None => ()
  }
  if has_best {
    return best
  }
  fallback
}

///|
/// Segments of the other edges in the scene, used as congestion context when
/// routing one edge. Bounded to 48 edges / 256 segments for deterministic cost.
fn edge_avoid_segments(
  scene : Scene,
  edge : Edge,
) -> Array[(Double, Double, Double, Double)] {
  let segs : Array[(Double, Double, Double, Double)] = []
  let mut used = 0
  for e in scene.edges {
    if used >= 48 || segs.length() >= 256 {
      break
    }
    if e.id == edge.id {
      continue
    }
    if (e.from == edge.from && e.to == edge.to) ||
      (e.from == edge.to && e.to == edge.from) {
      continue
    }
    match (find_shape(scene, e.from), find_shape(scene, e.to)) {
      (Some(ea), Some(eb)) => {
        let pts = if e.via.length() > 0 {
          route_via(ea, eb, e.via, e.from_port, e.to_port)
        } else if e.from_port.length() > 0 || e.to_port.length() > 0 {
          route_ports(ea, eb, e.from_port, e.to_port)
        } else {
          route_avoiding(scene, ea, eb)
        }
        for i = 0; i + 1 < pts.length(); i = i + 1 {
          let p = pts[i]
          let q = pts[i + 1]
          if absd(p.0 - q.0) > 0.001 || absd(p.1 - q.1) > 0.001 {
            segs.push((p.0, p.1, q.0, q.1))
          }
        }
        used = used + 1
      }
      _ => ()
    }
  }
  segs
}

///|
/// Squared distance from a point to a segment.
pub fn seg_dist2(
  px : Double,
  py : Double,
  ax : Double,
  ay : Double,
  bx : Double,
  by : Double,
) -> Double {
  let vx = bx - ax
  let vy = by - ay
  let wx = px - ax
  let wy = py - ay
  let len2 = vx * vx + vy * vy
  if len2 <= 0.0001 {
    return wx * wx + wy * wy
  }
  let mut t = (wx * vx + wy * vy) / len2
  if t < 0.0 {
    t = 0.0
  }
  if t > 1.0 {
    t = 1.0
  }
  let qx = ax + vx * t
  let qy = ay + vy * t
  let dx = px - qx
  let dy = py - qy
  dx * dx + dy * dy
}

///|
/// Returns the topmost shape under a world point, or None.
pub fn shape_at(scene : Scene, x : Double, y : Double) -> Shape? {
  let mut i = scene.shapes.length() - 1
  while i >= 0 {
    let s = scene.shapes[i]
    if hit_shape(s, x, y) {
      return Some(s)
    }
    i = i - 1
  }
  None
}

///|
/// Whether a world point is close enough to an edge polyline.
pub fn hit_polyline(
  pts : Array[(Double, Double)],
  x : Double,
  y : Double,
) -> Bool {
  let tol2 = 64.0
  let n = pts.length()
  for i = 0; i < n - 1; i = i + 1 {
    let a = pts[i]
    let b = pts[i + 1]
    if seg_dist2(x, y, a.0, a.1, b.0, b.1) <= tol2 {
      return true
    }
  }
  false
}

///|
/// Point on the shape border facing `(tx, ty)` (side chosen by dominant axis).
fn port_toward(s : Shape, tx : Double, ty : Double) -> (Double, Double) {
  let cx = center_x(s)
  let cy = center_y(s)
  if absd(tx - cx) >= absd(ty - cy) {
    if tx >= cx {
      (s.x + s.w, cy)
    } else {
      (s.x, cy)
    }
  } else if ty >= cy {
    (cx, s.y + s.h)
  } else {
    (cx, s.y)
  }
}

///|
/// Fixed border anchor for a named side, or automatic side facing `(tx, ty)`.
fn port_point(
  s : Shape,
  port : String,
  tx : Double,
  ty : Double,
) -> (Double, Double) {
  match port {
    "top" => (center_x(s), s.y)
    "right" => (s.x + s.w, center_y(s))
    "bottom" => (center_x(s), s.y + s.h)
    "left" => (s.x, center_y(s))
    _ => port_toward(s, tx, ty)
  }
}

///|
/// Orthogonal route between two shapes honoring named endpoint anchors.
fn route_ports(
  a : Shape,
  b : Shape,
  from_port : String,
  to_port : String,
) -> Array[(Double, Double)] {
  let dx = center_x(b) - center_x(a)
  let dy = center_y(b) - center_y(a)
  let auto_h = absd(dx) >= absd(dy)
  let start = port_point(a, from_port, center_x(b), center_y(b))
  let end = port_point(b, to_port, center_x(a), center_y(a))
  let sh = if from_port == "left" || from_port == "right" {
    true
  } else if from_port == "top" || from_port == "bottom" {
    false
  } else {
    auto_h
  }
  let eh = if to_port == "left" || to_port == "right" {
    true
  } else if to_port == "top" || to_port == "bottom" {
    false
  } else {
    auto_h
  }
  let raw : Array[(Double, Double)] = []
  raw.push(start)
  if sh && eh {
    let mx = (start.0 + end.0) * 0.5
    raw.push((mx, start.1))
    raw.push((mx, end.1))
  } else if !sh && !eh {
    let my = (start.1 + end.1) * 0.5
    raw.push((start.0, my))
    raw.push((end.0, my))
  } else if sh {
    raw.push((end.0, start.1))
  } else {
    raw.push((start.0, end.1))
  }
  raw.push(end)
  compress_ortho(raw)
}

///|
/// Control points for a smooth cubic curve between two points.
pub fn edge_bezier_controls(
  first : (Double, Double),
  last : (Double, Double),
) -> ((Double, Double), (Double, Double)) {
  let dx = last.0 - first.0
  let dy = last.1 - first.1
  if absd(dx) >= absd(dy) {
    ((first.0 + dx * 0.5, first.1), (last.0 - dx * 0.5, last.1))
  } else {
    ((first.0, first.1 + dy * 0.5), (last.0, last.1 - dy * 0.5))
  }
}

///|
/// Cubic controls for an edge: explicit `via` handles win (1 handle is a
/// quadratic control converted to cubic; 2+ handles are the cubic controls),
/// otherwise auto-smooth controls between the endpoints.
pub fn edge_curve_controls(
  e : Edge,
  first : (Double, Double),
  last : (Double, Double),
) -> ((Double, Double), (Double, Double)) {
  if e.via.length() == 1 {
    let q = e.via[0]
    let c1 = (
      first.0 + (q.0 - first.0) * 2.0 / 3.0,
      first.1 + (q.1 - first.1) * 2.0 / 3.0,
    )
    let c2 = (
      last.0 + (q.0 - last.0) * 2.0 / 3.0,
      last.1 + (q.1 - last.1) * 2.0 / 3.0,
    )
    (c1, c2)
  } else if e.via.length() >= 2 {
    (e.via[0], e.via[1])
  } else {
    edge_bezier_controls(first, last)
  }
}

///|
/// Sample one cubic Bezier into a 17-point polyline.
pub fn edge_bezier_points(
  first : (Double, Double),
  last : (Double, Double),
  c1 : (Double, Double),
  c2 : (Double, Double),
) -> Array[(Double, Double)] {
  let pts : Array[(Double, Double)] = []
  let steps = 16
  let mut i = 0
  while i <= steps {
    let t = i.to_double() / steps.to_double()
    let u = 1.0 - t
    let x = u * u * u * first.0 +
      3.0 * u * u * t * c1.0 +
      3.0 * u * t * t * c2.0 +
      t * t * t * last.0
    let y = u * u * u * first.1 +
      3.0 * u * u * t * c1.1 +
      3.0 * u * t * t * c2.1 +
      t * t * t * last.1
    pts.push((x, y))
    i = i + 1
  }
  pts
}

///|
/// Sample the automatic cubic curve into a polyline (used by hit testing and
/// PDF/arrows).
pub fn edge_curve_points(
  first : (Double, Double),
  last : (Double, Double),
) -> Array[(Double, Double)] {
  let (c1, c2) = edge_bezier_controls(first, last)
  edge_bezier_points(first, last, c1, c2)
}

///|
/// Orthogonal polyline through explicit waypoints (border -> via... -> border).
fn route_via(
  a : Shape,
  b : Shape,
  via : Array[(Double, Double)],
  from_port : String,
  to_port : String,
) -> Array[(Double, Double)] {
  let start = port_point(a, from_port, via[0].0, via[0].1)
  let last = via[via.length() - 1]
  let goal = port_point(b, to_port, last.0, last.1)
  let points : Array[(Double, Double)] = []
  points.push(start)
  for p in via {
    points.push(p)
  }
  points.push(goal)
  let raw : Array[(Double, Double)] = []
  raw.push(points[0])
  let start_vertical = absd(start.0 - center_x(a)) < 0.01
  let mut prev_horizontal = !start_vertical
  for i = 0; i + 1 < points.length(); i = i + 1 {
    let p = points[i]
    let q = points[i + 1]
    let same_x = absd(p.0 - q.0) < 0.001
    let same_y = absd(p.1 - q.1) < 0.001
    if same_x || same_y {
      raw.push(q)
      if same_y {
        prev_horizontal = true
      } else {
        prev_horizontal = false
      }
    } else {
      if prev_horizontal {
        raw.push((q.0, p.1))
      } else {
        raw.push((p.0, q.1))
      }
      raw.push(q)
      prev_horizontal = !prev_horizontal
    }
  }
  compress_ortho(raw)
}

///|
/// Route one edge: explicit waypoints if present, else obstacle-aware routing
/// with parallel edges (same unordered node pair, including reversed) fanned
/// out along the terminal border so they do not overlap.
fn fan_edge(
  scene : Scene,
  edge : Edge,
  a : Shape,
  b : Shape,
  base : Array[(Double, Double)],
) -> Array[(Double, Double)] {
  let peers : Array[Edge] = []
  for e in scene.edges {
    if (e.from == edge.from && e.to == edge.to) ||
      (e.from == edge.to && e.to == edge.from) {
      peers.push(e)
    }
  }
  if peers.length() <= 1 {
    return base
  }
  let mut index = -1
  for i = 0; i < peers.length(); i = i + 1 {
    if peers[i].id == edge.id {
      index = i
    }
  }
  if index < 0 || base.length() < 2 {
    return base
  }
  let n = base.length()
  let start_vertical = absd(base[0].0 - base[1].0) < 0.01
  let end_vertical = absd(base[n - 2].0 - base[n - 1].0) < 0.01
  if start_vertical != end_vertical {
    return base
  }
  let dim = if start_vertical { mind(a.w, b.w) } else { mind(a.h, b.h) }
  let allowed = maxd(dim * 0.32 - 2.0, 0.0)
  let count = peers.length()
  let span = if count > 1 { (count - 1).to_double() } else { 1.0 }
  let step = mind(12.0, allowed * 2.0 / span)
  let off = (index.to_double() - (count - 1).to_double() * 0.5) * step
  if absd(off) < 0.01 {
    return base
  }
  let out : Array[(Double, Double)] = []
  for p in base {
    if start_vertical {
      out.push((p.0 + off, p.1))
    } else {
      out.push((p.0, p.1 + off))
    }
  }
  out
}

///|
/// Route one edge: explicit waypoints if present, else obstacle-aware routing
/// with parallel edges (same unordered node pair, including reversed) fanned
/// out along the terminal border so they do not overlap. Port anchors and
/// straight/curved routing are applied on top of the orthogonal base path.
pub fn route_edge(scene : Scene, edge : Edge) -> Array[(Double, Double)] {
  match (find_shape(scene, edge.from), find_shape(scene, edge.to)) {
    (Some(a), Some(b)) => {
      let r = edge_routing(edge)
      if r == "curve" {
        // For curves, `via` holds Bezier control handles rather than
        // orthogonal waypoints; derive the border endpoints from the ports /
        // obstacle route first so the curve still attaches cleanly.
        let base = if edge.from_port.length() == 0 && edge.to_port.length() == 0 {
          let avoid = edge_avoid_segments(scene, edge)
          route_avoiding_with(scene, a, b, avoid)
        } else {
          route_ports(a, b, edge.from_port, edge.to_port)
        }
        let routed = fan_edge(scene, edge, a, b, base)
        if routed.length() < 2 {
          return routed
        }
        let first = routed[0]
        let last = routed[routed.length() - 1]
        let (c1, c2) = edge_curve_controls(edge, first, last)
        return edge_bezier_points(first, last, c1, c2)
      }
      if edge.via.length() > 0 {
        return route_via(a, b, edge.via, edge.from_port, edge.to_port)
      }
      let base = if edge.from_port.length() == 0 && edge.to_port.length() == 0 {
        let avoid = edge_avoid_segments(scene, edge)
        route_avoiding_with(scene, a, b, avoid)
      } else {
        route_ports(a, b, edge.from_port, edge.to_port)
      }
      let routed = fan_edge(scene, edge, a, b, base)
      if r == "straight" {
        if routed.length() < 2 {
          routed
        } else {
          [routed[0], routed[routed.length() - 1]]
        }
      } else {
        routed
      }
    }
    _ => []
  }
}

///|
/// Arc-length midpoint of a polyline (used for labels on waypoint routes).
pub fn path_midpoint(pts : Array[(Double, Double)]) -> (Double, Double) {
  if pts.length() == 0 {
    return (0.0, 0.0)
  }
  if pts.length() == 1 {
    return pts[0]
  }
  let mut total = 0.0
  for i = 0; i + 1 < pts.length(); i = i + 1 {
    total = total +
      absd(pts[i + 1].0 - pts[i].0) +
      absd(pts[i + 1].1 - pts[i].1)
  }
  let half = total * 0.5
  let mut acc = 0.0
  for i = 0; i + 1 < pts.length(); i = i + 1 {
    let a = pts[i]
    let b = pts[i + 1]
    let seg = absd(b.0 - a.0) + absd(b.1 - a.1)
    if acc + seg >= half && seg > 0.0001 {
      let t = (half - acc) / seg
      return (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t)
    }
    acc = acc + seg
  }
  pts[pts.length() - 1]
}
