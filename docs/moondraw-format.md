# `.moondraw` 文件格式

`.moondraw` 是一个 UTF-8 的 JSON 文件，保存一份场景。它也用于 `localStorage`
持久化（键名 `moondraw_docs_v1`，结构见文末「多文档」）。

## 顶层

```json
{
  "shapes": [ /* Shape */ ],
  "edges":  [ /* Edge */ ],
  "next_id": 12
}
```

| 字段 | 类型 | 说明 |
|---|---|---|
| `shapes` | array | 图形，按数组顺序绘制（后者在上） |
| `edges` | array | 有向边 |
| `next_id` | number | 下一个可用的元素 id；读入后按 `max(id)+1` 重算，避免冲突 |

## Shape

```json
{
  "id": 1,
  "kind": "round",
  "x": 120, "y": 140, "w": 150, "h": 64,
  "text": "开始",
  "fill": "#ffffff",
  "stroke": "#d4d4d4"
}
```

| 字段 | 类型 | 可选 | 说明 |
|---|---|---|---|
| `id` | number | 否 | 场景内唯一 |
| `kind` | string | 否 | 见下表 |
| `x` `y` | number | 否 | 左上角，世界坐标 |
| `w` `h` | number | 否 | 尺寸 |
| `text` | string | 否 | 显示文本；`chart` 有特殊编码，见下 |
| `fill` `stroke` | string | 否 | `#rrggbb` |
| `strokeWidth` | number | **是** | 描边宽度；缺省（0 或缺省）为 `1.5` |
| `textColor` | string | **是** | 文字颜色 `#rrggbb`；缺省为 `#171717`（`text` 图形为 `#0070f3`） |
| `group` | number | **是** | 编组 id，0 或缺省表示未编组 |
| `data` | number[] | **是** | 载荷：图表数值序列 / 笔迹折线 |
| `start` `end` | number | **是** | 甘特条的时间区间 |
| `lane` | number | **是** | 甘特条所在行 |

### `kind` 取值

| 值 | 渲染 | 载荷 |
|---|---|---|
| `rect` | 矩形 | — |
| `round` | 圆角矩形 | — |
| `diamond` | 菱形 | — |
| `ellipse` | 椭圆 | — |
| `text` | 纯文本 | — |
| `parallelogram` `hexagon` `cylinder` `document` `circle` `triangle` `star` | 对应几何形 | — |
| `image` | 图片（按框等比缩放，SVG `<image>` / Canvas；PDF 内嵌 JPEG / PNG（含 Adam7）/ SVG data URI（含线性/径向渐变 shading、clipPath 与内嵌 PNG/JPEG），CLI `pdf` 会先把远程 http(s) URL 下载为 data URI） | `text` = URL 或 `data:image/...` |
| `chart` | 柱状 / 折线 | `data` 数值；`text` 见下 |
| `stroke` | 笔迹折线 | `data` = `[x0,y0,x1,y1,...]` |
| `gantt` | 甘特条 | `start` `end` `lane` |
| `gantt-axis` | 时间轴刻度线 | `start` = 刻度值，`text` = 标签 |

### `chart` 的 text 编码

图表没有独立的类型字段，类型、分类标签与（可选）系列名编码在 `text` 里，用 `|` 分隔：

```
单系列:  "<type>|label1|label2|..."
多系列:  "<type>|label1|label2|...||name1|name2|..."
```

- `type`：`bar` 或 `line`
- 单系列：其后每段是一个分类标签；`data` 与标签一一对应
  - 例：`"bar|一月|二月|三月"` + `"data": [12,30,18]`
- 多系列：标签后出现空段 `||`，其后每段是一个系列名；`data` 按**系列优先**展开，即先放系列 1 的所有标签值，再放系列 2 的所有标签值
  - 例：`"line|一月|二月||营收|成本"` + `"data": [12,30,8,20]` 表示营收=[12,30]、成本=[8,20]
