# moondraw/kernel

纯 MoonBit 图表内核：零 FFI、零 DOM，`js` / `native` / `wasm` 均可构建与测试。编辑器、CLI 与第三方 MoonBit 项目共用这一份内核。

## 能力

- 文档模型：`Shape` / `Edge` / `Scene` / `View`，含 12 种图形（含 `Triangle` / `Star`）、图形样式（`stroke_width` / `text_color`，有效值见 `shape_stroke_width` / `shape_text_color`）、连线样式（`stroke` / `dashed` / `arrow_start` / `arrow_end` / `stroke_width` / `routing` / `from_port` / `to_port`）与图表 / 甘特 / 笔迹 / 图片载荷；`View` 相机数学含 `pinch_view`（双指缩放/平移）。
- 输入：Mermaid flowchart 解析（含 `[/平行四边形/]`、`{{六边形}}`、`[(圆柱)]`、`(((圆)))`，以及 `subgraph` 分组、`style` / `classDef` / `class` 的 fill/stroke/stroke-width/color、`linkStyle` 的 stroke/stroke-dasharray/stroke-width、`-.->`/`==>`/`---` 边运算符）、`sequenceDiagram` / `stateDiagram` / `classDiagram` / `erDiagram` / `gitGraph` / `pie` / `timeline` / `mindmap` / `quadrantChart` / `journey` / `sankey-beta` / `xychart-beta` 导入（`mermaid_kinds.mbt`，映射为图形+连线/图表）、draw.io XML（`parse_drawio`，含组容器、节点描边宽度/文字色、边样式/路由/锚点/线宽、图片与图表/甘特/笔迹 SVG 单元）、缩进大纲、项目依赖图、CSV 图表（单系列 / 多系列）、甘特（可带依赖列）、白板笔迹与图片（`Image`，URL / data URI）。
- 输出：`scene_to_mermaid` / `scene_to_mermaid_dir`（Mermaid 往返，含子图、fill/stroke/stroke-width/color 样式、linkStyle 与边运算符）、`scene_to_svg` / `scene_to_svg_in`（SVG，含 `<image>`、图形描边宽度/文字色、边样式/箭头/曲线/控制点/锚点/线宽）、`scene_to_pdf`（纯 MoonBit 矢量 PDF：内容流 ASCII85+Flate 压缩、旋转矩阵、边样式/曲线/控制点、JPEG/PNG（含 Adam7 隔行）图片 XObject（RGBA 带 SMask）与 SVG data URI 矢量渲染（含线性/径向渐变 Shading、clipPath 裁剪与内嵌 PNG/JPEG 图片 XObject））、`scene_to_drawio`（draw.io XML，含组容器、节点 strokeWidth/fontColor、边样式/路由/锚点/线宽、`shape=image` 图片，以及图表/甘特/笔迹的 SVG image 单元与 `moondrawKind` 往返）、`scene_to_json` / `parse_json_text` / `scene_from_json_val`（`.moondraw` JSON）；内置模板 `add_template`（flow / org / mindmap）；图表辅助 `chart_labels` / `chart_series_names` / `chart_value` / `chart_to_csv` / `chart_color`；图片辅助 `base64_encode` / `image_data_uri` / `is_remote_image_url`。
- 路由：`route_edge` 处理 `Edge.via` 折点/曲线控制点、直线/曲线路由、固定端口锚点、平行边分散、全局稀疏通道网格避障（障碍边界 + 通道中线 + 端口，二叉堆 Dijkstra）与多边拥塞惩罚（重叠/交叉代价；`geom.mbt`）；基准 `kernel_bench`。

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
