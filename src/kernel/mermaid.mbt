// Mermaid flowchart import.
//
// Maps the subset that corresponds to editable nodes: flowchart node shapes
// and text, style/classDef fill/stroke/stroke-width/color, subgraphs,
// linkStyle and directed/undirected links with optional labels. Also accepts
// sequenceDiagram / stateDiagram / classDiagram and maps them onto the same
// graph model (see mermaid_kinds.mbt). Click handlers and other directives are
// skipped — an editor wants a graph, not a painted picture.

///|
pub(all) enum Direction {
  TopDown
  LeftRight
}

///|
/// Stable name, used by tests and debugging output.
pub fn dir_name(d : Direction) -> String {
  match d {
    TopDown => "TD"
    LeftRight => "LR"
  }
}

///|
/// A node parsed from a Mermaid flowchart line, plus optional style and
/// subgraph membership (`group` 0 = not in a subgraph).
pub struct ParsedNode {
  key : String
  mut text : String
  kind : ShapeKind
  mut fill : String
  mut stroke : String
  mut group : Int32
  mut stroke_width : Double
  mut text_color : String
  /// Optional numeric payload (pie slices mapped to a chart node).
  data : Array[Double]
}

///|
/// A directed edge parsed from a Mermaid flowchart.
pub struct ParsedEdge {
  from : String
  to : String
  label : String
  mut stroke : String
  mut dashed : Bool
  mut stroke_width : Double
  arrow_end : Bool
}

///|
/// Result of parsing Mermaid source: nodes, edges, direction and warnings.
pub struct MermaidDoc {
  direction : Direction
  nodes : Array[ParsedNode]
  edges : Array[ParsedEdge]
  warnings : Array[String]
}

///|
fn chars_of(s : String) -> Array[Char] {
  s.to_array()
}

///|
fn slice_str(cs : Array[Char], start : Int32, stop : Int32) -> String {
  let b = StringBuilder(capacity=32)
  let mut i = start
  while i < stop && i < cs.length() {
    b.write_char(cs[i])
    i = i + 1
  }
  b.to_string()
}

///|
/// Strip a `|label|` that follows a link operator.
priv enum SegKind {
  SegNode
  SegOp
  SegLabel
}

///|
priv struct Seg {
  kind : SegKind
  text : String
}

///|
priv struct LinkSplit {
  tokens : Array[String]
  labels : Array[String]
  ops : Array[String]
}

///|
fn is_bracket_open(c : Char) -> Bool {
  c == '[' || c == '(' || c == '{'
}

///|
fn is_bracket_close(c : Char) -> Bool {
  c == ']' || c == ')' || c == '}'
}

///|
/// Characters that can appear inside a link operator (`-->`, `-.->`, `===`).
fn is_op_char(c : Char) -> Bool {
  c == '-' || c == '=' || c == '.' || c == '>'
}

///|
/// Split a line into node / operator / label segments.
fn tokenize_line(line : String) -> Array[Seg] {
  let cs = chars_of(line)
  let n = cs.length()
  let segs : Array[Seg] = []
  let mut cur : Array[Char] = []
  let mut depth = 0
  let mut in_quote = false
  let mut i = 0
  while i < n {
    let ch = cs[i]
    if depth > 0 {
      // Brackets inside a quoted label (A["a]b"]) do not change nesting.
      if ch == '"' {
        in_quote = !in_quote
      } else if !in_quote {
        if is_bracket_open(ch) {
          depth = depth + 1
        } else if is_bracket_close(ch) {
          depth = depth - 1
        }
      }
      cur.push(ch)
      i = i + 1
      continue
    }
    if is_bracket_open(ch) {
      depth = depth + 1
      cur.push(ch)
      i = i + 1
      continue
    }
    if is_op_char(ch) {
      let start = i
      while i < n && is_op_char(cs[i]) {
        i = i + 1
      }
      if cur.length() > 0 {
        segs.push(Seg::{
          kind: SegNode,
          text: chars_to_string(cur).trim().to_owned(),
        })
        cur = []
      }
      segs.push(Seg::{ kind: SegOp, text: slice_str(cs, start, i), })
      // Optional |label| straight after the operator.
      let mut k = i
      while k < n && cs[k] == ' ' {
        k = k + 1
      }
      if k < n && cs[k] == '|' {
        let mut e = k + 1
        while e < n && cs[e] != '|' {
          e = e + 1
        }
        segs.push(Seg::{
          kind: SegLabel,
          text: slice_str(cs, k + 1, e).trim().to_owned(),
        })
        i = if e < n { e + 1 } else { e }
      }
      continue
    }
    cur.push(ch)
    i = i + 1
  }
  if cur.length() > 0 {
    segs.push(Seg::{
      kind: SegNode,
      text: chars_to_string(cur).trim().to_owned(),
    })
  }
  segs
}

