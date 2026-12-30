// Mermaid sequenceDiagram / stateDiagram / classDiagram import.
//
// These diagram types are mapped onto the same editable graph model as
// flowcharts: participants / states / classes become shapes and messages,
// transitions or relations become labelled edges. Export still emits
// `flowchart`, since the editor's native intermediate representation is a
// graph, not a painted diagram.

///|
fn mk_slice(cs : Array[Char], start : Int32, stop : Int32) -> String {
  let b = StringBuilder(capacity=32)
  let mut i = start
  while i < stop && i < cs.length() {
    b.write_char(cs[i])
    i = i + 1
  }
  b.to_string()
}

///|
fn mermaid_first_header(src : String) -> String {
  for raw in src.split("\n") {
    let line = raw.trim().to_owned()
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    return line.to_lower()
  }
  ""
}

///|
fn mk_ensure_node(
  nodes : Array[ParsedNode],
  key : String,
  text : String,
  kind : ShapeKind,
) -> Unit {
  let k = key.trim().to_owned()
  if k.length() == 0 {
    return
  }
  for n in nodes {
    if n.key == k {
      if text.length() > 0 && text != k && (n.text == k || n.text.length() == 0) {
        n.text = text
      }
      return
    }
  }
  nodes.push(ParsedNode::{
    key: k,
    text: if text.length() > 0 {
      text
    } else {
      k
    },
    kind,
    fill: "",
    stroke: "",
    group: 0,
    stroke_width: 0.0,
    text_color: "",
    data: [],
  })
}

///|
fn mk_split_label(line : String) -> (String, String) {
  match line.find(":") {
    Some(p) => (line[:p].trim().to_owned(), line[p + 1:].trim().to_owned())
    None => (line.trim().to_owned(), "")
  }
}

///|
fn mk_split_as(rest : String) -> (String, String) {
  let lower = rest.to_lower()
  match lower.find(" as ") {
    Some(p) => (rest[:p].trim().to_owned(), rest[p + 4:].trim().to_owned())
    None => (rest.trim().to_owned(), "")
  }
}

///|
fn mk_find_op(line : String, ops : Array[String]) -> (Int32, Int32, String)? {
  let mut best_pos = -1
  let mut best_len = 0
  let mut best_op = ""
  for op in ops {
    match line.find(op) {
      Some(p) =>
        if best_pos < 0 ||
          p < best_pos ||
          (p == best_pos && op.length() > best_len) {
          best_pos = p
          best_len = op.length()
          best_op = op
        }
      None => ()
    }
  }
  if best_pos >= 0 {
    Some((best_pos, best_pos + best_len, best_op))
  } else {
    None
  }
}

// ---------------------------------------------------------------------------
// sequenceDiagram
// ---------------------------------------------------------------------------

///|
fn mk_seq_arrow(head : String) -> (String, String, String)? {
  let cs = head.to_array()
  let n = cs.length()
  let mut i = 0
  while i < n {
    let c = cs[i]
    if c == '-' || c == '=' || c == '<' || c == '>' {
      let start = i
      while i < n &&
            (
              cs[i] == '-' ||
              cs[i] == '=' ||
              cs[i] == '>' ||
              cs[i] == '<' ||
              cs[i] == 'x' ||
              cs[i] == ')'
            ) {
        i = i + 1
      }
      let arrow = mk_slice(cs, start, i)
      let left = mk_slice(cs, 0, start).trim().to_owned()
      let mut rs = i
      while rs < n && (cs[rs] == '+' || cs[rs] == '-') {
        rs = rs + 1
      }
      let right = mk_slice(cs, rs, n).trim().to_owned()
      if left.length() > 0 && right.length() > 0 && arrow.contains("-") {
        return Some((left, right, arrow))
      }
      return None
    }
    if c == '"' {
      i = i + 1
      while i < n && cs[i] != '"' {
        i = i + 1
      }
    }
    i = i + 1
  }
  None
}

///|
fn parse_sequence_diagram(src : String) -> MermaidDoc {
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  for raw in src.split("\n") {
    let line = raw.trim().to_owned()
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    let lower = line.to_lower()
    if lower.has_prefix("sequencediagram") {
      continue
    }
    if lower.has_prefix("participant ") || lower.has_prefix("actor ") {
      let offset = if lower.has_prefix("participant ") { 12 } else { 6 }
      let rest = line[offset:].trim().to_owned()
      let (key, alias_text) = mk_split_as(rest)
      let k = unquote(key.trim().to_owned())
      let t = if alias_text.length() > 0 {
        unquote(alias_text.trim().to_owned())
      } else {
        k
      }
      mk_ensure_node(nodes, k, t, Rect)
      continue
    }
    if lower.has_prefix("note ") ||
      lower.has_prefix("activate ") ||
      lower.has_prefix("deactivate ") ||
      lower.has_prefix("autonumber") ||
      lower.has_prefix("loop") ||
      lower.has_prefix("alt") ||
      lower.has_prefix("opt") ||
      lower.has_prefix("par") ||
      lower.has_prefix("critical") ||
      lower.has_prefix("break") ||
      lower.has_prefix("rect") ||
      lower.has_prefix("box") ||
      lower == "else" ||
      lower == "end" {
      continue
    }
    let (head, label) = mk_split_label(line)
    match mk_seq_arrow(head) {
      Some((frm, to, arrow)) => {
        let f = unquote(frm.trim().to_owned())
        let t = unquote(to.trim().to_owned())
        if f.length() > 0 && t.length() > 0 {
          mk_ensure_node(nodes, f, f, Rect)
          mk_ensure_node(nodes, t, t, Rect)
          edges.push(ParsedEdge::{
            from: f,
            to: t,
            label: unquote(label),
            stroke: "",
            dashed: arrow.contains("--"),
            stroke_width: 0.0,
            arrow_end: true,
          })
        }
      }
      None => warnings.push("无法解析: " + line)
    }
  }
  MermaidDoc::{ direction: TopDown, nodes, edges, warnings, }
}

