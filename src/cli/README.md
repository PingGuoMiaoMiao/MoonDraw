# moondraw CLI

`moondraw` 的原生命令行入口（`render` / `layout` / `check` / `mindmap` / `deps` / `chart` / `gantt` / `poster` / `whiteboard` / `mermaid` 十个子命令）：读取文本输入，经 ELK 布局输出 SVG、打印派生坐标，或用 `mermaid` 把场景导回 Mermaid flowchart（`--direction TD|LR`）；退出码 0 成功 / 1 输入或内容问题 / 2 用法错误。
