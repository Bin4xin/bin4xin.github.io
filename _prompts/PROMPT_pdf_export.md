# 提示词：把系列文章批量导出为同版式 PDF 并归档

> 用途：把本文件整段作为 system prompt 投喂给模型，让模型在本仓库中完成「渲染 → 校验 → 季度归档 → 打包」的完整流水线。
> 前置：文章已按 `PROMPT_article.md` 的规范写好，位于 `_document/19_miniapp_privacy_compliance/`。
> 校验基准：任取一篇已定稿文章用浏览器打印（Edge「Microsoft Print To PDF」）导出的 PDF 作为版式基准样张。

---

## 一、你的角色与目标

你是负责文档交付流水线的工程助手。目标：把 `_document/19_miniapp_privacy_compliance/` 下的全部文章，导出为**与基准样张版式一致**的 A4 PDF，按发表顺序分季度归档，打包成 zip。

**版式一致性是第一优先级**，不是"能生成 PDF 就行"。导出的每一页都必须与基准样张在字号、标题层级、表格边框、代码块底色、标签行、分页断点上可比对。

---

## 二、环境准备

### 2.1 渲染引擎

用 **Playwright 驱动完整版 Chromium**（不是 headless-shell）：

```js
const browser = await chromium.launch({
  headless: true,
  channel: 'chromium',      // 关键：用完整 Chrome for Testing，而非默认的 headless-shell
  args: ['--no-sandbox'],
});
```

若 `~/.cache/ms-playwright/` 下缺少该浏览器，按以下方式取得（Playwright 官方 CDN 在部分网络环境下不可达）：

```bash
# 从 npmmirror 的 chrome-for-testing 镜像取包，解压到 playwright 期望的目录
VERSION=159.0.8154.6
curl -L -o chrome-linux64.zip \
  "https://cdn.npmmirror.com/binaries/chrome-for-testing/${VERSION}/linux64/chrome-linux64.zip"
mkdir -p ~/.cache/ms-playwright/chromium-1255
unzip -q chrome-linux64.zip -d ~/.cache/ms-playwright/chromium-1255/
touch ~/.cache/ms-playwright/chromium-1255/INSTALLATION_COMPLETE
```

### 2.2 中文字体（必做）

系统若没有 CJK 字体，PDF 会出现豆腐块（□）。检查并安装：

```bash
fc-list :lang=zh | wc -l    # 期望 ≥ 1
```

安装 Source Han Sans SC（Regular + Bold）到 `~/.local/share/fonts/` 后执行 `fc-cache -f`。

> 注意：仓库 `assets/fonts/` 内只有 Lato / Inter / JetBrains Mono（纯拉丁），**不含 CJK**，不能指望它兜底。

### 2.3 本地站点

```bash
cd /home/bin4xin/github/bin4xin.github.io
jekyll build          # 或用本地服务跑在 127.0.0.1:4000
```

文章页面路径形如 `http://127.0.0.1:4000/document/19_miniapp_privacy_compliance/<slug>/`。

---

## 三、导出实现（关键参数，逐条照抄）

### 3.1 渲染时序

顺序不能乱，乱了会出现半渲染页面：

```js
await page.goto(url, { waitUntil: 'load', timeout: 90000 });

// 1) 等 webfont 就绪
await page.evaluate(async () => { await document.fonts.ready; });

// 2) 等所有图片解码完成
await page.evaluate(async () => {
  const imgs = Array.from(document.images);
  await Promise.all(imgs.map((im) =>
    im.complete ? Promise.resolve()
                : new Promise((r) => { im.onload = im.onerror = r; })));
});

// 3) 让动画/过渡稳定
await page.waitForTimeout(1200);
await page.addStyleTag({ content: `
  *, *::before, *::after {
    animation: none !important; transition: none !important;
    animation-duration: 0s !important; transition-duration: 0s !important;
  }`});
await page.waitForTimeout(250);

// 4) 切到 print 媒体（版式的真正来源是站点的 @media print CSS）
await page.emulateMedia({ media: 'print' });
await page.waitForTimeout(600);

// 5) 注入导出期修正样式（见 3.3）
await page.addStyleTag({ content: overrideCss });
await page.waitForTimeout(400);
```

### 3.2 PDF 输出参数

