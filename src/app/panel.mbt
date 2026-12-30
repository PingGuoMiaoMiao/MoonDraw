// Properties panel bridge: the shell renders inputs from this JSON and writes
// edits back through the ui_set_* functions below.

///|
/// Compact description of the current selection for the panel.
pub fn selection_panel_json() -> String {
  let b = StringBuilder(capacity=192)
  let ids = app_state.sel
  if ids.length() == 0 || app_state.sel_edge >= 0 {
    // No shape (or a connector) selected.
    if app_state.sel_edge >= 0 {
      for e in app_state.scene.edges {
        if e.id == app_state.sel_edge {
          b.write_string("{\"kind\":\"edge\",\"label\":\"")
          b.write_string(@k.json_escape(e.label))
          b.write_string("\",\"stroke\":\"")
          b.write_string(@k.edge_color(e))
          b.write_string("\",\"dashed\":")
          b.write_string(if e.dashed { "true" } else { "false" })
          let arrow = match (e.arrow_start, e.arrow_end) {
            (true, true) => "both"
            (true, false) => "start"
            (false, false) => "none"
            _ => "end"
          }
          b.write_string(",\"arrow\":\"")
          b.write_string(arrow)
          b.write_string("\",\"width\":")
          b.write_string(@k.edge_width(e).to_string())
          b.write_string(",\"routing\":\"")
          b.write_string(@k.edge_routing(e))
          b.write_string("\",\"fromPort\":\"")
          b.write_string(e.from_port)
          b.write_string("\",\"toPort\":\"")
          b.write_string(e.to_port)
          b.write_string("\",\"count\":1}")
          return b.to_string()
        }
      }
    }
    b.write_string("null")
    return b.to_string()
  }
  if ids.length() > 1 {
    b.write_string("{\"kind\":\"multi\",\"count\":")
    b.write_string(ids.length().to_string())
    b.write_string("}")
    return b.to_string()
  }
  match @k.find_shape(app_state.scene, ids[0]) {
    Some(s) => {
      b.write_string("{\"kind\":\"")
      b.write_string(@k.kind_name(s.kind))
      b.write_string("\",\"count\":1,\"x\":")
      b.write_string(s.x.to_int().to_string())
      b.write_string(",\"y\":")
      b.write_string(s.y.to_int().to_string())
      b.write_string(",\"w\":")
      b.write_string(s.w.to_int().to_string())
      b.write_string(",\"h\":")
      b.write_string(s.h.to_int().to_string())
      b.write_string(",\"fill\":\"")
      b.write_string(s.fill)
      b.write_string("\",\"stroke\":\"")
      b.write_string(s.stroke)
      b.write_string("\",\"text\":\"")
      b.write_string(@k.json_escape(s.text))
      b.write_string("\"")
      b.write_string(",\"angle\":")
      b.write_string(s.angle.to_int().to_string())
      b.write_string(",\"strokeWidth\":")
      b.write_string(@k.shape_stroke_width(s).to_string())
      b.write_string(",\"textColor\":\"")
      b.write_string(@k.shape_text_color(s))
      b.write_string("\"")
      // Charts and gantt bars carry editable payloads.
      match s.kind {
        @k.Chart => {
          b.write_string(",\"payload\":\"chart\",\"chartType\":\"")
          b.write_string(@k.chart_type(s))
          b.write_string("\",\"series\":[")
          let labels = @k.chart_labels(s)
          for i = 0; i < s.data.length(); i = i + 1 {
            if i > 0 {
              b.write_string(",")
            }
            b.write_string("{\"label\":\"")
            if i < labels.length() {
              b.write_string(@k.json_escape(labels[i]))
            }
            b.write_string("\",\"value\":")
            b.write_string(s.data[i].to_string())
            b.write_string("}")
          }
          b.write_string("]")
          b.write_string(",\"csv\":\"")
          b.write_string(@k.json_escape(@k.chart_to_csv(s)))
          b.write_string("\"")
        }
        @k.GanttBar => {
          b.write_string(",\"payload\":\"gantt\",\"start\":")
          b.write_string(s.start.to_string())
          b.write_string(",\"end\":")
          b.write_string(s.end.to_string())
        }
        @k.Image => b.write_string(",\"payload\":\"image\"")
        _ => ()
      }
      b.write_string("}")
    }
    None => b.write_string("null")
  }
  b.to_string()
}

