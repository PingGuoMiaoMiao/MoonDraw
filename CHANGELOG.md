# 更新日志

按版本倒序，只记对使用者可见的变更。所有版本已发布到 mooncakes（`PingGuoMiaoMiao/moondraw`）。

## 0.25.0 — 2026-12

- **PDF SVG 裁剪与内嵌位图**：SVG data URI 支持 `<clipPath>`（rect / circle / ellipse / polygon / polyline / path，支持元素与 `<g>` 上的 `clip-path="url(#id)"`，以 `q ... W n ... Q` 裁剪，保留变换与嵌套裁剪）；支持 `<image href="data:image/png|jpeg;base64,...">` 内嵌位图（含 `xlink:href`、x/y/width/height 与 transform 矩阵）转为 PDF Image XObject 复用 PNG/JPEG 嵌入管线；仍跳过 `<filter>` 与嵌套 SVG。
- **Mermaid 更多图类型**：新增 `journey`（section 分区链 + 任务节点，分数写入 `data`、演员写入标签）、`sankey-beta`（CSV 流向关系映射为带数值标签的边，支持引号字段）、`xychart-beta`（title / x-axis 标签 / bar 与 line 映射为 Chart 节点并携带数据）导入；导出仍统一为 flowchart。
- **安装包验证**：重新构建 `shell/tauri/src-tauri/target/release/bundle/nsis/MoonDraw_0.25.0_x64-setup.exe`（37.98 MiB / 39,819,610 字节）与 `moondraw-shell.exe`（42,401,792 字节），并实测 NSIS 静默安装/卸载（`/S /NS /D=...` 安装 exit 0，生成 `moondraw-shell.exe` 与 `uninstall.exe`；`uninstall.exe /S` 卸载 exit 0，等待自删除后残留文件 0；需要可写 TEMP）；交互式安装向导与窗口交互仍需桌面环境人工确认。
- 文档与测试：新增 SVG clipPath/内嵌 PNG 与 Mermaid journey/sankey/xychart 测试；js 207 / native 155 用例；更新 README、feature-gap、moondraw-format、kernel/shell README 与申报书。

## 0.24.0 — 2026-12

- **PDF SVG 渐变**：SVG data URI 中的 `linearGradient` / `radialGradient`（`fill` / `stroke` 的 `url(#id)`、百分比或小数 `offset`、多 stop）转为 PDF Shading 资源（线性 ShadingType 2 / 径向 ShadingType 3；2 stop 用 FunctionType 2，多 stop 用 FunctionType 3 + `/Bounds` / `/Encode` / `/Extend`），按路径裁剪并用 `/ShN sh` 填充、随后重放描边；渐变文字取首 stop 纯色，无法解析的渐变回退首 stop。
- **Mermaid 新图类型**：新增 `timeline`（时间段节点串联事件节点，可选标题）、`mindmap`（缩进层级 + `root((mindmap))` / `(圆角)` / `[矩形]` / `{菱形}` 形状语法）、`quadrantChart`（标题 / 轴 / 象限 / 数据点映射为可编辑节点）导入；导出仍统一为 flowchart。
- **路由拥塞惩罚**：`route_edge` 路由时收集其它连线已路由线段（最多参考 48 条边 / 256 段，平行边仍由端口分散处理），在简单走廊选择与全局稀疏通道网格 Dijkstra 中加入拥塞代价（共线重叠按 80 + 2×重叠长度计罚、垂直交叉计 55），多边分支与交叉口自动错开；`route_avoiding` 公开签名与行为保持兼容。
- **安装包验证**：重新构建 `shell/tauri/src-tauri/target/release/bundle/nsis/MoonDraw_0.24.0_x64-setup.exe`（37.97 MiB / 39,815,007 字节）与 `moondraw-shell.exe`（42,398,208 字节），并实测 NSIS 静默安装/卸载（`/S /NS /D=...` 安装 exit 0，生成 `moondraw-shell.exe` 与 `uninstall.exe`；`uninstall.exe /S` 卸载 exit 0，等待自删除后残留文件 0；需要可写 TEMP）；交互式安装向导与窗口交互仍需桌面环境人工确认。
- 文档与测试：新增 SVG PDF 渐变（线性/径向/多 stop）、Mermaid timeline/mindmap/quadrantChart 与路由拥塞/分支分散测试；js 205 / native 153 用例；更新 README、feature-gap、moondraw-format、kernel/shell README 与申报书。

