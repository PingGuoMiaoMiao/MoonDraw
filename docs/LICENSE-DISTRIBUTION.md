# MoonDraw 分发包许可声明

本文件是**分发包自带的许可清单**。

MoonDraw 是编译后的 MoonBit 程序，任何一个发布物里都同时含有**三种不同许可**的代码。
本工程的 MIT 许可**不能替代**其中任何一个。三种义务各自独立履行，缺一即为分发缺陷。

| 组件 | 许可 | 义务 | 本文对应材料 |
|---|---|---|---|
| MoonDraw 自身代码 | **MIT** | 附版权与许可文本 | `LICENSE` |
| `moonbitlang/core` 标准库 | **Apache-2.0** | §4(a) 附许可副本；§4(d) 附 NOTICE | **页面内嵌全文** + 随附 `LICENSE-APACHE-2.0.txt`、`NOTICE-APACHE-2.0-moonbit-core.txt` |
| `moonbit-community/elk` 布局引擎 | **EPL-2.0** | §3.2 告知源码获取方式 | 本文「三、」节 + `LICENSE-EPL-2.0.txt` |

---

## 一、本工程自身：MIT

```
MIT License

Copyright (c) 2026 陈永祺 (PingGuoMiaoMiao)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

---

## 二、MoonBit 标准库：Apache License 2.0

任何 MoonBit 程序在编译后都会包含工具链标准库中实际被调用的部分
（`String`、`Array`、`StringBuilder`、数值运算等）。本工程没有直接 `import`
`moonbitlang/core` 的顶层包，但编译器仍会把用到的标准库实现内联进产物，
因此分发物中包含 Apache-2.0 代码。

| 项 | 内容 |
|---|---|
| 组件 | `moonbitlang/core`（MoonBit 工具链标准库） |
| 当前工具链版本 | 0.1.20261218（moonc 1.0.0-rc3） |
| 版权 | International Digital Economy Academy（<https://www.idea.edu.cn/>） |
| 许可 | **Apache License, Version 2.0** |
| 许可副本 | **全文内嵌于页面本身**（下方「许可全文」）；同一文本亦随附 [`LICENSE-APACHE-2.0.txt`](LICENSE-APACHE-2.0.txt) —— 满足 §4(a) |
| 归属声明 | **全文内嵌于页面本身**；同一文本亦随附 [`NOTICE-APACHE-2.0-moonbit-core.txt`](NOTICE-APACHE-2.0-moonbit-core.txt) —— 满足 §4(d) |
| 源码 | <https://github.com/moonbitlang/core> |

### 为什么必须附 NOTICE

标准库自带 `NOTICE` 文件，其中除 IDEA 的归属声明外，还注明了部分实现改编自
v8 / fdlibm（Sun Microsystems）并保留了其许可声明。Apache-2.0 §4(d) 要求
衍生作品在分发时**一并提供该 NOTICE 的可读副本**，因此本工程原样附带，未作修改。

### 本工程对标准库的改动

无。未修改任何标准库源码，也未打补丁。

---

## 三、ELK 布局引擎移植：Eclipse Public License 2.0

| 项 | 内容 |
|---|---|
| 组件 | `moonbit-community/elk` |
| 版本 | **0.4.2** |
| 来源 | <https://github.com/moonbit-community/moon_elk> |
| 包页面 | <https://mooncakes.io/docs/moonbit-community/elk> |
| 上游项目 | Eclipse Layout Kernel（ELK），<https://github.com/eclipse-elk/elk> |
| 许可 | **Eclipse Public License 2.0** |
| 许可全文 | [`LICENSE-EPL-2.0.txt`](LICENSE-EPL-2.0.txt) · <https://www.eclipse.org/legal/epl-2.0/> |
| 形态 | 编译为 JavaScript 后内联进页面 |

版权归其贡献者所有（Eclipse Foundation 及 moonbit-community 维护者）。

### 对应源码的获取方式（EPL-2.0 §3.2 要求）

该组件以**目标代码形式**随本分发物提供，其**完整源码**可通过以下任一方式获取：

1. **上游仓库**：<https://github.com/moonbit-community/moon_elk>（0.4.2 对应提交）
2. **包管理器**：执行 `moon add moonbit-community/elk@0.4.2`，
   源码位于 `.mooncakes/moonbit-community/elk/`
3. **本工程仓库**：<https://github.com/PingGuoMiaoMiao/MoonDraw>

本工程对 ELK **未作任何修改**，是直接的、未经补丁的依赖。

---

## 四、不在分发物中的依赖

| 组件 | 许可 | 为何不在分发物里 |
|---|---|---|
| `moonbitlang/async` 0.22.7 | Apache-2.0 | 只被 `src/cli` 使用，而该包 `supported_targets = "+native"`，不进入网页产物 |

若将来把 CLI 编译为可分发二进制，则该二进制同样需要附上 async 的许可与 NOTICE。

---

## 五、两条发布路径与声明落点

两条路径都会内联标准库与 ELK，因此都必须携带上述全部材料：

| 发布路径 | 脚本 | 产物 | 声明落点 |
|---|---|---|---|
| 网页 | `tools/publish-pages.ps1` | `docs/index.html` | `<head>` 注释 + 页面「许可」弹窗 + 随附文件 |
| 单文件 / 便携 exe | `tools/build-exe.ps1` | `dist/moondraw.html`、`dist/MoonDraw.exe` | 同上，声明打进内嵌 HTML |

注入与校验逻辑只写一份，位于 `tools/licence.ps1`，两个脚本共同调用。

---

## 六、如何验证

```bash
pwsh tools/verify.ps1
```

脚本对每个产物检查 16 项必需字符串，其中包括：

- `MoonDraw — distribution notice`（头部声明存在）
- `TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION` /
  `Licensed under the Apache License, Version 2.0`（Apache-2.0 正文）
- `This product includes software developed at` / `International Digital Economy Academy`
- `Eclipse Public License - v 2.0` / `eclipse.org/legal/epl-2.0`
- `Permission is hereby granted, free of charge`（MIT 正文）
- `LICENSE-APACHE-2.0.txt` / `NOTICE-APACHE-2.0-moonbit-core.txt` /
  `LICENSE-DISTRIBUTION.md` / `moonbit-community/elk <版本>` /
  `github.com/moonbit-community/moon_elk` / `Copyright (c) 2026`

并检查每个产物目录下随附的 6 个许可文件是否存在且被 git 跟踪。

任一项缺失即判定失败。**发布脚本在写入文件之前**同样做断言，
因此不可能产出缺少声明的包。

反向验证：删除任一必需字符串后 `verify.ps1` 立即以非零码退出并指出缺失项。
