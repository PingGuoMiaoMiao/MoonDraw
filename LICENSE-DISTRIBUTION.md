# MoonDraw 分发包许可声明

本文件是**分发包（网页 / 单文件 HTML / 便携 exe）自带的许可声明**。
它随每一份构建产物一起生成，不是只在仓库里放着。

---

## 本工程的许可

MoonDraw 自身代码（`src/`、`shell/`、`tools/`、编辑器前端）采用 **MIT**。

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

## 包含的上游组件

本分发包内联了一个采用 **Eclipse Public License 2.0** 的组件：

| 项 | 内容 |
|---|---|
| 组件 | `moonbit-community/elk` |
| 版本 | **0.4.2** |
| 来源 | <https://github.com/moonbit-community/moon_elk> |
| 包页面 | <https://mooncakes.io/docs/moonbit-community/elk> |
| 上游项目 | Eclipse Layout Kernel (ELK)，<https://github.com/eclipse-elk/elk> |
| 许可 | **Eclipse Public License 2.0**（EPL-2.0） |
| 形态 | 编译为 JavaScript 后内联进本页面的 `<script>` 中 |

版权归其贡献者所有（Eclipse Foundation 及 moonbit-community 维护者）。

### 对应源码的获取方式（EPL-2.0 §3.2 要求）

该组件以**目标代码形式**随本分发物提供，其**完整源码**可通过以下任一方式获取：

1. **上游仓库**：<https://github.com/moonbit-community/moon_elk>（版本 0.4.2 对应的提交）
2. **包管理器**：执行 `moon add moonbit-community/elk@0.4.2` 后，源码位于 `.mooncakes/moonbit-community/elk/`
3. **本工程仓库内的副本**：<https://github.com/PingGuoMiaoMiao/MoonDraw> 中的 `.mooncakes/` 目录（如存在）或构建说明 `docs/THIRD-PARTY-SOURCE.md`

本项目对 ELK **未作任何修改**，是直接的、未经补丁的依赖。

### 许可全文

EPL-2.0 全文可在以下位置获得：

- <https://www.eclipse.org/legal/epl-2.0/>
- 本仓库 `LICENSE-EPL-2.0.txt`
- 上游仓库 `LICENSE` 文件：<https://github.com/moonbit-community/moon_elk/blob/main/LICENSE>

---

## 其它第三方

| 组件 | 许可 | 用途 |
|---|---|---|
| 无 | — | Rust 便携壳只用标准库与 Win32 API |

参考产品的界面、图标、文件格式（ioDraw / draw.io）**未**被复制进本工程或其产物。

---

## 如何验证本声明随产物存在

本工程有**两条发布路径**，两条都会内联 ELK，因此都必须携带本声明：

| 发布路径 | 脚本 | 产物 | 声明落点 |
|---|---|---|---|
| 网页 | `tools/publish-pages.ps1` | `docs/index.html` | `<head>` 注释 + 页面「许可」弹窗 + `docs/` 随附文件 |
| 单文件 / 便携 exe | `tools/build-exe.ps1` | `dist/moondraw.html`、`dist/MoonDraw.exe` | 同上，声明打进内嵌 HTML |

注入与校验逻辑只写一份，放在 `tools/licence.ps1`，由两个脚本共同调用——
避免两份声明文案各自漂移。

```bash
pwsh tools/verify.ps1
```

该脚本会逐个检查上述产物是否包含全部 8 项必需字符串：

- `MoonDraw — distribution notice`（头部声明存在）
- `Eclipse Public License 2.0`
- `moonbit-community/elk`
- `moonbit-community/elk <版本>`（版本号从 `moon.mod` 读取，非硬编码）
- 源码地址 `github.com/moonbit-community/moon_elk`
- `eclipse.org/legal/epl-2.0`
- `LICENSE-DISTRIBUTION.md`
- `Copyright (c) 2026`

并检查每个产物目录下随附的 `LICENSE`、`LICENSE-EPL-2.0.txt`、
`LICENSE-DISTRIBUTION.md` 是否存在且被 git 跟踪。

任一项缺失即判定构建失败。发布脚本在写入文件**之前**也会做同样的断言，
因此不可能产出缺少声明的包。
