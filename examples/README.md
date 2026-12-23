# Examples

## mermaid_preview（命令行，无需浏览器）

把一段 Mermaid flowchart 解析成可编辑图形，再导出 SVG。用来证明内核
（解析 → 布局 → 导出）不依赖 DOM。

```bash
moon run src/cmd_mermaid_preview --target js
```

输出：

```
节点: 5  连线: 5
  收到工单  @(0,0)
  是否 P1  @(0,180)
  ...
SVG: 2742 字节
<svg xmlns="http://www.w3.org/2000/svg" width="426" height="778" ...>
```

## ticket-export.mmd（Mermaid 导出示例）

`moondraw mermaid examples/flow/ticket.mmd ticket-export.mmd` 的输出，展示
`Scene -> Mermaid` 往返：节点键为 `N<id>`，形状与边标签保持可读。
由 `tools/regen-examples.ps1` 生成并校验。

## 图形化界面

`index.html` 本身就是示例：双击打开即见示例文档，工具栏有「Mermaid」按钮
可直接导入一段流程图。

```bash
moon build --target js --release
# 浏览器打开 index.html
```

## shapes.mmd / shapes.svg / shapes-export.mmd

覆盖 8 种可往返的 Mermaid 图形（矩形 / 圆角 / 菱形 / 椭圆 / 圆 / 平行四边形 / 六边形 / 圆柱）的解析、ELK 布局与 `scene_to_mermaid` 导出。

## plan-deps.csv / gantt-deps.svg

甘特任务表可选第 4 列写前置任务（`;` 分隔），`add_gantt` 会为依赖关系生成连接条形的箭头。

## sales-multi.csv / chart-multi-bar.svg / chart-multi-line.svg

多系列图表示例：首行表头（`月份,营收,成本`）指定系列名，后续每行 `标签,数值1,数值2`；柱状图渲染为分组柱，折线图渲染多条折线，均带图例。
