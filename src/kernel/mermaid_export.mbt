// Mermaid flowchart export.
//
// Inverse of mermaid.mbt for the subset that fits a flowchart: diagram nodes
// and labelled directed edges. Non-diagram content (charts, strokes, gantt)
// has no Mermaid counterpart and is skipped, together with edges touching it.
//
// Node keys are `N<shape id>` and every node is emitted with an explicit shape
// syntax, so re-import never confuses a key with a piece of text. Text and
// edge labels are sanitised: line breaks and double quotes become spaces or
// single quotes, and bracketed text is wrapped in double quotes so bracket
// characters survive the parser.

///|
fn mermaid_node_delims(kind : ShapeKind) -> (String, String)? {
  match kind {
    Rect | Text | Document => Some(("[", "]"))
    Round => Some(("(", ")"))
    Diamond => Some(("{", "}"))
    Ellipse => Some(("((", "))"))
    Circle => Some(("(((", ")))"))
    Parallelogram => Some(("[/", "/]"))
    Hexagon => Some(("{{", "}}"))
    Cylinder => Some(("[(", ")]"))
    Triangle | Star => Some(("[", "]"))
    Image | Chart | Stroke | GanttBar | GanttAxis => None
  }
}

///|
fn mermaid_clean_text(raw : String) -> String {
  raw
  .replace_all(old="\r\n", new=" ")
  .replace_all(old="\n", new=" ")
  .replace_all(old="\r", new=" ")
  .replace_all(old="\"", new="'")
}

///|
fn mermaid_node_text(raw : String) -> String {
  let text = mermaid_clean_text(raw)
  let mut quote = false
  for c in text.to_array() {
    match c {
      '[' | ']' | '(' | ')' | '{' | '}' | '|' => quote = true
      _ => ()
    }
  }
  if quote {
    "\"" + text + "\""
  } else {
    text
  }
}

///|
fn mermaid_edge_label(raw : String) -> String {
  let text = mermaid_clean_text(raw).replace_all(old="|", new="'")
  text.trim().to_owned()
}

///|
/// Export the diagram content of a scene as a Mermaid flowchart (TD).
///
/// ```mbt check
/// test {
///   let sc = @kernel.new_scene()
///   let _ = @kernel.add_shape(sc, Rect, 0.0, 0.0, 100.0, 60.0, "开始")
///   let _ = @kernel.add_shape(sc, Diamond, 0.0, 100.0, 100.0, 60.0, "判断")
///   let _ = @kernel.add_edge(sc, 1, 2, "是")
///   let text = @kernel.scene_to_mermaid(sc)
///   assert_true(text.has_prefix("flowchart TD"))
///   assert_true(text.contains("N1[开始]"))
///   assert_true(text.contains("N2{判断}"))
///   assert_true(text.contains("N1 -->|是| N2"))
/// }
/// ```
pub fn scene_to_mermaid(scene : Scene) -> String {
  scene_to_mermaid_dir(scene, TopDown)
}

///|
fn mermaid_write_node(b : StringBuilder, s : Shape, indent : String) -> Bool {
  match mermaid_node_delims(s.kind) {
    Some((open, close)) => {
      b.write_string(indent)
      b.write_string("N")
      b.write_string(s.id.to_string())
      b.write_string(open)
      b.write_string(mermaid_node_text(s.text))
      b.write_string(close)
      b.write_string("\n")
      true
    }
    None => false
  }
}

