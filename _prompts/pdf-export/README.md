# pdf-export — 通用 PDF 导出工具

与本站具体版式无关的通用工具：把任意站点的一组文档导出为版式一致的 A4 PDF，分组归档并打包。

配套提示词：`../PROMPT_pdf_export_generic.md`（整段投喂给模型即可驱动整套流程）。

## 文件

| 文件 | 用途 |
| --- | --- |
| `export-pdf.mjs` | 导出器：渲染 → 断言 → 重试 → 逐页空白页检测 |
| `package-archive.mjs` | 归档器：按序分组 → 生成 manifest.md → zip 打包 |
| `print-default.css` | 通用 A4 打印兜底样式（站点**没有** `@media print` 规则时注入） |
| `config.example.json` | 配置模板；复制为 `config.json` 后按站点修改 |

## 快速开始

```bash
npm install playwright pdfjs-dist @napi-rs/canvas
npx playwright install chromium          # 或用镜像装，见提示词 §2.2

cp config.example.json config.json       # 填写 items / output / selectors
node export-pdf.mjs --config config.json
node package-archive.mjs --config config.json
```

`export-pdf.mjs` 另有 `--only 1,2,3`（只导出指定序号）与 `--out <dir>`（指定暂存目录）。
`package-archive.mjs` 读取 `<output.dir>/_staging/_report.json`，**导出全部成功才会打包**（有失败即非零退出）。

## 设计要点

- **配置驱动，不绑定站点**：条目列表、输出目录、分组大小、命名前缀、选择器、校验阈值全在 `config.json`；同一套脚本可直接用于其他 CMS、其他 collection、其他站点。
- **样式来源二选一**：站点自带 `@media print` 就用站点的（`builtinPrintCss: false`）；没有才注入 `print-default.css` 兜底。注入前应先探测渲染结果，避免覆盖站点已有设计。
- **失败即失败**：HTTP 非 200、标题不匹配、正文过短、文件过小、0 页、出现空白页、纸张非 A4 —— 任一断言不过就重试，仍失败进失败清单并以非零码退出，不产出占位文件。
- **末尾空白页自动修复**：内容容器带较大 `padding-bottom` 时，末页会溢出一张全白页。导出器检测到"仅末页空白"时，自动把正文容器祖先链上的下内边距归零后重新输出（该内边距位于最后一个内容盒之后，不会移动任何文字）。归零后仍有空白页才算失败。
- **两道校验**：版面侧做逐页墨迹占比检测（识别空白页），内容侧做源文片段与渲染文本的归一化比对。
- **归档幂等**：已存在的目标文件直接覆盖，不重复生成。

## 已知注意

- **CJK 字体必须系统级安装**（如 Source Han Sans SC），否则中文渲染为豆腐块；站点自带的 `assets/fonts/` 通常只有拉丁字体。
- `preferCSSPageSize: true` 依赖站点 CSS 里的 `@page` 规则；没有该规则时需改用 `margin` 显式给页边距。
- 打包前确认临时目录 `_staging/` 未被打进 zip（打包脚本只收录分组文件夹与 manifest，不会误收）。
- **页数会随版式微调而变**：给站点加了导出期修正样式（哪怕只是几 pt 的字号/内边距），分页断点就会移动，个别文章可能少一页或多一页。这是正常现象，**必须以"内容完整"而非"页数相同"为准**做校验。
