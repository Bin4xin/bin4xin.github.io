---
layout: post
title: "Strix 部署与首次扫描记录"
date: 2027-01-01
author: Bin4xin
toc: true
categories:
  - blog
tags:
  - Strix
  - Docker
  - Python
  - Security
---

本文记录在 Linux 环境中从源码安装 Strix、配置 Docker 沙箱与 OpenAI 兼容模型网关，并通过本地 Web Viewer 观察一次**已获授权**扫描的过程。版本和性能数据均为当时单机实测，其他环境可能不同。文中的目标、凭据、地址和路径均使用通用示例；不要将真实目标信息、令牌或 Viewer 授权链接发布到公开文章。

---

## 0. 最终结果速览

{: .table}
| 项 | 值 |
|---|---|
| Strix 版本 | `strix-agent 1.8.1`（源码 editable 安装到 `.venv/`） |
| Python | 3.14.4（项目要求 `>=3.12`） |
| Docker | 29.10.1（daemon 正常） |
| 沙箱镜像 | `ghcr.io/usestrix/strix-sandbox:1.4.2`（5.87 GB，linux/amd64） |
| 镜像来源 | 国内镜像 `ghcr.nju.edu.cn`（18.6 MB/s），digest 与官方一致 |
| LLM | OpenAI 兼容网关（示例配置见下文） |
| 扫描 run | 本机生成的 run 目录（目标信息不公开） |
| Web Viewer | 本机回环地址；使用启动日志中的一次性授权链接 |

---

## 1. 环境前提与检查

{% raw %}
```bash
# 基础信息
python3 --version          # 3.14.4
docker info --format '{{.ServerVersion}}'   # 29.10.1
df -h /                    # 68G 总，部署前空闲 7.6G
uname -m                   # x86_64 → 需要 linux/amd64 镜像
```
{% endraw %}

**硬性前提**

1. **Docker 可用**（Strix 的所有工具都在沙箱容器里跑，唯一 backend 是 docker，见 `strix/runtime/backends.py`）
2. **一个可用的 LLM 接口**：`STRIX_LLM` + `LLM_API_KEY`（或 `strix auth login chatgpt` 走订阅）
3. **磁盘**：沙箱镜像解压后 **5.87 GB**，加上扫描产物，建议至少留 8 GB
4. **授权**：只扫你拥有或已获书面授权的目标（`AGENTS.md` 与官方 skill 的硬性要求）

---

## 2. 安装 Strix

### 2.1 本机情况

- 系统 Python 受 PEP 668 保护：`pip install --user uv` 直接被拒
  （`error: externally-managed-environment`）
- 本机没有 `uv` / `pipx`，但 `python3 -m venv` 可用

### 2.2 采用方案：项目内 venv + pip（等价于仓库的 `make install`）

```bash
cd ~/src/strix

python3 -m venv .venv                       # .venv 已在 .gitignore
.venv/bin/python -m pip install -U pip
.venv/bin/pip install -e .                  # editable 安装，读当前源码
```

> 仓库标准做法是 uv（`Makefile:29 install: uv sync --no-dev`）。本机无 uv，用 venv+pip 等价；
> 装了 uv 的话直接 `make install` / `make dev-install` 即可。

### 2.3 验证安装

```bash
.venv/bin/strix --help          # 打印完整参数表
.venv/bin/strix view --help     # viewer 子命令
```

关键依赖版本（本次解析结果）：`openai-agents 0.19.4`、`litellm 1.116.0`、`openai 2.54.0`、
`docker 7.2.0`、`pydantic 2.14.4`。

---

## 3. 网络可达性实测（决定用哪家 LLM / 哪个镜像源）

这台机器出网有白名单，**不是所有厂商/registry 都能用**。实测（`curl` 12–30s 窗口）：

### 3.1 LLM 厂商

