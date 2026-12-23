# moondraw/elk_layout

`kernel` 的 `Scene` 与 Eclipse Layout Kernel（`moonbit-community/elk`，MoonBit 移植）之间的桥接包。布局通过 ELK 自己的 JSON 格式往返，不复制 ELK 内部类型。

## 接口

- `layout_with_elk(scene, algorithm, direction) -> String`：就地写回坐标；成功返回空串，否则返回可读原因（调用方通常保留内核自带的分层后备布局）。
- `scene_to_elk_json(scene, algorithm, direction) -> String`：把场景序列化成 ELK graph JSON。
- `known_algorithms() -> Array[String]`：当前内置引擎实际注册的算法名。

常用算法：`layered` / `force` / `stress` / `mrtree` / `radial` / `rectpacking`；完整列表与耗时矩阵可用 CLI 查看：

```bash
moondraw bench --nodes 120
moondraw bench --nodes 50 --algorithm layered
```

测试见 `bridge_wbtest.mbt`。