// ---------------------------------------------------------------------------
// stateDiagram
// ---------------------------------------------------------------------------

///|
fn mk_state_node(raw : String, is_target : Bool) -> (String, String, ShapeKind) {
  let key = unquote(raw.trim().to_owned())
  if key == "[*]" {
    if is_target {
      ("__end", "结束", Circle)
    } else {
      ("__start", "开始", Circle)
    }
  } else {
    (key, key, Round)
  }
}

///|
fn parse_state_diagram(src : String) -> MermaidDoc {
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  let ops = ["-->", "->"]
  for raw in src.split("\n") {
    let line = raw.trim().to_owned()
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    let lower = line.to_lower()
    if lower.has_prefix("statediagram") {
      continue
    }
    if line == "}" {
      continue
    }
    if lower.has_prefix("state ") {
      let mut rest = line[6:].trim().to_owned()
      if rest.has_suffix("{") {
        rest = rest[:rest.length() - 1].trim().to_owned()
      }
      let (key_part, alias_text) = mk_split_as(rest)
      let key = unquote(key_part.trim().to_owned())
      let text = if alias_text.length() > 0 {
        unquote(alias_text.trim().to_owned())
      } else {
        key
      }
      if key.length() > 0 {
        mk_ensure_node(nodes, key, text, Round)
      }
      continue
    }
    if lower.has_prefix("classdef") ||
      lower.has_prefix("class ") ||
      lower.has_prefix("style ") ||
      lower.has_prefix("direction ") ||
      lower.has_prefix("note ") ||
      lower.has_prefix("<<") ||
      line.has_prefix("--") {
      continue
    }
    match mk_find_op(line, ops) {
      Some((pos, end, op)) => {
        let left = line[:pos].trim().to_owned()
        let after = line[end:].trim().to_owned()
        let (right_text, label) = mk_split_label(after)
        let (fk, ft, fk_kind) = mk_state_node(left, false)
        let (tk, tt, tk_kind) = mk_state_node(right_text, true)
        if fk.length() > 0 && tk.length() > 0 {
          mk_ensure_node(nodes, fk, ft, fk_kind)
          mk_ensure_node(nodes, tk, tt, tk_kind)
          edges.push(ParsedEdge::{
            from: fk,
            to: tk,
            label: unquote(label),
            stroke: "",
            dashed: op.contains("."),
            stroke_width: 0.0,
            arrow_end: true,
          })
        }
      }
      None =>
        if !line.contains(":") && !line.contains("{") && !line.contains("}") {
          warnings.push("无法解析: " + line)
        }
    }
  }
  MermaidDoc::{ direction: TopDown, nodes, edges, warnings, }
}

// ---------------------------------------------------------------------------
// classDiagram
// ---------------------------------------------------------------------------

///|
fn mk_is_mult_token(t : String) -> Bool {
  let s = t.trim().to_owned()
  if s.length() == 0 {
    return false
  }
  if s == "n" || s == "*" {
    return true
  }
  if s[0] == '"' {
    return true
  }
  let cs = s.to_array()
  let mut has_alpha = false
  for c in cs {
    if (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') {
      has_alpha = true
    }
  }
  !has_alpha &&
  (
    s.contains("..") ||
    s.contains("*") ||
    (cs.length() == 1 && (s == "0" || s == "1"))
  )
}

///|
fn mk_split_tokens_rev(s : String) -> (String, String) {
  let t = s.trim().to_owned()
  let cs = t.to_array()
  let mut i = cs.length() - 1
  while i >= 0 && cs[i] != ' ' && cs[i] != '\t' {
    i = i - 1
  }
  if i < 0 {
    ("", t)
  } else {
    (
      mk_slice(cs, 0, i).trim().to_owned(),
      mk_slice(cs, i + 1, cs.length()).trim().to_owned(),
    )
  }
}