{: .table}
| 厂商 / 接入方式 | 结果 | 结论 |
|---|---|---|
| Vercel AI Gateway `ai-gateway.vercel.sh` | `200` | 可用 |
| DeepSeek / 智谱 `open.bigmodel.cn` / 阿里 DashScope / Novita | `401`（缺 key） | 服务端可达；配置有效凭据后再验证 |
| Anthropic `api.anthropic.com` | `403` | 请求被拒绝，需检查访问策略；不能据此判定可用 |
| **OpenRouter** | `000` | **不可用**（README 默认推荐的那个） |
| **api.openai.com / chatgpt.com** | `000` | **不可用** → `strix auth login chatgpt` 这条路也走不通 |
| raw.githubusercontent.com | `000` | LiteLLM 价目表拉不到（无害，见 §9） |

### 3.2 镜像源（ghcr.io）

{: .table}
| 源 | 速度 | 备注 |
|---|---|---|
| `ghcr.io`（官方） | **8.6 KB/s**，daemon 侧还会 `TLS handshake timeout` | 基本卡死 |
| `ghcr.1ms.run` | 60–105 KB/s | 需 token（realm `https://ghcr.1ms.run/openapi/v1/auth/token`），太慢 |
| **`ghcr.nju.edu.cn`** | **18.6 MB/s** | ✅ 匿名可拉（`/v2/` 直接 `200`，无需 token），采用 |
| `ghcr.m.daocloud.io` | — | `denied: 这镜像不在白名单` |
| `docker.m.daocloud.io/ghcr.io/...` | — | `invalid repository` |
| `docker.1ms.run/ghcr.io/...` | — | `no such manifest` |
| `ghcr.1panel.live` / `ghcr.dockerpull.org` / `dockerpull.org` | — | DNS/连接失败 |

> 注意：`/etc/docker/daemon.json` 里配的 `registry-mirrors`（daocloud、1ms）**只对 docker.io 生效，对 ghcr.io 无效**。

---

## 4. 拉取沙箱镜像（走国内镜像 + 校验 + 打标签）

Strix 默认镜像来自 `strix/config/settings.py:228`（可用 `STRIX_IMAGE` 覆盖）：
`ghcr.io/usestrix/strix-sandbox:1.4.2`

启动时 `strix/interface/environment.py:191 pull_docker_image()` 会检查本地是否有该镜像，
**有就跳过、不会联网拉**；所以只要本地有同名 tag 即可。

### 4.1 拉取

```bash
docker pull ghcr.nju.edu.cn/usestrix/strix-sandbox:1.4.2
# 1:29 完成，镜像 5.87 GB
```

### 4.2 校验与官方一致（重要，别跳过）

```bash
# 官方 digest
TOK=$(curl -s "https://ghcr.io/token?scope=repository:usestrix/strix-sandbox:pull&service=ghcr.io" \
      | python3 -c 'import sys,json;print(json.load(sys.stdin)["token"])')
curl -sI -H "Authorization: Bearer $TOK" \
  -H "Accept: application/vnd.oci.image.index.v1+json,application/vnd.docker.distribution.manifest.list.v2+json" \
  https://ghcr.io/v2/usestrix/strix-sandbox/manifests/1.4.2 | tr -d '\r' | grep -i docker-content-digest

# 镜像站 digest（匿名）
curl -sI -H "Accept: application/vnd.oci.image.index.v1+json,application/vnd.docker.distribution.manifest.list.v2+json" \
  https://ghcr.nju.edu.cn/v2/usestrix/strix-sandbox/manifests/1.4.2 | tr -d '\r' | grep -i docker-content-digest
```

本次两者一致：

```
sha256:3f1bf575830745935d8102aadcf70de66e4c3df174ecc375c715c51bf81ca719
```

`docker pull` 输出里的 `Digest:` 也是同一个值。

### 4.3 打上官方名字的标签

{% raw %}
```bash
docker tag ghcr.nju.edu.cn/usestrix/strix-sandbox:1.4.2 ghcr.io/usestrix/strix-sandbox:1.4.2
docker images | grep strix-sandbox
docker inspect ghcr.io/usestrix/strix-sandbox:1.4.2 --format '{{.Os}}/{{.Architecture}}'  # linux/amd64
```
{% endraw %}