///|
/// Shell-facing accessor used for the initial panel sync.
#export_name("ui_selection_panel")
pub fn ui_selection_panel() -> String {
  selection_panel_json()
}

///|
fn selected_one() -> @k.Shape? {
  if app_state.sel.length() != 1 {
    return None
  }
  @k.find_shape(app_state.scene, app_state.sel[0])
}

///|
/// Edit one geometry field of the single selected shape.
#export_name("ui_set_geom")
pub fn ui_set_geom(field : String, value : Double) -> Unit {
  match selected_one() {
    Some(s) => {
      snapshot()
      match field {
        "x" => s.x = value
        "y" => s.y = value
        "w" => s.resize_to(@k.maxd(value, 8.0), s.h)
        "h" => s.resize_to(s.w, @k.maxd(value, 8.0))
        _ => ()
      }
      persist()
      render_all()
    }
    None => ()
  }
}

///|
/// Edit the fill or stroke colour of the single selected shape.
#export_name("ui_set_paint")
pub fn ui_set_paint(field : String, hex : String) -> Unit {
  if hex.length() == 0 {
    return
  }
  match selected_one() {
    Some(s) => {
      snapshot()
      if field == "fill" {
        s.fill = hex
      } else {
        s.stroke = hex
      }
      persist()
      render_all()
    }
    None => ()
  }
}

///|
/// Replace the text of the single selected shape.
#export_name("ui_set_shape_text")
pub fn ui_set_shape_text(text : String) -> Unit {
  match selected_one() {
    Some(s) => {
      snapshot()
      s.set_text(text)
      persist()
      render_all()
    }
    None => ()
  }
}

///|
/// Edit shape-level style fields: `strokeWidth` (number text) or `textColor`.
#export_name("ui_set_shape_style")
pub fn ui_set_shape_style(field : String, value : String) -> Unit {
  match selected_one() {
    Some(s) => {
      snapshot()
      match field {
        "strokeWidth" =>
          match @k.parse_number(value) {
            Some(w) => s.set_border_width(w)
            None => ()
          }
        "textColor" => if value.length() > 0 { s.set_text_color(value) }
        _ => ()
      }
      persist()
      render_all()
    }
    None => ()
  }
}

///|
/// Rename the label of the selected connector.
#export_name("ui_set_edge_label")
pub fn ui_set_edge_label(label : String) -> Unit {
  for e in app_state.scene.edges {
    if e.id == app_state.sel_edge {
      snapshot()
      e.set_label(label)
      persist()
      render_all()
      return
    }
  }
}

///|
/// Edit connector style: `dashed` ("1"/"0"), `arrow` (end/start/both/none),
/// `stroke` colour or `label` text.
#export_name("ui_set_edge_style")
pub fn ui_set_edge_style(field : String, value : String) -> Unit {
  for e in app_state.scene.edges {
    if e.id == app_state.sel_edge {
      snapshot()
      match field {
        "dashed" => e.set_dashed(value == "1" || value == "true")
        "arrow" =>
          match value {
            "both" => e.set_arrows(true, true)
            "start" => e.set_arrows(true, false)
            "none" => e.set_arrows(false, false)
            _ => e.set_arrows(false, true)
          }
        "stroke" => if value.length() > 0 { e.set_stroke(value) }
        "label" => e.set_label(value)
        "width" =>
          match @k.parse_number(value) {
            Some(w) => e.set_stroke_width(w)
            None => ()
          }
        "routing" =>
          e.set_routing(if value == "orthogonal" { "" } else { value })
        "fromPort" =>
          e.set_ports(if value == "auto" { "" } else { value }, e.to_port)
        "toPort" =>
          e.set_ports(e.from_port, if value == "auto" { "" } else { value })
        _ => ()
      }
      persist()
      render_all()
      return
    }
  }
}

///|
/// Insert a built-in diagram template into the current document.
#export_name("ui_insert_template")
pub fn ui_insert_template(kind : String) -> Unit {
  if kind != "flow" && kind != "org" && kind != "mindmap" {
    ffi_status("未知模板：" + kind)
    return
  }
  snapshot()
  let c = ffi_dom_canvas("board")
  let w = ffi_client_width(c)
  let h = ffi_client_height(c)
  let v = app_state.view()
  let cx = @k.wx_of(v, w * 0.5) - 300.0
  let cy = @k.wy_of(v, h * 0.5) - 200.0
  let ids = @k.add_template(app_state.scene, kind, cx, cy)
  app_state.sel = ids
  app_state.sel_edge = -1
  persist()
  ffi_status("已插入模板 · " + ids.length().to_string() + " 个图形")
  render_all()
}