///| Split `A[x] -->|yes| B(y)` and `A -- text --> B` into node tokens plus

///|
/// the label belonging to each consecutive pair.
fn split_links(line : String) -> LinkSplit {
  let segs = tokenize_line(line)
  let tokens : Array[String] = []
  let labels : Array[String] = []
  let ops : Array[String] = []
  let mut pending = ""
  let mut last_op = ""
  for idx = 0; idx < segs.length(); idx = idx + 1 {
    let seg = segs[idx]
    match seg.kind {
      SegOp => last_op = seg.text
      SegLabel => pending = seg.text
      SegNode => {
        // `A -- text --> B`: a node sandwiched between two operators is a label,
        // but only when the leading operator carries no arrow head (otherwise
        // `A --> B --> C` would lose B).
        let mut between_ops = false
        if idx > 0 && idx + 1 < segs.length() {
          match (segs[idx - 1].kind, segs[idx + 1].kind) {
            (SegOp, SegOp) =>
              if !segs[idx - 1].text.contains(">") {
                between_ops = true
              }
            _ => ()
          }
        }
        if between_ops {
          pending = seg.text
        } else if tokens.length() == 0 {
          tokens.push(seg.text)
        } else {
          labels.push(pending)
          ops.push(last_op)
          pending = ""
          tokens.push(seg.text)
        }
      }
    }
  }
  LinkSplit::{ tokens, labels, ops, }
}

///|
fn chars_to_string(cs : Array[Char]) -> String {
  slice_str(cs, 0, cs.length())
}

///|
/// Parse `A`, `A[Text]`, `B(Round)`, `B((Ellipse))`, `C{Diamond}`, plus the
/// Mermaid shapes the exporter emits: `[/Para/]`, `{{Hex}}`, `[(Cyl)]`, `(((Circ)))`.
fn parse_node_token(tok : String) -> (String, String, ShapeKind) {
  let cs = chars_of(tok)
  let n = cs.length()
  if n == 0 {
    return ("", "", Rect)
  }
  let mut open = -1
  for i = 0; i < n; i = i + 1 {
    if is_bracket_open(cs[i]) {
      open = i
      break
    }
  }
  if open <= 0 {
    // Bare reference (`B` inside `B --> C`): it carries no label, and must not
    // overwrite one that an earlier line already defined.
    return (tok, "", Rect)
  }
  let key = slice_str(cs, 0, open)
  let first = cs[open]
  let mut kind = Rect
  let mut start = open + 1
  let mut para_arm = ' '
  match first {
    '{' =>
      if start < n && cs[start] == '{' {
        kind = Hexagon
        start = start + 1
      } else {
        kind = Diamond
      }
    '(' =>
      if start + 1 < n && cs[start] == '(' && cs[start + 1] == '(' {
        kind = Circle
        start = start + 2
      } else if start < n && cs[start] == '(' {
        kind = Ellipse
        start = start + 1
      } else {
        kind = Round
      }
    '[' =>
      if start < n && cs[start] == '(' {
        kind = Cylinder
        start = start + 1
      } else if start < n && (cs[start] == '/' || cs[start] == '\\') {
        kind = Parallelogram
        para_arm = cs[start]
        start = start + 1
      } else {
        kind = Rect
      }
    _ => ()
  }
  let mut stop = n
  while stop > start && is_bracket_close(cs[stop - 1]) {
    stop = stop - 1
  }
  match kind {
    Parallelogram =>
      if stop > start && cs[stop - 1] == para_arm {
        stop = stop - 1
      }
    _ => ()
  }
  let text = if start < stop {
    slice_str(cs, start, stop).trim().to_owned()
  } else {
    ""
  }
  (key, unquote(text), kind)
}