---

## 5. 配置 LLM 网关

### 5.1 相关环境变量（`strix/config/settings.py:41 LlmSettings`）

{: .table}
| 变量 | 作用 | 必需 |
|---|---|---|
| `STRIX_LLM` | 模型 ID，LiteLLM 风格 `provider/model` | ✅ |
| `LLM_API_KEY`（或 `OPENAI_API_KEY`） | 密钥 | ✅ |
| `LLM_API_BASE`（或 `OPENAI_BASE_URL` / `LITELLM_BASE_URL` / `OLLAMA_API_BASE`） | 自定义网关 base | 可选 |
| `STRIX_API_TYPE` | 强制 `responses` 或 `chat_completions` | 可选 |
| `STRIX_EFFORT_LLMS` / `STRIX_MODEL_CONNECTIONS` | 子 agent 分档模型 / 独立连接 | 可选 |
| `STRIX_TELEMETRY` | 遥测开关（默认 `true`，设 `false` 关闭） | 可选 |
| `STRIX_IMAGE` / `STRIX_RUNTIME_BACKEND` | 沙箱镜像 / backend（默认 docker） | 可选 |

### 5.2 路由规则（读源码确认）

- `openai/<model>` 前缀 → 走 SDK 原生 OpenAI 客户端；`LLM_API_BASE` 会同时写入
  `OPENAI_BASE_URL` 和 LiteLLM 默认 base（`strix/config/models.py:801-803`）
- 协议默认 **chat completions**；只有 LiteLLM 目录里登记了 `/v1/responses` 的模型才走 Responses
  （`strix/config/models.py:818-831`）。自建网关建议显式设 `STRIX_API_TYPE=chat_completions`
- 其它前缀（`deepseek/...`、`openrouter/...`、`azure/...`）→ 走 LiteLLM（`models.py:579-685`）

### 5.3 本次配置：`.env.local`（权限 600，已在 `.gitignore:51`）

```bash
LLM_API_BASE="https://your-gateway.example/v1"
STRIX_LLM="openai/cyber-model-1"
STRIX_API_TYPE="chat_completions"
LLM_API_KEY=""          # 在本机填入密钥；不要提交包含真实密钥的文件
```

> 仓库不会自动读 `.env.local`，每次执行前需要：
> ```bash
> set -a; . ./.env.local; set +a
> ```
> 备选：写进 `~/.strix/cli-config.json`（`strix/config/loader.py`，env 优先于该文件）。

### 5.4 验证网关可用（不打印 key）

```bash
set -a; . ./.env.local; set +a
curl -sS -o /tmp/key-check.json -w "HTTP %{http_code}\n" \
  "$LLM_API_BASE/chat/completions" \
  -H 'Content-Type: application/json' \
  -H "Authorization: Bearer $LLM_API_KEY" \
  --data '{"model":"cyber-model-1","messages":[{"role":"user","content":"reply with the single word: ready"}],"max_tokens":16}'
```

本次结果：`HTTP 200`，响应内容为 `ready`。
未带 key 时网关返回 `401 {"error":{"message":"缺少 API 密钥"}}` —— 说明链路通、只差凭证。

---

## 6. 启动扫描（headless）

将示例域名替换为**明确获得书面授权**的目标后再运行；不要直接对未授权目标执行扫描。

```bash
cd ~/src/strix
set -a; . ./.env.local; set +a

nohup .venv/bin/strix -n \
  -t https://authorized.example.com \
  -m standard --max-budget 20 \
  --instruction "仅测试已获书面授权的目标；禁止拒绝服务、压力测试以及修改或删除数据；验证限于最小影响的只读方式，不得超出书面授权范围。" \
  > /tmp/strix-scan.log 2>&1 &
```

成功标志（日志）：