## 0.23.0 — 2026-12

- **PDF 图片**：新增 SVG data URI 矢量渲染（`pdf_svg.mbt`：rect / circle / ellipse / line / polyline / polygon / path（M/L/H/V/C/S/Q/T/A/Z）/ text，fill/stroke/stroke-width 与内联样式，viewBox 等比适配，translate/scale/rotate/matrix 变换及 `<g>` 继承）；CLI `pdf` 导出前异步下载远程 http(s) 图片（PNG / JPEG / SVG，15s 超时）转为 data URI 后嵌入，失败或不支持的格式回退占位框；库 API `scene_to_pdf` 保持纯同步。
- **Mermaid 更多图类型**：新增 `erDiagram`（实体 / 关系 / 基数）、`gitGraph`（commit / branch / checkout / merge 生成提交节点与边）、`pie`（映射为 Chart 图形，标题作为 Text；`ParsedNode` 增加 `data` 载荷，Chart 布局 320×220）。
- **路由通道优化**：`route_on_grid` 引入障碍边界 + 通道中线 + 端口的全局稀疏正交网格，Dijkstra 改用二叉堆，网格容量提升至 64 障碍 / 16384 网格点。
- **安装包验证**：重新构建 `MoonDraw_0.23.0_x64-setup.exe`，并实测 NSIS 静默安装/卸载（`/S /NS /D=...` 安装 exit 0，生成 `moondraw-shell.exe` 与 `uninstall.exe`；卸载 exit 0，残留文件 0）；临时目录需要可写 TEMP。
- 文档与测试：新增 SVG PDF 矢量、远程 data URI 辅助、Mermaid ER/gitGraph/pie、通道网格测试；js 201 / native 149 用例；更新 README、feature-gap、格式文档、kernel/shell README 与申报书。

## 0.22.0 — 2026-12

- **PNG / PDF**：PNG 解码支持 Adam7 隔行（7 个 pass 反滤波与合成，覆盖 RGBA/调色板等既有色彩类型与位深），隔行 PNG 不再退化为占位框；保持 ASCII85+Flate 图像 XObject 与 RGBA SMask。
- **draw.io 全图元**：图表 / 甘特条 / 甘特轴 / 笔迹不再跳过——导出为内嵌 SVG 的 `shape=image` 单元格，样式携带 `moondrawKind`、`moondrawData`、`moondrawStart`/`moondrawEnd`/`moondrawLane` 与样式字段，导入时无损恢复为原生图形（含数据、时间与颜色）。
- **曲线控制点**：曲线路由下 `Edge.via` 作为贝塞尔控制点（1 个按二次曲线转三次，2 个为三次控制点），`edge_curve_controls` / `edge_bezier_points` 统一供几何、SVG、Canvas、PDF 使用；交互上 Shift+点击添加控制点、拖动调整、双击删除，最多 2 个。
- **Mermaid 更多图类型**：新增 `sequenceDiagram`、`stateDiagram`/`stateDiagram-v2`、`classDiagram` 导入（参与者/状态/类映射为图形，消息/迁移/关系映射为带标签连线，`[*]` 映射为开始/结束圆形节点，识别类图 multiplicity 与关系方向）；导出仍统一为 flowchart。
- **触摸与界面**：双指捏合缩放与双指平移（`pinch_view` 内核相机函数 + `ffi_attach` 双指 Touch 处理）；左侧形状图库支持折叠/展开并读写 localStorage。
- 文档与测试：新增内核测试覆盖 Adam7 PNG、drawio 全图元往返、曲线控制点、`pinch_view` 与 Mermaid 多图类型；e2e 新增 Z1–Z4（共 140 条断言）；更新 README、`docs/feature-gap.md`、`docs/moondraw-format.md`、`src/kernel/README.md`、`shell/README.md` 与 Tauri 安装包版本 0.22.0。

## 0.21.0 — 2026-12

