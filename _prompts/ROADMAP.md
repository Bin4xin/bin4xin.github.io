# 优化路线图（ROADMAP）

依据 `_includes/jekyll-optimization.md` 末尾的「优化优先级矩阵」，结合本站（Jekyll 3.9.5 + GitHub Pages 静态部署）的实际构建产物逐项评估、落地与验收。
按 P0 → P1 → P2 → P3 顺序推进；每完成一项、通过下方验收标准后再勾选 `[x]`。

## 矩阵与可行性总览

| 优化项 | 矩阵优先级 | 性能收益 | 实施难度 | 预计工时 | 本站可行性 / 结论 | 状态 |
| --- | --- | --- | --- | --- | --- | --- |
| 图片懒加载（`loading="lazy"`） | P0 | ⭐⭐⭐⭐⭐ | 🟢 低 | 2h | **可行**。构建期 `post_render` 插件统一为正文/模板 `<img>` 注入 `loading="lazy" decoding="async"`；跳过 `src` 为空的 lightbox 占位图，首屏 logo/固定按钮显式保持 `eager`；`srcset`/`data-src`/lightbox 点击逻辑不受影响。覆盖不了 CSS 背景图与外站图床自身懒加载策略 | [x] |
| Bootstrap 按需导入 / PurgeCSS | P0 | ⭐⭐⭐⭐⭐ | 🟡 中 | 4h | **可行**。新增构建期插件 `_plugins/css_prune.rb`，按所有已渲染 HTML、内联脚本与 JS 文件中的 class/id 及动态状态白名单裁剪输出 CSS（源码不动）；36 个 CSS 合计 1,413,886 → 454,785 B，`bootstrap.css` 173→58 KB、`footer.css` 251→13 KB、`style.css` 174→114 KB，无需引入 Node 构建链 | [x] |
| JS 脚本 defer/async 化 | P0 | ⭐⭐⭐⭐ | 🟢 低 | 2h | **可行**。已全部外链脚本改 `defer`（273 页 0 个阻塞型 `<script src>`）；移除未使用的 `jquery.lazyload`、`jquery.sticky`；依赖 jQuery/Swiper/FlipClock 等外链库的内联脚本包入 `DOMContentLoaded` | [x] |
| 图片转 WebP | P0 | ⭐⭐⭐⭐ | 🟢 低 | 3h | **部分可行**。站内本地栅格图共 29 个（约 413 KB），正文绝大多数图片在外站图床无法离线转换；已为 22 个站内引用 PNG 生成无损 WebP（282 KB → 105 KB，原图保留），`pic.html` / `about.html` 与 Markdown 输出通过 `<picture>` 优先加载 WebP，404 背景用 `image-set` WebP 优先 + PNG 回退，OG/favicon 保持原格式 | [x] |
| 字体 `font-display: swap` | P1 | ⭐⭐⭐ | 🟢 低 | 1h | **可行**。为 Lato 等文本 `@font-face` 加 `font-display: swap`；图标字体保留 `block` 避免显示成方框 | [x] |
| 字体子集化 | P1 | ⭐⭐⭐ | 🟡 中 | 3h | **可行**。已用 `pyftsubset` 将 Lato Regular/Bold/Italic 裁剪为 Latin 子集（Basic Latin/Latin-1/Extended-A + 常用标点/货币/箭头/数学/符号，各 36–38 KB，源码 183–196 KB），合计 563,324 → 110,032 B（-80.5%）；`_Lato.scss` 仅保留子集 woff2，原字体文件保留；实际用到的 43 个 Lato 字形零丢失 | [x] |
| 内联关键 CSS | P1 | ⭐⭐⭐⭐ | 🟡 中 | 4h | **暂缓**。现有 `scripts/css-optimize.js` 依赖 critters/npm 且未接入 CI，全量内联会把数百 KB CSS 重复写入 273 个 HTML；应先完成 CSS 裁剪，再评估按模板抽样关键 CSS | [ ] |
| 第三方库迁移 CDN + SRI | P1 | ⭐⭐⭐ | 🟢 低 | 2h | **不采纳**。本站脚本较小且已由 GitHub Pages 压缩/缓存；改 CDN 会引入第三方可用性、隐私与国内访问波动，SRI 也不能校验整页依赖链 | [ ] |
| Gulp 构建管道（压缩+合并+rev） | P2 | ⭐⭐⭐ | 🔴 高 | 8h | **不采纳**。引入 Node 构建链会增加 CI 维护成本；Jekyll 插件 + Sass 已能完成当前所需压缩/裁剪/指纹以外的优化 | [ ] |
| SCSS 模块化重构 | P2 | ⭐⭐ | 🔴 高 | 12h | **暂缓**。`style.scss` 近 4000 行，重构风险高且不直接带来运行期收益，留待样式大改时进行 | [ ] |
| HTML 压缩（compress.html） | P2 | ⭐⭐ | 🟢 低 | 1h | **可行（改用安全插件）**。仓库内 `compress.html` 的 endings/comments 步骤会破坏内联脚本字符串（321 个脚本含 `</div>` 等片段、207 个含 `<!--`），改为 `_plugins/html_minify.rb` 在 `post_write` 阶段压缩：保护 `script/style/pre/textarea/xmp`，仅删除普通注释、折叠标签间纯空白；273 页 18,959,422 → 15,484,465 B（-18.3%） | [x] |
| Lighthouse CI（GitHub Actions） | P2 | ⭐⭐ | 🟡 中 | 4h | **不接入 CI**。本地 desktop Lighthouse（Chrome headless）已跑：首页 98/90/100/100、blog 93/85/100/100、usage 95/80/100/100、about 97/87/100/90（Performance/A11y/BP/SEO）；剩余瓶颈为未用 CSS ~181–252 KiB、未用 JS ~84–190 KiB、未压缩 CSS ~40–47 KiB 及少量 a11y 标记问题。Actions 中运行需自起站点服务 + Chrome，耗时且易波动，暂不接入 | [x] |
| 资源预加载（preload/preconnect） | P2 | ⭐⭐⭐ | 🟢 低 | 2h | **可行**。`<head>` 预加载 Lato Regular 子集 woff2（`crossorigin`，跳过不使用 Lato 的首页/更新日志，共 270 页），并预连接 `image.isisy.com` / `avatars.githubusercontent.com`（附 `dns-prefetch`）；Chrome 验证字体仅一次 `link` 预加载请求、无重复下载与未使用警告 | [x] |
| Liquid 模板重构 | P3 | ⭐⭐ | 🔴 高 | 16h | **不实施**。收益低、回归面大 | [ ] |
| 迁移 Eleventy + Vite | P3 | ⭐⭐⭐⭐ | 🔴 极高 | 40h+ | **不实施**。本站生态（Jekyll 插件/集合/CI）已稳定，迁移成本远高于收益 | [ ] |