```
╭─ STRIX ───────────────────────────────╮
│  Penetration test initiated           │
│  Target  1 target                     │
│  Output  strix_runs/<run-name>        │
╰───────────────────────────────────────╯
```

**关键行为**

- `-n`（headless）必须加：默认 TUI 会阻塞 agent
- run 目录在**沙箱起来之前**就已落盘（`strix/interface/scan_setup.py:342 _persist_run_record`
  在 `run_cli()` 之前执行），所以可以立刻起 viewer
- 产物：`strix_runs/<run>/` → `penetration_test_report.md`、`vulnerabilities/*.md`、
  `vulnerabilities.json/csv`、`findings.sarif`、`run.json`
- 退出码：`0` 无漏洞 / `1` 致命错误 / `2` 发现漏洞。**`0` 不代表覆盖完整**：预算或轮次耗尽也会
  提前收尾并可能仍返回 `0`，要看 `run.json` 的 `status` 与 `llm_usage.cost`

**常用参数**

| 参数 | 含义 |
|---|---|
| `-t, --target` | URL / 仓库 / 本地路径 / 域名 / IP / OpenAPI / Postman，可重复 |
| `--target-list PATH` | 目标清单文件（每行一个，`#` 注释） |
| `-n` | headless |
| `-m {quick,standard,deep}` | 强度：分钟 / ~30min / 数小时（默认 deep） |
| `--instruction` / `--instruction-file` | 凭证、范围、禁区 |
| `--max-budget USD` | LLM 花费硬上限 |
| `--max-turns N` | 每 agent 轮次上限（默认 500） |
| `--fail-on SEVERITY` | headless 下达到该等级才退出 `2` |
| `-r, --resume [RUN]` | 恢复历史 run（不能与 `-t` 同用） |
| `--workspace-file PATH[:DEST]` | 往沙箱 `/workspace` 放字典/规范文件 |

---

## 7. 启动本地 Web Viewer（127.0.0.1:9998）

```bash
cd ~/src/strix
setsid nohup .venv/bin/strix view your-run \
  --host 127.0.0.1 --port 9998 --no-open \
  > /tmp/viewer.log 2>&1 &
```

启动日志会打印**带 token 的授权链接**（这是唯一能拿到数据的入口）：

```
Serving your-run (live) at:
  http://127.0.0.1:9998/?token=<TOKEN>
```

默认仅允许本机访问：

```
http://127.0.0.1:9998/?token=<TOKEN>
```

不要把带 token 的完整 URL 写进文章、日志或共享消息。确有局域网访问需求时，才考虑绑定 `0.0.0.0`；应同时限制网络访问，并在可信网络中使用。

**机制（`strix/interface/viewer/server.py`）**

- 服务端纯标准库、每次请求直接读盘；live 与 finished 一视同仁，前端靠 `finished` 决定是否继续轮询
  （`POLL_MS = 500`，`frontend/src/App.tsx`）
- token 只在**首次加载 index.html 且 query 带对 token** 时换成 HttpOnly + SameSite=Strict 的
  session cookie，cookie 名带端口：`strix_viewer_session_9998`（`server.py:114`、`658`）
- 裸访问端口拿不到 cookie → 所有数据接口 `403`；历史 run 列表还要额外邮箱验证
- **独立 `strix view` 是只读**：`/api/capabilities` 返回 `{"can_steer": false}`。
  steer / 审批只在「viewer 与扫描同进程」（TUI 启动器，`strix/interface/tui/backend/controller.py:506`）
  时可用，而 TUI 启动的 viewer 只绑 `127.0.0.1` + 随机端口
- 前端 bundle 已随仓库提交（`strix/interface/viewer/static/`）；缺失时重建：
  `cd strix/interface/viewer/frontend && npm ci && npm run build`（或 `make viewer`）

**端点一览**

