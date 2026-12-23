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
    Chart | Stroke | GanttBar | GanttAxis => None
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
/// Export with an explicit direction header (`flowchart TD` / `flowchart LR`).
pub fn scene_to_mermaid_dir(scene : Scene, direction : Direction) -> String {
  let b = StringBuilder(capacity=256)
  b.write_string("flowchart ")
  b.write_string(dir_name(direction))
  b.write_string("\n")
  let emitted : Array[Int32] = []
  for s in scene.shapes {
    match mermaid_node_delims(s.kind) {
      Some((open, close)) => {
        b.write_string("  N")
        b.write_string(s.id.to_string())
        b.write_string(open)
        b.write_string(mermaid_node_text(s.text))
        b.write_string(close)
        b.write_string("\n")
        emitted.push(s.id)
      }
      None => ()
    }
  }
  for e in scene.edges {
    if emitted.contains(e.from) && emitted.contains(e.to) {
      b.write_string("  N")
      b.write_string(e.from.to_string())
      let label = mermaid_edge_label(e.label)
      if label.length() > 0 {
        b.write_string(" -->|")
        b.write_string(label)
        b.write_string("| N")
      } else {
        b.write_string(" --> N")
      }
      b.write_string(e.to.to_string())
      b.write_string("\n")
    }
  }
  b.to_string()
}