## 执行清单

### P0

- [x] **P0-1 图片懒加载**
  - 实现：`_plugins/` 的渲染后处理为全站 `<img>` 注入 `loading="lazy"` 与 `decoding="async"`；已有 `loading` 属性、空 `src`（lightbox 占位）不处理；首屏/固定 UI 图片（搜索/usage 的 `pic.html`、about 侧栏切换按钮）显式 `loading="eager"`。
  - 验收：构建产物中除占位与显式 eager 外全部真实 `<img>` 含 `loading="lazy"`；浏览器首屏图片正常加载，滚动后懒加载图片正常显示，lightbox 点击/翻页正常。
  - 备注：移除 `_layouts/post.html` 中重复引入的 lightbox（`default` 已引入），避免同一页出现两个 `#lb-img`。
- [x] **P0-2 Bootstrap / CSS 按需裁剪**
  - 实现：`_plugins/css_prune.rb` 在构建写出前扫描全部 HTML、内联脚本与 JS 的 class/id/动态状态类并裁剪输出 CSS，保留标签/属性选择器、`@font-face`、`@keyframes`、条件 at-rule，白名单覆盖 Swiper/Bootstrap/目录等运行期类；构建可加 `CSS_PURGE_DEBUG=1` 查看各文件裁剪前后体积。
  - 验收：`bootstrap.css`、`footer.css`、`style.css` 等显著缩小；15 个关键页面明/暗主题与裁剪前基线逐元素 computed style 对比无样式缺失；首页轮播、更新日志时间线、博客筛选/折叠、文档目录/侧栏、主题切换、搜索下拉、lightbox 等交互正常且无控制台报错。