///|
fn mk_split_tokens_fwd(s : String) -> (String, String) {
  let t = s.trim().to_owned()
  let cs = t.to_array()
  let mut i = 0
  while i < cs.length() && cs[i] != ' ' && cs[i] != '\t' {
    i = i + 1
  }
  (mk_slice(cs, 0, i), mk_slice(cs, i, cs.length()).trim().to_owned())
}

///|
fn mk_class_clean_left(s : String) -> String {
  let mut cur = s.trim().to_owned()
  let mut steps = 0
  while steps < 4 {
    steps = steps + 1
    let (head, tail) = mk_split_tokens_rev(cur)
    if head.length() > 0 && mk_is_mult_token(tail) {
      cur = head.trim().to_owned()
    } else {
      break
    }
  }
  cur
}

///|
fn mk_class_clean_right(s : String) -> String {
  let mut cur = s.trim().to_owned()
  let mut steps = 0
  while steps < 4 {
    steps = steps + 1
    let (head, rest) = mk_split_tokens_fwd(cur)
    if rest.length() > 0 && mk_is_mult_token(head) {
      cur = rest
    } else {
      break
    }
  }
  cur
}

///|
fn parse_class_diagram(src : String) -> MermaidDoc {
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  let ops = [
    "<|--", "--|>", "<|..", "..|>", "*--", "--*", "o--", "--o", "<--", "-->", "..>",
    "<..", "--", "..",
  ]
  for raw in src.split("\n") {
    let line = raw.trim().to_owned()
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    let lower = line.to_lower()
    if lower.has_prefix("classdiagram") {
      continue
    }
    if lower.has_prefix("class ") {
      let mut rest = line[6:].trim().to_owned()
      if rest.has_suffix("{") {
        rest = rest[:rest.length() - 1].trim().to_owned()
      }
      let (head, _) = mk_split_tokens_fwd(rest)
      let mut key = unquote(head.trim().to_owned())
      if key.length() > 0 && key.contains("[") {
        match key.find("[") {
          Some(p) => key = key[:p].trim().to_owned()
          None => ()
        }
      }
      if key.length() > 0 {
        mk_ensure_node(nodes, key, key, Rect)
      }
      continue
    }
    if lower.has_prefix("note ") ||
      lower.has_prefix("classdef") ||
      lower.has_prefix("cssclass") ||
      lower.has_prefix("namespace") ||
      lower.has_prefix("direction ") ||
      lower.has_prefix("style ") ||
      lower.has_prefix("<<") ||
      line == "}" {
      continue
    }
    match mk_find_op(line, ops) {
      Some((pos, end, op)) => {
        let left_raw = line[:pos].trim().to_owned()
        let right_part = line[end:].trim().to_owned()
        let (right_raw, label) = mk_split_label(right_part)
        let lk = unquote(mk_class_clean_left(left_raw))
        let rk = unquote(mk_class_clean_right(right_raw))
        if lk.length() > 0 && rk.length() > 0 {
          mk_ensure_node(nodes, lk, lk, Rect)
          mk_ensure_node(nodes, rk, rk, Rect)
          let (from, to) = if op.has_prefix("<") { (rk, lk) } else { (lk, rk) }
          edges.push(ParsedEdge::{
            from,
            to,
            label: unquote(label),
            stroke: "",
            dashed: op.contains(".."),
            stroke_width: 0.0,
            arrow_end: true,
          })
        }
      }
      None => ()
    }
  }
  MermaidDoc::{ direction: TopDown, nodes, edges, warnings, }
}

// ---------------------------------------------------------------------------
// erDiagram
// ---------------------------------------------------------------------------

///|
fn mk_entity_left(s : String) -> String {
  let t = s.trim().to_owned()
  if t.length() == 0 {
    return ""
  }
  let cs = t.to_array()
  if cs[0] == '"' {
    let mut i = 1
    while i < cs.length() && cs[i] != '"' {
      i = i + 1
    }
    return mk_slice(cs, 1, i)
  }
  let (head, _) = mk_split_tokens_fwd(t)
  head
}

///|
fn mk_entity_right(s : String) -> String {
  let t = s.trim().to_owned()
  if t.length() == 0 {
    return ""
  }
  let cs = t.to_array()
  if cs[cs.length() - 1] == '"' {
    let mut i = cs.length() - 2
    while i >= 0 && cs[i] != '"' {
      i = i - 1
    }
    if i >= 0 {
      return mk_slice(cs, i + 1, cs.length() - 1)
    }
  }
  let (_, tail) = mk_split_tokens_rev(t)
  tail
}

