#!/usr/bin/env bash
# 嘉立创EDA专业版连接自检：定位可执行文件 → doctor → session list
# 用法: bash scripts/check.sh
set -u

find_eda() {
  for p in \
    "${LCEDA_PRO:-}" \
    "/d/softwore/lceda-pro/lceda-pro.exe" \
    "/c/Program Files/lceda-pro/lceda-pro.exe" \
    "/c/Program Files (x86)/lceda-pro/lceda-pro.exe" \
    "/Applications/EasyEDA Pro.app/Contents/MacOS/easyeda-pro" \
    "$(command -v lceda-pro 2>/dev/null)" \
    "$(command -v easyeda-pro 2>/dev/null)"; do
    [ -n "$p" ] && [ -x "$p" ] && { echo "$p"; return 0; }
  done
  return 1
}

L="$(find_eda)" || { echo "[x] 未找到 lceda-pro / easyeda-pro，请设置 LCEDA_PRO 环境变量指向可执行文件"; exit 1; }
echo "[i] 客户端: $L"
echo "[i] 版本: $("$L" --help 2>/dev/null | grep -m1 -E '^(JLCEDA|EasyEDA)' || echo unknown)"

echo "--- doctor ---"
"$L" doctor 2>/dev/null | grep -v '^$'

echo "--- sessions ---"
"$L" session list 2>/dev/null | grep -v '^$'
