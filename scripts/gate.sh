#!/usr/bin/env bash
#
# 提交门禁入口：本地 pre-commit 与 GitHub Actions 共用同一套检查。
#
#   scripts/gate.sh --staged               暂存区增量检查（.githooks/pre-commit 默认）
#   scripts/gate.sh --repo [--dest DIR]    全仓库检查，不构建
#   scripts/gate.sh --full [--dest DIR]    全仓库检查 + jekyll build + 产物断言（CI）
#   scripts/gate.sh --output DIR           只对已有产物做断言
#   scripts/gate.sh --help
#
# 环境变量：
#   GATE_DEST         产物目录（默认 _site）
#   GATE_SKIP_BUILD=1 --full 时跳过构建，复用已有产物
#
# 退出码：0 通过；1 存在 FAIL；2 参数/环境错误。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 2

MODE=""
DEST="${GATE_DEST:-_site}"
SKIP_BUILD="${GATE_SKIP_BUILD:-0}"

usage() {
  sed -n '3,16p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
  case "$1" in
    --staged) MODE="staged" ;;
    --repo) MODE="repo" ;;
    --full) MODE="full" ;;
    --output)
      MODE="output"
      shift
      [ $# -gt 0 ] || { echo "ERROR  --output 需要产物目录" >&2; exit 2; }
      DEST="$1"
      ;;
    --dest)
      shift
      [ $# -gt 0 ] || { echo "ERROR  --dest 需要目录" >&2; exit 2; }
      DEST="$1"
      ;;
    --skip-build) SKIP_BUILD=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "ERROR  未知参数：$1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

[ -n "$MODE" ] || MODE="staged"

# --dest 会被 rm -rf，必须挡住明显危险的取值
case "$DEST" in
  ""|"/"|"."|"..") echo "ERROR  拒绝危险的 --dest：'$DEST'" >&2; exit 2 ;;
esac
case "$DEST" in
  /*)
    case "$DEST" in
      "$ROOT"/*|/tmp/*|/tmp) ;;
      *) echo "ERROR  --dest 只允许仓库内或 /tmp 下的目录：$DEST" >&2; exit 2 ;;
    esac
    ;;
esac

run_checks() {
  if ! command -v ruby >/dev/null 2>&1; then
    echo "FAIL  未找到 ruby，无法执行门禁检查" >&2
    return 1
  fi
  ruby "$ROOT/scripts/gate_checks.rb" "$@"
}

build_site() {
  if [ "$SKIP_BUILD" = "1" ]; then
    echo "INFO  GATE_SKIP_BUILD=1，复用已有产物 $DEST"
    return 0
  fi
  if ! command -v bundle >/dev/null 2>&1; then
    echo "FAIL  未找到 bundle，无法构建站点（先执行 bundle install）" >&2
    return 1
  fi

  local log
  log="$(mktemp "${TMPDIR:-/tmp}/gate-build.XXXXXX.log")"
  echo "INFO  清理并构建到 $DEST（日志：$log）"
  rm -rf "$DEST"
  if ! bundle exec jekyll build -d "$DEST" --trace >"$log" 2>&1; then
    echo "FAIL  jekyll build 失败，日志尾部："
    tail -40 "$log"
    return 1
  fi
  echo "INFO  构建完成：$DEST"
}

status=0

case "$MODE" in
  staged)
    # 暂存区文件列表由 gate_checks.rb 自己从 git 读取，避免参数过长
    run_checks staged --dest "$DEST" || status=1
    ;;
  repo)
    run_checks repo "$DEST" || status=1
    ;;
  output)
    run_checks output "$DEST" || status=1
    ;;
  full)
    echo "== 1/3 仓库检查 =="
    run_checks repo "$DEST" || status=1
    echo "== 2/3 构建 =="
    build_site || exit 1
    echo "== 3/3 产物断言 =="
    run_checks output "$DEST" || status=1
    ;;
  *)
    echo "ERROR  未知模式：$MODE" >&2
    exit 2
    ;;
esac

if [ "$status" -eq 0 ]; then
  echo "GATE PASSED (mode=$MODE dest=$DEST)"
else
  echo "GATE FAILED (mode=$MODE dest=$DEST)" >&2
fi
exit "$status"
