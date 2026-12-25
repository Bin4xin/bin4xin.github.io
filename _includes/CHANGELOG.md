<div align="center">

### 📜 构建历程 · Changelog

<sub>哨兵博客 (bin4xin.github.io) 完整构建与维护记录 · 2020 – 2026</sub>

<br>

![sentrylab build sync and reload.](https://github.com/Bin4xin/bin4xin.github.io/workflows/sentrylab%20build%20sync%20and%20reload./badge.svg)

</div>

---

#### 2026

| 日期 | 变更内容 | 备注 |
|:---|:---|:---|
| 2026/12/24 | WEB 版本更新到 4.1.1 | [_config.yml](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_config.yml#L9) |
| 2026/12/24 | feat: 首页重构为全屏视频门户；文案、统计、入口和视频源由 _data/home.yml 驱动；导航复用 nav.html；原项目展示页迁至 /projects/ | [_data/home.yml](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_data/home.yml) |
| 2026/12/24 | feat: 新增 banner-1 / banner-2 WebM 视频源；首页按序播放两段视频 | [index.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/index.html) |
| 2026/12/24 | perf: 为首页 readme-banner2 海报生成 WebP 版本，图片由 8.4 MB PNG 缩减至约 952 KB | [readme-banner2.webp](https://github.com/Bin4xin/bin4xin.github.io/blob/main/assets/img/readme-banner2.webp) |
| 2026/12/22 | fix: 修复白天模式下导航汉堡按钮不可见：补齐 prefers-color-scheme: light 下的图标、边框与 hover 配色 | [style.scss](https://github.com/Bin4xin/bin4xin.github.io/blob/main/assets/css/style.scss) |
| 2026/12/22 | feat: About 侧边栏折叠按钮改为 Apple 风格毛玻璃边缘把手；移动端新增文章目录底部抽屉，移除旧 sidebar-toggle-btn | [about.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_layouts/about.html) |
| 2026/12/22 | fix: Document 侧边栏折叠把手与 About 统一（毛玻璃胶囊 + chevron + aria 状态），目录滚动时把手保持固定 | [doc-nav.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/common-index/doc-nav.html) |
| 2026/12/22 | fix: 页脚站点版本改为实心紫色胶囊并随明暗主题切换（白天深紫 / 夜间亮紫），图标与文字同色 | [footer.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/footer.html) |
| 2026/12/22 | WEB 版本更新到 4.0.1 | [_config.yml](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_config.yml#L9) |
| 2026/12/16 | 🎉🎉 WEB大版本更新到4.0.0 🎉🎉 | [_config.yml](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_config.yml#L9) |
| 2026/12/16 | feat: /search 热门搜索改为卡片：图标 + 标签名 + 文章数，删除「热门搜索」字样；桌面 4 列 / 移动 2 列，搜索时自动收起 | [search.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_primaryindex/search.html) |
| 2026/12/16 | feat: /search 版式重排：内容组在导航与底栏之间居中、卡片与搜索框同宽、页脚改为底栏（语言切换 + 链接） | [style.scss](https://github.com/Bin4xin/bin4xin.github.io/blob/main/assets/css/style.scss) |
| 2026/12/16 | fix: 修复全文检索失效：search.json 的 base64 正文解码后再参与匹配；按 标题 > 标签 > 分类 > 链接 > 正文 排序，只显示前 20 条 | [search.json](https://github.com/Bin4xin/bin4xin.github.io/blob/main/search.json) |
| 2026/12/16 | feat: 搜索结果新增命中字段徽标（标签 / 分类 / 正文 / 链接 / 日期），无结果时给出热门标签建议 | [search.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_primaryindex/search.html) |
| 2026/12/16 | feat: 搜索框新增 ⌘K / Ctrl+K 聚焦；ESC 收起后点击输入框可重新展开；/search?keyword= 旧链接直接展开结果 | [oh-sentry.js](https://github.com/Bin4xin/bin4xin.github.io/blob/main/assets/js/oh-sentry.js) |
| 2026/12/16 | feat: /blog/ 视图切换与 /search 语言切换改为图标按钮（保留 title / aria-label / aria-pressed） | [blog/index.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/blog/index.html) |
| 2026/12/16 | chore: 删除搜索页配色预览面板与 5 套预览配色（CSS 341 行 + JS 73 行），保留默认配色 | [style.scss](https://github.com/Bin4xin/bin4xin.github.io/blob/main/assets/css/style.scss) |
| 2026/12/16 | chore: 标签规范化（vulnhub → Vulnhub、python → Python、FRIDA → Frida）；修复 daily 文章图片 | [_posts](https://github.com/Bin4xin/bin4xin.github.io/tree/main/_posts) |
| 2026/12/15 | feat: 新增站点设计基线页：主色 #82318E、四套大字报撞色、海报卡 / 时间线 / 诗句墙 / 图标规范 | [sentinel-design.md](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_primaryindex/sentinel-design.md) |
| 2026/12/15 | 通知组新增「Sentinel Design」卡片指向设计基线页；修正 svg_link / display_bg_link 缺省时渲染空 img 的问题 | [notes.yml](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_data/notes.yml) |
| 2026/12/15 | dual-player 视频源切换条重做：链接改为 button、主色描边、当前源 is-active 高亮并支持键盘操作；修复 fab fa-youtube-play 图标不显示 | [dual-player.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/extensions/dual-player.html) |
| 2026/12/15 | 通知组整组改为 royal 海报卡（色带 + 3px 描边 + 硬阴影），内部保留玻璃卡并可逐条关闭 | [notice.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/search-provider/notice.html) |
| 2026/12/15 | 侧栏（.bl-side / .categories-sidebar）切换为 royal 配色；暗色模式下通知按钮由绿改金 #FFD400 | [style.scss](https://github.com/Bin4xin/bin4xin.github.io/blob/main/assets/css/style.scss) |
| 2026/12/15 | feat: /blog/ 重写为单页索引：列表 / 卡片双视图、按年分组（超 8 篇默认折叠）、标签前 16 个 + 展开全部，默认 paper 配色 | [blog/index.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/blog/index.html) |
| 2026/12/15 | 旧分页地址 /blog/page/N/ 统一跳回 /blog/；删除 paginator-blog.html 与 .blog-card 样式（214 行） | [404.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_primaryindex/404.html) |
| 2026/12/15 | changelog 新增 strike 字段：已作废的变更用删除线显示且不再渲染链接 | [changelog-timeline.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_layouts/changelog-timeline.html) |
| 2026/12/15 | feat: /categories/ 改用时间线布局 + 大字报撞色 + 诗句背景墙，分类按 upcase 归并去重 | [categories.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_primaryindex/categories.html) |
| 2026/12/15 | feat: /newest/ 改用时间线布局 + gold 配色 + 诗句背景墙，日常（daily）并入该页 | [newest.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_primaryindex/newest.html) |
| 2026/12/15 | /daily/ 改为跳转桩（sitemap: false）；导航与首页入口合并到 /newest/#daily | [daily.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_primaryindex/daily.html) |
| 2026/12/15 | 修复导航吸顶失效：非文档页去掉 div[role=navigation] 包裹层，并新增 scroll-padding-top: 64px 让锚点避开导航 | [nav.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/nav.html) |
| 2026/12/15 | Font Awesome 升级到 6.7.2（all.min.css + v4-shims.min.css），清理重复引入，品牌图标统一 fab 前缀 | [head.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/head.html) |
| 2026/12/15 | copy.js 移动端逻辑增加 #post-content 空值保护，避免在 /newest/、/categories/ 抛错 | [copy.js](https://github.com/Bin4xin/bin4xin.github.io/blob/main/assets/js/copy.js) |
| 2026/09/09 | feat: 新增代码高亮组件，代码预览区域显示高亮/新增/删除，优化文档布局和样式 | [_includes/components/code-line-highlight.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/components/code-line-highlight.html) |
| 2026/09/04 | feat: 更新 DDoS 和数据泄露文档状态为稳定，工作文档版本至 3.0；新增 repo-sources-*.yml 配置； | [repo-sources-*.yml](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_data/repo-sources.yml) |
| 2026/08/26 | 🎉🎉 WEB大版本更新到3.2.0 🎉🎉 | [_config.yml](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_config.yml#L9) |
| 2026/08/26 | 新增通用下载链接引用页面和验证配置，优化文档导航和样式 | [_includes/components/download-panel.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/components/download-panel.html) |
| 2026/08/26 | 修复了一些`_document`布局下在4k显示下的bug | [cate-document.js](https://github.com/Bin4xin/bin4xin.github.io/blob/main/assets/js/cate-document.js) |
| 2026/08/23 | include里的prefers-color-scheme.html终于派上用场了，并且更新了文档作者和版本信息，统一为sentryCyberSec和2.0 | [prefers-color-scheme.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/common-index/prefers-color-scheme.html) |
| 2026/08/21 | 新增响应手册文档系统，含侧边栏导航、TOC目录、明暗主题切换、图片预览放大 | [_document](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_document/) |
| 2026/08/20 | 图片预览功能bug修复 | [function collectImages()](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/components/lightbox.html#L37-L71) |
| 2026/08/20 | 新增图片预览放大功能，支持多图浏览、缩放、拖拽、键盘/触屏操作 | [components/lightbox.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/components/lightbox.html) |
| 2026/08/17 | 新增更新日志页面和相关组件；优化搜索功能 | [changelog-timeline.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_layouts/changelog-timeline.html) |
| 2026/08/17 | 同上 | [_data/changelog.yml](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_data/changelog.yml) |
| 2026/08/15 | 添加 DevSecOps 文章参考文献列表；优化样式结构与搜索结果展示 | [DevSecOps](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_posts/about/DevSecOps/2026-07-30-Introduction-to-DevSecOps-Security-Toolchain-Solutions.md) |
| 2026/08/14 | 更新多个页面；新增 wrench-inject 组件；优化反馈链接 | [wrench-inject](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/wrench-inject.html) |
| 2026/08/12 | 更新配置文件版本；优化代码块样式；添加 Burp Suite 安装教程 | [Burp Suite for Catalina](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_posts/blog/2026-08-08-Burp-Suite-macOS-Catalina-install-setup-walkthrough.md) |
| 2026/08/07 | 更新页脚样式和内容；新增链接；更新 Font Awesome 资产 | [footer.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/footer.html) |
| 2026/08/06 | 新增 card theater 布局用于项目展示；移除 sentinel bar | [card-theater.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_layouts/card-theater.html) |
| 2026/07/31 | 更新 permalink 结构；清理 HTML；新增首页布局 | [index.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_layouts/card-theater.html) |
| 2026/07/29 | 侧边栏、导航栏与博客布局全面重构；MiniToc 样式重设计；新增「复制为 Markdown」按钮组 | [style.scss](https://github.com/Bin4xin/bin4xin.github.io/blob/main/assets/css/style.scss) |
| 2026/07/29 | TOC 侧边栏 GitHub MiniToc 样式重设计 | [article-index.html#L34](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/article-index.html#L34) |
| 2026/07/29 | 新增同研究分类文章导航（「X 篇中的第 Y 篇」） | — |
| 2026/07/29 | 侧边栏折叠按钮跟随 border-right 贴合；保留折叠后 1px 分割线 | — |
| 2026/07/29 | ~~博客列表 paginator-blog.html 重构为 .blog-card 卡片布局~~ | — |
| 2026/07/29 | 修复 blog-card-footer 中 ymh-* 样式在白色背景下的兼容性 | — |
| 2026/07/29 | About 页面侧边栏滚动条修复；折叠按钮始终保持可点击 | — |
| 2026/07/29 | 侧边栏、导航栏与博客布局重构及 Bug 修复 | — |
| 2026/07/24 | 重构 Shiro 文档结构；新增通用 include 和 TOC | — |
| 2026/07/22 | README 现代化设计重写；完善项目信息 | [README](https://github.com/Bin4xin/bin4xin.github.io/blob/main/README.md) |
| 2026/07/16 | 新增 Poseidon3 漏洞报告（未授权访问/信息泄露/用户名枚举） | — |
| 2026/07/16 | 删除多个草稿文件，清理项目文档 | — |
| 2026/04/04 | 优化 About 分类展示与默认提示信息 | [categories.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_primaryindex/categories.html) |
| 2026/04/03 | 新增 scripts/css-optimize.js 及 Action 自动化 CSS 优化 | [css-optimize.js](https://github.com/Bin4xin/bin4xin.github.io/blob/main/scripts/css-optimize.js) |
| 2026/04/03 | 同上 | [jekyll-optimization.md](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/jekyll-optimization.md) |
| 2026/03/29 | 修复部分文章空值显示问题；移动 CSS 样式至外部文件 | — |
| 2026/03/28 | 重构 Research 分类导航；新增 aside 折叠按钮；新增 base64 编解码搜索功能 | — |
| 2026/03/28 | 新增反馈卡片组件 card-feedback.html | [card-feedback.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_includes/card/card-feedback.html) |
| 2026/03/26 | 新增通用 warning banner（CVE/漏洞提醒）；新增 info/warn/error 通用提示组件 | — |
| 2026/03/26 | 新增 Claude Code 漏洞/CVE 绕过文章分类 | — |
| 2026/03/20 | 删除 GA 计数器（API 已弃用）；修复计数器显示 Bug | — |
| 2026/03/06 | 域名硬编码改为 $domain 变量引用 | — |
| 2026/02/05 | 更新 README 格式；移除 CN 镜像链接；移除 CNAME | — |
| 2026/02/05 | 更新配置文件 URL；修订 steghide 编译说明文章 | — |
| 2026/01/26 | 新增微信小程序逆向系列文章（入门/进阶/专家篇） | — |
| 2026/01/25 | 更新 CNAME 指向 blog.memolist.me | — |

#### 2025

| 日期 | 变更内容 | 备注 |
|:---|:---|:---|
| 2025/10/17 | 更新 Job 配置 JSON payload URL | — |
| 2025/09/11 | 新增 4 篇 Android 逆向技术博客文章 | — |
| 2025/09/11 | 新增 5 篇 Android 安全测试自动化博客文章 | — |
| 2025/07/19 | 重构站点导航 & 更新分页功能 | — |
| 2025/03/30 | 新增文章（季度考核相关） | — |
| 2025/02/19 | Workflow 文件更新至 cache@v4 | — |
| 2025/02/18 | 新增 get-start 英文版本 & 中文翻译 | [get-start.md](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_posts/about/2025-02-01-get-start.md) |
| 2025/02/17 | 更新 About 布局代码 | — |
| 2025/01/31 | 修复 deploy.yml / harmony.yml rubygems 缓存 & bundle config set | — |
| 2025/01/20 | 修复 deploy.yml / harmony.yml rubygems 加载 & 依赖安装 | — |

#### 2024

| 日期 | 变更内容 | 备注 |
|:---|:---|:---|
| 2024/12/07 | Research 侧边栏新增展开图标 | — |
| 2024/09/08 | Daily 分类文章 poster 功能调试 | — |
| 2024/08/05 | 新增百度站点验证 baidu-site-verification | — |
| 2024/08/01 | 新增 JimuReport 漏洞复现文章 | — |
| 2024/07/18 | 新增《升级你的 XZ 版本》文章 | [文章](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_posts/blog/2024-07-18-Upgrade-Your-XZ-Version.md) |
| 2024/04/16 | 新增时间线页面 time.html | — |
| 2024/03/30 | 更新 _config.yml 图片域名；新增 extract_topic_from_filename 脚本 | — |
| 2024/01/30 | 完善 deploy.yml 自动提交工作流 v1.1 | — |
| 2024/01/29 | 发布 snippets.sh v1.0.2；Web 版本升级至 v3.0.1 | — |
| 2024/01/17 | 新增部分博客 og:description meta 标签 | — |
| 2024/01/05 | 新增 Ubuntu Mono 代码字体；修复展示 bug | — |

#### 2023

| 日期 | 变更内容 | 备注 |
|:---|:---|:---|
| 2023/12/06 | 新增 snippets.sh 站点版本检查脚本（多轮迭代） | — |
| 2023/12/04 | 修复代码 bug | — |
| 2023/11/15 | Common/Search 页面 TODO 提交 | — |
| 2023/03/09 | 修改 GAE Version | — |
| 2023/02/24 | 修复路由 bug；新增 OpenliteSpeed 标签文章 | — |

#### 2022

| 日期 | 变更内容 | 备注 |
|:---|:---|:---|
| 2022/12/13 | 新增 OBS 录音文章；编辑 harmony.yml | [文章](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_posts/blog/2022-11-28-Record-Sounds-in-macOS13-by-OBS.md) |
| 2022/12/12 | 新增 bilibili 图标；编辑图片域名 _config.yml | — |
| 2022/11/18 | 新增 Jekyll 访客统计系列文章（Part I & II）；GA 数据本地备份 | [Part I](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_posts/blog/2022-11-18-Jekyll-devOps-how-to-add-vistor-and-times-I.md) |
| 2022/11/15 | 新增 Google Analytics gtag & 数据统计 | — |
| 2022/11/08 | 重构 About 分类路由/展示；新增最新文章按日期排序 | — |
| 2022/11/03 | 新增全省通信和互联网行业职业技能竞赛 WriteUp | [文章](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_posts/blog/2022-11-03-Provincial-Communication-and-Internet-Industry-Vocational-Skills-Competition.md) |
| 2022/10/31 | 完善分类页展示；准备分页功能 | — |
| 2022/10/26 | 新增 newest.html；新增 CVE-2022-40664 研究；修复搜索 keydown/keyup | — |
| 2022/10/21 | 完善搜索功能；新增 search.json 数据源 | — |
| 2022/10/19 | 新增博客 banner；新增 Issue 模板；修复 404 默认图展示 | — |
| 2022/10/12 | 新增代码块 pre/code hover 效果 | — |
| 2022/10/08 | 新增若依漏洞总结文章；修复 404 页面/作者链接/搜索功能 | [文章](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_posts/blog/2022-10-08-ruoyi-vuln-summary.md) |
| 2022/09/25 | About/Daily 布局重构 | — |
| 2022/09/22 | 新增网鼎杯 Web FindIT；更新 copy.js | — |
| 2022/09/17 | 新增 btnloadmore.js 加载更多按钮 | — |
| 2022/09/14 | 更改书签显示为 flex-column；修改 Blog 展示页面 | [blog/index.html](https://github.com/Bin4xin/bin4xin.github.io/blob/main/blog/index.html) |
| 2022/09/10 | 新增《互联网记忆》日志文章 | — |
| 2022/09/07 | 新增网鼎杯 2022 白虎 WriteUp；编辑 Action 文章 | — |
| 2022/07/17 | 修复 .tooltipped:after 暗黑模式显示 | — |
| 2022/07/09 | 修复 Firefox display 定位问题 | [style.scss](https://github.com/Bin4xin/bin4xin.github.io/blob/main/assets/css/style.scss) |
| 2022/07/08 | 新增单窗口按钮关闭对应窗口 | [oh-sentry.js](https://github.com/Bin4xin/bin4xin.github.io/blob/main/assets/js/oh-sentry.js) |
| 2022/07/04 | 远程图片迁移；优化 Index/Post 展示 | — |
| 2022/07/03 | 删除 navbar sticky；优化 blog 展示 | — |
| 2022/06/28 | copy.js 新增 custom_close 功能 | — |
| 2022/06/27 | 优化 sentrybar/footer 数据展示；图片远程 URL 迁移 | — |
| 2022/06/23 | 新增文章搜索功能 | — |
| 2022/06/22 | 新增响应式移动端置顶按钮；修复 pre/code 展示 | — |
| 2022/06/12 | 删除 Gitee Pages | — |
| 2022/06/11 | 新增 Apereo CAS RCE 文章 | [文章](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_posts/about/Apereo-CAS/) |
| 2022/06/06 | 修复 layout h5 & CSS 代码展示 | — |
| 2022/05/27 | 更新 _layouts & JavaScript | — |
| 2022/05/18 | 新增 GitLab CVE-2020-10977 / CVE-2021-22205 文章 | — |
| 2022/05/16 | 新增鱼叉攻击策略文章 | — |
| 2022/05/13 | 修复打印模块 (@media print) | — |
| 2022/05/05 | 新增 GitLab CVE-2020-10977 RCE 文章 | — |
| 2022/04/29 | 新增 GitLab LFR CVE-2020-10977 文章 | — |
| 2022/04/07 | 修复移动端 code/pre 不换行；完善代码引用声明 | — |
| 2022/04/05 | 新增 MongoDB 未授权渗透复现文章 | [文章](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_posts/blog/2022-04-05-mongoDB-unauth-pentest-walkthrough.md) |
| 2022/04/03 | 优化复制板 UX | — |
| 2022/03/16 | 导航栏毛玻璃样式 | — |
| 2022/03/15 | 新增 CVE-2022-22947 文章 | — |
| 2022/03/06 | 发布 v2.1.5；修复订阅功能；修复分类模块 | — |
| 2022/03/03 | 修复标签栏；删除外部 Icon-JS 引用，加快加载速度 | — |
| 2022/02/27 | 添加 _include 引用（页尾/评价） | — |
| 2022/02/26 | 新增目录选中效果 | — |
| 2022/02/24 | 新增 jekyll-roman 插件 | — |
| 2022/02/19 | 新增 Cobalt Strike 分类 | — |
| 2022/02/10 | 修复 _config.yml；由配置文件调取作者头像 | — |
| 2022/02/09 | 完善文章分类展示（v3 → v4） | — |
| 2022/02/04 | 新增 Card CWS Banner Shadow & 暗黑模式 | — |
| 2022/01/24 | 修复标题/内容大小显示；新增 Google 站点验证 | — |
| 2022/01/22 | 新增 BLOG 区内容展示；修复 avatar 404 | — |
| 2022/01/21 | 增加 About 博文 banner 展示；增加代码块拷贝按钮 | [参考](http://qclog.cn/1060) |
| 2022/01/05 | 修复 navbar；新增 navbar logo/title 置顶功能 | — |

#### 2021

| 日期 | 变更内容 | 备注 |
|:---|:---|:---|
| 2021/12/30 | 新增仓库 Wiki 及快速跳转 | — |
| 2021/12/28 | 新增 Apache Log4j 2.14+ Walkthrough | — |
| 2021/12/27 | 新增 Apache Log4j PoC 调试代码 | — |
| 2021/12/16 | 更新 Apache Log4j 文章；新增 QuickStart 导航 | — |
| 2021/12/14 | 添加国家公祭日页面构建灰色流程；调试 harmony.yml 触发流程 | [harmony.yml](https://github.com/Bin4xin/bin4xin.github.io/blob/main/.github/workflows/harmony.yml#L42) |
| 2021/12/12 | 修改 Action 至 Gitee 同步；优化 ACTION 许可 | [deploy.yml](https://github.com/Bin4xin/bin4xin.github.io/blob/main/.github/workflows/deploy.yml#L74) |
| 2021/12/11 | 更新 BUILD 流程；测试 IDEA Git 推送 | — |
| 2021/12/04 | 更新 FOOTER（多轮迭代） | — |
| 2021/12/03 | 新增 CAPTCHA-BYPASS-WALKTHROUGH 文章 | [文章](https://github.com/Bin4xin/bin4xin.github.io/blob/main/_posts/about/2021-11-23-CAPTCHA-BYPASS-WALKTHROUGH.md) |
| 2021/12/01 | 托管镜像域名跳转（CNAME 多镜像解析） | [映射教程](https://daijiangtao.gitee.io/2018/06/29/domain-to-github/) |
| 2021/11/22 | 添加 window.print() 打印功能（blog / about 多轮调试） | — |
| 2021/11/19 | 修复 about 表格/导航/post 布局问题（多轮 DEBUG） | — |
| 2021/11/18 | 修复图片 URL 404（图床 sm.ms）；更新评论模块（多轮 DEBUG） | — |
| 2021/11/16 | 修复订阅页面 code 标签导致 XML 标签提前闭合 | — |
| 2021/11/15 | 使用 GitHub Action 构建；解决 GitHub ↔ Gitee 同步问题 | [Action 踩坑](/usage/) |
| 2021/11/12 | 更新 About 分类；新增仓库同步 Action | — |
| 2021/11/10 | 修改页头页尾；_config.yml 添加 profile 变量 | — |
| 2021/11/08 | 初始 Action 修复（多次迭代） | — |
| 2021/08/26 | B4xinSync 同步提交 | — |
| 2021/05/10 | _includes/footer.html 新增访客统计 | [统计](https://profile-counter.glitch.me/bin4xin.github.io) |
| 2021/04/15 | 紧急响应记录文章更新 | — |
| 2021/03/13 | 日常更新 | — |
| 2021/02/18 | sentrylab 首次提交至 GitHub | — |

#### 2020

| 日期 | 变更内容 | 备注 |
|:---|:---|:---|
| 2020/11/12 | 哨兵安全博客 v0.1 首页上线 | — |
| 2020/11/11 | Initial commit · 项目初始化 | — |

---

<div align="center">

<sub>共 500+ commits · 2020/11 – 2026/12 · © <a href="https://bin4xin.github.io/">哨兵博客</a></sub>

</div>
