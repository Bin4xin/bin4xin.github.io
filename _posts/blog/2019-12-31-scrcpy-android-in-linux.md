---
layout: post
toc: true
title: "「scrcpy」:Linux 与 macOS 投屏折腾记～"
author: Bin4xin
wrench: 2026-12-20
categories:
    - blog
tags:
    - 笔记
---

{% include common-index/index-preset.html level="warn" msg="下面这段是 2022 年的 <code>brew install scrcpy</code> 记录，<strong>照抄已会失败</strong>——Homebrew 5.0（2025-11）起不再支持 macOS Catalina。现行可行方案见下文《macOS Catalina 安装 scrcpy 完整踩坑记》。" %}

用scrcpy主要是因为开源且干净，先上效果图。

![2022-03-30-5.15.11.png]({{site.PicturesLinks_Domain}}/images/2022/03/30/2022-03-30-5.15.11.png)

安装也很简单：

```bash
brew install scrcpy
```

不过当时我一直报错：

```console
Error: python@3.9: the bottle needs the Apple Command Line Tools to be installed.

Error: scrcpy: Failed to download resource "imath"
```
来回的报错，而且brew的cache下载文件夹一直在下载，我就很慌；然后在知乎上找到[@知乎用户](https://www.zhihu.com/question/38722634/answer/1351407129)的回答：

> mac用户使用homebrew安装scrcpy时，请注意如果使用了国内源，则有可能安装不到scrcpy的最新版本（目前是v1.14），如果安装了旧版本，则某些手机可
> 能无法使用scrcpy，报segement error。 所以，请确保能安装到最新版本的scrcpy：

- 1、使用默认源；
- 2、使用地址直接安装特定版本；
- 3、安装完成后，使用 `brew info scrcpy` ，确认一下版本。

豁然开朗；直接修改默认源在下载就好了：

```bash
git -C "$(brew --repo)" remote set-url origin 'https://github.com/Homebrew/brew.git'
git -C "$(brew --repo homebrew/core)" remote set-url origin 'https://github.com/Homebrew/homebrew-core.git'
git -C "$(brew --repo homebrew/cask)" remote set-url origin 'https://github.com/Homebrew/homebrew-cask.git'
brew update
```

info:
```bash
$ brew info scrcpy

scrcpy: stable 1.23 (bottled)
Display and control your Android device
https://github.com/Genymobile/scrcpy
/usr/local/Cellar/scrcpy/1.23 (10 files, 295.9KB) *
  Poured from bottle on 2022-03-30 at 16:51:20
From: https://github.com/Homebrew/homebrew-core/blob/HEAD/Formula/scrcpy.rb
License: Apache-2.0
```

## macOS Catalina 安装 scrcpy 完整踩坑记：从 Homebrew 到 MacPorts 源码编译

> 2026/12/20 补充：记录在 macOS Catalina (10.15.7) 上安装 scrcpy 3.3.4 的完整过程——从走不通的路、踩过的坑，到最终跑通。目标读者是还在用 Intel Mac + Catalina、想给 Android 手机投屏的老设备用户。

## 0. TL;DR 结论先行

在 macOS Catalina 上装 scrcpy 3.3.4，一句话结论：**Catalina 被 Homebrew 官方抛弃、官方预编译包也不兼容，唯一稳路是 MacPorts 装依赖 + 源码编译 scrcpy v3.3.4（SDL2 时代的最后一个版本）**。请注意，这是一套"能用"的老系统续命方案，不是长期正解——设备和系统允许的话，还是建议升级。

本文所有踩坑都在下面这个环境里复现过，环境事实如下（严格照抄，别自行替换版本号）：

{: .table}
| 项目 | 值 |
|------|----|
| 系统 | macOS 10.15.7 (19H1323)，Intel x86_64，16GB 内存，zsh (iTerm2) |
| 投屏设备 | Nexus 6P（Android 8.1），USB 连接 |
| 网络 | GitHub 需走本地代理 localhost:7890 |
| 最终组合 | scrcpy 3.3.4（源码编译）+ libsdl2 2.32.x（MacPorts）+ FFmpeg 9.x（MacPorts）+ adb（Android Debug Bridge 1.0.41 / 36.0.2-14143358） |

## 1. 第一条死路：Homebrew + 国内源（失败）

**现象**：配好 USTC 镜像（`HOMEBREW_API_DOMAIN`、`HOMEBREW_BOTTLE_DOMAIN`、`HOMEBREW_BREW_GIT_REMOTE`）后执行 `brew install scrcpy`，接连吃了两轮报错。

第一轮：

```console
✘ JSON API packages.x86_64_dunno.jws.json
```

**排查**：分别拿 USTC 镜像和官方 `formulae.brew.sh` 去请求这个文件，双双 404。

**原因**：文件名里的 `dunno` 是 Homebrew 认不出系统版本时填的占位符——它压根不知道 Catalina 是什么版本。这个 API 文件在任何服务器上都不存在，换镜像、换网络都没用。

第二轮：

```console
Unable to automatically install a working Git. Minimum required version: 2.30.0
Your Git version: 2.24.3
```

**原因**：Homebrew 5.0（2025-11）起不再支持 macOS Catalina 及更早版本，官方文档原话是 "macOS 10.15 (Catalina) and older will not run Homebrew at all"；Intel Mac 同时被降为 Tier 3，不再构建新 bottles。系统自带 Git 2.24.3 也够不到最低要求 2.30.0。

**附带小坑（简写）**：USTC 自 2026-06 起停供 homebrew-core 的 git 镜像，`HOMEBREW_CORE_GIT_REMOTE` 会报 `repository not found`，这个变量直接删掉即可——但它救不了上面两个问题。

**解法**：没有解法。这不是镜像配置问题，是系统版本问题，放弃 Homebrew。

## 2. 第二条路：MacPorts（可行）

**现象/背景**：MacPorts 至今仍为 Catalina 提供安装包，去 [MacPorts packages 下载页](https://packages.macports.org/) 找 `MacPorts-2.x-10.15-Catalina.pkg` 安装即可。

**换源踩坑**：编辑 `/opt/local/etc/macports/sources.conf`，把最后一行 rsync 源换掉，`[default]` 标签必须保留。

{% include common-index/index-preset.html level="warn" msg="修改 <code>sources.conf</code> 前先备份：<code>sudo cp /opt/local/etc/macports/sources.conf /opt/local/etc/macports/sources.conf.bak</code>；<code>[default]</code> 标签丢了会导致 <code>port</code> 直接不可用。" %}

错误示范（清华旧路径）：

```text
rsync://mirrors.tuna.tsinghua.edu.cn/macports/release/ports/ [default]
```

**现象**：`rsync: [sender] change_dir "/release/ports" (in macports) failed`——该路径早已不存在。

**解法（推荐）**：换成 MacPorts 官方北京 rsync 节点：

```text
rsync://pek.cn.rsync.macports.org/macports/release/tarballs/ports.tar [default]
```

备选清华源：

```text
rsync://mirrors.tuna.tsinghua.edu.cn/macports/macports-ports/ [default]
```

其他地区镜像见 [MacPorts 官方镜像列表](https://trac.macports.org/wiki/Mirrors)。

**小警告**：出现 "Xcode Command Line Tools receipt appears to be missing" 警告时，按 [MacPorts ProblemHotlist#reinstall-clt](https://trac.macports.org/wiki/ProblemHotlist#reinstall-clt) 重装 CLT：

```bash
sudo rm -rf /Library/Developer/CommandLineTools
xcode-select --install
```

本案例中它不是致命问题，可以先往下走。

## 3. 三条死路（每个都要写清"为什么不行"，这是教程的核心价值）

### 3.1 官方 macOS 预编译包

**现象**：v2.0 及更早版本根本没有 macOS 资产（只有 win32/win64/scrcpy-server/源码包）；网上流传的 scrcpy-macos-v1.25.zip、scrcpy-macos-v2.0.zip 等链接全是 404。

**排查**：去 [scrcpy GitHub Releases](https://github.com/Genymobile/scrcpy/releases) 逐个版本看 Assets 就明白了——macOS 资产是 v3.x 起才有的，文件名格式也变了：`scrcpy-macos-x86_64-vX.Y.Z.tar.gz`，是 tar.gz 不是 zip。

**原因**：就算下到 v3.x 的 tar.gz 也跑不了，这些二进制按新 SDK 构建，Catalina 上启动即崩：

```text
Symbol not found: _kIOMainPortDefault
```

**解法**：没有。预编译包这条路对 Catalina 是死的。

### 3.2 MacPorts 直接装 scrcpy（连带 SDL3 编译失败）

**现象**：`sudo port install scrcpy` 跑到 SDL3 编译阶段报错，日志关键行：

```text
property 'physicalInputProfile' not found on object of type 'GCController *'
'UniformTypeIdentifiers/UniformTypeIdentifiers.h' file not found
use of undeclared identifier 'GCSystemGestureStateDisabled'
```

**排查**：三条报错都指向 GameController / UniformTypeIdentifiers 相关 API，属于 SDK 缺失而非配置错误。

**原因**：新版 scrcpy 依赖 SDL3，SDL3 的 Cocoa/手柄代码用了 macOS 11+ 的 API 和 framework，Catalina 的 10.15 SDK 里根本没有。这是硬性编译失败，与工具链、镜像都无关，对应 MacPorts 官方 ticket [#72761](https://trac.macports.org/ticket/72761)《Ports depending on SDL3 can't be installed on &lt; macOS 11》。

**关键转折（破局点）**：scrcpy v4.0 才从 SDL2 迁移到 SDL3，所以 **v3.3.4 是最后一个纯 SDL2 版本**，而 SDL2 在 Catalina 上编译毫无问题——这就是本文的破局点。

### 3.3 想升级到 scrcpy 4.x/5.x 修复问题

**现象**：遇到 bug 第一反应是升版本。

**原因**：不可行。4.x 起必须 SDL3，回到 3.2 的死路；上游修复除零 bug 的版本也在 SDL3 时代。别指望"升个版本就好了"，在 Catalina 上升版本只会把路堵死。

## 4. 依赖安装小坑

**现象一**：`sudo port install sdl2 ffmpeg` 报 `Port sdl2 not found`。

**排查**：`port search sdl2` 一看便知。

**原因**：MacPorts 端口改名了，SDL2 现在叫 `libsdl2`。

**解法**：

```bash
sudo port install libsdl2 ffmpeg
```

**现象二**：`port installed` 显示两个 libsdl2（一新一旧），像是装重了。

**原因/解法**：不是故障，旧版本是 inactive 备份，只有带 `(active)` 的生效；想清爽可以清理：

```bash
sudo port uninstall inactive
```

## 5. 源码编译 scrcpy v3.3.4（成功路径，命令要完整）

GitHub 一律走本地代理。先下载预编译 server（用它可以免去 JDK / Android SDK 环境）：

```bash
curl -x http://localhost:7890 -LO \
  https://github.com/Genymobile/scrcpy/releases/download/v3.3.4/scrcpy-server-v3.3.4
```

拉源码并切到 v3.3.4（**client 与 server 版本必须严格一致**）：

```bash
git -c http.proxy=http://localhost:7890 \
    -c https.proxy=http://localhost:7890 \
    clone https://github.com/Genymobile/scrcpy.git
cd scrcpy
git checkout v3.3.4
```

配置、编译、安装（`/绝对路径/` 换成你放 server 的实际路径）：

```bash
meson setup build --buildtype=release \
  -Dprebuilt_server=/绝对路径/scrcpy-server-v3.3.4
ninja -C build
sudo ninja -C build install
```

验证：

```console
$ scrcpy --version
scrcpy 3.3.4
SDL 2.32.10
libavcodec 63.x
```

显示 SDL 2.32.10 / libavcodec 63.x 即成功。

{% include common-index/index-preset.html level="success" msg="走到这里，编译安装环节全部通过，剩下的都是运行期问题，见下文第 6、7 节。" %}

## 6. adb

**现象**：编译完发现 `adb: command not found`，第一反应是安装过程把 adb 搞没了。

**排查**：手动找一下，adb 好端端在原地：

```bash
ls /usr/local/adb-google-1.0.41/bin/adb
/usr/local/adb-google-1.0.41/bin/adb version
# Android Debug Bridge version 1.0.41
# Version 36.0.2-14143358
```

**原因**：编译安装根本不会动 adb；adb 一直在 `/usr/local/adb-google-1.0.41/bin/adb`（Android Debug Bridge 1.0.41 / 36.0.2-14143358），只是该目录不在 PATH 里。

**解法**：

```bash
echo 'export PATH="/usr/local/adb-google-1.0.41/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

{% capture _tips %}<strong>延伸阅读（站内）</strong>：把 adb 的 PATH 配好只是起点，往深了走可以看这几篇——<br>
基础：<a href="/blog/2019/android-debug-brige/">「安卓渗透」：天之骄子ADB</a>，adb 常用命令、调试技巧与投屏之外的用法<br>
进阶：<a href="/blog/2019/android-drozer-scan/">「安卓渗透」:Amazing drozer Scanning frame</a>，基于 adb 端口转发的 drozer 组件扫描与攻击面枚举<br>
进阶：<a href="/about/wechat-miniapp-reverse-beginner/">微信小程序逆向入门</a> → <a href="/about/wechat-miniapp-reverse-intermediate-frida-hook/">Frida Hook 抓加密明文</a>，miniapp 从解包到动态 Hook 的完整链路{% endcapture %}
{% include common-index/index-preset.html level="info" msg=_tips %}

## 7. 运行期崩溃（第二次关键踩坑）

**现象**：scrcpy 能识别设备、推送 server、建立 Texture 1440x2560，随后：

```text
zsh: floating point exception
```

（注：日志里 `WARN: Audio disabled: it is not supported before Android 11` 是正常提示，Nexus 6P 是 Android 8.1，本就不支持音频转发，别被它带偏排查方向。）

**排查**：崩溃报告证据——Exception Type `EXC_ARITHMETIC (SIGFPE)`，代码 `EXC_I386_DIV (divide by zero)`；崩溃栈 `sc_screen_convert_window_to_frame_coords` → `sc_input_manager_handle_event`。再用只读模式对照：

```bash
scrcpy --no-control
```

稳定运行 → 证明崩溃只在输入路径上，与投屏本身无关。

**原因**：上游已知 bug——[scrcpy Issue #6568](https://github.com/Genymobile/scrcpy/issues/6568)《Divide by zero exception at start》，环境同样是 macOS Catalina + scrcpy 3.3.x：SDL 在首帧创建之前就派发鼠标事件，坐标换算函数的分母（内容矩形尺寸）还是 0，直接除零。

**解法一（规避，立即可用）**：启动瞬间鼠标不要停在 scrcpy 窗口上，例如把窗口挪开再启动：

```bash
scrcpy --window-x 1400 --window-y 800
```

等首帧画面出现后再操作。

**解法二（根治，可选进阶）**：在 `app/src/screen.c` 的坐标换算函数开头加 0 保护——内容矩形宽高为 0 时直接返回屏幕外坐标（服务端会忽略），重新安装：

```bash
ninja -C build && sudo ninja -C build install
```

{% include common-index/index-preset.html level="warn" msg="解法二是<strong>本地补丁</strong>，重新 git pull 或重新 clone 会丢，建议自己留一份 patch 文件。" %}

## 8. 收尾

**最终验证清单**：

- [ ] `scrcpy --version` 正常，显示 scrcpy 3.3.4 / SDL 2.32.10 / libavcodec 63.x
- [ ] `adb devices` 识别到 Nexus 6P
- [ ] `scrcpy` 投屏正常，键鼠控制可用

**常见疑问 FAQ**：

1. **为什么不升 scrcpy 4.x/5.x？** 4.x 起强依赖 SDL3，Catalina 的 10.15 SDK 编不过（见 3.2/3.3）。v3.3.4 是 SDL2 时代的终点，也是 Catalina 的天花板。
2. **为什么不修 Homebrew？** Homebrew 5.0 起明确不支持 Catalina，`dunno` 占位符和 Git 版本报错都无解，继续折腾是浪费时间。
3. **音频为什么没有？** 音频转发要求 Android 11 以上，Nexus 6P 停在 Android 8.1，`Audio disabled` 提示属正常。
4. **为什么不用官方预编译包？** 早期版本没有 macOS 资产，v3.x 的包按新 SDK 构建，Catalina 上启动即崩（见 3.1）。
5. **MacPorts 换源报 rsync 错误？** `release/ports` 旧路径已失效，换成官方北京节点或清华 `macports-ports` 路径（见上文第 2 节）。

**不推荐 / 不要做清单**：

- 不要为 scrcpy 升级到 4.x/5.x，会直接撞上 SDL3 编译死路
- 不要在 Catalina 上继续折腾 Homebrew，官方已明确放弃
- 不要轻信网上 v1.x/v2.x 的 macOS 预编译包下载链接，基本全是 404 或跑不起来

最后说句实话：这套「MacPorts 装依赖 + 源码编译 v3.3.4」的方案是老系统续命，能用、稳定，但它是被上游版本节奏逼出来的妥协。长期看，升级 macOS 或换设备才是正解；在那之前，先让手头的 Intel Mac + Catalina 多干几年活吧。

## Linux

```bash
# apt install snapd
正在读取软件包列表... 完成
正在分析软件包的依赖关系树       
正在读取状态信息... 完成       
snapd 已经是最新版 (2.42.1-1)。
升级了 0 个软件包，新安装了 0 个软件包，要卸载 0 个软件包，有 26 个软件包未被升级
sudo snap install scrcpy.snap --dangerous
```

由于直接设置 http_proxy 环境变量无法设置上, 作者在 snapd 中直接设置proxy, 方法如下:
```bash
# 前置操作, 修改  systemctl edit 使用的编辑器为 VIM, 如果不介意 Nano 可以跳过这一步
$ sudo tee -a /etc/profile <<-'EOF' 
export SYSTEMD_EDITOR="/bin/vim"
EOF
$ source /etc/profile

# 开始设置代理
$ sudo systemctl edit snapd
# 加上：
[Service]
Environment="http_proxy=http://127.0.0.1:port"
Environment="https_proxy=http://127.0.0.1:port"
```
```bash
$ sudo systemctl daemon-reload
$ sudo systemctl restart snapd
```
实测相当有效
```bash
root@kali:/usr/local/scrcpy-test/scrcpy# sudo snap install scrcpy
2019-12-31T11:28:41+08:00 INFO Waiting for restart...
Download snap "core18" (1288) from channel "stable"             11% 14.7kB/s 57.7m^C^C^Z
[2]+  已停止               sudo snap install scrcpy
```
如上下所示，速度快了十倍～十倍的快乐～
```bash
root@kali:/usr/local/scrcpy-test/scrcpy# sudo snap install scrcpy
2019-12-31T11:36:30+08:00 INFO Waiting for restart...
Download snap "scrcpy" (199) from channel "stable"               7%  129kB/s 9m51s
Warning: /snap/bin was not found in your $PATH. If you've not restarted your session since you
         installed snapd, try doing that. Please see https://forum.snapcraft.io/t/9469 for more
         details.

scrcpy v1.12 from sisco311 installed
```

- scrcpy投屏需要usb调试权限； 
  - 具体步骤为[开发者模式]-[打开usb调试]

否则会报错：

```bash
root@kali:~# scrcpy
INFO: scrcpy 1.12 <https://github.com/Genymobile/scrcpy>
adb: error: failed to get feature set: no devices/emulators found
ERROR: "adb push" returned with value 1
```

## 其他报错

```bash
root@kali:/snap/bin# ./scrcpy
cannot change profile for the next exec call: No such file or directory
snap-update-ns failed with code 1: No such file or directory
#查看版本：
root@kali:~# snap version
snap    2.42.5
snapd   2.42.5
series  16
kali    2019.4
kernel  5.3.0-kali3-amd64
root@kali:~# snap version
snap    2.42.5
snapd   2.42.5
series  16
kali    2019.4
kernel  5.3.0-kali3-amd64
```
解决：
```bash
root@kali:/var/lib/snapd/apparmor/profiles# apparmor_parser -r /var/lib/snapd/apparmor/profiles/
```

## 参考

- [snapInstall.md;snap安装过慢解决方案](https://kuricat.com/gist/snap-install-too-slow-zmbjy){:target="_blank"}
- [Snap-update-ns failing, cannot launch snaps;linux重启后启动scrcpy，snap报错](https://forum.snapcraft.io/t/snap-update-ns-failing-cannot-launch-snaps/11956){:target="_blank"}
- [@知乎用户](https://www.zhihu.com/question/38722634/answer/1351407129){:target="_blank"}
- [Homebrew查看并修改源配置](https://allanhao.com/2020/07/26/homebrew-source/){:target="_blank"}