---
layout: post
title: 设计基线 / Sentinel Design Baseline
toc: true
categories: [design, wiki]
author: Bin4xin
date: 2026-12-15
wrench: 2026-12-15
permalink: /sentinel-design/
---

> 哨兵博客的视觉基线：主色、四套大字报撞色、海报卡结构、时间线、诗句背景墙、通知组、导航与图标规则。新做页面或组件之前先看这里，再动手。

## 零、三条原则

1. 所有配色从站点主色 `#82318E` 出发，不引入第二个主色。
2. 卡片统一用「色带 + 粗描边 + 硬阴影」的大字报语言，不混用圆角玻璃卡做容器。
3. 任何新组件都要同时给出亮色和暗色两版，不能只写一套。

---

## 一、基础令牌

{: .table}
| 令牌 | 亮色 | 暗色 | 用途 |
|---|---|---|---|
| `--color-primary` | `#82318E` | `#C353D3` | 主色：徽标、强调、描边与阴影 |
| `--color-bg` | `#ffffff` | `#222` | 页面底色 |
| `--color-text` | `#384452` | `#ddd` | 正文 |
| `--color-link` | `#088acb` | `#6793cf` | 链接 |

定义在 `assets/css/style.scss` 的 `:root`；暗色版分别写在 `@media (prefers-color-scheme: dark)`、`body.theme-dark`、`body.theme-light` 三处。

字体：正文是 `Lato` + CJK 回退栈（`Hiragino Sans GB` / `Source Han Sans SC` / `Noto Sans CJK SC` / `微软雅黑`）；等宽用 `JetBrains Mono`（部分老组件还在用 `DM Mono` / `Fira Mono`）。

---

## 二、四套大字报撞色（data-palette）

{: .table}
| 配色 | `--c-band` 顶带 | `--c-body` 底色 | `--c-edge` 描边 | `--c-shadow` 阴影 | `--c-hot-bg` / `--c-hot-fg` |
|---|---|---|---|---|---|
| `gold` 紫 × 明黄 | `#82318E` | `#FFD400` | `#1e0a22` | `#82318E` | `#82318E` / `#FFD400` |
| `paper` 紫 × 米白（默认） | `#82318E` | `#F7F0E4` | `#24102a` | `#82318E` | `#82318E` / `#fff8ec` |
| `white` 紫 × 白 | `#82318E` | `#ffffff` | `#82318E` | `#24102a` | `#82318E` / `#ffffff` |
| `royal` 紫底 × 黄条 | `#FFD400` | `#82318E` | `#2a0b2e` | `#2a0b2e` | `#FFD400` / `#2a0b2e` |

暗色版的 `--c-band` / `--c-body`：`gold` → `#C353D3` / `#17091c`，`paper` → `#C353D3` / `#150a19`，`white` → `#82318E` / `#140917`，`royal` → `#C353D3` / `#3a1245`。

令牌含义（三页共用同一套命名）：

- 文字：`--c-fg` 正文 / `--c-title` 大标题 / `--c-muted` 次要文字
- 分隔与悬停：`--c-hair` 分隔线 / `--c-hover` 行悬停底色 / `--c-accent` 行悬停标题色
- 反色：`--c-hot-bg` · `--c-hot-fg` 徽标与按钮的反色对
- 卡片：`--c-band` 顶部色条 / `--c-body` 卡片底色 / `--c-edge` 粗描边 / `--c-shadow` 偏移硬阴影 / `--c-stripe` 斜纹
- 诗句墙：`--c-poem` 主层 / `--c-poem-echo` 回声层 / `--c-poem-o` 浓度

挂载方式：写在页面容器的 `data-palette` 上（`.bl-wrap` / `.cat-wrap` / `.newest-wrap`），自定义属性可继承，抬头、分组标签、卡片共用同一套变量。

---

## 三、海报卡（poster card）

参照实现：侧栏的 `.categories-help-card` 与通知组 `.ntc-group`。

- 顶部 10px 色带（`--c-band`），其余是 `--c-body`
- 3px 描边（`--c-edge`）+ 6px 偏移硬阴影（`--c-shadow`）+ 圆角 2px（接近直角）
- 按钮 / 链接：透明底 + 2px 描边方框 + `--c-fg` 文字，悬停反色成 `--c-hot-bg` / `--c-hot-fg`
- 徽标：32px 紫圆（`#82318E`，暗色 `#C353D3`）+ FA 图标，下方用 `data-cap` 挂一行小字

最短实现（前提：所在容器已经挂了 `--c-*` 令牌）：

```css
.poster-card {
    padding: 22px 18px 18px;
    background: linear-gradient(180deg, var(--c-band) 0 10px, var(--c-body) 10px 100%);
    border: 3px solid var(--c-edge);
    border-radius: 2px;
    box-shadow: 6px 6px 0 var(--c-shadow);
}
```

---

## 四、时间线

