#!/usr/bin/env bash
# 步骤 04：安装 SF Pro 字体到 ~/.local/share/fonts/SF-Pro
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

if [[ "${SKIP_FONTS:-0}" == "1" ]]; then
  log "SKIP_FONTS=1，跳过 SF Pro 字体安装（界面会回退到系统默认字体）。"
  exit 0
fi

if [[ -d "$FONT_DIR" ]] && [[ -n "$(find "$FONT_DIR" -maxdepth 1 -type f \( -iname '*.otf' -o -iname '*.ttf' \) -print -quit 2>/dev/null)" ]]; then
  log "目标目录中已有 SF Pro 字体文件，跳过下载。"
  if have fc-cache; then fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || true; fi
  exit 0
fi

require_cmd curl
require_cmd tar

ensure_dir "$CACHE_DIR/src" "$FONT_DIR"
tgz="$CACHE_DIR/src/sf-pro-${SF_FONTS_REF}.tar.gz"
download "https://github.com/${SF_FONTS_REPO}/archive/${SF_FONTS_REF}.tar.gz" "$tgz"

tmp="$CACHE_DIR/src/sf-pro-extract"
rm -rf "$tmp"
ensure_dir "$tmp"
tar xzf "$tgz" -C "$tmp" --strip-components=1

count=0
while IFS= read -r -d '' f; do
  cp -f "$f" "$FONT_DIR/"
  count=$((count + 1))
done < <(find "$tmp" -maxdepth 3 -type f \( -iname '*.otf' -o -iname '*.ttf' \) -print0)

((count > 0)) || die "字体压缩包里没有找到 .otf/.ttf 文件。"
log "已复制 $count 个字体文件到 $FONT_DIR"

if have fc-cache; then
  fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || fc-cache -f >/dev/null 2>&1 || warn "fc-cache 执行失败，字体可能需要重新登录后生效。"
else
  warn "缺少 fc-cache，字体缓存未刷新。"
fi

if have fc-list && fc-list : family 2>/dev/null | grep -qi "SF Pro"; then
  ok "SF Pro 字体已可用（SF Pro / SF Pro Display / SF Pro Text）。"
else
  warn "fc-list 暂未检测到 SF Pro；若界面字体未生效，请重新登录会话。"
fi
