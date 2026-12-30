# ioDraw 功能对照表（按当前版本复核）

| 能力 | ioDraw | MoonDraw 现状 | 计划 |
|---|---|---|---|
| 基础图元 | 矩形/圆角/圆/椭圆/菱形/文本 | ✅ 有 | — |
| 扩展图元 | 平行四边形、六边形、圆柱、文档、云、三角形、星形… | ✅ 平行四边形/六边形/圆柱/文档/圆形/三角形/星形（共 12 种图形） | 可继续补云形/泳道等 |
| 形状库（分类面板） | 分类：基础/流程图/UML/网络/BPMN | ✅ 左侧轨道按「基础 / 流程 / 扩展 / 操作」分组（共 12 种图形 + 选择/连线/文本/平移）；顶部按钮可折叠/展开并持久化 | — |
| 连线 | 正交/直线/曲线、虚线、箭头样式、折点编辑 | ✅ 正交/直线/曲线路由、箭头/虚线/颜色/线宽面板、起点终点锚点（上右下左/自动）、折点编辑、曲线贝塞尔控制点（1 个二次 / 2 个三次）、拖动端点重连、平行边分散、简单走廊+全局稀疏通道网格（障碍边界/通道中线/端口，二叉堆 Dijkstra，最多 64 障碍 / 16384 节点）与多边拥塞惩罚（共线重叠/垂直交叉计罚，最多参考 48 条其它边 / 256 段） | — |
| 对齐 | 左/中/右/上/中/下 | ✅ 6 种 | — |
| 分布 | 横/纵 | ✅ | — |
| 层级 | 置顶/置底/上移/下移 | ✅ 4 种 | — |
| 组合/解组 | ✅ | ✅ 组合 / 解组，成员同选中、同移动、画组框 | — |
| 属性面板 | 样式/文本/排列/图层 | ✅ 几何/旋转/填充/描边/描边线宽/文字颜色/文本/连线（颜色/虚线/箭头/线宽/路径/锚点） | — |
| 多页 | ✅ 页面管理 | ✅ 标签页 | — |
| 流程图模板 | ✅ | ✅ 插入菜单：流程图 / 组织结构 / 思维导图模板（`add_template`） | 更多模板可加 |
| 思维导图 | ✅ 专用模式 | ✅ 缩进大纲 + mrtree 树布局 | — |
| 甘特图 | ✅ 专用模式 | ✅ 时间轴 + 可选依赖箭头（第 4 列 `dep;dep`） | — |
| 白板/手绘 | ✅ 画笔 | ✅ 笔迹折线 + Chaikin 平滑 | — |
| Mermaid | ✅ 导入+编辑 | ✅ 导入 + 导出（往返，含子图分组、fill/stroke/stroke-width/color 节点样式、`linkStyle` stroke/dasharray/stroke-width、`-.->`/`==>`/`---` 运算符样式）；导入支持 flowchart 以及 sequenceDiagram / stateDiagram / classDiagram / erDiagram / gitGraph / pie / timeline / mindmap / quadrantChart / journey / sankey-beta / xychart-beta（映射为图形+连线/图表）+ 自动布局 | gantt/packet 等其它图类型待补 |
| 图片插入 | ✅ | ✅ 插入本地图片（data URI / URL），Canvas / SVG / draw.io 绘制/往返；PDF 内嵌 JPEG、PNG（非隔行及 Adam7 隔行）与 SVG data URI 矢量渲染（基本图元/path/text/变换/linear+radial 渐变 shading/clipPath/内嵌 PNG+JPEG）；CLI `pdf` 异步下载远程 http(s) 图片（PNG/JPEG/SVG）转 data URI 嵌入 | SVG 滤镜与嵌套 SVG 等特性仍跳过；远程下载仅 CLI，库 API 保持同步 |
| 导出 | PNG/SVG/PDF/JSON/drawio | ✅ PNG/SVG/JSON/PDF/drawio（PDF 内容流 Flate 压缩、旋转矩阵、边样式/路由/线宽/锚点与完整 PNG（含 Adam7）/JPEG 嵌入、SVG 矢量（含渐变 shading、clipPath 与内嵌 PNG/JPEG）；drawio 支持节点样式（含 strokeWidth/fontColor）、组容器、边样式/路由/锚点/线宽、图片，以及图表/甘特/笔迹的 SVG image 单元与往返） | — |
| 撤销/重做 | ✅ | ✅（每个标签独立保留撤销/重做栈） | — |
| 演示模式 | ✅ | ✅ 底栏「演示」隐藏全部界面，Esc 退出 | — |
| 触摸 / 触控笔 | ✅ | ✅ 单指触摸映射鼠标事件（拖拽/框选/绘制）；双指捏合缩放与双指平移 | 真实硬件验证 |