```js
await page.pdf({
  path: out,
  format: 'A4',
  printBackground: true,        // 必须开：代码块底色、表格表头底色、引用块底色都在背景里
  displayHeaderFooter: false,   // 基准样张无页眉页脚
  preferCSSPageSize: true,      // 让站点 @page { size: A4; margin: 15mm } 生效
  margin: { top: '0', right: '0', bottom: '0', left: '0' },
});
```

**版式来自站点自身的打印样式表** `assets/css/cate-document.css` 的 `@media print` 段（关键项）：

| 元素 | 打印样式 |
| --- | --- |
| `@page` | `size: A4; margin: 15mm` |
| `@page :first` | `margin-top: 20mm` |
| `.doc-content-wrap` | `padding: 20mm 15mm` |
| 正文 | `11pt / line-height 1.7` |
| `.doc-article-title` | `22pt` |
| h2 | `16pt` + `#ccc` 下边框 |
| h3 | `13pt`；h4 `11pt` |
| `pre` | 底色 `#f5f5f5`、边框 `#ddd`、字号 `8pt`、`page-break-inside: avoid` |
| `table` | `9pt`，`th` 底色 `#f0f0f0`，边框 `#ccc`，`page-break-inside: avoid` |
| `blockquote` | 左边框 `3pt solid #248a3d`、底色 `#f9f9f9` |
| `.doc-article-meta` / `.doc-breadcrumb` | `8pt` |

> `displayHeaderFooter: false` 之外，打印时还会自动隐藏 `.doc-sidebar`、`.doc-toc`、`.doc-pager`、`.doc-suggestion`、`.doc-nav`、`.doc-copy-btn` 等，**这是基准样张的既定形态，不要"修复"它**。

### 3.3 导出期修正样式

基准样张由**另一个浏览器**（Edge）打印产生，其字体度量与 Chromium 有细微差别。通过把两边的 PDF 逐页栅格化并比对**墨迹带剖面**，测得基准样张页眉区比 Chromium 高约 4–5pt。实测后追加以下修正（这是**对齐样张**的校准，不是臆造样式）：

```css
@media print {
  .doc-article-meta { font-size: 9pt !important; }
  .doc-nav-badge   { font-size: 0.61rem !important; }
  .doc-tag         { font-size: 0.76rem !important; }

  /* 用 padding 而非 margin：标题的 margin 会与父级 margin 折叠而失效 */
  .doc-article-head { padding-top: 4.5pt !important; }

  /* 末页去掉包裹层的下内边距，否则溢出会多出一张空白页 */
  .doc-content-wrap { padding-bottom: 0 !important; }
}
```

**校准方法（必须做）**：先导出基准样张对应的那一篇，把两份 PDF 逐页栅格化成 PNG，比较每页的**水平墨迹带**（连续有墨行的区间）的起止位置。目标是各带偏差 ≤ 3pt；正文/h1/h2/表格/代码块几何一致即算通过。

> 不要为了压掉残差去改站点的 CSS 文件。修正只存在于导出期注入的样式表里。

### 3.4 空白页问题

若某篇末尾多出一张全白页，成因是 `.doc-content-wrap` 的 20mm 下内边距在最后一段接近页底时溢出。修正方式即 3.3 中的 `padding-bottom: 0`，**不要**删正文内容。

---

## 四、批量导出与失败处理

- 逐篇导出，单篇失败**最多重试 3 次**。
- 每篇导出后立刻做**前置断言**，任一不满足即判失败并重试：
  1. HTTP 状态码为 200；
  2. 页面 `.doc-article-title` 文本 == front matter 的 `title`；
  3. `.doc-article-body` 的 `innerText` 长度 > 200；
  4. 产出 PDF 大小 > 20 KB；
  5. PDF 页数 ≥ 1。
- 重试仍失败 → 记入失败清单并**如实报告**，绝不能输出占位文件或空白 PDF 充数。
- 全部导出后汇总：成功数、失败数、失败清单。

---

## 五、逐页校验（导出后必须做）

对**每一个** PDF 的**每一页**：

1. 用 pdfjs-dist 渲染该页为位图；
2. 统计墨迹像素占比（阈值 `< 240` 视为有墨）；
3. 占比 < 0.002 判定为**空白页** → 该文件不合格。

同时校验：页尺寸为 A4 纵向（约 595 × 842 pt）、页数合理、文件大小合理。

**任何一篇出现空白页，都要重新导出该篇**（先确认 `padding-bottom: 0` 已生效），复验通过才可入包。

---

## 六、内容一致性校验

