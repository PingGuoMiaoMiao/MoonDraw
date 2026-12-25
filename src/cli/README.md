# moondraw CLI

`moondraw` 的原生命令行入口（`render` / `layout` / `check` / `mindmap` / `deps` / `chart` / `gantt` / `poster` / `whiteboard` / `mermaid` / `bench` / `pdf` / `drawio` 十三个子命令）：读取文本输入（含 `.moondraw` 与 `.drawio`），经 ELK 布局输出 SVG / PDF / draw.io XML、打印派生坐标，用 `chart` 读取单/多系列 CSV（`标签,数值[,数值...]`，可带表头），用 `mermaid` 把场景导回 Mermaid flowchart（`--direction TD|LR`），或用 `bench` 查看各布局算法的耗时矩阵；退出码 0 成功 / 1 输入或内容问题 / 2 用法错误。