///|
/// Zoom by a factor, anchored at the canvas centre.
#export_name("ui_zoom")
pub fn ui_zoom(factor : Double) -> Unit {
  if factor <= 0.0 {
    return
  }
  let c = ffi_dom_canvas("board")
  let w = ffi_client_width(c)
  let h = ffi_client_height(c)
  let cx = w * 0.5
  let cy = h * 0.5
  let v = app_state.view()
  let wx = @k.wx_of(v, cx)
  let wy = @k.wy_of(v, cy)
  let mut next = app_state.zoom * factor
  if next < 0.25 {
    next = 0.25
  }
  if next > 3.0 {
    next = 3.0
  }
  app_state.zoom = next
  app_state.cam_x = cx - wx * next
  app_state.cam_y = cy - wy * next
  render_all()
}

///|
/// Jump back to 100% zoom around the view centre.
#export_name("ui_zoom_reset")
pub fn ui_zoom_reset() -> Unit {
  let c = ffi_dom_canvas("board")
  let w = ffi_client_width(c)
  let h = ffi_client_height(c)
  let v = app_state.view()
  let wx = @k.wx_of(v, w * 0.5)
  let wy = @k.wy_of(v, h * 0.5)
  app_state.zoom = 1.0
  app_state.cam_x = w * 0.5 - wx
  app_state.cam_y = h * 0.5 - wy
  render_all()
}

///|
/// Align the selection (left | hcenter | right | top | vcenter | bottom).
#export_name("ui_align")
pub fn ui_align(mode : String) -> Unit {
  if app_state.sel.length() < 2 {
    ffi_status("对齐需要选中至少 2 个图形")
    return
  }
  snapshot()
  let _ = align_selection(app_state, mode)
  persist()
  ffi_status("已对齐")
  render_all()
}

///|
/// Change stacking order (front | back | forward | backward).
#export_name("ui_layer")
pub fn ui_layer(op : String) -> Unit {
  if app_state.sel.length() == 0 {
    ffi_status("请先选中图形")
    return
  }
  snapshot()
  if layer_op(app_state, op) {
    persist()
    ffi_status("已调整层级")
  }
  render_all()
}

///|
/// Re-run automatic layout with Eclipse Layout Kernel.
#export_name("ui_elk_layout")
pub fn ui_elk_layout(algorithm : String) -> Unit {
  let dir = "DOWN"
  snapshot()
  let err = @elk_layout.layout_with_elk(app_state.scene, algorithm, dir)
  if err.length() > 0 {
    ffi_status(err)
    return
  }
  persist()
  ui_fit()
  ffi_status("ELK 自动布局完成 · " + algorithm)
}

///|
/// Which algorithms the bundled ELK engine reports.
#export_name("ui_elk_algorithms")
pub fn ui_elk_algorithms() -> String {
  let b = StringBuilder(capacity=128)
  b.write_string("[")
  let known = @elk_layout.known_algorithms()
  for i = 0; i < known.length(); i = i + 1 {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\"")
    b.write_string(known[i])
    b.write_string("\"")
  }
  b.write_string("]")
  b.to_string()
}

///|
/// Group the current selection so it selects and moves as one.
#export_name("ui_group")
pub fn ui_group() -> Unit {
  if app_state.sel.length() < 2 {
    ffi_status("组合需要选中至少 2 个图形")
    return
  }
  snapshot()
  if group_selection(app_state) {
    persist()
    ffi_status(
      "已组合 · " + app_state.sel.length().to_string() + " 个图形",
    )
    render_all()
  }
}

///|
/// Break the selection out of its groups.
#export_name("ui_ungroup")
pub fn ui_ungroup() -> Unit {
  snapshot()
  if ungroup_selection(app_state) {
    persist()
    ffi_status("已解组")
    render_all()
  } else {
    ffi_status("选中的图形不在任何组里")
  }
}

// ---------------------------------------------------------------------------
// Insert the non-diagram content types into the current document, so the web
// editor exposes the same seven content families the CLI can produce.
// ---------------------------------------------------------------------------