- **图形样式**：`Shape` 新增 `strokeWidth`（描边宽度，缺省 1.5）与 `textColor`（文字颜色，缺省 `#171717`，`Text` 为 `#0070f3`）；新增 `set_border_width` / `set_text_color` 与 `shape_stroke_width` / `shape_text_color`；JSON / 剪贴板 / Canvas / SVG / PDF / draw.io（`strokeWidth` / `fontColor`）/ Mermaid（节点 `style` / `classDef` 的 `stroke-width` 与 `color`）全链路读写；属性面板「外观」新增线宽与文字颜色输入。
- **Tauri 安装包**：补 `shell/tauri/package-lock.json`，用 `@tauri-apps/cli` 2.13.1 执行 `tauri build --bundles nsis`（自动下载 NSIS 3.13 与 nsis_tauri_utils 0.6.1），生成 `shell/tauri/src-tauri/target/release/bundle/nsis/MoonDraw_0.21.0_x64-setup.exe`（约 37.9 MiB）；应用标识改为 `com.moondraw.desktop`，版本号同步 0.21.0。
- 文档与测试：新增内核测试覆盖图形样式跨格式往返与 Mermaid 节点样式；e2e 新增 Y1-Y4（共 136 条断言）；更新 README、`docs/feature-gap.md`、`docs/moondraw-format.md`、`src/kernel/README.md` 与 `shell/README.md`。

## 0.20.0 — 2026-12

- **连线路由增强**：`Edge` 新增 `strokeWidth` / `routing`（正交 / 直线 / 曲线）/ `fromPort` / `toPort`（自动或上右下左锚点），属性面板可调；SVG / Canvas / PDF（含压缩）/ draw.io / 剪贴板 / JSON 全链路；Mermaid 支持 `-.->` / `==>` / `---` 运算符与 `linkStyle` 的 `stroke-width`；draw.io 导出 `curved` / `edgeStyle=none` / `exitX`… / `strokeWidth`。
- **PDF 增强**：内容流改为 ASCII85 + FlateDecode 压缩；PNG 解码完整支持灰度/RGB/RGBA/调色板与 1/2/4/8/16-bit（非隔行），RGBA 生成 SMask，所有图片以 FlateDecode 图像 XObject 嵌入；JSON/drawio 图片导出/导入同步（draw.io 用 `shape=image` + 转义 data URI）。
- **编辑体验**：基础触摸/触控笔事件映射（单指拖拽/绘制）；属性面板连线线条/路由/锚点控件；e2e 增至 132 断言。
- **Tauri 壳构建**：修复 `frontendDist` 相对路径（`../../../dist`），补充 `icons/icon.ico`，`Cargo.lock` 固定兼容 rustc 1.95 的 `cargo-platform 0.3.3`，release profile 关闭 fat LTO；通过 rsproxy 镜像拉取依赖并成功 `cargo build --release`（`moondraw-shell.exe` 42.4 MB，启动后进程存活）；安装包打包未做（缺 npm/@tauri-apps/cli）。
- 文档：更新功能对照表、格式文档、README 与内核 README；新增 `docs/bench.md` 已在前一版加入。

## 0.19.0 — 2026-12

- **图形与图库**：新增 `Triangle` / `Star` 图元（JSON/SVG/Canvas/PDF/drawio 全链路 + 命中测试）；左侧工具轨按「基础 / 流程 / 扩展 / 操作」分类图库，三角/星形工具按钮与快捷键 G/S；Canvas 补齐圆形/平行四边形/六边形/文档/圆柱的绘制。
- **连线样式与端点拖拽**：`Edge` 新增 `stroke` / `dashed` / `arrowStart` / `arrowEnd`（JSON 可选字段、剪贴板、SVG/Canvas/PDF/drawio 全链路）；选中连线属性面板可改标签/颜色/虚线/箭头（终点/起点/双向/无），拖动两端手柄可重连到其他图形；Mermaid `linkStyle` 的 `stroke` 与 `stroke-dasharray` 支持解析与导出。
- **模板与演示模式**：插入菜单新增流程图 / 组织结构 / 思维导图模板（`add_template` 内核 API）；底栏新增演示模式（隐藏全部 chrome，Esc 退出）。
- **互操作增强**：draw.io 导出/导入支持组容器与连线样式（`dashed` / `startArrow` / `endArrow` / `strokeColor`）；PDF 支持形状旋转矩阵，并把 JPEG / 8-bit 灰度·RGB PNG data URI 以 ASCII85 + DCTDecode/FlateDecode 图像 XObject 真实嵌入（其余图片仍为占位框）。
- 文档与测试：新增 `features_wbtest.mbt`、e2e X1-X9、`docs/bench.md`，更新格式文档与功能对照表。

## 0.18.1 — 2026-12