- [x] **P0-3 JS defer/async 化**
  - 实现：`head.html`、`default-add-func.html`、`sentrybar.html`、`common.html`、`about.html`、`document.html`、`card-theater.html`、`changelog-timeline.html`、`search.html`、`time.html` 的外链脚本统一 `defer`；删除未使用的 `jquery.lazyload` 与 `jquery.sticky`；依赖外链库的内联脚本（`top.html`、`about-default.html`、`search.html`、`time.html`、首页/更新日志 Swiper 初始化）包入 `DOMContentLoaded`。
  - 验收：273 个渲染页中 0 个阻塞型 `<script src>`、无 `jquery.lazyload`/`jquery.sticky` 引用；Headless Chromium 检查搜索页、FlipClock、Swiper 首页/更新日志、文档侧栏与目录、关于页侧栏/链接图标、代码复制按钮、tooltip 插件、lightbox、MathJax 页面均无 `$`/库未定义或脚本异常，交互正常。
- [x] **P0-4 本地栅格图 WebP 化**
  - 实现：为站内被引用的 22 个 PNG（`logo-small` / `expand-icon` / `missing` 明暗与多倍图）生成无损 WebP 并保留原 PNG；`pic.html`、`_layouts/about.html` 输出 `<picture>` WebP 源 + 原格式 fallback；新增 `_plugins/webp_picture.rb` 自动为 Markdown/模板中的站内 PNG/JPG `<img>` 包裹 `<picture>`（支持 `srcset`/`sizes`，跳过已有 `<picture>` 与空 `src`）；404 背景图使用 `image-set` WebP 候选并保留 PNG 回退；OG/favicon 保持原格式。
  - 验收：本地图片请求优先命中 WebP 且可正常解码显示（明/暗主题均验证），旧格式 fallback 文件仍在且 HTML 中可回退；清理历史失效本地图片引用后，全站构建产物 0 个缺失本地图片 URL、0 个本地图片 404。

### P1

- [x] **P1-1 字体 `font-display: swap`**
  - 实现：Lato 三个 `@font-face` 及 `bootstrap.css` 等文本字体加 `font-display: swap`；图标字体（Glyphicons/cloudflare-icons 等）显式 `font-display: block`。
  - 验收：构建后 `style.css` 中 Lato `@font-face` 含 `font-display: swap`；页面首屏无字体阻塞。
- [x] **P1-2 Lato 字体子集化**
  - 实现：`pyftsubset` 生成 `Lato-{Regular,Bold,Italic}-subset.woff2`（Latin + 常用标点/货币/箭头/数学符号），`_Lato.scss` 指向子集 woff2；保留源码原字体文件。
  - 验收：子集体积明显小于原 woff2；浏览器实际请求子集文件且无缺字/回退异常；Latin、数字、代码符号、中文回退显示正常。
- [ ] **P1-3 内联关键 CSS（暂缓）** — 见总览结论，CSS 裁剪完成后再评估。
- [ ] **P1-4 第三方库迁移 CDN + SRI（不采纳）** — 本地托管更适合本站部署方式与访问环境。

### P2

- [ ] **P2-1 Gulp 构建管道（不采纳）**
- [ ] **P2-2 SCSS 模块化重构（暂缓）**
- [x] **P2-3 HTML 压缩（compress.html）**
  - 实现：评估后改用 `_plugins/html_minify.rb`（保护 `script/style/pre/textarea/xmp`，删除普通注释、折叠标签间纯空白）；`_config.yml` 增加 `html_minify: true`，`HTML_MINIFY_DEBUG=1` 可查看统计。
  - 验收：HTML 体积下降，页面渲染与交互无异常。
- [x] **P2-4 Lighthouse CI** — 本地已跑关键页 Lighthouse 并记录分数与瓶颈；不接入 Actions（需 CI 内自起服务与 Chrome，耗时且易波动）。
- [x] **P2-5 资源预加载（preload/preconnect）**
  - 实现：预加载 Lato Regular 子集字体（带 `crossorigin`，首页/更新日志除外），预连接图片/头像域名。
  - 验收：构建产物 `<head>` 中链接正确；浏览器控制台无预加载警告；字体与图片请求正常。

### P3

- [ ] **P3-1 Liquid 模板重构（不实施）**
- [ ] **P3-2 迁移 Eleventy + Vite（不实施）**

## 验收记录