///|
/// Insert a bar or line chart from `label,value` text at the view centre.
#export_name("ui_insert_chart")
pub fn ui_insert_chart(data : String, kind : String) -> Unit {
  let series = @k.parse_series(data)
  if series.values.length() == 0 {
    ffi_status("图表数据为空：请用「标签,数值」每行一条")
    return
  }
  snapshot()
  let c = ffi_dom_canvas("board")
  let w = ffi_client_width(c)
  let h = ffi_client_height(c)
  let v = app_state.view()
  let cx = @k.wx_of(v, w * 0.5) - 230.0
  let cy = @k.wy_of(v, h * 0.5) - 130.0
  let s = @k.add_chart(app_state.scene, series, kind, cx, cy, 460.0, 260.0)
  sel_only(app_state, s.id)
  persist()
  let nser = @k.chart_series_count(s)
  let total = @k.chart_labels(s).length() * nser
  let extra = if nser > 1 {
    " · " + nser.to_string() + " 个系列"
  } else {
    ""
  }
  ffi_status(
    "已插入" +
    kind +
    "图表 · " +
    total.to_string() +
    " 个数据点" +
    extra,
  )
  render_all()
}

///|
/// Insert an image shape from a URL or data URI at the view centre.
#export_name("ui_insert_image")
pub fn ui_insert_image(data : String) -> Unit {
  let src = data.trim().to_owned()
  if src.length() == 0 {
    ffi_status("图片为空：请选择图片文件或填写图片地址")
    return
  }
  snapshot()
  let c = ffi_dom_canvas("board")
  let w = ffi_client_width(c)
  let h = ffi_client_height(c)
  let v = app_state.view()
  let cx = @k.wx_of(v, w * 0.5) - 120.0
  let cy = @k.wy_of(v, h * 0.5) - 80.0
  let s = @k.add_shape(app_state.scene, @k.Image, cx, cy, 240.0, 160.0, src)
  sel_only(app_state, s.id)
  persist()
  ffi_status("已插入图片 · 选中后可拖动 / 缩放 / 删除")
  render_all()
}

///|
/// Pick a local image file and insert it as a data-URI image shape.
#export_name("ui_open_image")
pub fn ui_open_image() -> Unit {
  ffi_open_image((data, name) => {
    let _ = name
    ui_insert_image(data)
  })
}

///|
/// Replace the source of the selected image shape.
#export_name("ui_set_image_src")
pub fn ui_set_image_src(src : String) -> Unit {
  match selected_one() {
    Some(s) =>
      match s.kind {
        @k.Image => {
          let next = src.trim().to_owned()
          if next.length() == 0 {
            ffi_status("图片地址为空")
            return
          }
          snapshot()
          s.set_text(next)
          persist()
          ffi_status("已更新图片地址")
          render_all()
        }
        _ => ffi_status("当前选中的不是图片")
      }
    None => ffi_status("请先选中一张图片")
  }
}

///|
/// Insert a gantt block from `task,start,duration` text.
#export_name("ui_insert_gantt")
pub fn ui_insert_gantt(data : String) -> Unit {
  let tasks = @k.parse_gantt(data)
  if tasks.length() == 0 {
    ffi_status(
      "甘特数据为空：请用「任务,开始,时长」每行一条",
    )
    return
  }
  snapshot()
  let c = ffi_dom_canvas("board")
  let w = ffi_client_width(c)
  let h = ffi_client_height(c)
  let v = app_state.view()
  let cx = @k.wx_of(v, w * 0.5) - 260.0
  let cy = @k.wy_of(v, h * 0.5) - 100.0
  @k.add_gantt(app_state.scene, tasks, cx, cy, 420.0)
  sel_clear(app_state)
  persist()
  ffi_status(
    "已插入甘特图 · " + tasks.length().to_string() + " 个任务",
  )
  render_all()
}

///|
/// Insert a whiteboard stroke run from `x,y x,y ...` text.
#export_name("ui_insert_strokes")
pub fn ui_insert_strokes(data : String) -> Unit {
  let strokes = @k.parse_strokes(data)
  if strokes.length() == 0 {
    ffi_status("笔迹数据为空：请用「x,y x,y ...」每行一条")
    return
  }
  snapshot()
  let sc = @k.scene_from_strokes(strokes, "#171717")
  for s in sc.shapes {
    app_state.scene.shapes.push(s)
  }
  persist()
  ffi_status("已插入 " + strokes.length().to_string() + " 条笔迹")
  render_all()
}

