# 文档索引

按主题分组。行数/统计类数字以当月申报书与 `moon test` 的实测为准，本文只做导航。

## 定位与对比

| 文件 | 内容 |
|---|---|
| [positioning.md](positioning.md) | 定位修订：从「画布编辑器」到「结构化图表引擎」 |
| [compare-moonlight.md](compare-moonlight.md) | 与 Moonlight 的能力对照（答复驳回意见） |
| [compare-drawio.md](compare-drawio.md) | 三方对照：ioDraw / draw.io / MoonDraw |
| [scenario-compare.md](scenario-compare.md) | 同一编辑场景下的操作级对比 |
| [feature-gap.md](feature-gap.md) | ioDraw 功能对照表 |
| [reply-to-review.md](reply-to-review.md) | 对初审意见的答复 |

## 格式与实现

| 文件 | 内容 |
|---|---|
| [moondraw-format.md](moondraw-format.md) | `.moondraw` 文件格式 |
| [ai-usage.md](ai-usage.md) | AI 使用说明 |
| [adr/0001-ai-assisted-development.md](adr/0001-ai-assisted-development.md) | ADR：AI 辅助开发 |
| [bench.md](bench.md) | 布局算法与内核序列化基准方法及样例输出 |

## 包文档

| 文件 | 内容 |
|---|---|
| [src/kernel/README.md](../src/kernel/README.md) | 图内核：模型、解析 / 导出、最小 API 与文档测试 |
| [src/elk_layout/README.md](../src/elk_layout/README.md) | ELK 桥接与 `moondraw bench` 用法 |
| [src/cli/README.md](../src/cli/README.md) | 命令行入口与退出码契约 |
| [src/kernel_demo/README.md](../src/kernel_demo/README.md) | 纯内核消费示例 |
| [src/app/README.md](../src/app/README.md) | 浏览器参考前端与 FFI 边界 |

## 许可与合规

| 文件 | 内容 |
|---|---|
| [THIRD_PARTY.md](THIRD_PARTY.md) | 第三方组件与许可证（ELK / 标准库） |
| [LICENSE-DISTRIBUTION.md](LICENSE-DISTRIBUTION.md) | 分发包许可声明与义务对照 |
| [LICENSE](../LICENSE) | 项目自身 MIT 许可 |
| [LICENSE-APACHE-2.0.txt](LICENSE-APACHE-2.0.txt) | Apache-2.0 全文（标准库） |
| [NOTICE-APACHE-2.0-moonbit-core.txt](NOTICE-APACHE-2.0-moonbit-core.txt) | 标准库 NOTICE |
| [LICENSE-EPL-2.0.txt](LICENSE-EPL-2.0.txt) | EPL-2.0 全文（ELK） |

## 页面与截图

| 文件 | 内容 |
|---|---|
| [index.html](index.html) | GitHub Pages 发布页（单文件，内嵌许可正文） |
| `board.png` · `app-window.png` · `ui-new.png` | 编辑器整体界面 |
| `multi-select.png` · `band-select.png` | 多选与框选 |
| `mermaid-import.png` · `pages-live.png` | Mermaid 导入、线上页面 |

## 归档

- `archive/`：十一月申报与答复的历史材料（数字已过期，仅供追溯）。

## 根目录文档

| 文件 | 内容 |
|---|---|
| [CHANGELOG.md](../CHANGELOG.md) | 版本更新日志（0.1 → 当前） |
| [README.md](../README.md) | 项目总览、快速开始与开发验证说明 |