///|
fn unquote(s : String) -> String {
  let cs = chars_of(s)
  let n = cs.length()
  if n >= 2 && cs[0] == '"' && cs[n - 1] == '"' {
    slice_str(cs, 1, n - 1)
  } else {
    s
  }
}

///|
fn contains_node(nodes : Array[ParsedNode], key : String) -> Bool {
  for n in nodes {
    if n.key == key {
      return true
    }
  }
  false
}

///|
fn style_prop(props : String, key : String) -> String {
  let prefix = key + ":"
  for part in props.split(",") {
    let p = part.to_owned().trim().to_owned()
    if p.has_prefix(prefix) {
      return p[prefix.length():].trim().to_owned()
    }
  }
  ""
}

///|
/// Parse a `stroke-width` style property, stripping an optional `px` suffix.
fn style_width(props : String) -> Double {
  let width_text = style_prop(props, "stroke-width")
    .replace_all(old="px", new="")
    .trim()
    .to_owned()
  match parse_number(width_text) {
    Some(w) => if w > 0.0 { w } else { 0.0 }
    None => 0.0
  }
}

///|
fn split_first_word(s : String) -> (String, String) {
  let t = s.trim().to_owned()
  let cs = t.to_array()
  let mut i = 0
  while i < cs.length() && cs[i] != ' ' && cs[i] != '\t' {
    i = i + 1
  }
  (slice_str(cs, 0, i), slice_str(cs, i, cs.length()).trim().to_owned())
}

///|
fn split_last_word(s : String) -> (String, String) {
  let t = s.trim().to_owned()
  let cs = t.to_array()
  let mut i = cs.length() - 1
  while i >= 0 && cs[i] != ' ' && cs[i] != '\t' {
    i = i - 1
  }
  if i < 0 {
    return ("", t)
  }
  (
    slice_str(cs, 0, i).trim().to_owned(),
    slice_str(cs, i + 1, cs.length()).trim().to_owned(),
  )
}

///|
fn split_commas(s : String) -> Array[String] {
  let out : Array[String] = []
  let cs = s.to_array()
  let mut start = 0
  for i = 0; i < cs.length(); i = i + 1 {
    if cs[i] == ',' {
      out.push(slice_str(cs, start, i).trim().to_owned())
      start = i + 1
    }
  }
  out.push(slice_str(cs, start, cs.length()).trim().to_owned())
  out
}

///|
/// Parse `G12` (the deterministic id form the exporter emits); -1 otherwise.
fn parse_nonneg_int(s : String) -> Int32 {
  let cs = s.trim().to_owned().to_array()
  if cs.length() == 0 {
    return -1
  }
  let mut v = 0
  for c in cs {
    let d = c.to_int() - '0'.to_int()
    if d < 0 || d > 9 {
      return -1
    }
    v = v * 10 + d
  }
  v
}

///|
fn parse_group_id(title : String) -> Int32 {
  let cs = title.trim().to_owned().to_array()
  if cs.length() < 2 || (cs[0] != 'G' && cs[0] != 'g') {
    return -1
  }
  let mut v = 0
  for i = 1; i < cs.length(); i = i + 1 {
    let d = cs[i].to_int() - '0'.to_int()
    if d < 0 || d > 9 {
      return -1
    }
    v = v * 10 + d
  }
  if v > 0 {
    v
  } else {
    -1
  }
}

///|
/// Lines that carry presentation or grouping only.
fn should_skip(lower : String) -> Bool {
  if lower == "end" || lower.has_prefix("subgraph") {
    return true
  }
  if lower.has_prefix("style") || lower.has_prefix("classdef") {
    return true
  }
  if lower.has_prefix("class ") || lower.has_prefix("click") {
    return true
  }
  if lower.has_prefix("linkstyle") || lower.has_prefix("direction") {
    return true
  }
  false
}