///|
/// Mermaid style properties for a shape whose fill/stroke differ from defaults.
fn mermaid_shape_style_props(s : Shape) -> String {
  let b = StringBuilder(capacity=32)
  let mut first = true
  if s.fill != fill_for(s.kind) {
    b.write_string("fill:")
    b.write_string(s.fill)
    first = false
  }
  if s.stroke != stroke_for(s.kind) {
    if !first {
      b.write_string(",")
    }
    b.write_string("stroke:")
    b.write_string(s.stroke)
    first = false
  }
  if s.stroke_width > 0.0 && s.stroke_width == s.stroke_width {
    if !first {
      b.write_string(",")
    }
    b.write_string("stroke-width:")
    b.write_string(s.stroke_width.to_string())
    first = false
  }
  if s.text_color.length() > 0 {
    if !first {
      b.write_string(",")
    }
    b.write_string("color:")
    b.write_string(s.text_color)
  }
  b.to_string()
}

///|
/// Export with an explicit direction header (`flowchart TD` / `flowchart LR`).
pub fn scene_to_mermaid_dir(scene : Scene, direction : Direction) -> String {
  let b = StringBuilder(capacity=256)
  b.write_string("flowchart ")
  b.write_string(dir_name(direction))
  b.write_string("\n")
  let emitted : Array[Int32] = []
  let group_order : Array[Int32] = []
  for s in scene.shapes {
    match mermaid_node_delims(s.kind) {
      Some(_) =>
        if s.group != 0 && !group_order.contains(s.group) {
          group_order.push(s.group)
        }
      None => ()
    }
  }
  for gid in group_order {
    b.write_string("  subgraph G")
    b.write_string(gid.to_string())
    b.write_string("\n")
    let mut member_count = 0
    for s in scene.shapes {
      if s.group == gid && mermaid_write_node(b, s, "    ") {
        emitted.push(s.id)
        member_count = member_count + 1
      }
    }
    if member_count == 0 {
      ()
    }
    b.write_string("  end\n")
  }
  for s in scene.shapes {
    if s.group == 0 && mermaid_write_node(b, s, "  ") {
      emitted.push(s.id)
    }
  }
  let emitted_edges : Array[Edge] = []
  for e in scene.edges {
    if emitted.contains(e.from) && emitted.contains(e.to) {
      emitted_edges.push(e)
      let op = if e.dashed {
        if e.arrow_end {
          "-.->"
        } else {
          "-.-"
        }
      } else if e.stroke_width >= 2.0 {
        if e.arrow_end {
          "==>"
        } else {
          "==="
        }
      } else if e.arrow_end {
        "-->"
      } else {
        "---"
      }
      b.write_string("  N")
      b.write_string(e.from.to_string())
      let label = mermaid_edge_label(e.label)
      if label.length() > 0 {
        b.write_string(" ")
        b.write_string(op)
        b.write_string("|")
        b.write_string(label)
        b.write_string("| N")
      } else {
        b.write_string(" ")
        b.write_string(op)
        b.write_string(" N")
      }
      b.write_string(e.to.to_string())
      b.write_string("\n")
    }
  }
  for i = 0; i < emitted_edges.length(); i = i + 1 {
    let e = emitted_edges[i]
    let props = StringBuilder(capacity=32)
    if e.stroke.length() > 0 {
      props.write_string("stroke:")
      props.write_string(e.stroke)
    }
    if e.dashed {
      if props.to_string().length() > 0 {
        props.write_string(",")
      }
      props.write_string("stroke-dasharray: 6 4")
    }
    if e.stroke_width > 0.0 && e.stroke_width == e.stroke_width {
      if props.to_string().length() > 0 {
        props.write_string(",")
      }
      props.write_string("stroke-width:")
      props.write_string(e.stroke_width.to_string())
    }
    if props.to_string().length() > 0 {
      b.write_string("  linkStyle ")
      b.write_string(i.to_string())
      b.write_string(" ")
      b.write_string(props.to_string())
      b.write_string("\n")
    }
  }
  for s in scene.shapes {
    if emitted.contains(s.id) {
      let props = mermaid_shape_style_props(s)
      if props.length() > 0 {
        b.write_string("  style N")
        b.write_string(s.id.to_string())
        b.write_string(" ")
        b.write_string(props)
        b.write_string("\n")
      }
    }
  }
  b.to_string()
}
