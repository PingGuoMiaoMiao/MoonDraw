# MoonDraw

[![ci](https://github.com/PingGuoMiaoMiao/MoonDraw/actions/workflows/ci.yml/badge.svg)](https://github.com/PingGuoMiaoMiao/MoonDraw/actions/workflows/ci.yml)

**仓库**：<https://github.com/PingGuoMiaoMiao/MoonDraw>
**在线版**：<https://pingguomiaomiao.github.io/MoonDraw/>
**mooncakes**：`moon add PingGuoMiaoMiao/moondraw@0.25.0`

> **当月申报书**：[`申报书-2026-12.md`](申报书-2026-12.md)（2026 年 12 月）。
> 历史材料在 [`docs/archive/`](docs/archive/)，数字可能过期，以当月申报书为准。

**MoonBit 的结构化图表引擎**：六种输入（流程图 / 大纲 / 项目源码 / 数据表 / 任务表 / 笔迹）→ SVG，无浏览器即可运行。
附带一个可编辑前端作为参考实现。

它不是画布白板，而是"图（graph）"的引擎：节点与边是一等数据，坐标由布局算法派生，
可以随时按算法重排。前端只是这个引擎的一个使用方。

| 交付面 | 形态 | 说明 |
|---|---|---|
| **图内核** | `moondraw/kernel`（mooncakes） | 文档模型、12 种图形（含三角形/星形）、图形样式（填充/描边/描边宽度/文字颜色）、连线样式（虚线/箭头/颜色/线宽/路由/锚点/曲线控制点）、Mermaid（flowchart / sequence / state / class / ER / gitGraph / pie / timeline / mindmap / quadrantChart / journey / sankey-beta / xychart-beta）/大纲/项目图/draw.io 解析、Mermaid 双向导出、通道网格正交路由（含多边拥塞惩罚）、SVG / PDF（Adam7 PNG、SVG data URI 矢量与渐变 shading、clipPath 与内嵌 PNG/JPEG、CLI 远程图片）/ draw.io（全图元往返）导出、图片节点与内置模板，零 FFI |
| **布局** | `moondraw/elk_layout` | 桥接 Eclipse Layout Kernel（MoonBit 移植） |
| **命令行** | `moondraw render/mindmap/deps/chart/gantt/whiteboard/poster/layout/check/mermaid/pdf/drawio/bench` | native 可执行，CI 与脚本可用 |
| **编辑器** | <https://pingguomiaomiao.github.io/MoonDraw/> | 参考前端，证明内核可用 |

**安装：** `moon add PingGuoMiaoMiao/moondraw@0.25.0`

## 快速开始 / Quickstart

### 1. 命令行（主入口，无需浏览器）

```bash
moon build src/cli --target native --release
_build/native/release/build/cli/cli.exe render examples/flow/ticket.mmd out.svg
```

（Windows 产物为 `cli.exe`，macOS / Linux 为同目录下的 `cli`；下文用 `moondraw` 代指该可执行文件。）

```
已写入 out.svg · 节点 7 · 边 7 · 无环
```

CLI 共十三个子命令：

```bash
moondraw render     <in.mmd>  <out.svg>  # Mermaid 流程图
moondraw mindmap    <in.md>   <out.svg>  # 缩进大纲 -> 思维导图（mrtree）
moondraw deps       <模块根目录> <out.svg> # MoonBit 包依赖图
moondraw chart      <data.csv> <out.svg> [--algorithm bar|line]
moondraw gantt      <tasks.csv> <out.svg>
moondraw whiteboard <strokes.txt> <out.svg>
moondraw poster     <out.svg> [--algorithm A4|A3|16:9]
moondraw layout     <in.mmd>             # 打印每个节点的派生坐标
moondraw check      <in.mmd>             # 图体检：节点/边数、孤立节点、是否成环
moondraw mermaid    <in.mmd|.moondraw> <out.mmd> [--direction TD|LR]  # 场景导出为 Mermaid
moondraw pdf        <in.mmd|.moondraw|.drawio> <out.pdf>  # 单页矢量 PDF
moondraw drawio     <in.mmd|.moondraw|.drawio> <out.drawio>  # draw.io XML
moondraw bench      [--nodes 120] [--algorithm <name>]  # 布局算法耗时矩阵 + 内核序列化基准
```

`mermaid` 把场景导回 Mermaid flowchart（节点键 `N<id>`）：矩形 / 圆角 / 菱形 / 椭圆 / 圆 / 平行四边形 / 六边形 / 圆柱可往返，`--direction TD|LR` 指定方向；`.moondraw` / `.json` 同样可导出。导入端还支持 `sequenceDiagram` / `stateDiagram` / `classDiagram`（参与者/状态/类映射为图形，消息/迁移/关系映射为带标签连线）、`erDiagram`（实体/关系与基数）、`gitGraph`（commit / branch / checkout / merge 生成提交节点与边）、`pie`（映射为 Chart 图形，标题作为 Text）、`timeline`（时间段 + 事件链）、`mindmap`（缩进层级 / 形状语法）、`quadrantChart`（标题 / 轴 / 象限 / 数据点为可编辑节点）、`journey`（分区 / 任务链，分数写入节点载荷）、`sankey-beta`（CSV 流向边及数值标签）与 `xychart-beta`（标题 / x 轴标签 / bar 与 line 映射为 Chart 节点）。

`bench` 在同一组合成图上运行 ELK 实际注册的全部算法，输出耗时与状态表，并附带 `kernel_bench` 的 JSON/SVG 序列化基准：`moondraw bench --nodes 120`，或用 `--algorithm layered` 只看单个算法。

`pdf` 输出单页矢量 PDF（中文以 STSong-Light CID 字体的 UTF-16BE 十六进制文本写入，内容流 ASCII85 + FlateDecode 压缩；支持旋转矩阵、连线样式/路由/线宽/锚点与曲线控制点，以及真实图片：JPEG 与 PNG（非隔行及 Adam7 隔行）的灰度/RGB/RGBA/调色板与 1/2/4/8/16-bit 以压缩流 XObject 嵌入（RGBA 用 SMask），SVG data URI 按矢量元素绘制（rect/circle/ellipse/line/polyline/polygon/path/text + viewBox/translate/scale/rotate/matrix，linearGradient/radialGradient 转为 PDF Shading 资源并支持多 stop，`<clipPath>` 裁剪（rect/circle/ellipse/polygon/polyline/path，元素与 `<g>` 上的 `clip-path`），`<image href='data:image/png|jpeg;base64,...'>` 内嵌位图转为 PDF Image XObject 并按变换摆放），远程 http(s) 图片在 CLI `pdf` 导出前异步下载为 data URI（PNG/JPEG/SVG，15s 超时；失败或不支持格式回退占位框））；`drawio` 输出 draw.io XML（含节点样式（含描边宽度/文字色）、连线样式/折点/路由/锚点/线宽、组容器、`shape=image` 图片；图表/甘特/笔迹以 SVG `shape=image` 单元嵌入并携带 `moondrawKind` 标记与载荷，可往返为原生图形），`.drawio` 也可直接作为 `render` / `layout` / `check` / `mermaid` / `pdf` 的输入。

**退出码**：`0` 成功；`1` 输入/内容问题（解析失败、或 `check` 发现环）；`2` 用法错误
（未知命令、缺参数）。脚本可直接据此判断：

```bash
moondraw render a.mmd a.svg || echo "render failed ($?)"
moondraw check cycle.mmd; echo $?        # 有环 -> 1
```

六种输入与画板共用同一个 `Scene`、同一套渲染与导出链路。差别只在内容的表达方式：

| 输入 | 内容 | 布局 |
|---|---|---|
| Mermaid | 节点 + 有向边 | layered（可换 6 种） |
| 缩进大纲 | 树 | mrtree 横向 |
| 项目源码 | 包 + import 边 | layered |
| 数据表 | 柱状 / 折线（多列即多系列，可带表头） | 无（自绘坐标轴） |
| 任务表 | 甘特条（可选第 4 列 `前置任务;前置任务` 生成依赖箭头） | 按时间比例排布 |
| 笔迹 | 自由折线 | 无 |
| 画板 | 固定尺寸 | 无 |

比"四套独立文档模型"少写大约 80% 的代码，而编辑、导出、撤销、多文档全部共享。

依赖图直接读项目本身——扫描模块下的 `moon.pkg`，取 `import { ... }` 里的模块路径，
只保留指向本项目内的边：

```
$ moondraw deps . deps.svg
包 5 · 依赖 6 · 最大入度 4 · 最大出度 2
已写入 deps.svg
```

思维导图输入就是普通缩进大纲：

```markdown
# 产品规划
- 用户研究
  - 访谈
  - 问卷
- 功能设计
  - 流程图
  - 思维导图
```

`check` 会做真实的有向图分析，而不只是统计行数：

```
$ moondraw check examples/flow/cycle.mmd
节点 3 · 边 3 · ⚠ 存在环
```

### 2. 网页 / 桌面

| 形态 | 命令 | 产物 |
| --- | --- | --- |
| 网页 | `moon build --target js --release` → 打开 `index.html` | 无（`file://` 可用） |
| 单文件 | `tools/build-exe.ps1` | `dist/moondraw.html` · 9.6 MB（内联 ELK） |
| 便携 exe | 双击 `dist/MoonDraw.exe` 或 `dist/MoonDraw.cmd` | `dist/MoonDraw.exe` · 9.9 MB |
| Tauri 安装包 | `shell/tauri` 下 `npm run build`（或 `tauri build --bundles nsis`） | `MoonDraw_0.25.0_x64-setup.exe` · 约 38 MiB（复用 WebView2） |

详见 [shell/README.md](shell/README.md)（Tauri 壳已能构建 release exe 与 NSIS 安装包）。

### 3. 作为库

```moonbit
import {
  "PingGuoMiaoMiao/moondraw/kernel" @k,
  "PingGuoMiaoMiao/moondraw/elk_layout" @elk_layout,
}

let doc = @k.parse_mermaid(src)
let scene = @k.scene_from_mermaid(doc)
let _ = @elk_layout.layout_with_elk(scene, "layered", "DOWN")
let svg = @k.scene_to_svg(scene)
let mmd = @k.scene_to_mermaid(scene)      // 可选：导回 Mermaid flowchart
let pdf = @k.scene_to_pdf(scene)          // 纯 MoonBit 单页矢量 PDF
let xml = @k.scene_to_drawio(scene)       // draw.io XML
let scene2 = @k.parse_drawio(xml)         // draw.io 导入
```

### 4. 验证与构建

```bash
moon build --target js --release     # 开发：直接打开 index.html
pwsh tools/build-exe.ps1             # 单文件 + 便携 exe（dist/）
pwsh tools/verify.ps1                # 一条命令：check + 单测 + 构建 + 产物新鲜度 + 端到端
pwsh tools/publish-pages.ps1         # 生成 docs/index.html（Pages 用的单文件，已提交）
moon test --target js                # 207 个用例（含内核 doc-tests）
moon test --target native            # 155 个用例（内核与 DOM 无关的证明）
moon build --target native           # 内核 + 命令行示例，不需要浏览器
moon run src/cmd_mermaid_preview --target js   # 5 节点 / 5 连线 / 2.7 KB SVG
moon run src/kernel_demo --target native       # parse -> layout -> svg，与 js 后端输出一致
pwsh tools/cdp-e2e.ps1               # 140 项端到端断言（需要本机 Chrome）
pwsh tools/cdp-shot.ps1              # 生成 docs/*.png 截图
```

> 两种入口的差别：`MoonDraw.exe` 自己 spawn 浏览器，在部分受限环境会被拦（本机就是）；`MoonDraw.cmd` 走 shell 的 `start`，已验证能出窗口。详见 [shell/README.md](shell/README.md)（Tauri 壳可本地构建 release exe 与 NSIS 安装包，踩过的坑都在那里）。

## 操作

| 操作 | 方式 |
| --- | --- |
| 选择 / 移动 | 选择工具下拖拽图形；移动时自动吸附网格并对齐邻近图形（红色对齐线） |
| 多选 | Shift + 点击切换；空白处拖拽框选（只选中完全框住的图形） |
| 全选 / 删除 | Ctrl+A / Delete |
| 多文档 | 标签栏 `+` 新建（Ctrl+T）、点击切换、`×` 关闭（Ctrl+W）、双击标签重命名 |
| 等间距分布 | 选中 3+ 图形后点「⇹ 横分布 / ⇕ 纵分布」，两端不动、中间等间距（不吸附，保证严格相等） |
| 缩放图形 | 拖拽四角控制点（仅单选时出现） |
| 新建图形 | 左侧分类图库（基础 / 流程 / 扩展 / 操作）：矩形/圆角/菱形/椭圆/圆形/文本/平行四边形/六边形/圆柱/文档/三角形/星形；拖拽或单击给默认尺寸，落点吸附 8px 网格 |
| 图库折叠 | 图库顶部 « / » 按钮折叠或展开左侧工具轨，折叠状态写入 localStorage 并在刷新后保持 |
| 图形外观 | 选中单个图形后在属性面板改填充 / 描边 / 描边线宽 / 文字颜色，实时生效并随 `.moondraw` 保存，同步进入 SVG / PDF / draw.io / Mermaid 导出 |
| 连线 | 连线工具：从 A 拖到 B；单击可选中（高亮），Delete 删除；属性面板改标签/颜色/虚线/箭头（终点/起点/双向/无）/线宽/路径（正交、直线、曲线）/起点终点锚点（自动、上右下左） |
| 连线折点 | 选中连线后 Shift+点击添加折点，拖动折点调整，双击折点删除；曲线路由下折点作为贝塞尔控制点（最多 2 个：1 个按二次曲线转换、2 个为三次控制点）；同一对图形的多条连线自动分散 |
| 连线端点 | 选中连线后拖动两端的方形手柄到另一图形即可重连；松开在空白处取消 |
| 改文字 / 连线标签 | 双击图形改文字，双击连线改标签，双击空白处插入文本 |
| 平移 / 缩放画布 | H 或中键拖拽 / 滚轮（以指针为锚点） |
| 撤销 / 重做 | Ctrl+Z / Ctrl+Shift+Z |
| 适配视图 | F |
| 打开 / 保存 | 打开 `.moondraw` / `.json` / `.drawio` / `.mmd`；保存为 `.moondraw` |
| 导入 Mermaid | 工具栏「Mermaid」按钮导入示例；`打开` 也支持 `.mmd` 文件 |
| 导出 | 先选范围（整图 / 选区 / 视口），再点 SVG 或 PNG；PNG 固定 2x，Ctrl+S 存本地 |
| 插入内容 | 顶栏「插入 ▾」：柱状图 / 折线图 / 甘特图 / 图片…（本地文件转 data URI）/ 白板笔迹 / 流程图・组织结构・思维导图模板 / 海报画板；图片与连线选中后可在属性面板改样式 |
| 复制粘贴 | Ctrl+C / Ctrl+V / Ctrl+X / Ctrl+D；方向键 1px 微调，Shift 10px |
| 旋转 | 属性面板「旋转」输入框 + 逆/顺时针 15° 按钮；SVG 导出带 transform |
| 编辑数据 | 选中图表：改「标签,数值」文本或切柱状/折线；选中甘特条：改开始与时长 |
| 自动布局 | 顶栏选算法（分层/力导向/应力/树形/辐射/装箱）→「自动布局」；Mermaid 导入也走 ELK |
| 演示模式 | 底栏「演示」隐藏顶栏、图库、面板与底栏，只留画布；Esc 退出 |
| 触摸 / 触控笔 | 单指触摸映射鼠标事件（拖拽/框选/绘制）；双指捏合缩放、双指平移画布（以两指中点为锚点） |

## 架构

```
src/kernel/         纯 MoonBit 内核：不引用 FFI，js / native / wasm 都能构建
  types.mbt      Shape / Edge / Scene / View / Drag / App 数据结构
  geom.mbt       命中测试、正交路由、点到线段距离
  scene.mbt      增删改查、示例文档、JSON 序列化（含转义）、包围盒
  select.mbt     选择集、框选、连线命中、删除、网格吸附、对齐辅助线
  mermaid.mbt    Mermaid flowchart 子集解析（节点/连线/标签/方向，含扩展图形）
  mermaid_kinds.mbt  Mermaid sequence / state / class / ER / gitGraph / pie / timeline / mindmap / quadrantChart / journey / sankey-beta / xychart-beta 导入
  mermaid_export.mbt  Mermaid 导出（scene -> flowchart，节点键 N<id>）
  drawio.mbt     draw.io XML 导出 / 导入（mxCell / mxGeometry / 边折点 / 组容器 / 边样式 / 图表甘特笔迹 SVG 单元）
  pdf.mbt        单页矢量 PDF 导出（纯 MoonBit，内容流 Flate 压缩，含旋转/边样式/路由与 PNG（含 Adam7）·JPEG 图片嵌入）
  pdf_svg.mbt    SVG data URI 的 PDF 矢量渲染（基本图元 / path / text / 变换 / 渐变 Shading / clipPath / 内嵌位图）
  image_util.mbt base64 / data URI / 远程 URL 辅助
  templates.mbt  内置流程图 / 组织结构 / 思维导图模板
  layout.mbt     分层自动布局（BFS 定层 → 按层排布）
  svg.mbt        SVG 导出（与画布同一套坐标与样式）
  render.mbt     Canvas 绘制：网格、边、图形、选中框、框选框、对齐线、HUD、离屏导出
  app.mbt        交互状态机、撤销栈、文本编辑、文件读写、对外 API
  ffi.mbt        唯一的 JS 边界（canvas / 事件 / 文件 / 下载 / 存储 / JSON）
  bench.mbt      内核基准（时钟由调用方注入，保持纯函数）
  view.mbt       相机变换
  shape_ops.mbt  字段变更的具名操作
  kernel_wbtest.mbt   内核单测
  import_wbtest.mbt   Mermaid 解析与布局单测
  interop_wbtest.mbt  图片 / draw.io / PDF 互操作测试
  features_wbtest.mbt 图形 / 边样式 / 模板 / linkStyle / drawio / 曲线控制点 / 手势 / Mermaid 多图类型 / PDF 渐变测试
src/app/            JS 后端：交互状态机 + Canvas 渲染 + 文件 IO
  app.mbt render.mbt ffi.mbt docs.mbt scene_json.mbt types_app.mbt
  select.mbt arrange.mbt
  *_wbtest.mbt
tools/
  build-exe.ps1  内联前端 + 编译便携壳 → dist/moondraw.html、dist/MoonDraw.exe
  cdp-e2e.ps1    140 项端到端断言：真实鼠标/键盘/触摸事件 → 状态 → 持久化 → 磁盘文件
  cdp-shot.ps1   抓取 board / multi-select / band-select / mermaid-import 截图
shell/
  launcher/      零依赖 Rust 便携壳（9.9 MB，内嵌前端 + ELK，Edge/Chrome app 模式）
  tauri/         Tauri v2 壳（release exe 与 NSIS 安装包均可构建，前端用根 dist/index.html）
```

设计要点：

- **布局交给 ELK**：src/elk_layout 把 Scene 转成 ElkGraph JSON，调用 moonbit-community/elk 的引擎，再把坐标写回；自带的分层实现保留为后备。
- **内核不碰 DOM**。`geom` / `scene` / `select` / `svg` / `mermaid` / `layout` 可在任何后端跑，可单测。
- **渲染与视口解耦**：`draw_scene(ctx, view, scene, w, h, grid)` 既画交互画布，也画离屏导出画布——PNG 导出复用同一套绘制代码，不会出现“截图像素和 SVG 不一致”。
- **文本编辑走 DOM textarea 覆盖层**，不在 canvas 里自绘光标。canvas 没有 IME 支持，中文输入必须借宿主输入框。
- **高 DPI**：后备存储 = CSS 尺寸 × `devicePixelRatio`，几何一律用 CSS 像素。
- **吸附优先级**：先对齐网格，再叠加对齐辅助线（对齐线优先，和 Figma 一致），所以最终坐标不一定落在 8 的倍数上——这是有意的。
- **撤销**用序列化快照（JSON），简单、可预测；代价是每步 O(文档大小)。
- **Mermaid 导入保留图结构与可编辑样式**：`subgraph` 映射为组，`style` / `classDef` / `class` 的 fill/stroke/stroke-width/color 写回图形；sequenceDiagram / stateDiagram / classDiagram / erDiagram / gitGraph / timeline / mindmap / quadrantChart / journey / sankey-beta 统一映射为图形+连线（timeline 时间段串联、mindmap 树、quadrantChart 象限与数据点、journey 分区与任务链、sankey 流向边），pie 与 xychart-beta 映射为 Chart 图形；`linkStyle`、`click` 等渲染/交互指令仍忽略——编辑器要的是可编辑的图，不是一张画。

## 验证结果（可复现）

单元测试：`moon test --target js` → **207 passed / 0 failed**（含 3 条 kernel doc-tests）；`moon test --target native` → **155 passed / 0 failed**。
端到端：`tools/cdp-e2e.ps1` → **140/140 PASS**（真实 CDP 事件，断言落在 localStorage、DOM 与磁盘文件上）。

| 断言 | 结果 |
| --- | --- |
| 拖拽 + 吸附 | (120,140) → (160,171)，x 对齐网格、y 被对齐线拉走 |
| Ctrl+Z 恢复 | 回到 (120,140) |
| 框选 3 个并整体移动 | 三个都 +24/+20，未选中的不动 |
| Ctrl+A → Delete → 撤销 | 4 → 0 → 4 |
| 双击连线改标签 | `activeElement=inline-editor`，写入后标签为「是」 |
| 新建图形吸附 | (184,520)，w=120 h=72 |
| Mermaid 导入 | 7 节点 / 7 连线，形状映射为 rect/diamond/round/ellipse |
| 导入后画布重绘 | 非背景像素 764,940 |
| `.moondraw` 落盘 | JSON 可解析，shapes=7 |
| 打开 `.moondraw` | 通过 `DOM.setFileInputFiles` 注入文件 → 场景替换为 2 个图形 + 1 条连线 |
| 整图 PNG 落盘 | 文件头有效、尺寸 852×1120（= 2× 包围盒）、约 47 KB 非空白 |
| SVG 落盘 | 含中文节点文本「上报工单」 |
| 中文组合输入 | `Input.imeSetComposition` 组合中文本进入 textarea，回车后落成图形文字「中文」 |
| **真实 app 窗口** | `MoonDraw.cmd` 双击 → Chromium app 窗口 2160×1350，canvas 背景 510,552 采样点、菱形节点色 5,695 点（`docs/app-window.png`） |
| 多文档 | 新建/切换/关闭后各文档内容与视口独立保留；刷新页面后标签从 `moondraw_docs_v1` 恢复 |
| 导出范围 | 整图 = 包围盒+48 padding 的 2 倍；视口 = 画布 CSS 尺寸的 2 倍（所见即所得）；选区 = 选中图形包围盒的 2 倍（实测 432×352） |
| 等间距分布 | 三图形拖拽后点横分布 → 间距 220/220，两端 104..784 不变；撤销能恢复 200/240 的不均匀原状 |
| 高 DPI 后备存储 | CSS 1230×612 → 后备 2460×1224（dpr=2） |
| 工具栏不溢出 | 1440/1180/980/760 四档 `scrollWidth == clientWidth` |
| 内核性能 | `moondraw bench --nodes 120` 输出各布局算法耗时矩阵；`kernel_bench` 附带 JSON / SVG 序列化耗时与体积（每次数字随机器变化，CI 验证输出结构） |
| 跨后端 | `moon build --target native` 成功；`moon check --deny-warn` 覆盖 js / native / wasm-gc / wasm；native 155 项测试通过 |

端到端抓到过两个单测漏掉的真 bug：`delete_selected` 忘了记快照（Delete 后无法撤销）、Mermaid 的 `|标签|` 被当成链接符吞掉。都已修复并被断言覆盖。

**未验证 / 已知限制**：

- 中文 IME 的**候选框与真实上屏**（自动化已覆盖 `compositionstart/update/end` 事件链路，但输入法候选窗只能人工看）。
- Canvas 帧时间：headless 虚拟时钟下 `performance.now()` 不推进，测不出可信帧率；需 DevTools 手测。
- 触摸 / 触控笔：双指缩放/平移通过合成 TouchEvent 断言；真实触屏/触控笔硬件与更多手势未验证。
- 撤销 / 重做栈按标签独立保留，但不写入 localStorage（刷新页面后清空）。
- Mermaid 支持 flowchart 子集：`A[文本]`、`B(圆角)`、`C((椭圆))`、`D{菱形}`、`E(((圆)))`、`F[/平行四边形/]`、`G{{六边形}}`、`H[(圆柱)]`、`-->` / `---` / `-.->` / `==>`（虚线/粗线/无箭头写回边样式）、`|标签|` 与 `-- 标签 -->`，以及引号内括号；`subgraph` 映射为组（导出为 `subgraph G<id>`）；`style` / `classDef` / `class` 支持 `fill` / `stroke` / `stroke-width` / `color` 并导回 `style N<id> ...`；`linkStyle` 支持 `stroke`、`stroke-dasharray` 与 `stroke-width`（写回边颜色/虚线/线宽并导出）。`click` 仍忽略；`sequenceDiagram` / `stateDiagram` / `classDiagram` 导入时映射为可编辑图形+连线（时序/状态/类图按图模型近似，导出仍为 flowchart）；`erDiagram`（实体/关系/基数）、`gitGraph`（commit/branch/checkout/merge）、`pie`（映射为 Chart + Text）、`timeline`（时间段与事件链）、`mindmap`（缩进层级与 `((圆))`/`(圆角)`/`[矩形]`/`{菱形}` 形状语法）、`quadrantChart`（象限 / 轴 / 数据点为节点）、`journey`（分区与任务链，分数写入 `data`）、`sankey-beta`（CSV 边与数值标签）、`xychart-beta`（bar/line 映射为 Chart 图形 + 标题/轴标签）导入时同样映射到可编辑图形+连线/图表；`gantt` / `packet-beta` / `requirementDiagram` 等其它图类型仍不支持；`scene_to_mermaid` 对 `Text` / `Document` / `Triangle` / `Star` 导出为矩形且不导出坐标。
- 图表支持单系列与多系列（`标签,数值1,数值2`，首行非数字即表头；分组柱 / 多折线 + 图例）；饼图、面积图、堆叠柱等其它图型不支持。
- 正交路由避障使用简单走廊 + 全局稀疏通道网格（障碍边界 + 通道中线 + 四侧端口候选，二叉堆 Dijkstra + 长度/拐弯代价，最多 64 个障碍、16384 个网格点，超出回退简单走廊），并加入多边拥塞惩罚（与其它已路由边的共线重叠按长度计罚、垂直交叉计罚，参考最多 48 条其它边 / 256 段），但仍非 libavoid 的完整全局拥塞优化。
- PDF 导出为单页压缩矢量：文本依赖查看器的 STSong-Light CID 字体支持，内容流用 ASCII85 + FlateDecode 压缩；图片内嵌 JPEG 及 PNG（非隔行与 Adam7 隔行；灰度/RGB/RGBA/调色板，1/2/4/8/16-bit，RGBA 带 SMask）；SVG data URI 以矢量绘制（rect/circle/ellipse/line/polyline/polygon/path/text，fill/stroke/stroke-width/内联样式，viewBox 等比适配与 translate/scale/rotate/matrix 变换，linearGradient/radialGradient 转为 PDF Shading 资源（2 stop 用 FunctionType 2，多 stop 用 FunctionType 3 + Bounds/Encode，描边重放，文字渐变取首 stop 纯色），`<clipPath>`（rect/circle/ellipse/polygon/polyline/path，元素与 `<g>` 上的 `clip-path`）以 `q ... W n ... Q` 裁剪，`<image href='data:image/png|jpeg;base64,...'>` 内嵌位图转为 PDF Image XObject 并按 x/y/width/height 与变换矩阵摆放，未知元素跳过；仍跳过 `<filter>` 与嵌套 SVG）；远程 http(s) 图片由 CLI `pdf` 导出前下载转 data URI（PNG/JPEG/SVG，15s 超时），库 API `scene_to_pdf` 保持同步纯函数（远程 URL 与不支持的格式/SVG 子集外元素回退占位框）；旋转以 `cm` 矩阵包裹（图形与文字一同旋转）；draw.io 导出覆盖图形、连线（含样式、描边宽度/文字色、`via` 折点、组容器、路由/锚点/线宽）、图片（`shape=image`），以及图表/甘特/笔迹（渲染为 SVG `shape=image` 单元格 + `moondrawKind` 标记与数据载荷，导入恢复为原生图形）；图片以 URL/data URI 存入 Shape `text`，Canvas 异步加载完成前显示占位框。
- 打开文件走浏览器文件选择框，端到端测试无法驱动（该路径只在单测层面覆盖）。
- **便携 exe 的窗口弹出**：`MoonDraw.cmd` 已验证出窗口（像素已核对）；`MoonDraw.exe` 自解包与浏览器解析正确，但**它自己拉起浏览器的那一步在本机被拦**——同一条命令行从 shell 执行正常，从 GUI 子进程执行时 Chrome 以 `0x80000003` 退出、Edge 报 `%TEMP% is not writable` 后停白页。这是环境限制，不是命令拼写问题。
- Tauri 壳已构建 release exe（`shell/tauri/src-tauri/target/release/moondraw-shell.exe`，42,401,792 字节）与 NSIS 安装包（`bundle/nsis/MoonDraw_0.25.0_x64-setup.exe`，37.98 MiB / 39,819,610 字节，由 `@tauri-apps/cli` 2.13.1 + NSIS 3.13 生成）；release exe 启动后进程保持存活；已实测 NSIS 静默安装/卸载（`/S /NS /D=<dir>`：安装 exit 0 生成 `moondraw-shell.exe` 与 `uninstall.exe`；`uninstall.exe /S` 卸载 exit 0，等待自删除后残留文件 0，需可写 TEMP）；交互式安装向导与窗口交互仍需桌面环境人工确认。

## M4 产物体积对比

| | 体积 | 依赖 |
| --- | --- | --- |
| ioDraw（Electron 便携单文件） | 256.7 MiB | 自带 Chromium |
| MoonDraw（本方案，含 ELK 布局引擎） | **9.6 MB** | 复用系统 Edge/Chrome |
| MoonDraw + Tauri（已打 NSIS 安装包） | 38.0 MiB 安装包 / 42.4 MB exe | 复用系统 WebView2 |

## 后续

- 功能方向见 [docs/feature-gap.md](docs/feature-gap.md)：SVG 滤镜等更完整的 SVG 支持、更多 Mermaid 图类型（gantt/packet 等）、libavoid 式更完整的全局拥塞/端口规划、更多模板等。
- 想要真正的独立窗口而不依赖系统浏览器：在 `shell/tauri` 下构建 release exe 或 NSIS 安装包（步骤见 `shell/README.md`）。
- 想要零依赖且不依赖浏览器：需要自己实现 WebView2 COM 绑定或原生自绘渲染，代价见最初的风险表。

## 许可

本仓库代码采用 MIT（见 `LICENSE`）。

构建产物会把 `moonbit-community/elk`（EPL-2.0）内联进单文件，分发义务与源码出处见 [THIRD_PARTY.md](THIRD_PARTY.md)。

## 纯内核路径

src/kernel_demo 只依赖 moondraw/kernel 与 moondraw/elk_layout，不引编辑器、不碰 DOM、无 FFI：

```bash
moon run src/kernel_demo --target native   # 与 js 目标输出一致
```

它跑完 parse → layout → svg 并打印产物，两个后端产生同一份 SVG。
这说明引擎可以独立使用——编辑器只是它的一个消费方。

> moondraw/app 是浏览器产物，导出经 iife 暴露为 window.ui_*，
> 不提供 MoonBit 侧 API；需要库接口请用 moondraw/kernel。

## 开发与验证

持续集成见 [`.github/workflows/ci.yml`](.github/workflows/ci.yml)，**权威清单以该文件为准**。
工具链装当前发行版（本仓库在 moon 0.1.20261218 / moonc 1.0.0-rc3 上验证），并**强制 `moonc` 不低于 1.0.0-rc3**（验收要求，低于即失败）；每次运行都会打印实际版本，
结果可据日志复现。CI 共四个 job：

| job | 平台 | 覆盖内容 |
|---|---|---|
| `verify` | ubuntu | `moon fmt --check`；`moon check --deny-warn`（js / native / wasm-gc / wasm）；`moon test --deny-warn`（js + native）；CLI 冒烟与退出码契约；申报书度量一致；`deps` 数字与申报书一致；版本号四处一致；示例 SVG 与当前 CLI 输出一致；纯内核示例双后端输出逐字节一致 |
| `licence` | ubuntu | 重建 `docs/index.html` 并校验与仓库版本一致；检查许可正文与声明字符串、5 个随附许可文件 |
| `e2e` | ubuntu | `moon build --target js --release` 后用 headless Chrome（CDP）跑 `tools/cdp-e2e.ps1` |
| `windows` | windows-latest | `tools/verify.ps1 -SkipE2E -SkipBuild`：check / test / CLI 退出码契约 / `deps` 数字 / 度量 / 版本 / 示例（便携 exe 需 MSVC 链接环境，windows runner 跳过） |

本地一键验证（与 CI 同一条命令链）：

```bash
pwsh tools/verify.ps1            # 全量；没有 Chrome 时用 -SkipE2E
```

`verify.ps1` 许可一节校验：分发物构建后检查许可正文与声明字符串（Apache-2.0、NOTICE、
EPL、MIT）与 5 个随附许可文件，缺一即失败；发布脚本写入前对 16 项字符串做断言。

发布：打 `vX.Y.Z` 标签（或手动触发 `.github/workflows/release.yml`）会校验版本与全量检查，
用仓库 Secret `MOONCAKES_CREDENTIALS`（`moon login` 后 `~/.moon/credentials.json` 的内容）
执行 `moon publish --dry-run` / `moon publish`，并用 `tools/release-notes.ps1` 从 CHANGELOG 生成 GitHub Release 说明。

## 提交身份

2026-11 至 2026-12 早期的 50 个提交使用本地占位邮箱 `moondraw@example.com`（未关联 GitHub 账号），
作者均为本人；后续提交使用 GitHub noreply 地址（`149125378+PingGuoMiaoMiao@users.noreply.github.com`）。
仓库根的 [`.mailmap`](.mailmap) 把占位邮箱统一映射到该 GitHub 身份，`git shortlog -sne` 统计为单一作者。