///|
fn parse_er_diagram(src : String) -> MermaidDoc {
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  let ops = ["--", ".."]
  for raw in src.split("\n") {
    let line = raw.trim().to_owned()
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    let lower = line.to_lower()
    if lower.has_prefix("erdiagram") ||
      lower.has_prefix("direction ") ||
      lower.has_prefix("classdef") ||
      lower.has_prefix("style ") ||
      line == "}" {
      continue
    }
    let (head, label) = mk_split_label(line)
    let rel = mk_find_op(head, ops)
    if line.contains("{") && rel is None {
      let cut = match line.find("{") {
        Some(p) => p
        None => line.length()
      }
      let key = unquote(mk_entity_left(line[:cut].trim().to_owned()))
      if key.length() > 0 {
        mk_ensure_node(nodes, key, key, Rect)
      }
      continue
    }
    match rel {
      Some((pos, end, op)) => {
        let left_part = head[:pos].trim().to_owned()
        let right_part = head[end:].trim().to_owned()
        let lk = unquote(mk_entity_left(left_part))
        let rk = unquote(mk_entity_right(right_part))
        if lk.length() > 0 && rk.length() > 0 {
          mk_ensure_node(nodes, lk, lk, Rect)
          mk_ensure_node(nodes, rk, rk, Rect)
          edges.push(ParsedEdge::{
            from: lk,
            to: rk,
            label: unquote(label),
            stroke: "",
            dashed: op.contains(".."),
            stroke_width: 0.0,
            arrow_end: false,
          })
        }
      }
      None => ()
    }
  }
  MermaidDoc::{ direction: TopDown, nodes, edges, warnings, }
}

// ---------------------------------------------------------------------------
// gitGraph
// ---------------------------------------------------------------------------

///|
fn mk_branch_head(heads : Map[String, String], name : String) -> String {
  match heads.get(name) {
    Some(v) => v
    None => ""
  }
}

///|
fn mk_set_branch_head(
  heads : Map[String, String],
  name : String,
  head : String,
) -> Unit {
  heads[name] = head
}

///|
fn mk_git_quoted_id(line : String) -> String {
  let lower = line.to_lower()
  match lower.find("id:") {
    Some(p) => {
      let rest = line[p + 3:].to_owned()
      match rest.find("\"") {
        Some(q) => {
          let after = rest[q + 1:].to_owned()
          match after.find("\"") {
            Some(r) => after[:r].to_owned()
            None => ""
          }
        }
        None => ""
      }
    }
    None => ""
  }
}

///|
fn parse_gitgraph_diagram(src : String) -> MermaidDoc {
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  let heads : Map[String, String] = Map([])
  let mut current_branch = "main"
  let mut commit_no = 0
  for raw in src.split("\n") {
    let line = raw.trim().to_owned()
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    let lower = line.to_lower()
    if lower.has_prefix("gitgraph") ||
      lower.has_prefix("options") ||
      lower.has_prefix("acctitle") ||
      lower.has_prefix("accdescr") {
      continue
    }
    if lower.has_prefix("commit") || lower.has_prefix("merge ") {
      commit_no = commit_no + 1
      let key = "c" + commit_no.to_string()
      let is_merge = lower.has_prefix("merge ")
      let text = if is_merge {
        "merge " + line[6:].trim().to_owned()
      } else {
        let id = mk_git_quoted_id(line)
        if id.length() > 0 {
          id
        } else {
          current_branch + " #" + commit_no.to_string()
        }
      }
      mk_ensure_node(nodes, key, text, Circle)
      let cur = mk_branch_head(heads, current_branch)
      if is_merge {
        let target = line[6:].trim().to_owned()
        let other = mk_branch_head(heads, target)
        if cur.length() > 0 {
          edges.push(ParsedEdge::{
            from: cur,
            to: key,
            label: "",
            stroke: "",
            dashed: false,
            stroke_width: 0.0,
            arrow_end: true,
          })
        }
        if other.length() > 0 && other != cur {
          edges.push(ParsedEdge::{
            from: other,
            to: key,
            label: "",
            stroke: "",
            dashed: false,
            stroke_width: 0.0,
            arrow_end: true,
          })
        }
      } else if cur.length() > 0 {
        edges.push(ParsedEdge::{
          from: cur,
          to: key,
          label: "",
          stroke: "",
          dashed: false,
          stroke_width: 0.0,
          arrow_end: true,
        })
      }
      mk_set_branch_head(heads, current_branch, key)
      continue
    }
    if lower.has_prefix("branch ") {
      let name = line[7:].trim().to_owned()
      let cur = mk_branch_head(heads, current_branch)
      mk_set_branch_head(heads, name, cur)
      continue
    }
    if lower.has_prefix("checkout ") || lower.has_prefix("switch ") {
      let offset = if lower.has_prefix("checkout ") { 9 } else { 7 }
      let name = line[offset:].trim().to_owned()
      if name.length() > 0 {
        current_branch = name
      }
      continue
    }
    if lower.has_prefix("cherry-pick") || lower.has_prefix("tag ") {
      continue
    }
    warnings.push("无法解析: " + line)
  }
  MermaidDoc::{ direction: TopDown, nodes, edges, warnings, }
}

// ---------------------------------------------------------------------------
// pie
// ---------------------------------------------------------------------------

