// A minimal consumer of the engine: parse -> layout -> SVG.
//
// This package deliberately depends on `kernel` and `elk_layout` only. It does
// not import `app`, does not touch the DOM, and has no FFI, so the same code
// runs on the js and native backends. It exists to show that the diagram engine
// is usable on its own — the editor is one consumer, not a requirement.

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
fn describe(scene : @k.Scene) -> String {
  "nodes=" +
  scene.shapes.length().to_string() +
  " edges=" +
  scene.edges.length().to_string()
}

///|
fn main {
  let doc = @k.parse_mermaid(SAMPLE)
  let scene = @k.scene_from_mermaid(doc)
  println("parsed   : " + describe(scene))

  // Layout is what makes coordinates a derived value rather than user data.
  let err = @elk_layout.layout_with_elk(scene, "layered", "DOWN")
  if err.length() > 0 {
    println("layout   : " + err)
  } else {
    println("layout   : layered/DOWN")
    for s in scene.shapes {
      println(
        "  " +
        s.text +
        " @" +
        s.x.to_int().to_string() +
        "," +
        s.y.to_int().to_string(),
      )
    }
  }

  let svg = @k.scene_to_svg(scene)
  println("svg      : " + svg.length().to_string() + " bytes")
  println("")
  println(svg)
}