- **验收准备**：CI 工具链下限改为 `moonc >= 1.0.0-rc3`（解析 rc 版本并按序比较），单测统一 `--deny-warn`；`tools/verify.ps1` 同步启用 `--deny-warn` 检查（js / native）与测试。
- **文档更新**：README 校正工具链版本、CLI 清单及已实现的 Mermaid 子图/样式、PDF/draw.io、图片能力；`LICENSE-DISTRIBUTION.md` 记录当前工具链 `0.1.20261218（moonc 1.0.0-rc3）`；新增 `.mailmap` 将早期占位邮箱统一到 GitHub 身份。

## 0.18.0 — 2026-12

- **draw.io 互操作**：新增 `scene_to_drawio` / `parse_drawio`（mxCell / mxGeometry / mxPoint 读写，样式 fillColor/strokeColor、HTML 值清洗、边折点 `via`）；图表/甘特/笔迹/图片导出时跳过。CLI 新增 `drawio` 子命令，`.drawio` 可作为 `render` / `layout` / `check` / `mermaid` / `pdf` / `drawio` 输入；编辑器打开文件支持 `.drawio`。
- **PDF 导出**：新增纯 MoonBit 单页矢量 `scene_to_pdf`（无压缩 ASCII，形状/连线/文字/图表/甘特/笔迹；文本以 STSong-Light UTF-16BE 十六进制写入，xref 偏移自洽；图片以占位框表示，旋转简化）；CLI 新增 `pdf` 子命令。
- **图片插入**：`ShapeKind` 新增 `Image`（`text` 即 URL / data URI），SVG 输出 `<image>`、Canvas 缓存绘制与加载占位、JSON/剪贴板/路由/导出全链路支持；编辑器「插入 ▾ → 图片…」读取本地文件为 data URI，属性面板可改图片地址；e2e 新增 U6/U6b。
- CLI 增至 13 个子命令；`verify.ps1` 与 CI 冒烟覆盖 `pdf` / `drawio` 及 `.drawio` 往返渲染。

## 0.17.0 — 2026-12

- **Mermaid 子图与样式导入导出**：`subgraph` 映射为组（导出为 `subgraph G<id>`，往返保留组号与成员）；`style` / `classDef` / `class` 的 `fill`、`stroke` 写回 Shape 颜色并导回 `style N<id> ...`；`linkStyle` / `color` / `stroke-width` / `click` 仍忽略。
- **连线折点与平行边**：`Edge` 新增 `via` 折点（JSON 可选 `via` 字段、剪贴板复制粘贴偏移、`.moondraw` 读写）；新增 `route_edge`（折点正交路径 + 同一节点对平行边沿端口分散）与 `path_midpoint`；SVG、Canvas、选中高亮与命中测试统一使用 `route_edge`。
- **编辑器交互**：选中连线后 Shift+点击添加折点、拖动折点调整、双击折点删除，选中连线显示折点手柄；同步更新 README、`docs/moondraw-format.md`、`docs/feature-gap.md` 与 kernel README。

## 0.16.0 — 2026-12

- **文档校订**：README 更新过期的验证数字（画布像素、PNG 尺寸、内核性能改为命令说明）、「后续」方向与 CI 表；`docs/feature-gap.md` 按当前能力复核；`docs/moondraw-format.md` 补充多系列图表编码（`||系列名` + 系列优先 `data`）。
- **WASM 守卫**：CI 的 `verify` 与 `tools/verify.ps1` 新增 `moon check --deny-warn --target wasm-gc` 与 `--target wasm`，兑现内核跨后端声明。
- **健壮性测试**：新增 `src/kernel/robustness_wbtest.mbt`：Mermaid 全图形/边标签往返、引号/管道/换行转义、CRLF/semicolon/注释容错；JSON 畸形输入、转义/未知字段/大数/往返；障碍网格上的路由不变量。同步修复 `route` 在水平或垂直对齐时产生重复顶点的问题（仍保持四个不同顶点）。
- **发布自动化**：新增 `.github/workflows/release.yml`（`vX.Y.Z` 标签或手动触发，使用 `MOONCAKES_CREDENTIALS` secret 执行 dry-run/publish 并创建 GitHub Release）与 `tools/release-notes.ps1`（从 CHANGELOG 提取版本说明，verify 校验）。

## 0.15.0 — 2026-12