///|
fn parse_pie_diagram(src : String) -> MermaidDoc {
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  let labels : Array[String] = []
  let values : Array[Double] = []
  let mut title = ""
  for raw in src.split("\n") {
    let line = raw.trim().to_owned()
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    let lower = line.to_lower()
    if lower.has_prefix("pie") {
      let mut rest = line[3:].trim().to_owned()
      if rest.to_lower().has_prefix("showdata") {
        rest = rest[8:].trim().to_owned()
      }
      if rest.to_lower().has_prefix("title ") {
        title = rest[6:].trim().to_owned()
      }
      continue
    }
    if lower.has_prefix("title ") {
      title = line[6:].trim().to_owned()
      continue
    }
    let (head, val_text) = mk_split_label(line)
    let label = unquote(head.trim().to_owned()).trim().to_owned()
    match parse_number(val_text.trim().to_owned()) {
      Some(v) =>
        if label.length() > 0 {
          labels.push(label)
          values.push(v)
        }
      None => warnings.push("无法解析: " + line)
    }
  }
  if labels.length() > 0 {
    let text = StringBuilder(capacity=32)
    text.write_string("bar|")
    for i = 0; i < labels.length(); i = i + 1 {
      if i > 0 {
        text.write_string("|")
      }
      text.write_string(labels[i].replace_all(old="|", new="/"))
    }
    if title.length() > 0 {
      nodes.push(ParsedNode::{
        key: "__title",
        text: title,
        kind: Text,
        fill: "",
        stroke: "",
        group: 0,
        stroke_width: 0.0,
        text_color: "",
        data: [],
      })
    }
    nodes.push(ParsedNode::{
      key: "__pie",
      text: text.to_string(),
      kind: Chart,
      fill: "",
      stroke: "",
      group: 0,
      stroke_width: 0.0,
      text_color: "",
      data: values,
    })
  }
  MermaidDoc::{ direction: TopDown, nodes, edges, warnings, }
}

// ---------------------------------------------------------------------------
// timeline
// ---------------------------------------------------------------------------

///|
fn parse_timeline_diagram(src : String) -> MermaidDoc {
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  let mut title = ""
  let mut prev_period = ""
  let mut period_index = 0
  for raw in src.split("\n") {
    let line = raw.trim().to_owned()
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    let lower = line.to_lower()
    if lower.has_prefix("timeline") ||
      lower.has_prefix("section ") ||
      lower.has_prefix("axisformat") {
      continue
    }
    if lower.has_prefix("title ") {
      title = line[6:].trim().to_owned()
      continue
    }
    let (head, rest) = mk_split_label(line)
    let parts : Array[String] = []
    for p in rest.split(":") {
      let t = p.to_owned().trim().to_owned()
      if t.length() > 0 {
        parts.push(t)
      }
    }
    let period = unquote(head.trim().to_owned())
    if period.length() == 0 {
      warnings.push("无法解析: " + line)
      continue
    }
    let pkey = "tl_p" + period_index.to_string()
    mk_ensure_node(nodes, pkey, period, Round)
    if prev_period.length() > 0 {
      edges.push(ParsedEdge::{
        from: prev_period,
        to: pkey,
        label: "",
        stroke: "",
        dashed: false,
        stroke_width: 0.0,
        arrow_end: true,
      })
    }
    for j = 0; j < parts.length(); j = j + 1 {
      let ekey = "tl_e" + period_index.to_string() + "_" + j.to_string()
      mk_ensure_node(nodes, ekey, parts[j], Rect)
      edges.push(ParsedEdge::{
        from: pkey,
        to: ekey,
        label: "",
        stroke: "",
        dashed: false,
        stroke_width: 0.0,
        arrow_end: false,
      })
    }
    prev_period = pkey
    period_index = period_index + 1
  }
  if title.length() > 0 {
    nodes.push(ParsedNode::{
      key: "__title",
      text: title,
      kind: Text,
      fill: "",
      stroke: "",
      group: 0,
      stroke_width: 0.0,
      text_color: "",
      data: [],
    })
  }
  MermaidDoc::{ direction: LeftRight, nodes, edges, warnings, }
}

// ---------------------------------------------------------------------------
// mindmap
// ---------------------------------------------------------------------------

///|
fn mk_find_ascii(s : String, code : Int32) -> Int32 {
  let mut i = 0
  while i < s.length() {
    if s[i].to_int() == code {
      return i
    }
    i = i + 1
  }
  -1
}

///|
fn mk_prefix_is_id(t : String, end : Int32) -> Bool {
  let mut i = 0
  while i < end {
    let c = t[i]
    if c == ' ' || c == '\t' {
      return false
    }
    i = i + 1
  }
  true
}