### P0-1 图片懒加载
- 新增 `_plugins/image_lazy.rb`，在 `pages` / `documents` 的 `post_render` 阶段处理 `<img>`（跳过 `<script>/<style>/<pre>`、空 `src` 的 `lb-img` 占位，已有 `loading` 的只补 `decoding="async"`）。
- `_includes/pic.html` 与 `_layouts/about.html` 的 logo/侧栏按钮显式 `loading="eager" decoding="async"`；同时修正 about 页 `logo-small.jpg` 不存在的 src，并去掉 `_layouts/post.html` 中与 `default` 重复的 lightbox include。
- 重新构建：273 个 HTML、682 个 `<img>`；其中 355 个 `loading="lazy" decoding="async"`、60 个 `eager`（搜索页/关于页 logo）、267 个空 `src` 占位（`lb-img`），0 个遗漏；每页 `#lb-img` 仅 1 个（此前 83 页重复）。
- Headless Chromium 验证：`/search` 与 `/about/` 的 logo `complete && naturalWidth > 0`；长文页 25 张正文图全部为 `lazy/async`，滚动后正常加载无破图；点击正文图片成功打开 lightbox（`1 / 25`）且 ESC 关闭；控制台 0 异常。

### P0-2 Bootstrap / CSS 按需裁剪
- 新增 `_plugins/css_prune.rb`：`post_write` 阶段遍历输出 CSS，用自实现的选择器解析器递归进入 `@media/@supports` 等，移除未使用的 `.class` / `#id` 选择器（跳过 `:not/:is/:where/:has` 内类名），保留 `@font-face`、`@keyframes`、标签/属性/伪类选择器；构建时扫描全站 273 个 HTML、内联脚本及站点 JS，并内置 Swiper/Bootstrap/目录等运行期状态白名单。仅修改 `_site`/输出目录中的 CSS，不改源码。
- `CSS_PURGE_DEBUG=1 bundle exec jekyll build` 统计：36 个 CSS 合计 1,413,886 → 454,785 B；`bootstrap.css` 173,273 → 57,936；`footer.css` 251,038 → 12,923（源文件末尾多余 `}` 容错跳过）；`style.css` 173,571 → 114,242；`card.css` 58,228 → 7,081；`cate-document.css` 74,732 → 57,416；`swiper-bundle.min.css` 18,454 → 18,328；输出 CSS 花括号配平。
- 回归：对 15 个关键页面在明/暗两种配色下与裁剪前基线逐元素比对 computed style，除站点端口 host 差异与首屏动画瞬时 opacity/transform 采样差外 0 差异；Headless Chromium 交互验证首页 card-theater Swiper（3D/perspective、圆点切换、中英模式）、changelog Swiper、博客文章折叠/标签筛选/标签展开、文档页 TOC h2/h3 样式/侧栏分组折叠/主题切换、搜索框下拉、lightbox 均正常，控制台 0 异常。

### P0-3 JS defer/async 化
- `_includes/head.html` 中 `jquery.min.js`、`bootstrap.min.js`、MathJax 改 `defer`，保留 `pace.min.js` defer，移除未使用的 `jquery_lazyload`、`jquery.sticky`；`default-add-func.html`、`sentrybar.html`、`common.html`、`about.html`、`document.html`、`card-theater.html`、`changelog-timeline.html`、`search.html`、`time.html` 的外链脚本全部 `defer`。
- `_layouts/top.html`、`_primaryindex/top.html`、`_layouts/about-default.html`、`_primaryindex/search.html`、`_primaryindex/time.html` 以及 card-theater/changelog 内联初始化包入 `DOMContentLoaded`；未依赖第三方库的内联脚本（导航、文档侧栏、lightbox、复制按钮等）保持立即执行。
- 重新构建：273 个 HTML 页面中 0 个阻塞型 `<script src>`，无 `jquery.lazyload`/`jquery.sticky` 引用；扫描所有页面内联脚本确认使用 `$`/jQuery/Swiper/FlipClock 的脚本均已延迟或为 CTF 页局部 `$` 别名。
- Headless Chromium 验证：首页 card-theater（14 圆点/激活 slide）、changelog（7 圆点/时间线 8 节点）、搜索页（输入 `Jekyll` 出 10 条结果、下拉展开、方向键选中、中英切换、`?keyword=Jekyll` 自动回填并展开）、`/time` FlipClock（时/分/秒）、文档页 cate-document（20 分组/26 条 TOC/折叠）、关于页侧栏折叠与链接图标装饰、代码复制按钮（`usage` 136 个 `<pre>` 均注入）、Bootstrap tooltip 插件、lightbox 打开/ESC 关闭、MathJax 页面加载均正常，无 `$` 未定义等脚本异常；MathJax 页面原有 `fontdata.js` 404 经基线对照为历史缺失，与本次改动无关。