- **正交避障路由增强**：`route_avoiding` 在首选走廊被其它图形挡住时改走另一侧；两侧均被挡住时回退到稀疏正交栅格 Dijkstra（障碍边界 + 终端端口，长度 + 拐弯代价），输出端点仍在图形边界上。新增 3 条路由测试，重新生成 `deps.svg` / `gantt-deps.svg` / `ticket-mrtree.svg`。
- **图表多系列**：`parse_series` 支持 `标签,数值1,数值2,...` 多列与可选表头（`月份,营收,成本`）；`add_chart` / `chart_apply_series` 按系列优先编码，新增 `chart_series_names` / `chart_series_count` / `chart_value` / `chart_color` / `chart_to_csv`。
- SVG 与 Canvas 支持多系列分组柱、多条折线 + 图例；CLI `chart`、编辑器数据面板与 `index.html` 支持多系列 CSV 回显与编辑；新增示例 `sales-multi.csv`、`chart-multi-bar.svg`、`chart-multi-line.svg`，e2e 新增多系列写回断言。

## 0.14.0 — 2026-12

- **布局基准矩阵**：CLI 新增第十一个子命令 `moondraw bench [--nodes N] [--algorithm name]`，对 ELK 实际注册的全部算法输出耗时/状态表，并附带 `kernel_bench` 的 JSON/SVG 序列化基准。
- **每标签撤销/重做**：`Doc` 保存各自的撤销 / 重做栈，切换标签时互换，不再随切换重置；新增单元测试。
- **甘特依赖箭头**：任务 CSV 支持可选第 4 列 `前置任务;前置任务`，`add_gantt` 为依赖生成连接条形的边；新增示例 `examples/flow/plan-deps.csv` 与 `gantt-deps.svg`。
- **形状示例**：新增 `examples/flow/shapes.mmd`、`shapes.svg`、`shapes-export.mmd`，覆盖 8 种图形的解析与 Mermaid 往返。
- 子包补齐 README：`src/kernel/README.md`、`src/elk_layout/README.md`、`src/app/README.md`；`docs/README.md` 增加包文档索引。
- `tools/check-versions.ps1` 增加 CHANGELOG 顶部版本与 `moon.mod` 的一致性校验。
- `tools/release.ps1` 发布前先跑 `moon publish --dry-run` 校验打包 zip（需已登录 mooncakes）。
- `docs/feature-gap.md` 同步已落地能力（思维导图 / 甘特 / 白板 / 撤销）。

## 0.13.0 — 2026-12

- **Mermaid 导出**：新增 `scene_to_mermaid` / `scene_to_mermaid_dir`（`kernel`），把场景导回可读的 Mermaid flowchart（节点键 `N<id>`，支持矩形 / 圆角 / 菱形 / 椭圆 / 圆 / 平行四边形 / 六边形 / 圆柱的往返；非图形内容自动跳过）。
- Mermaid 解析器补齐 `[/平行四边形/]`、`{{六边形}}`、`[(圆柱)]`、`(((圆)))` 与引号内括号；`%%` 仅作为行首注释。
- CLI 新增第十个子命令 `moondraw mermaid <in.mmd|.moondraw> <out.mmd> [--direction TD|LR]`；`tools/verify.ps1` 与 CI 冒烟同步覆盖。
- `kernel` 关键 API 增加 `mbt check` 文档测试（`scene_to_svg` / `scene_from_mermaid` / `scene_to_mermaid`），`moon test` 直接运行。
- 新增往返示例 `examples/flow/ticket-export.mmd`（`tools/regen-examples.ps1` 校验）。
- README 清理：合并重复的 Quickstart 段落，更新测试数量与已知限制（Mermaid 双向能力）。

## 0.12.13 — 2026-12

- README 补充历史提交身份说明：早期 50 个提交使用本地占位邮箱 `moondraw@example.com`（未关联 GitHub 账号），作者均为本人；后续提交使用 GitHub noreply 地址。
- 页面新鲜度守卫改为源码摘要契约（`<!-- source-digest -->`，由 `tools/publish-pages.ps1` 嵌入，CI 比对重建后的摘要）：不再依赖编译器输出的字节，MoonBit 工具链升级后仍稳定；同步重建 `docs/index.html`。

## 0.12.12 — 2026-12