///|
/// Replace the document with a poster artboard of the given size.
#export_name("ui_new_poster")
pub fn ui_new_poster(size : String) -> Unit {
  let dims = match size {
    "A3" => (1191.0, 1684.0)
    "16:9" => (1920.0, 1080.0)
    _ => (794.0, 1123.0)
  }
  snapshot()
  @k.clear_scene(app_state.scene)
  let _ = @k.add_artboard(app_state.scene, "画板", dims.0, dims.1)
  app_state.zoom = 0.5
  app_state.cam_x = 40.0
  app_state.cam_y = 40.0
  sel_clear(app_state)
  persist()
  ffi_status(
    "海报画板 " +
    dims.0.to_int().to_string() +
    "×" +
    dims.1.to_int().to_string(),
  )
  render_all()
}

///|
/// Replace the data series of the selected chart. Input is \label,value\ text.
#export_name("ui_set_chart_data")
pub fn ui_set_chart_data(text : String) -> Unit {
  match selected_one() {
    Some(s) =>
      match s.kind {
        @k.Chart => {
          let series = @k.parse_series(text)
          if series.values.length() == 0 {
            ffi_status("数据为空：请用「标签,数值」每行一条")
            return
          }
          snapshot()
          let kind = @k.chart_type(s)
          @k.chart_apply_series(s, series, kind)
          persist()
          let nser = series.columns.length()
          let total = if nser > 1 {
            series.labels.length() * nser
          } else {
            series.values.length()
          }
          let extra = if nser > 1 {
            " · " + nser.to_string() + " 个系列"
          } else {
            ""
          }
          ffi_status(
            "已更新图表数据 · " + total.to_string() + " 点" + extra,
          )
          render_all()
        }
        _ => ffi_status("当前选中的不是图表")
      }
    None => ffi_status("请先选中一个图表")
  }
}

///|
/// Switch the selected chart between bar and line.
#export_name("ui_set_chart_type")
pub fn ui_set_chart_type(kind : String) -> Unit {
  match selected_one() {
    Some(s) =>
      match s.kind {
        @k.Chart => {
          snapshot()
          let labels = @k.chart_labels(s)
          let names = @k.chart_series_names(s)
          let b = StringBuilder(capacity=64)
          b.write_string(kind)
          for label in labels {
            b.write_string("|")
            b.write_string(label)
          }
          if names.length() > 0 {
            b.write_string("||")
            for i = 0; i < names.length(); i = i + 1 {
              if i > 0 {
                b.write_string("|")
              }
              b.write_string(names[i])
            }
          }
          s.set_text(b.to_string())
          persist()
          ffi_status("图表类型: " + kind)
          render_all()
        }
        _ => ()
      }
    None => ()
  }
}

///|
/// Shift the selected gantt bar on the time axis.
#export_name("ui_set_gantt_span")
pub fn ui_set_gantt_span(start : Double, duration : Double) -> Unit {
  match selected_one() {
    Some(s) =>
      match s.kind {
        @k.GanttBar => {
          snapshot()
          let dur = if duration < 1.0 { 1.0 } else { duration }
          s.set_span(start, start + dur, s.lane)
          persist()
          ffi_status("甘特条已更新")
          render_all()
        }
        _ => ffi_status("当前选中的不是甘特条")
      }
    None => ffi_status("请先选中一个甘特条")
  }
}

///|
/// Set the rotation (degrees) of every selected shape.
#export_name("ui_set_angle")
pub fn ui_set_angle(degrees : Double) -> Unit {
  let ids = app_state.sel
  if ids.length() == 0 {
    ffi_status("请先选中图形")
    return
  }
  snapshot()
  for id in ids {
    match @k.find_shape(app_state.scene, id) {
      Some(s) => s.set_angle(degrees)
      None => ()
    }
  }
  persist()
  ffi_status("旋转 " + degrees.to_int().to_string() + " deg")
  render_all()
}

///|
/// Rotate the selection by a delta, handy for +/- buttons.
#export_name("ui_rotate_by")
pub fn ui_rotate_by(delta : Double) -> Unit {
  let ids = app_state.sel
  if ids.length() == 0 {
    ffi_status("请先选中图形")
    return
  }
  snapshot()
  for id in ids {
    match @k.find_shape(app_state.scene, id) {
      Some(s) => s.rotate_by(delta)
      None => ()
    }
  }
  persist()
  render_all()
}

