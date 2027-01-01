#!/usr/bin/env bash
# 在嘉立创EDA里执行一段 JS（async 函数体）
# 用法:
#   bash scripts/eda.sh -f probe.js            # 复用第一个会话
#   bash scripts/eda.sh -f probe.js -s <id>    # 指定会话
#   bash scripts/eda.sh -f probe.js -a '{"a":1}'
#   bash scripts/eda.sh -c 'return eda.sys_Environment.getEditorCurrentVersion()'
set -euo pipefail

L="${LCEDA_PRO:-}"
if [ -z "$L" ]; then
  for p in "/d/softwore/lceda-pro/lceda-pro.exe" "/c/Program Files/lceda-pro/lceda-pro.exe" "$(command -v lceda-pro 2>/dev/null || true)" "$(command -v easyeda-pro 2>/dev/null || true)"; do
    [ -n "$p" ] && [ -x "$p" ] && { L="$p"; break; }
  done
fi
[ -n "$L" ] || { echo "未找到 lceda-pro，请设置 LCEDA_PRO" >&2; exit 1; }

S="${EDA_SESSION:-}"; FILE=""; CODE=""; ARGS=""; TIMEOUT="60000"
while [ $# -gt 0 ]; do
  case "$1" in
    -s) S="$2"; shift 2;;
    -f) FILE="$2"; shift 2;;
    -c) CODE="$2"; shift 2;;
    -a) ARGS="$2"; shift 2;;
    -t) TIMEOUT="$2"; shift 2;;
    *) echo "未知参数: $1" >&2; exit 2;;
  esac
done

if [ -z "$S" ]; then
  S="$( "$L" session list 2>/dev/null | sed -n 's/.*"sessionId":"\([^"]*\)".*/\1/p' | head -1 )"
fi
[ -n "$S" ] || { echo "没有可用会话：请先在 GUI 打开客户端，或运行 $L open" >&2; exit 1; }

CMD=("$L" invoke --session "$S" --timeout "$TIMEOUT")
if [ -n "$FILE" ]; then CMD+=(--code-file "$FILE"); else CMD+=(--code "$CODE"); fi
[ -n "$ARGS" ] && CMD+=(--args "$ARGS")

"${CMD[@]}" 2>/dev/null | grep -v '^$'
