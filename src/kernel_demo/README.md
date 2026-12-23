# kernel_demo

纯内核消费示例：只依赖 `moondraw/kernel` 与 `moondraw/elk_layout`，不引编辑器、不碰 DOM、无 FFI；native 与 js 两个后端输出同一份 SVG，证明图表引擎可独立使用。

最小 API 路径（对应 `kernel` 中的 `mbt check` 文档测试）：

```moonbit
import {
  "PingGuoMiaoMiao/moondraw/kernel" @k,
}

let doc = @k.parse_mermaid("flowchart TD\n A[开始] --> B[结束]")
let scene = @k.scene_from_mermaid(doc)
let svg = @k.scene_to_svg(scene)                 // 零 FFI / 零 DOM
let mmd = @k.scene_to_mermaid(scene)             // 可选：导回 Mermaid
```

也可以直接运行 `moon run src/kernel_demo --target native` 查看完整输出。
