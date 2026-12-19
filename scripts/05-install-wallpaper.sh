#!/usr/bin/env bash
# 步骤 05：下载 macOS 15 Sequoia 浅色/深色壁纸到 ~/.local/share/backgrounds/macos-sequoia
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_cmd curl
ensure_dir "$WALLPAPER_DIR"

LIGHT_DST="$WALLPAPER_DIR/macos-sequoia-light.jpg"
DARK_DST="$WALLPAPER_DIR/macos-sequoia-dark.jpg"

if [[ -n "${LIGHT_WALLPAPER:-}" ]]; then
  [[ -f "$LIGHT_WALLPAPER" ]] || die "LIGHT_WALLPAPER 指定的文件不存在：$LIGHT_WALLPAPER"
  cp -f "$LIGHT_WALLPAPER" "$LIGHT_DST"
  ok "使用本地浅色壁纸：$LIGHT_WALLPAPER"
elif [[ ! -s "$LIGHT_DST" ]]; then
  download "https://raw.githubusercontent.com/${WALLPAPERS_REPO}/${WALLPAPERS_REF}/15-Sequoia-Light-6K.jpg" "$LIGHT_DST"
fi

if [[ -n "${DARK_WALLPAPER:-}" ]]; then
  [[ -f "$DARK_WALLPAPER" ]] || die "DARK_WALLPAPER 指定的文件不存在：$DARK_WALLPAPER"
  cp -f "$DARK_WALLPAPER" "$DARK_DST"
  ok "使用本地深色壁纸：$DARK_WALLPAPER"
elif [[ ! -s "$DARK_DST" ]]; then
  download "https://raw.githubusercontent.com/${WALLPAPERS_REPO}/${WALLPAPERS_REF}/15-Sequoia-Dark-6K.jpg" "$DARK_DST"
fi

[[ -s "$LIGHT_DST" ]] || die "浅色壁纸缺失：$LIGHT_DST"
[[ -s "$DARK_DST" ]] || die "深色壁纸缺失：$DARK_DST"
ok "Sequoia 壁纸已就绪：$WALLPAPER_DIR"