///|
fn mk_mindmap_text(raw : String) -> (String, ShapeKind) {
  let t = raw.trim().to_owned()
  let n = t.length()
  if n == 0 {
    return ("", Rect)
  }
  if t.has_prefix("::") {
    return ("", Rect)
  }
  // Mindmap nodes may carry an identifier before their shape delimiters,
  // e.g. `root((mindmap))` or `item[Label]`.
  if n > 4 && t.has_suffix("))") {
    let pos = if t.has_prefix("((") { 0 } else { mk_find_ascii(t, 40) }
    if pos >= 0 && n - pos > 4 && mk_prefix_is_id(t, pos) {
      return (t[pos + 2:n - 2].trim().to_owned(), Circle)
    }
  }
  if n > 2 && t.has_suffix(")") {
    let pos = if t.has_prefix("(") { 0 } else { mk_find_ascii(t, 40) }
    if pos >= 0 && n - pos > 2 && mk_prefix_is_id(t, pos) {
      return (t[pos + 1:n - 1].trim().to_owned(), Round)
    }
  }
  if n > 2 && t.has_suffix("]") {
    let pos = if t.has_prefix("[") { 0 } else { mk_find_ascii(t, 91) }
    if pos >= 0 && n - pos > 2 && mk_prefix_is_id(t, pos) {
      return (t[pos + 1:n - 1].trim().to_owned(), Rect)
    }
  }
  if n > 2 && t.has_suffix("}") {
    let pos = if t.has_prefix("{") { 0 } else { mk_find_ascii(t, 123) }
    if pos >= 0 && n - pos > 2 && mk_prefix_is_id(t, pos) {
      return (t[pos + 1:n - 1].trim().to_owned(), Diamond)
    }
  }
  (t, Rect)
}

///|
fn parse_mindmap_diagram(src : String) -> MermaidDoc {
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  let stack_indent : Array[Int32] = []
  let stack_key : Array[String] = []
  let mut idx = 0
  for raw in src.split("\n") {
    let trimmed = raw.trim().to_owned()
    if trimmed.length() == 0 || trimmed.has_prefix("%%") {
      continue
    }
    let lower = trimmed.to_lower()
    if lower.has_prefix("mindmap") {
      continue
    }
    if trimmed.has_prefix("::") ||
      lower.has_prefix("classdef") ||
      lower.has_prefix("style ") {
      continue
    }
    let mut indent = 0
    let cs = raw.to_array()
    while indent < cs.length() && (cs[indent] == ' ' || cs[indent] == '\t') {
      indent = indent + 1
    }
    let (text, kind) = mk_mindmap_text(trimmed)
    if text.length() == 0 {
      continue
    }
    while stack_indent.length() > 0 &&
          stack_indent[stack_indent.length() - 1] >= indent {
      let _ = stack_indent.pop()
      let _ = stack_key.pop()
    }
    let key = "mm_" + idx.to_string()
    idx = idx + 1
    mk_ensure_node(nodes, key, text, kind)
    if stack_key.length() > 0 {
      let parent = stack_key[stack_key.length() - 1]
      edges.push(ParsedEdge::{
        from: parent,
        to: key,
        label: "",
        stroke: "",
        dashed: false,
        stroke_width: 0.0,
        arrow_end: false,
      })
    }
    stack_indent.push(indent)
    stack_key.push(key)
  }
  MermaidDoc::{ direction: TopDown, nodes, edges, warnings, }
}

// ---------------------------------------------------------------------------
// quadrantChart
// ---------------------------------------------------------------------------

///|
fn parse_quadrant_diagram(src : String) -> MermaidDoc {
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  let mut idx = 0
  let mut has_title = false
  for raw in src.split("\n") {
    let line = raw.trim().to_owned()
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    let lower = line.to_lower()
    if lower.has_prefix("quadrantchart") {
      continue
    }
    if lower.has_prefix("title ") {
      let key = "qc_t" + idx.to_string()
      idx = idx + 1
      mk_ensure_node(nodes, key, line[6:].trim().to_owned(), Text)
      if !has_title {
        has_title = true
      }
      continue
    }
    if lower.has_prefix("x-axis ") || lower.has_prefix("y-axis ") {
      let key = "qc_a" + idx.to_string()
      idx = idx + 1
      mk_ensure_node(nodes, key, line, Text)
      continue
    }
    if lower.has_prefix("quadrant-") {
      let body = line[9:].trim().to_owned()
      let (qid, label) = match body.split_once(":") {
        Some((h, l)) => (h.trim().to_owned(), l.trim().to_owned())
        None =>
          match body.split_once(" ") {
            Some((h, l)) => (h.trim().to_owned(), l.trim().to_owned())
            None => (body, "")
          }
      }
      let key = "qc_q" + idx.to_string()
      idx = idx + 1
      let qname = "quadrant-" + qid
      let text = if label.length() > 0 { qname + ": " + label } else { qname }
      mk_ensure_node(nodes, key, text, Round)
      continue
    }
    let (head, rest) = mk_split_label(line)
    let name = unquote(head.trim().to_owned())
    if name.length() > 0 && rest.length() > 0 && rest.has_prefix("[") {
      let key = "qc_p" + idx.to_string()
      idx = idx + 1
      let vals = svg_num_list(
        rest
        .trim()
        .to_owned()
        .replace_all(old="[", new="")
        .replace_all(old="]", new=""),
      )
      let label = if vals.length() >= 2 {
        name + " (" + vals[0].to_string() + ", " + vals[1].to_string() + ")"
      } else {
        name
      }
      mk_ensure_node(nodes, key, label, Rect)
      continue
    }
    warnings.push("无法解析: " + line)
  }
  MermaidDoc::{ direction: TopDown, nodes, edges, warnings, }
}