- CLI 读/写失败改为可读中文提示（含路径），不再抛裸 `OSError`；`verify.ps1` 与 CI 增加负向断言。
- README「开发与验证」与 `ci.yml` 四个 job 对齐（verify / licence / e2e / windows），并移除正文中的手写测试数。
- CI 新增 `Committed page matches a fresh build`：重建 `docs/index.html` 后与仓库版本比较（归一化换行与平台浮点字面量差异）。
- CI 新增 `windows-latest` job（`verify.ps1 -SkipE2E -SkipBuild`）。
- 三个子包新增 README（`cli` / `cmd_mermaid_preview` / `kernel_demo`）；`docs/README.md` 索引补根目录 `CHANGELOG`。
- 仓库 `git gc`：松散对象 880 → 1 个 pack，27.56 MiB → 6.52 MiB。

## 0.12.11 — 2026-12

- 修复 `deps` 的跨平台不确定性：目录遍历先排序，包顺序（及渲染出的依赖图）不再依赖文件系统顺序。
- `tools/regen-examples.ps1` 改用平台原生路径分隔符（上一版把 `examples\flow` 写死，在 Linux CI 上找不到输入文件）。
- 重新生成 `examples/flow/deps.svg`。

## 0.12.10 — 2026-12

- **CLI 退出码契约**：`0` 成功；`1` 输入/内容问题（解析失败、`check` 发现环）；`2` 用法错误（未知命令、缺参数）。CI 与 `verify.ps1` 增加正反两面的断言。
- 示例 SVG 由 `tools/regen-examples.ps1` 重生成，CI 校验其与当前 CLI 输出一致（此前 Y 轴刻度、路由改动后示例曾滞后）。
- README 修复：损坏的 code fence、过期子命令计数与许可断言数、体积数字；补充退出码说明。
- kernel 全部公共声明带 `///` 文档（48 处补齐）。
- 新增 `tools/check-versions.ps1`：版本号在 `moon.mod` / README / 申报书之间的一致性守卫，接入 CI。
- 端到端（116 条断言）进入 CI：独立 job 用真实 Chrome（CDP）跑 `tools/cdp-e2e.ps1`。
- `kernel_bench` 改为返回字符串，`moon test` 不再被基准日志污染。
- 新增 `CHANGELOG.md` 与 `docs/README.md`。

## 0.12.8 — 2026-12-17

- 分发物（网页 / 单文件 / 便携 exe）内嵌 Apache-2.0 与标准库 NOTICE 全文，满足 Apache-2.0 §4(a)/§4(d)。
- 许可守卫新增正文串断言（共 16 项）。

## 0.12.5 — 2026-12-13

- 纯内核消费示例 `src/kernel_demo`（仅依赖 kernel + elk_layout；native 与 js 输出同一份 SVG）。
- 度量由 `tools/sync-metrics.ps1` 生成、CI 校验；发布顺序固化在 `tools/release.ps1`。

## 0.12.2 — 2026-12-13

- 接入 GitHub Actions：`verify`（fmt / check / test / CLI 冒烟 / demo）与 `licence` 两个 job。
- 工具链统一到 moonc 1.0.0-rc2；网页导出迁移到 `#export_name`（`foreign_library`）。

## 0.11.0 — 2026-12-08

- 复制 / 剪切 / 粘贴 / 再制；方向键 1px、Shift 10px 微调。

## 0.10.0 — 2026-12-05

- 图形旋转（命中测试反向变换 + Canvas/SVG 渲染 + 属性面板）。
- 图表 Y 轴刻度（nice-step 取整，标签取整）。

## 0.9.1 — 2026-12-01

- 分发许可合规：EPL-2.0 声明与随附文件由发布流程强制校验。

## 0.9.0 — 2026-11-29

- 避障正交路由；甘特时间轴、图表数值标签、笔迹平滑、`.moondraw` 读取。
- 图表与甘特条的数据编辑（属性面板）。

## 0.3.0 – 0.8.0 — 2026-11-28

- 思维导图（缩进大纲）、MoonBit 包依赖图、图表 / 甘特 / 白板笔迹 / 海报画板。
- 网页编辑器接入四种新内容；native CLI 扩展到九个子命令。

## 0.2.0 — 2026-11-26

- 定位修订为「结构化图表引擎」，新增 native 命令行（render / layout / check）。

## 0.1.0 — 2026-11-25

- 首个版本：MoonBit 流程图 / 白板编辑器（kernel + app + ELK 布局 + SVG 导出 + 测试）。