### P0-4 本地栅格图 WebP 化
- 本地 PNG/JPG 实际 29 个（413 KB，多数为 logo/404 背景）；用 Pillow 为 22 个站内引用 PNG（`logo-small`、`expand-icon`、`missing` 的明暗与 1x–4x 变体）生成无损 WebP，共 282,190 → 104,848 B（-62.8%），原 PNG 保留。
- `_includes/pic.html` 修正 `logo-small.jpg` 失效 fallback 为 `.png`，为明/暗主题各输出 `type="image/webp"` `<source>` + PNG `<source>`/`<img>` fallback；`_layouts/about.html` 侧栏切换按钮改为 `<picture>`（WebP srcset + PNG img fallback）。
- 新增 `_plugins/webp_picture.rb`：对渲染后 HTML 中未被 `<picture>` 包裹的站内 PNG/JPG `<img>`，若存在同名 `.webp` 则自动包裹为 `<picture><source type="image/webp">`，保留原 `<img>` 全部属性并支持 `srcset` 描述符/`sizes`，跳过 `<script>/<style>/<pre>` 与空 `src`。临时新增含 Markdown 图片和 raw `<img srcset>` 的文章构建验证后已删除并重新构建。
- `assets/css/style.scss` 的 404 `.not-found-bg` 增加 `image-set(... type("image/webp"))` 声明，保留上方 PNG/`-webkit-image-set` 回退；`logo-share.png`、`favicon.png` 保持原格式。
- 清理 `_posts/blog/2020-01-08-me-and-myGirlfriend-walkthrough.md` 中指向不存在文件 `post-pic/post-gf-bp.png` 的破图引用；重新构建后全站 HTML/CSS 本地图片引用 0 缺失。
- Headless Chromium 验证：搜索页明/暗主题 `currentSrc` 分别为 `logo-small.webp` / `logo-small-dark.webp`，`naturalWidth=64` 正常解码；关于页侧栏按钮 `currentSrc=logo-small.webp`，图片/按钮尺寸 22×17 / 32×32 与基线一致且折叠交互正常；404 页明/暗主题分别请求 `missing.webp` / `missing-dark.webp`；测试期间本地图片无 404、控制台无异常。

### P1-1 字体 `font-display: swap`
- `assets/css/_Lato.scss` 的 Bold/Italic/Regular 三个 `@font-face` 增加 `font-display: swap`；`assets/css/bootstrap.css` 的文本字体 `"Ubuntu"` 增加 `font-display: swap`，图标字体 `"Glyphicons Halflings"` 增加 `font-display: block`；`assets/css/footer.css` 图标字体 `cloudflare-icons` 增加 `font-display: block`（Font Awesome 各字体原本已为 `block`）。
- 重新构建后核对输出 CSS：`style.css` 3 个 Lato 字体均为 `swap`，`bootstrap.css` 中 Ubuntu=`swap` / Glyphicons=`block`，`footer.css` 中 cloudflare-icons=`block`。
- Headless Chromium 访问首页、`/usage/`、`/about/`、`/blog/`、`/search.html`：Lato 三个字重按需加载并 `loaded`，`document.fonts.check('16px Lato')` 为 true；阻断全部 `Lato-*` 字体请求后，使用 Lato 的 95 个可见文本元素仍以回退字体正常排版（首个标题尺寸 860×42），字体状态为 `error` 但页面文本、布局与交互不受阻塞，控制台无异常。

