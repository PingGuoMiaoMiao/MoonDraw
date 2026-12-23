# moondraw/app

浏览器参考前端：交互状态机、Canvas 渲染、多文档标签、撤销 / 重做与文件读写，运行在 JS 后端。它消费 `moondraw/kernel` 与 `moondraw/elk_layout`，本身不是库接口；需要嵌入其他 MoonBit 项目时请用 `moondraw/kernel`。

- 唯一 JS 边界在 `ffi.mbt`（canvas / 事件 / 文件 / 下载 / 存储 / JSON）；`app.mbt` 通过 `#export_name` 向页面暴露 `boot` 与 `window.ui_*`。
- 每个标签页保留自己的场景、视口与撤销 / 重做栈（`types_app.mbt` 的 `Doc` 字段），切换标签时互换。
- 纯逻辑测试在同目录 `*_wbtest.mbt`，`moon test --target js` 运行；页面 DOM 端到端断言在 `tools/cdp-e2e.ps1`。