// ---------------------------------------------------------------------------
// journey
// ---------------------------------------------------------------------------

///|
fn mk_csv_fields(line : String) -> Array[String] {
  let out : Array[String] = []
  let cur = StringBuilder(capacity=16)
  let cs = line.to_array()
  let mut i = 0
  let mut in_quote = false
  while i < cs.length() {
    let ch = cs[i]
    if in_quote {
      if ch == '"' {
        if i + 1 < cs.length() && cs[i + 1] == '"' {
          cur.write_char('"')
          i = i + 2
        } else {
          in_quote = false
          i = i + 1
        }
      } else {
        cur.write_char(ch)
        i = i + 1
      }
    } else if ch == '"' {
      in_quote = true
      i = i + 1
    } else if ch == ',' {
      out.push(cur.to_string().trim().to_owned())
      let _ = cur.reset()
      i = i + 1
    } else {
      cur.write_char(ch)
      i = i + 1
    }
  }
  out.push(cur.to_string().trim().to_owned())
  out
}

///|
fn mk_journey_task_text(
  name : String,
  score : String,
  actors : String,
) -> String {
  let mut t = name
  if score.length() > 0 {
    t = t + " (" + score + ")"
  }
  if actors.length() > 0 {
    t = t + " · " + actors
  }
  t
}

///|
fn parse_journey_diagram(src : String) -> MermaidDoc {
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  let mut title = ""
  let mut section_key = ""
  let mut prev_section = ""
  let mut section_no = 0
  let mut task_no = 0
  for raw in src.split("\n") {
    let line = raw.trim().to_owned()
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    let lower = line.to_lower()
    if lower.has_prefix("journey") {
      continue
    }
    if lower.has_prefix("title ") {
      title = line[6:].trim().to_owned()
      continue
    }
    if lower.has_prefix("section ") {
      let name = line[8:].trim().to_owned()
      let key = "js_s" + section_no.to_string()
      section_no = section_no + 1
      mk_ensure_node(nodes, key, name, Round)
      if prev_section.length() > 0 {
        edges.push(ParsedEdge::{
          from: prev_section,
          to: key,
          label: "",
          stroke: "",
          dashed: false,
          stroke_width: 0.0,
          arrow_end: true,
        })
      }
      prev_section = key
      section_key = key
      continue
    }
    let (head, rest) = mk_split_label(line)
    let name = unquote(head.trim().to_owned()).trim().to_owned()
    let (score_text, actors) = if rest.length() > 0 {
      let (s, a) = mk_split_label(rest)
      (s.trim().to_owned(), a.trim().to_owned())
    } else {
      ("", "")
    }
    let score : Double? = if score_text.length() > 0 {
      parse_number(score_text)
    } else {
      None
    }
    if name.length() == 0 ||
      (rest.length() > 0 && score_text.length() > 0 && score is None) {
      warnings.push("无法解析: " + line)
      continue
    }
    if section_key.length() == 0 {
      let key = "js_s" + section_no.to_string()
      section_no = section_no + 1
      mk_ensure_node(nodes, key, "Journey", Round)
      if prev_section.length() > 0 {
        edges.push(ParsedEdge::{
          from: prev_section,
          to: key,
          label: "",
          stroke: "",
          dashed: false,
          stroke_width: 0.0,
          arrow_end: true,
        })
      }
      prev_section = key
      section_key = key
    }
    let key = "js_t" + task_no.to_string()
    task_no = task_no + 1
    let data : Array[Double] = match score {
      Some(v) => [v]
      None => []
    }
    nodes.push(ParsedNode::{
      key,
      text: mk_journey_task_text(name, score_text, actors),
      kind: Rect,
      fill: "",
      stroke: "",
      group: 0,
      stroke_width: 0.0,
      text_color: "",
      data,
    })
    edges.push(ParsedEdge::{
      from: section_key,
      to: key,
      label: "",
      stroke: "",
      dashed: false,
      stroke_width: 0.0,
      arrow_end: false,
    })
  }
  if title.length() > 0 {
    nodes.push(ParsedNode::{
      key: "__title",
      text: title,
      kind: Text,
      fill: "",
      stroke: "",
      group: 0,
      stroke_width: 0.0,
      text_color: "",
      data: [],
    })
  }
  MermaidDoc::{ direction: LeftRight, nodes, edges, warnings, }
}

// ---------------------------------------------------------------------------
// sankey-beta
// ---------------------------------------------------------------------------

