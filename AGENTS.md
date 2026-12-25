# AGENTS.md

本仓库（bin4xin.github.io，Jekyll 3.9.5 静态站）的开发规范，面向人和 AI Agent。
按优先级排列：第 1 节违反即返工。

## 1. 改动纪律

1. **先通读实现，再判断有没有问题。** 动手前至少确认三件事：相关脚本/样式在哪个文件、选择器怎么写、这些文件被哪些页面加载。禁止基于猜测下结论。
2. **只修能复现的缺陷。** 有证据才改：实测数值不达标、门禁 FAIL、构建失败、链接 404、运行时报错。
3. **不为"完整性 / 对称 / 更一致 / 以防万一"给原本没问题的代码加代码。** 观感差异不是缺陷。
4. **分不清是设计意图还是缺陷时，先问，不改。**
5. **改动要能自证。** 写不出"哪条证据证明它坏了"的改动，主动撤回。
6. **未经明确要求不提交、不推送。**

踩过的坑，不要重复：曾以"手动选亮色时导航没有底板"为由给导航加了两条底板规则。读完实现后才知道——文档页的切换脚本**总是**写 `data-theme`，所以"手动选"和"跟随系统"在 CSS 里是同一个属性值，无法区分；真正没底板的是文档页整体，而这并不构成缺陷（文字压在白底上可读）。两条规则最后都撤回了。

## 2. 必须记住的实现事实

### 2.1 明暗主题

- 切换按钮只在文档页：`_layouts/document.html` 引入 `_includes/common-index/prefers-color-scheme.html`。
- 脚本行为：localStorage 键 `prefers-color-scheme`，取值 light / dark / auto；auto 先解析成当前系统值，然后**总是**给根元素写 `data-theme`；系统主题变化时，只有存的是 auto 才重写。
- 由此推出，写主题样式前必须想清楚：
  - 文档页：`data-theme` 恒存在 → `:root:not([data-theme])` 永不匹配。
  - 其他页面（首页、usage、about、各文章页）：`data-theme` 恒不存在 → `[data-theme="light"]`、`[data-theme="dark"]` 永不匹配，只能靠 `@media (prefers-color-scheme)`。
  - CSS 层面"手动选"和"跟随系统"没有区别。
- `assets/js/scripts/color-scheme-toggle.js` 没有任何模板引用（死代码），不要假设它在运行。
- `assets/css/cate-document.css` 由 `_includes/head.html` 全站加载。它的三块主题 token：`:root, [data-theme="dark"]`（默认与手动暗色）、`[data-theme="light"]`、`@media (prefers-color-scheme: light)` 里的 `:root:not([data-theme])`（只在没有 `data-theme` 的页面生效）。

### 2.2 样式分层与特异性

- 主题 mixin 在 `assets/css/style.scss`：`@mixin dark` 与 `@mixin dark-root`，输出 `@media (prefers-color-scheme: dark)` 下的 `:root:not([data-theme="light"]) &`，以及 `:root[data-theme="dark"] &`。
- `assets/css/_structure.scss` 里全局 `a` 的暗色分支会生成 `:root:not([data-theme="light"]) a`（特异性 0,2,1），压掉很多组件的链接色；组件要覆盖需要更高特异性或保证源顺序靠后。
- `:root:not([data-theme]) .sentinel-nav` 是 0,3,0，高于 `.homepage .sentinel-nav` 的 0,2,0 → 首页这类"页面专属"规则会被 `style.scss` 里的同类规则盖掉。
- 页面专属样式写在 `index.html` 的内联 style 块里（位于 style.css 之后加载）。

### 2.3 内容与模板

- `_posts/**`、`_document/**` 是内容；`_layouts/`、`_includes/` 是模板。
- 门禁的 Liquid 配对检查只扫模板（排除 `_posts/`、`_document/`、`assets/`、`scripts/`、`.github/`、`.githooks/`、`_data/`），正文里的示例 Liquid 不检查。
- front matter：`title` 与 `Researchname` 至少要有一个（否则 WARN）；`permalink` 建议以 `/` 开头；`permalink` 必须全站唯一（门禁查重复）。
- `target="_blank"` 的 `rel` 由 `_plugins/blank_link_rel.rb` 在渲染后补齐，模板里不用手写。
- 文章里的等级、强调颜色用 `.sev-high` / `.sev-mid` / `.sev-low` / `.sev-bold` class，不要写内联 `style="color:…"`，暗色下对比度不达标。

### 2.4 CSP

