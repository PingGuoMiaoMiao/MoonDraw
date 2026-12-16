// A minimal consumer of the engine: parse -> layout -> SVG.
//
// This package deliberately depends on `kernel` and `elk_layout` only. It does
// not import `app`, does not touch the DOM, and has no FFI, so the same code
// runs on the js and native backends.
//
// The two backends produce the same bytes, with one exception: on Windows the
// native runtime writes "\n" to a text stream as CRLF, so native output carries
// 12 extra carriage returns (measured: 5037 bytes vs 5025 for this sample).
// That is a stdout blocked-newline translation, not a difference in the diagram.
// The `Engine-only demo` step in .github/workflows/ci.yml strips "\r" before
// comparing the two outputs, which is what makes the equality assertion exact
// rather than approximate.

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