- 对应的 CSV / 面板输入：单系列 `标签,数值`；多系列 `标签,数值1,数值2,...`，首行非数字会作为表头提供系列名（如 `月份,营收,成本`），无表头时默认 `系列 1`、`系列 2`……
- 旧文件只有单系列编码，读取逻辑保持不变；多系列是向后兼容的扩展。

## Edge

```json
{ "id": 9, "from": 1, "to": 2, "label": "是" }
```

| 字段 | 类型 | 可选 | 说明 |
|---|---|---|---|
| `id` | number | 否 | 唯一 |
| `from` `to` | number | 否 | 引用 Shape 的 `id`；引用不存在的 id 时该边不绘制 |
| `label` | string | 否 | 边标签，可为空 |
| `via` | `[number, number][]` | **是** | 用户指定的折点（世界坐标）；正交路由为折点，`curve` 路由为贝塞尔控制点（1 个按二次曲线转三次，2 个及以上取前两个作三次控制点）；缺省为空，走自动避障路由 |
| `stroke` | string | **是** | 连线颜色 `#rrggbb`；缺省 `#a3a3a3` |
| `dashed` | bool | **是** | 是否虚线；缺省 `false` |
| `arrowStart` | bool | **是** | 起点是否画箭头；缺省 `false` |
| `arrowEnd` | bool | **是** | 终点是否画箭头；缺省 `true` |
| `strokeWidth` | number | **是** | 线宽；缺省 `1.6` |
| `routing` | string | **是** | 路由：`orthogonal`（缺省）/ `straight` / `curve` |
| `fromPort` `toPort` | string | **是** | 固定锚点：`top` / `right` / `bottom` / `left`；缺省自动侧 |

## 兼容性约定

- **未知字段**：读取时忽略，不会报错。
- **缺失的可选字段**：取默认值（Shape 的 `group`=0、`data`=[]、`start`/`end`=0、`strokeWidth`=1.5、`textColor` 默认；Edge 的 `via`=[]、`stroke`=""、`dashed`=false、`arrowStart`=false、`arrowEnd`=true、`strokeWidth`=1.6、`routing`=orthogonal、`fromPort`/`toPort` 自动）。
- **NaN / Infinity**：写入时跳过，读取时视为缺失。这是为了处理「字段不存在 → `Number(undefined)` → NaN」的情况。
- **版本**：当前格式没有显式版本号。字段只增不减；破坏性变更会改用新的存储键名。

## 多文档（localStorage）

`moondraw_docs_v1` 保存的是标签页集合，结构不同于单个 `.moondraw`：

```json
{
  "active": 0,
  "docs": [
    { "name": "文档 1", "cam_x": 90, "cam_y": 70, "zoom": 1, "scene": { /* 同 .moondraw 顶层 */ } }
  ]
}
```

`scene` 字段内嵌的是上面「顶层」那三字段的对象。

## 示例

最小可跑的文件：

```json
{
  "shapes": [
    { "id": 1, "kind": "round", "x": 0, "y": 0, "w": 120, "h": 60,
      "text": "开始", "fill": "#ffffff", "stroke": "#d4d4d4" },
    { "id": 2, "kind": "rect", "x": 240, "y": 0, "w": 120, "h": 60,
      "text": "结束", "fill": "#ffffff", "stroke": "#d4d4d4" }
  ],
  "edges": [{ "id": 3, "from": 1, "to": 2, "label": "" }],
  "next_id": 4
}
```

命令行读入并重新布局：

```bash
moondraw render example.moondraw out.svg              # 读入并按 layered 重排
moondraw render example.moondraw out.svg --algorithm force
moondraw check  example.moondraw                      # 只做体检，不改坐标
```

`.moondraw` / `.json` 由内核自带的 JSON 读取器解析（纯 MoonBit，无 FFI），
因此 native CLI 可以直接读写同一份文件。
