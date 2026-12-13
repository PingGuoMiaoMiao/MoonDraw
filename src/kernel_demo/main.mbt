// A minimal consumer of the engine: parse -> layout -> SVG.
//
// This package deliberately depends on `kernel` and `elk_layout` only. It does
// not import `app`, does not touch the DOM, and has no FFI, so the same code
// runs on the js and native backends.
//
// The whole report is assembled with explicit "\n" separators and printed once.
// `println` per line would emit the platform newline, which makes the native
// and js outputs differ by 12 carriage returns on Windows — a line-ending
// artefact, not a result difference, but enough to defeat a byte comparison.

///|
/// Sample input, kept inline so the demo needs no file IO on either backend.
const SAMPLE : String =
  #|flowchart TD
  #|  A[收到工单] --> B{是否 P1}
  #|  B -->|是| C(立即响应)
  #|  B -->|否| D{是否重复}
  #|  D -->|是| E(合并)
  #|  D -->|否| F(排期)
  #|  C --> G((结单))
  #|  F --> G

///|
fn main {
  let doc = @k.parse_mermaid(SAMPLE)
  let scene = @k.scene_from_mermaid(doc)
  let b = StringBuilder()

  b.write_string("parsed   : ")
  b.write_string(scene.shapes.length().to_string())
  b.write_string(" nodes / ")
  b.write_string(scene.edges.length().to_string())
  b.write_string(" edges\n")

  let err = @elk_layout.layout_with_elk(scene, "layered", "DOWN")
  if err.length() > 0 {
    b.write_string("layout   : ")
    b.write_string(err)
    b.write_string("\n")
  } else {
    b.write_string("layout   : layered/DOWN\n")
    for s in scene.shapes {
      b.write_string("  ")
      b.write_string(s.text)
      b.write_string(" @")
      b.write_string(s.x.to_int().to_string())
      b.write_string(",")
      b.write_string(s.y.to_int().to_string())
      b.write_string("\n")
    }
  }

  let svg = @k.scene_to_svg(scene)
  b.write_string("svg      : ")
  b.write_string(svg.length().to_string())
  b.write_string(" bytes\n\n")
  b.write_string(svg)

  // One write, no platform newline injected per line.
  println(b.to_string())
}