///|
/// Parse a Mermaid `flowchart` / `graph` document.
pub fn parse_mermaid(src : String) -> MermaidDoc {
  let first = mermaid_first_header(src)
  if first.has_prefix("sequencediagram") {
    return parse_sequence_diagram(src)
  }
  if first.has_prefix("statediagram") {
    return parse_state_diagram(src)
  }
  if first.has_prefix("classdiagram") {
    return parse_class_diagram(src)
  }
  if first.has_prefix("erdiagram") {
    return parse_er_diagram(src)
  }
  if first.has_prefix("gitgraph") {
    return parse_gitgraph_diagram(src)
  }
  if first.has_prefix("pie") {
    return parse_pie_diagram(src)
  }
  if first.has_prefix("timeline") {
    return parse_timeline_diagram(src)
  }
  if first.has_prefix("mindmap") {
    return parse_mindmap_diagram(src)
  }
  if first.has_prefix("quadrantchart") {
    return parse_quadrant_diagram(src)
  }
  if first.has_prefix("journey") {
    return parse_journey_diagram(src)
  }
  if first.has_prefix("sankey-beta") {
    return parse_sankey_diagram(src)
  }
  if first.has_prefix("xychart-beta") {
    return parse_xychart_diagram(src)
  }
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  let mut direction = TopDown
  let mut seen_header = false
  let class_defs : Array[(String, String, String, Double, String)] = []
  let class_assign : Array[(String, String)] = []
  let direct_styles : Array[(String, String, String, Double, String)] = []
  let link_styles : Array[(Int32, String, Bool, Double)] = []
  let group_stack : Array[Int32] = []
  let mut next_group = 1
  for raw in src.split("\n") {
    let mut line = raw.trim().to_owned()
    // `%%` starts a comment line; inside a quoted label it is plain text.
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    while line.length() > 0 {
      let last = line.to_array()[line.length() - 1]
      if last == ';' || last == '\r' {
        line = line[:line.length() - 1].to_owned()
      } else {
        break
      }
    }
    let lower = line.to_lower()
    if lower.has_prefix("flowchart") || lower.has_prefix("graph") {
      seen_header = true
      if line.contains("LR") || line.contains("RL") {
        direction = LeftRight
      }
      continue
    }
    if !seen_header {
      seen_header = true
    }
    if lower == "end" {
      if group_stack.length() > 0 {
        let _ = group_stack.pop()
      }
      continue
    }
    if lower.has_prefix("subgraph") {
      let mut title = line[8:].trim().to_owned()
      let cs = title.to_array()
      let mut cut = -1
      for i = 0; i < cs.length(); i = i + 1 {
        if cs[i] == '[' {
          cut = i
          break
        }
      }
      if cut >= 0 {
        title = slice_str(cs, 0, cut).trim().to_owned()
      }
      let mut gid = parse_group_id(title)
      if gid <= 0 {
        gid = next_group
      }
      if gid >= next_group {
        next_group = gid + 1
      }
      group_stack.push(gid)
      continue
    }
    if lower.has_prefix("classdef ") {
      let (cls, props) = split_first_word(line[8:].to_owned())
      if cls.length() > 0 {
        class_defs.push(
          (
            cls,
            style_prop(props, "fill"),
            style_prop(props, "stroke"),
            style_width(props),
            style_prop(props, "color"),
          ),
        )
      }
      continue
    }
    if lower.has_prefix("class ") {
      let rest = line[6:].trim().to_owned()
      let (node_list, cls) = split_last_word(rest)
      if cls.length() > 0 && node_list.length() > 0 {
        for key in split_commas(node_list) {
          if key.length() > 0 {
            class_assign.push((key, cls))
          }
        }
      }
      continue
    }
    if lower.has_prefix("style ") {
      let (key, props) = split_first_word(line[6:].trim().to_owned())
      if key.length() > 0 {
        direct_styles.push(
          (
            key,
            style_prop(props, "fill"),
            style_prop(props, "stroke"),
            style_width(props),
            style_prop(props, "color"),
          ),
        )
      }
      continue
    }
    if lower.has_prefix("linkstyle ") {
      let (idx_text, props) = split_first_word(line[10:].trim().to_owned())
      let idx = parse_nonneg_int(idx_text)
      if idx >= 0 {
        let width_text = style_prop(props, "stroke-width")
          .replace_all(old="px", new="")
          .trim()
          .to_owned()
        let sw = match parse_number(width_text) {
          Some(w) => if w > 0.0 { w } else { 0.0 }
          None => 0.0
        }
        link_styles.push(
          (
            idx,
            style_prop(props, "stroke"),
            style_prop(props, "stroke-dasharray").length() > 0,
            sw,
          ),
        )
      }
      continue
    }
    if should_skip(lower) {
      continue
    }
    let cur_group = if group_stack.length() > 0 {
      group_stack[group_stack.length() - 1]
    } else {
      0
    }
    let parts = split_links(line)
    if parts.tokens.length() == 0 {
      warnings.push("无法解析: " + line)
      continue
    }
    let mut prev_key = ""
    for i = 0; i < parts.tokens.length(); i = i + 1 {
      let tok = parts.tokens[i].trim().to_owned()
      if tok.length() == 0 {
        continue
      }
      let (key0, text, kind) = parse_node_token(tok)
      let key = if key0.length() > 0 {
        key0
      } else {
        "n" + nodes.length().to_string()
      }
      if !contains_node(nodes, key) {
        nodes.push(ParsedNode::{
          key,
          text: if text.length() > 0 {
            text
          } else {
            key
          },
          kind,
          fill: "",
          stroke: "",
          group: cur_group,
          stroke_width: 0.0,
          text_color: "",
          data: [],
        })
      } else {
        for n in nodes {
          if n.key == key {
            if text.length() > 0 {
              n.text = text
            }
            if cur_group != 0 && n.group == 0 {
              n.group = cur_group
            }
          }
        }
      }
      if i > 0 && prev_key.length() > 0 {
        let label = if i - 1 < parts.labels.length() {
          parts.labels[i - 1].trim().to_owned()
        } else {
          ""
        }
        let op = if i - 1 < parts.ops.length() { parts.ops[i - 1] } else { "" }
        let dashed = op.contains(".")
        let width = if op.contains("=") { 2.4 } else { 0.0 }
        let arrow_end = op.contains(">")
        edges.push(ParsedEdge::{
          from: prev_key,
          to: key,
          label: unquote(label),
          stroke: "",
          dashed,
          stroke_width: width,
          arrow_end,
        })
      }
      prev_key = key
    }
  }
  // Apply linkStyle directives (index refers to edge declaration order).
  for ls in link_styles {
    if ls.0 >= 0 && ls.0 < edges.length() {
      let e = edges[ls.0]
      if ls.1.length() > 0 {
        e.stroke = ls.1
      }
      if ls.2 {
        e.dashed = true
      }
      if ls.3 > 0.0 {
        e.stroke_width = ls.3
      }
    }
  }
  // Apply class styles first, then direct `style` lines (later ones win).
  for n in nodes {
    let mut fill = ""
    let mut stroke = ""
    let mut stroke_width = 0.0
    let mut text_color = ""
    for ca in class_assign {
      if ca.0 == n.key {
        for cd in class_defs {
          if cd.0 == ca.1 {
            if cd.1.length() > 0 {
              fill = cd.1
            }
            if cd.2.length() > 0 {
              stroke = cd.2
            }
            if cd.3 > 0.0 {
              stroke_width = cd.3
            }
            if cd.4.length() > 0 {
              text_color = cd.4
            }
          }
        }
      }
    }
    for ds in direct_styles {
      if ds.0 == n.key {
        if ds.1.length() > 0 {
          fill = ds.1
        }
        if ds.2.length() > 0 {
          stroke = ds.2
        }
        if ds.3 > 0.0 {
          stroke_width = ds.3
        }
        if ds.4.length() > 0 {
          text_color = ds.4
        }
      }
    }
    n.fill = fill
    n.stroke = stroke
    n.stroke_width = stroke_width
    n.text_color = text_color
  }
  MermaidDoc::{ direction, nodes, edges, warnings, }
}