- meta CSP 在 `_includes/head.html`，现有的宽松项（`unsafe-inline`、`unsafe-eval` 等）是有意为之。
- 必须保留 `frame-src https://player.bilibili.com https://www.youtube.com`（双播放器）。
- 不要在 meta 里加 `frame-ancestors` 或 `report-uri`，meta 形式无效。

## 3. 可访问性与对比度

- 阈值：正文 ≥ 4.5；大字（≥ 24px，或 ≥ 18.66px 且 bold）≥ 3。
- 判定方法，用来避免假阳性与假阴性：
  - 用计算样式，从元素向上把半透明背景合成到第一层不透明为止。
  - 自身或祖先用了 `background-image`（渐变）→ 标为"未知"，改用渲染像素取色核对，不要直接判 FAIL。
  - 元素的 opacity 要乘进前景色。
  - 测量前先让动画结束（把 `document.getAnimations()` 逐个 finish），否则量到的是动画中间态。
  - 渐变字（`background-clip: text` 加透明 text-fill）不按 `color` 判。
  - 全页截图取色会因视口变化产生坐标漂移，优先用元素级截图。
- 已知非问题：bilibili 播放器 iframe 的跨域 pageerror（`null.connect`）。
- 对比度审计目前是临时脚本，不在仓库里，不要把它当仓库工具引用。

## 4. 验证与门禁

- 构建：`bundle exec jekyll build`（Jekyll 3.9.5）。
- 门禁入口 `scripts/gate.sh`，本地 hook 与 CI 共用：
  - `--staged`：暂存区增量（`.githooks/pre-commit` 默认）
  - `--repo [--dest DIR]`：全仓库检查，不构建
  - `--full [--dest DIR]`：仓库检查 + 构建 + 产物断言（CI 用）
  - `--output DIR`：只对已有产物做断言
  - 退出码：0 通过、1 存在 FAIL、2 参数或环境错误；环境变量 `GATE_DEST`、`GATE_SKIP_BUILD=1`
- 本地 hook 启用：`git config core.hooksPath .githooks`。跳过：`GATE_SKIP=1 git commit ...`，并在提交信息里说明原因。
- CI：`.github/workflows/gate.yml`，PR、push 到 main、手动触发，跑 `scripts/gate.sh --full --dest _site`。
- 门禁覆盖：YAML、front matter、permalink 重复、源内链接、Liquid 配对、数据引用、禁止路径、大文件（超过 25 MB FAIL，超过 5 MB WARN）、配置、插件语法，以及产物侧的泄漏、空文件、CNAME、根页、feed、search.json、sitemap、HTML 合法性、CSS 括号平衡、链接、密钥、permalink 覆盖。
- 已知 WARN：`assets/img/readme-banner2.png`（8.3 MB）。是警告不是失败，不要为消 WARN 删文件。
- 改动后至少跑 `--repo` 和 `--output 产物目录`；涉及模板、样式、构建再跑 `--full`。

## 5. 提交与推送

- 未经明确要求：不提交、不推送。
- 提交前跑 `scripts/gate.sh --full`，提交信息写清动机与验证方式。

## 6. 文件保护

- 忽略且不要删：`bin4xin.github.io.wiki/`（自带 .git 的本地 wiki 克隆）、`assets/img/readme-banner.png`（8.7 MB，全站零引用）。
- 门禁禁止入库：`_site/`、`vendor/`、`node_modules/`、`.jekyll-cache/`、`.sass-cache/`、`.jekyll-metadata/`、`bin4xin.github.io.wiki/`、`Gemfile.lock`、`.env*`、`*.pem`、`*.key`、`*.p12`、`*.pfx`、`*.jks`、`id_rsa`、`id_dsa`、`id_ecdsa`、`id_ed25519`、`*.sqlite`、`*.sqlite3`、`*.log`。
- 不要动用户未提交的改动，例如 `_includes/nav.html` 里的 `page.nav_brand`。
- 构建必需但未跟踪的输入不要删：`index.html`、`_data/home.yml`、`assets/video/`、`robots.txt`、`assets/img/readme-banner2.webp`、`_plugins/blank_link_rel.rb`。

## 7. 交付前自检

- [ ] 每处改动都能指到一条可复现的缺陷证据（实测数值、门禁 FAIL 或报错）
- [ ] 没有"为了对称、完整、以防万一"的新增
- [ ] 读过相关实现（脚本、选择器、加载范围），结论不是猜的
- [ ] 拿不准的地方问过，而不是先改
- [ ] 验证跑过，结果能贴出来
- [ ] 未提交未推送（除非明确要求）