{: .table}
| 类型 | 端点 | 作用 |
|---|---|---|
| GET | `/api/run` `/api/vulnerabilities` `/api/report` `/api/transcript` `/api/approvals` | 单个 run 数据 |
| GET | `/api/runs` | 历史 run（需邮箱验证才解锁条目） |
| GET | `/api/capabilities` `/api/auth/status` | 能力 / 登录态 |
| POST | `/api/agents/steer` | 给运行中 agent 发指令（仅 TUI 内 viewer 可用） |
| POST | `/api/approvals/decide` | 审批动作（同上） |
| POST | `/api/report/send` `/api/feedback` `/api/auth/*` `/api/event` | 加密 PDF 报告、反馈、OTP、埋点 |

**没有任何「新建/启动扫描」的端点** —— 扫描只能从 CLI/TUI 发起，Web 只负责看。

---

## 8. 验证清单

```bash
read -rsp 'Viewer token: ' TOKEN
printf '\n'

# 1) 首页（无 token 也能拿到页面壳子）
curl -s -o /dev/null -w "HTTP %{http_code}\n" http://127.0.0.1:9998/            # 200

# 2) 无 cookie 读数据 → 必须 403
curl -s -o /dev/null -w "HTTP %{http_code}\n" http://127.0.0.1:9998/api/run      # 403

# 3) 用 token 换 session cookie
curl -s -c /tmp/vc.txt -o /dev/null -w "HTTP %{http_code}\n" "http://127.0.0.1:9998/?token=$TOKEN"   # 200

# 4) 带 cookie 读 run 状态
curl -s -b /tmp/vc.txt http://127.0.0.1:9998/api/run | python3 -m json.tool | head -20
#   run_name / status: running / finished: false / scan_mode / targets_info

# 5) 能力（独立 viewer 必然 false）
curl -s http://127.0.0.1:9998/api/capabilities        # {"can_steer": false}

# 6) 本机回环可达
curl -s -o /dev/null -w "HTTP %{http_code}\n" http://127.0.0.1:9998/              # 200

# 7) transcript（看 agent 是否在跑）
curl -s -b /tmp/vc.txt http://127.0.0.1:9998/api/transcript \
  | python3 -c "import sys,json;d=json.load(sys.stdin);print(len(d['agents']),'agents',len(d['events']),'events')"
```

本次验证：`status: running`、`finished: false`，并确认本机 Viewer 可访问。目标数量、run 名称和扫描数据不在本文公开。

---

## 9. 常见问题排查

{: .table}
| 现象 | 原因 | 处理 |
|---|---|---|
| `pip install` 报 `externally-managed-environment` | PEP 668 | 用 venv：`python3 -m venv .venv && .venv/bin/pip install -e .` |
| `docker pull ghcr.io/...` 极慢 / `TLS handshake timeout` | 本机到 ghcr/CDN 被限速或阻断 | 换国内镜像（本次 `ghcr.nju.edu.cn`），**校验 digest 后 `docker tag` 回官方名** |
| 拉取中途卡住、磁盘不增长 | daemon 侧重试中 | 先 `kill <docker pull PID>`，别并发再起一个 pull（并发会互相触发 TLS 超时） |
| `pkill -f "docker pull ..."` 把自己的 shell 也杀了 | `-f` 匹配整条命令行，自己的命令里含同字符串 | 用确切 PID，或 `pgrep -f "docker[ ]pull"` 括号技巧 |
| 日志刷 `LiteLLM: model cost map fetch ... Connection refused` | `raw.githubusercontent.com` 被拦 | **无害**，自动回退本地价目表；代价是成本估算可能偏差 |
| Docker Hub 拉不动 | `registry-mirrors` 只对 docker.io 生效 | 沙箱镜像在 ghcr，不受影响；其它镜像需自行配代理 |
| 页面能打开但一直转圈 / 接口 403 | 没用带 `?token=` 的链接 | 用启动日志里的完整链接（token 换 cookie） |
| 想在页面上给 agent 发指令 | 独立 viewer 无 steer 通道 | 只能在 TUI 里启动的 viewer（`can_steer: true`，但只绑 127.0.0.1） |
| 本机端口访问不了 | 服务未启动或端口不匹配 | 检查启动日志与 `ss -ltnp | grep 9998`；仅在需要远程访问时调整监听地址并限制网络范围 |
| 磁盘告急 | 镜像 5.87 GB + 产物 | 先清安全项（见 §10），动别人的镜像/容器前要确认 |