///|
fn parse_sankey_diagram(src : String) -> MermaidDoc {
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  let key_map : Map[String, String] = Map([])
  let mut node_no = 0
  for raw in src.split("\n") {
    let line = raw.trim().to_owned()
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    let lower = line.to_lower()
    if lower.has_prefix("sankey-beta") {
      continue
    }
    let fields = mk_csv_fields(line)
    if fields.length() < 3 {
      warnings.push("无法解析: " + line)
      continue
    }
    let from = unquote(fields[0].trim().to_owned()).trim().to_owned()
    let to = unquote(fields[1].trim().to_owned()).trim().to_owned()
    let value_text = fields[2].trim().to_owned()
    if from.length() == 0 ||
      to.length() == 0 ||
      parse_number(value_text) is None {
      warnings.push("无法解析: " + line)
      continue
    }
    let fkey = match key_map.get(from) {
      Some(k) => k
      None => {
        let k = "sk_n" + node_no.to_string()
        node_no = node_no + 1
        key_map[from] = k
        mk_ensure_node(nodes, k, from, Rect)
        k
      }
    }
    let tkey = match key_map.get(to) {
      Some(k) => k
      None => {
        let k = "sk_n" + node_no.to_string()
        node_no = node_no + 1
        key_map[to] = k
        mk_ensure_node(nodes, k, to, Rect)
        k
      }
    }
    edges.push(ParsedEdge::{
      from: fkey,
      to: tkey,
      label: value_text,
      stroke: "",
      dashed: false,
      stroke_width: 0.0,
      arrow_end: true,
    })
  }
  MermaidDoc::{ direction: LeftRight, nodes, edges, warnings, }
}

// ---------------------------------------------------------------------------
// xychart-beta
// ---------------------------------------------------------------------------

///|
fn mk_parse_axis_labels(s : String) -> Array[String] {
  let out : Array[String] = []
  match s.find("[") {
    Some(start) =>
      match s.find("]") {
        Some(end) =>
          if end > start {
            let inner = s[start + 1:end].to_owned()
            for part in inner.split(",") {
              let t = unquote(part.to_owned().trim().to_owned())
                .trim()
                .to_owned()
              if t.length() > 0 {
                out.push(t)
              }
            }
          }
        None => ()
      }
    None => ()
  }
  out
}

///|
fn mk_xychart_text(
  kind : String,
  labels : Array[String],
  count : Int32,
) -> String {
  let b = StringBuilder(capacity=32)
  b.write_string(kind)
  b.write_string("|")
  for i = 0; i < count; i = i + 1 {
    if i > 0 {
      b.write_string("|")
    }
    let lab = if i < labels.length() && labels[i].length() > 0 {
      labels[i]
    } else {
      (i + 1).to_string()
    }
    b.write_string(lab.replace_all(old="|", new="/"))
  }
  b.to_string()
}

///|
fn parse_xychart_diagram(src : String) -> MermaidDoc {
  let nodes : Array[ParsedNode] = []
  let edges : Array[ParsedEdge] = []
  let warnings : Array[String] = []
  let mut title = ""
  let mut labels : Array[String] = []
  let mut bar_vals : Array[Double] = []
  let mut line_vals : Array[Double] = []
  for raw in src.split("\n") {
    let line = raw.trim().to_owned()
    if line.length() == 0 || line.has_prefix("%%") {
      continue
    }
    let lower = line.to_lower()
    if lower.has_prefix("xychart-beta") {
      continue
    }
    if lower.has_prefix("title ") {
      title = unquote(line[6:].trim().to_owned()).trim().to_owned()
      continue
    }
    if lower.has_prefix("x-axis") {
      labels = mk_parse_axis_labels(line)
      continue
    }
    if lower.has_prefix("y-axis") {
      continue
    }
    if lower.has_prefix("bar ") || lower.has_prefix("line ") {
      let is_bar = lower.has_prefix("bar ")
      let off = if is_bar { 4 } else { 5 }
      let rest = line[off:].trim().to_owned()
      let body = rest.replace_all(old="[", new="").replace_all(old="]", new="")
      let vals = svg_num_list(body)
      if vals.length() == 0 {
        warnings.push("无法解析: " + line)
      } else if is_bar {
        bar_vals = vals
      } else {
        line_vals = vals
      }
      continue
    }
    warnings.push("无法解析: " + line)
  }
  if title.length() > 0 {
    nodes.push(ParsedNode::{
      key: "__title",
      text: title,
      kind: Text,
      fill: "",
      stroke: "",
      group: 0,
      stroke_width: 0.0,
      text_color: "",
      data: [],
    })
  }
  if bar_vals.length() > 0 {
    nodes.push(ParsedNode::{
      key: "__xychart_bar",
      text: mk_xychart_text("bar", labels, bar_vals.length()),
      kind: Chart,
      fill: "",
      stroke: "",
      group: 0,
      stroke_width: 0.0,
      text_color: "",
      data: bar_vals,
    })
  }
  if line_vals.length() > 0 {
    nodes.push(ParsedNode::{
      key: "__xychart_line",
      text: mk_xychart_text("line", labels, line_vals.length()),
      kind: Chart,
      fill: "",
      stroke: "",
      group: 0,
      stroke_width: 0.0,
      text_color: "",
      data: line_vals,
    })
  }
  MermaidDoc::{ direction: TopDown, nodes, edges, warnings, }
}