### P1-2 Lato 字体子集化
- 使用 `python -m fontTools.subset`（`pyftsubset` 等价入口）与 woff2 输出生成 `assets/fonts/Lato-{Regular,Bold,Italic}-subset.woff2`，字符范围覆盖 Basic Latin、Latin-1 Supplement、Latin Extended-A、站点用到的 `ǎ`/`Σ`、General Punctuation、上下标、货币、Letterlike、箭头、数学运算符、Misc Technical、Enclosed Alphanumerics、Box Drawing/Block/Geometric Shapes、Misc Symbols、Dingbats、Misc Symbols and Arrows、拉丁连字；保留 `kern/liga/clig/calt/ccmp/locl/mark/mkmk` 布局特性并去 hinting。
- 子集体积：Regular 182,708 → 36,196 B（19.8%）、Bold 184,912 → 36,092 B（19.5%）、Italic 195,704 → 37,744 B（19.3%），合计 563,324 → 110,032 B（-80.5%）；fontTools 校验原 Lato 在构建产物中用到的 43 个非 ASCII 字形在三个子集中均未丢失。原 `.eot/.woff/.woff2/.ttf` 文件保留。
- `assets/css/_Lato.scss` 三个 `@font-face` 改为仅引用对应 `-subset.woff2`（保留 `font-display: swap`）；重新构建确认输出 `style.css` 只含子集引用、不存在旧 Lato 文件名引用。
- Headless Chromium 验证：`/usage/` 实际请求三个 `Lato-*-subset.woff2` 均 200（`font/woff2`），三个 `FontFace` 均为 `loaded`；注入包含大小写拉丁、数字、ASCII 标点、货币、箭头、数学符号、圈号、方块、重音字符及中日文的测试节点，Latin/符号由自定义字体 Lato 渲染（93 个字形），中文回退到 `Source Han Sans SC`（7 个字形），纯拉丁文本与框线字符仅使用 Lato；与裁剪/子集化前基线 `/about/` 对比 66 个 Lato 文本元素的宽高和字重，66/66 完全一致，控制台 0 异常、0 失败请求。

### P2-3 HTML 压缩
- 未直接启用 `_layouts/compress.html`：其 `endings` 步骤会删除 `</div>` 等结束标签，`comments` 步骤会删除脚本内注释，而本站 321 个内联脚本含 `</div>` 之类字符串、207 个含 `<!--`，且空白折叠不保护 `<script>/<style>`，会破坏 JS 字符串与样式内容。
- 新增 `_plugins/html_minify.rb`（`post_write`，`_config.yml` 中 `html_minify: true` 启用）：`<script>/<style>/<pre>/<textarea>/<xmp>` 整块原样保留；删除普通 HTML 注释、保留条件注释；标签间纯空白文本节点折叠为单个空格，相邻标签任一为块级元素则完全删除；混合文本、属性值、doctype 不改动。按字节（ASCII 分隔符）处理，273 页压缩耗时 <1s，完整构建约 20s。
- `HTML_MINIFY_DEBUG=1 bundle exec jekyll build`：273 个 HTML 文件 18,959,422 → 15,484,465 B（81.67%，-18.3%），输出目录 HTML 总量同步下降。
- 回归：`/tmp/opencode/site-before-minify`（压缩前快照，端口 4323）与压缩后（4321）在明/暗主题下逐元素 computed style 对比 15 个关键页面，除服务器端口 host 与首屏动画瞬时 opacity/transform 采样差外 0 差异；全部 273 页逐页比较 `document.body.innerText` 与 `scrollWidth/scrollHeight`，唯一差异 `/daily/` 经单独复核为 meta refresh 跳转时序，等待后两边均跳转 `/newest/` 且文本、高度一致；4095 个 `<script>/<style>/<pre>` 原始块逐一核对无内容变化（`newest` 的看似差异为被删注释内含 `<style>` 字样导致的正则错位）；Headless Chromium 交互验证首页/更新日志 Swiper、搜索下拉与键盘/语言切换/`?keyword=`、FlipClock、文档侧栏与目录、关于页侧栏、代码复制按钮、lightbox 打开/ESC 均正常，除既有 MathJax `fontdata.js` 404 外无异常。

### P2-5 资源预加载
- `_includes/head.html` 增加 `<link rel="preload" ... as="font" type="font/woff2" crossorigin>` 预加载 `Lato-Regular-subset.woff2`（`crossorigin` 与字体请求的 CORS 模式一致，避免二次下载）；首页（`card-theater`）与更新日志（`changelog-timeline`）实测不使用 Lato 字体，通过 `{% unless %}` 跳过，避免无效预加载。
- 增加 `preconnect` + `dns-prefetch`：`https://image.isisy.com`（正文外链图片）与 `https://avatars.githubusercontent.com`（头像）。
- 重新构建：270 个页面含字体 preload，首页/更新日志为 0；`<head>` 中 preconnect/dns-prefetch 正确输出。
- Headless Chromium 验证：`/usage/`、`/search.html` 中 `Lato-Regular-subset.woff2` 仅 1 次请求且 `initiatorType=link`（预加载命中，36,496 B），Bold/Italic 仍按需加载；首页无任何 Lato 请求；三个页面控制台均无预加载未使用警告与异常。