---

## 10. 磁盘与清理

部署过程中的空间变化：

{: .table}
| 阶段 | 空闲 |
|---|---|
| 初始 | 7.6 GB |
| 镜像拉取后（+5.87 GB） | 2.2 GB（97%） |
| 清理后 | 3.7 GB（95%） |

**已执行（安全、无数据损失）**

```bash
docker builder prune -f     # 构建缓存，回收 1.369 GB
docker image prune -f       # 悬空镜像，本次 0B
rm -rf ~/.cache/pip         # pip 缓存，242 MB
```

**未执行（需要授权，可能影响其它项目）**

`docker system df` 显示还有：未使用镜像 **14.71 GB**、已停止容器 **1.65 GB**、
未使用卷 **369.8 MB**。这些大概率属于本机其它项目，**清理前必须确认**。

---

## 11. 安全须知

1. **授权**：只扫你拥有或已获书面授权的目标。Strix 会真的发送利用载荷并做 PoC 验证，不是被动扫描。
2. **生产环境约束**（写进 `--instruction`）：禁 DoS/压力测试、禁改删数据、最小影响只读 PoC、限定域名范围。
3. **Viewer token = 凭证**：拿到链接的人可读扫描数据、触发报告邮件。**不要外传**；`--host 0.0.0.0`
   会暴露到局域网，建议只在可信网络用，用完即关。
4. **密钥**：放 `.env.local`（`chmod 600`、已 gitignore）或 `~/.strix/cli-config.json`，不要提交、不要写进文档。
5. **遥测**：默认开启（PostHog/Scarf），`STRIX_TELEMETRY=false` 可关。
6. **本地路径目标**：`-t ./some/dir` 会把目录**可写**挂进沙箱，别指向你在意的未提交工作区。

---

## 12. 常用命令速查

```bash
cd ~/src/strix
set -a; . ./.env.local; set +a

# 跑一次扫描（headless）
.venv/bin/strix -n -t https://example.com -m quick --max-budget 10

# 目标清单
.venv/bin/strix -n --target-list ./targets.txt -m standard --max-budget 30

# 恢复历史 run
.venv/bin/strix -n -r your-run

# 看某个 run（默认最新）
.venv/bin/strix view                      # 最新 run，127.0.0.1 + 随机端口
.venv/bin/strix view your-run --host 127.0.0.1 --port 9998 --no-open

# 停止
kill <scan pid>      # 例：36605
kill <viewer pid>    # 例：37086
ss -ltnp | grep 9998 # 确认已释放

# 状态与产物
tail -f /tmp/strix-scan.log
ls strix_runs/your-run/
python3 -m json.tool strix_runs/your-run/run.json | head -40
```

---

## 13. 本次部署时间线（实录）

1. 环境检查：Docker 29.10.1 正常；`strix` 未安装；`STRIX_LLM`/`LLM_API_KEY` 未设置
2. `python3 -m venv .venv` → `pip install -e .` → `strix --help` / `strix view --help` 通过
3. 网关验证：示例网关无 key 返回 `401`、配置凭据后返回 `200`
4. 目标可达性：仅在书面授权范围内确认目标响应
5. 官方 `ghcr.io` 拉取卡死（8.6 KB/s）→ 测速对比 → 换 `ghcr.nju.edu.cn`（18.6 MB/s）
6. digest 校验一致 → `docker tag` 成官方名 → 磁盘 2.2 GB → 清理后 3.7 GB
7. 启动扫描：Strix 创建本地 run 目录，`Root Agent` 开始工作
8. 启动 viewer：`127.0.0.1:9998`，token 换 cookie 验证通过，`can_steer: false`
