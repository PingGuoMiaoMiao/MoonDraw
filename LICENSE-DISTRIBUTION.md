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

```bash
# 生成后自检：产物必须包含 EPL 声明、版权与源码链接
pwsh tools/verify.ps1
```

该脚本会检查 `docs/index.html` 中是否包含：

- `Eclipse Public License 2.0`
- `moonbit-community/elk`
- 源码地址 `github.com/moonbit-community/moon_elk`

任一项缺失即判定构建失败。