///|
/// Select shapes by id, comma separated (shell / test facing).
#export_name("ui_select_ids")
pub fn ui_select_ids(csv : String) -> Unit {
  let ids : Array[Int32] = []
  for part in csv.split(",") {
    let s = part.to_owned().trim().to_owned()
    if s.length() == 0 {
      continue
    }
    let n = parse_int_text(s)
    if n >= 0 && @k.find_shape(app_state.scene, n) is Some(_) {
      ids.push(n)
    }
  }
  app_state.sel = ids
  app_state.sel_edge = -1
  render_all()
}

///|
fn parse_int_text(s : String) -> Int32 {
  let mut v = 0
  let mut any = false
  for c in s {
    if c.to_int() >= '0'.to_int() && c.to_int() <= '9'.to_int() {
      v = v * 10 + (c.to_int() - '0'.to_int())
      any = true
    } else {
      return -1
    }
  }
  if any {
    v
  } else {
    -1
  }
}

///|
/// Read back the current selection, comma separated.
#export_name("ui_selected_ids")
pub fn ui_selected_ids() -> String {
  let b = StringBuilder(capacity=32)
  for i = 0; i < app_state.sel.length(); i = i + 1 {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(app_state.sel[i].to_string())
  }
  b.to_string()
}

// ---------------------------------------------------------------------------
// Clipboard and nudging
// ---------------------------------------------------------------------------

///|
/// Copy the current selection into the clipboard. Returns how many shapes.
#export_name("ui_copy")
pub fn ui_copy() -> Unit {
  let ids = app_state.sel
  if ids.length() == 0 {
    ffi_status("没有选中图形")
    return
  }
  app_state.set_clipboard(@k.copy_selection(app_state.scene, ids))
  ffi_status("已复制 " + ids.length().to_string() + " 个图形")
}

///|
/// Paste the clipboard with a small offset so the copy is visible.
#export_name("ui_paste")
pub fn ui_paste() -> Unit {
  if @k.clipboard_len(app_state.clipboard) == 0 {
    ffi_status("剪贴板为空")
    return
  }
  snapshot()
  let ids = @k.paste_clipboard(app_state.scene, app_state.clipboard, 18.0, 18.0)
  app_state.sel = ids
  app_state.sel_edge = -1
  persist()
  ffi_status("已粘贴 " + ids.length().to_string() + " 个图形")
  render_all()
}

///|
/// Cut = copy + delete.
#export_name("ui_cut")
pub fn ui_cut() -> Unit {
  let ids = app_state.sel
  if ids.length() == 0 {
    ffi_status("没有选中图形")
    return
  }
  app_state.set_clipboard(@k.copy_selection(app_state.scene, ids))
  snapshot()
  let keep_shapes : Array[@k.Shape] = []
  for s in app_state.scene.shapes {
    if !ids.contains(s.id) {
      keep_shapes.push(s)
    }
  }
  app_state.scene.shapes = keep_shapes
  let keep_edges : Array[@k.Edge] = []
  for e in app_state.scene.edges {
    if !ids.contains(e.from) && !ids.contains(e.to) {
      keep_edges.push(e)
    }
  }
  app_state.scene.edges = keep_edges
  app_state.sel = []
  app_state.sel_edge = -1
  persist()
  ffi_status("已剪切 " + ids.length().to_string() + " 个图形")
  render_all()
}

///|
/// Duplicate in place, offset so both are visible.
#export_name("ui_duplicate")
pub fn ui_duplicate() -> Unit {
  let ids = app_state.sel
  if ids.length() == 0 {
    ffi_status("没有选中图形")
    return
  }
  snapshot()
  let cb = @k.copy_selection(app_state.scene, ids)
  let new_ids = @k.paste_clipboard(app_state.scene, cb, 18.0, 18.0)
  app_state.sel = new_ids
  app_state.sel_edge = -1
  persist()
  ffi_status("已再制 " + new_ids.length().to_string() + " 个图形")
  render_all()
}

///|
/// Move the selection by a delta (arrow keys). `big` doubles the step.
#export_name("ui_nudge")
pub fn ui_nudge(dx : Double, dy : Double) -> Unit {
  let ids = app_state.sel
  if ids.length() == 0 {
    return
  }
  snapshot()
  @k.nudge_shapes(app_state.scene, ids, dx, dy)
  persist()
  render_all()
}

///|
/// True when there is something on the clipboard.
#export_name("ui_clipboard_empty")
pub fn ui_clipboard_empty() -> Bool {
  @k.clipboard_len(app_state.clipboard) == 0
}
