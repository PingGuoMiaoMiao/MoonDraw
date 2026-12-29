# 基准与性能记录

`moondraw bench` 在同一组合成图上运行 ELK 实际注册的全部布局算法，并在末尾附带内核 JSON/SVG 序列化基准。耗时随机器、负载和工具链变化，本文记录的命令与一次本机样例（moon 0.1.20261218 / moonc 1.0.0-rc3），**结构**由 CI 的 CLI 冒烟校验（`基准 · 节点 16` / `layered` / `内核序列化:`），数字不作为断言。

## 复现

```bash
moon build src/cli --target native --release
_build/native/release/build/cli/cli.exe bench --nodes 120
# 或只看单个算法：
_build/native/release/build/cli/cli.exe bench --nodes 120 --algorithm layered
```

## 样例输出（本机，2026-12）

```text
基准 · 节点 120 · 边 119 · 算法 14
算法	耗时(ms)	状态
fixed	8	ok
box	3	ok
random	9	ok
layered	34	ok
force	932	ok
stress	1885	ok
radial	356	ok
mrtree	18	ok
rectpacking	5	ok
sporeOverlap	652	ok
sporeCompaction	27	ok
vertiflex	28	ok
disco	74	ok
topdownpacking	2	ok
内核序列化: 120 节点 · JSON 0 ms / 17581 B · SVG 0 ms / 32812 B
```

## 观察

- 快速打包类算法（`fixed` / `box` / `random` / `rectpacking` / `topdownpacking`）在毫秒级；
- `layered` / `mrtree` 在本项目默认流程图规模下保持数十毫秒内；
- `force` / `stress` 属于重迭代算法，120 节点仍在秒级以内，交互场景按需选择；
- 内核序列化 120 节点 JSON 约 17 KB、SVG 约 32 KB，生成耗时低于 1 ms（毫秒粒度显示 0）。