- 复用 `assets/css/_structure.scss` 里的 `.categories-timeline` / `.tl-item` / `.tl-badge` / `.tl-body` / `.tl-card`，`/categories/` 与 `/newest/` 共用
- 徽标靠图标 + `data-cap` 区分类型：研究 `fas fa-flask`、博客 `fas fa-pen-nib`、日常 `fas fa-calendar-alt`（`data-cap` 写年份）
- 竖线是 `.tl-item:not(:last-child)::after`，2px，`#d0d7de`（暗色 `#30363d`）

---

## 五、诗句背景墙

- 三层叠放：主层 `--c-poem`（浓度 `--c-poem-o × 1.3`）、`ghost1` 描边层（`-webkit-text-stroke: 1.5px`，浓度 × 2.6）、`ghost2` 回声层（`--c-poem-echo`，浓度 × 1.04）
- 竖排 `writing-mode: vertical-rl`，字体 `STFangsong` / `STKaiti` / `KaiTi` / `Songti SC`
- 用 `mask-image` 做 45° 渐隐，整层 `pointer-events: none`，不拦截点击

---

## 六、通知组与侧栏

- `_includes/search-provider/notice.html` 把 `_data/notes.yml` 的整组通知包成一张海报卡（`.ntc-group`），固定用 royal（`--ntc-g-band` / `--ntc-g-body` / `--ntc-g-edge` / `--ntc-g-shadow`），不跟随页面的 `data-palette`
- 内部每条仍是玻璃卡 `.ntc-card`（`--ntc-*` 令牌：亮色 `rgba(255,255,255,.65)`，暗色 `rgba(22,27,34,.65)`），逐条可关
- 侧栏 `.bl-side` / `.categories-sidebar` 挂了同一套 royal 令牌，所以「帮助我们完善」和通知组颜色一致
- 新增一条通知只需要在 `_data/notes.yml` 里加一项：`note_node`（同时是元素 id）、`display_note`、`display_link`、`svg_link`、`display_bg_link`（可留空）、`btn_text`（可留空，默认「查看详情」）

---

## 七、导航与锚点

- `.sentinel-nav`：`position: sticky; top: 0; z-index: 900`，高度 53px
- 锚点让开导航：`html:not(:has(.doc-wrapper)) { scroll-padding-top: 64px }`
- 文档页的导航嵌在 `.doc-breadcrumb` 里，`_includes/nav.html` 只在 `page.url contains '/document/'` 时保留 `div[role="navigation"]` 包裹层（`cate-document.css` 有规则依赖它）；其它页面 `<nav>` 直接挂在 `<body>` 下才能吸顶

---

## 八、暗色

- 两套开关：系统 `prefers-color-scheme`，以及右下角手动开关（`_includes/common-index/prefers-color-scheme.html`，写 `html[data-theme]`，localStorage 键 `prefers-color-scheme`）
- 新组件至少写两处：`@media (prefers-color-scheme: dark) { :root:not([data-theme="light"]) … }` 和 `[data-theme="dark"] …`（`--ntc-*`、`.ntc-group`、侧栏令牌都是这个写法）
- 已知缺口：`/blog/`、`/categories/`、`/newest/` 的四套配色只写了 `prefers-color-scheme`，手动开关在这三页的海报卡上不生效

---

## 九、图标（Font Awesome 6.7.2）

- 引入：`_includes/head.html` 里的 `all.min.css`（solid + regular + brands）与 `v4-shims.min.css`（兼容 v4 旧名），字体在 `assets/webfonts/`
- 规则 1 · 品牌图标写 `fab fa-<FA6 名称>`：`fab` 提供 brands 字族，FA6 core 里品牌图标是普通类名（`.fa-youtube`、`.fa-github`）
- 规则 2 · v4 旧名必须带 `fa` 基类：shims 的选择器是 `.fa.<旧名>`（例如 `.fa.fa-youtube-play`）。写成 `fab fa-youtube-play` 时 `--fa` 取不到值，`content: var(--fa)` 失效，图标不显示
- 规则 3 · 图标元素统一用 `<i>`；自定义图标（如 `bilibili_icon.css` 的 `ico-*`，icomoon 字体）不要和 `fa` / `fab` 混用

---

## 十、站点全局覆盖点

新做海报卡时，下面两条全局样式会漏进来，需要在卡片作用域里覆盖掉：

- `h2 { border-bottom: 1px solid #d0d7de }`（`assets/css/_structure.scss`、`assets/css/card.css`）
- `summary:after { content: url("/assets/img/svg/chevron-down.svg") }`（`assets/css/bootstrap.css`）

---

## 十一、页面默认配色一览

{: .table}
| 位置 | 容器 | 默认配色 |
|---|---|---|
| `/blog/` | `.bl-wrap` | `paper` |
| `/categories/` | `.cat-wrap` | `paper` |
| `/newest/` | `.newest-wrap` | `gold` |
| 侧栏（通知组 + 帮助卡） | `.ntc-group` / `.bl-side` / `.categories-sidebar` | `royal`（固定） |