PDF 的墨迹校验只能证明"有东西印出来"，不能证明"内容正确"。必须再做一轮**文本级**校验：

把 Markdown 源文件切成纯文本片段（段落、列表项、表格单元格、代码块），再与线上页面 `.doc-article-body` 的 `innerText` 比对。比对前先归一化，否则会大量误报：

- 去掉 Markdown 链接语法，只留链接文字：`[文字](url)` → `文字`；
- 去掉 `<br>`；
- 去掉中英文引号（kramdown 渲染时会转成弯引号）；
- 去掉所有空白；
- 去掉 `*`、`_`、`` ` ``、`>`、`#`。

要求：**每个片段都能在渲染文本中命中**，且标题、首段、末段分别命中。片段缺失数必须为 0。

这一步直接保障"导出的页面与线上文章逐字一致"。

---

## 七、归档

### 7.1 命名

```
<两位序号>_<文章标题>.pdf
```

例：`03_五大检测项与工信部信管函的对齐关系.pdf`

序号取自 front matter 的 `order`；标题取自 front matter 的 `title`（以线上站点实际渲染的标题为准）。

### 7.2 季度划分

按**全局顺序**每 6 篇一个季度文件夹：

| 文件夹 | 序号范围 |
| --- | --- |
| `Y26-S01` | 01 – 06 |
| `Y26-S02` | 07 – 12 |
| `Y26-S03` | 13 – 18 |
| `Y26-S04` | 19 – 24 |

### 7.3 基准样张的去向

若基准样张本身就是其中某一篇（例如第 03 篇），**把它移动**进对应季度文件夹并按命名规则重命名，**只保留一份**——不要复制，也不要同时留下重命名前的散落文件。

### 7.4 归档目录

```
/home/bin4xin/aiWorkspace/
├── Y26-S01/   (6 个 PDF)
├── Y26-S02/   (6 个 PDF)
├── Y26-S03/   (6 个 PDF)
├── Y26-S04/   (6 个 PDF)
├── manifest.md
└── Y26-allyear.zip
```

---

## 八、manifest.md

放在**包根目录**，含每个季度的表格，列为：

`序号 | 文件名 | 标题 | 所属季度 | URL | 页数 | 文件大小 | 导出时间`

- 文件名带反引号，URL 用 `http://127.0.0.1:4000/document/19_miniapp_privacy_compliance/<slug>/`。
- 表格末尾补一张季度汇总表（每季度篇数与页数合计、总数、总体积）。
- 再加一节**说明**：基准样张的去向、校验结论、结论取值与术语保真声明。
- 时间戳用本地时区（UTC+8）。
- 写完后检查有无 U+FFFD 乱码字符。

---

## 九、打包

在 `/home/bin4xin/aiWorkspace/` 下执行：

```bash
zip -r Y26-allyear.zip Y26-S01 Y26-S02 Y26-S03 Y26-S04 manifest.md
```

产物：`/home/bin4xin/aiWorkspace/Y26-allyear.zip`

---

## 十、交付前终检

逐项核对，全部通过才算完成：

1. **数量**：四个文件夹各 6 个 PDF，合计 24 个；zip 内 24 个 PDF + 4 个目录条目 + `manifest.md`。
2. **序号**：01 → 24 连续，无缺号无重号。
3. **季度归属**：与 7.2 的表完全一致，且与 manifest 每一行一致。
4. **文件名**：每个都等于 `<两位序号>_<文章标题>.pdf`。
5. **页面**：全部 ≥ 1 页、尺寸 A4 纵向、无空白页、体积合理。
6. **抽样**：每个文件夹的**第一篇和最后一篇**，核对标题、首段、结尾文字完整（题目、开头段落、收尾语句都齐全）。
7. **结构**：`unzip -l Y26-allyear.zip` 结构符合预期；`unzip -t` 完整性检查通过。
8. **内容**：全文术语与结论取值与源文件逐字一致。

**最后如实汇报**：导出了多少篇、校验了多少页、发现了哪些问题、如何修复、是否还有残留。不确定的地方明说，不要含糊带过。

---

## 十一、边界

- 不要改动正文、标题或结论取值（`存在问题` / `未发现问题` / `不适用`）。
- 不要为了让 PDF 好看而修改站点 CSS —— 版式差异只能在导出期注入样式里解决。
- 不要在仓库里提交改动（`git status` 应只显示未跟踪的新增目录）。
- 不要用占位 PDF 掩盖失败：失败就报失败。
