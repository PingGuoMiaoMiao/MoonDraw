# moondraw/kernel

纯 MoonBit 图表内核：零 FFI、零 DOM，`js` / `native` / `wasm` 均可构建与测试。编辑器、CLI 与第三方 MoonBit 项目共用这一份内核。

## 能力

- 文档模型：`Shape` / `Edge` / `Scene` / `View`，含 12 种图形（含 `Triangle` / `Star`）、连线样式（`stroke` / `dashed` / `arrow_start` / `arrow_end`）与图表 / 甘特 / 笔迹 / 图片载荷。
- 输入：Mermaid flowchart 解析（含 `[/平行四边形/]`、`{{六边形}}`、`[(圆柱)]`、`(((圆)))`，以及 `subgraph` 分组、`style` / `classDef` / `class` 的 fill/stroke、`linkStyle` 的 stroke/stroke-dasharray）、draw.io XML（`parse_drawio`，含组容器与边样式）、缩进大纲、项目依赖图、CSV 图表（单系列 / 多系列）、甘特（可带依赖列）、白板笔迹与图片（`Image`，URL / data URI）。
- 输出：`scene_to_mermaid` / `scene_to_mermaid_dir`（Mermaid 往返，含子图、样式与 `linkStyle`）、`scene_to_svg` / `scene_to_svg_in`（SVG，含 `<image>` 与边样式/箭头）、`scene_to_pdf`（纯 MoonBit 矢量 PDF，含旋转矩阵、边样式与 JPEG/PNG 图片 XObject）、`scene_to_drawio`（draw.io XML，含组容器与边样式）、`scene_to_json` / `parse_json_text` / `scene_from_json_val`（`.moondraw` JSON）；内置模板 `add_template`（flow / org / mindmap）；图表辅助 `chart_labels` / `chart_series_names` / `chart_value` / `chart_to_csv` / `chart_color`。
- 布局后备 `layout.mbt`；正交路由与避障 `geom.mbt`（简单走廊被挡时换侧，两侧都挡时走稀疏正交栅格 Dijkstra）；`route_edge` 处理 `Edge.via` 折点与平行边分散；基准 `kernel_bench`。

## 最小用法

```moonbit
import {
  "PingGuoMiaoMiao/moondraw/kernel" @k,
}

let doc = @k.parse_mermaid("flowchart TD\n A[开始] --> B{判断}")
let scene = @k.scene_from_mermaid(doc)
let svg = @k.scene_to_svg(scene)          // 零 FFI / 零 DOM
let mmd = @k.scene_to_mermaid(scene)      // 可选：导回 Mermaid
```

更完整的消费示例见 [`src/kernel_demo`](../kernel_demo/README.md) 与根目录 `README.md`。
`scene_to_svg` / `scene_from_mermaid` / `scene_to_mermaid` 的文档注释中带有 `mbt check` 测试，`moon test` 会直接执行。
公开接口以 `pkg.generated.mbti` 为准；CI 对 js / native / wasm-gc / wasm 四个目标都做 `moon check --deny-warn`。
