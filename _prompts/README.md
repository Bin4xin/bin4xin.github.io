# _prompts

存放本站文档系列的**提示词（prompt）**。

| 文件 | 作用 | 使用时机 |
| --- | --- | --- |
| `PROMPT_article.md` | 撰写符合本系列版式与口径的文章 | 写新文章时，整段投喂为 system prompt |
| `PROMPT_pdf_export.md` | 把本系列文章导出为 PDF 并归档打包 | 本系列专用，整段投喂为 system prompt |
| `PROMPT_pdf_export_generic.md` | **通用** PDF 导出模板（任意站点/任意文档集） | 导出不属于本系列的文档时使用 |

> 另有 `ROADMAP.md`：基于 `_includes/jekyll-optimization.md` 优化矩阵的落地方案、勾选进度与验收记录。

`pdf-export/` 是配套的通用工具集，**与本站版式无关**，可直接用于其他站点：

| 文件 | 用途 |
| --- | --- |
| `pdf-export/export-pdf.mjs` | 通用导出器（渲染 + 断言 + 重试 + 空白页检测） |
| `pdf-export/package-archive.mjs` | 通用归档器（分组 + manifest + zip） |
| `pdf-export/print-default.css` | 站点没有 `@media print` 时的通用 A4 打印兜底样式 |
| `pdf-export/config.example.json` | 配置模板 |

> 目录以 `_` 开头，Jekyll 不会将其发布到站点；`_site/` 中不存在 `_prompts/`。

## 设计约定

- **单文件自包含**：每份提示词都写明了全部约束，不依赖对话上下文，可独立投喂。
- **术语与口径不可变**：12 个受保护标识符、5 个检测项名称与三种结论取值（`存在问题` / `未发现问题` / `不适用`）在两份提示词中都有显式约束，避免模型改写。
- **导出提示词记录的是实测结论**，不是设想的流程：包括 Chromium 完整版与 headless-shell 的区别、CJK 字体必须单独安装、`padding-bottom` 溢出导致空白页的成因与修法、以及由样张反推的导出期校准值。

## 版本对应

- 站点：`bin4xin.github.io`（Jekyll）
- 版式样式表：`assets/css/cate-document.css` 的 `@media print` 段
- 文档布局：`_layouts/document.html`
- 样张基准：系列第 03 篇的浏览器打印导出 PDF
