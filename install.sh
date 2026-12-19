#!/usr/bin/env bash
# 一键将 Ubuntu GNOME（Wayland，无 sudo）美化为 macOS 15 Sequoia 浅色风格
# 详细步骤与故障排查见 SKILL.md / README.md / docs/
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$ROOT/scripts/lib.sh"

SKIP_EXTENSIONS=0
SKIP_FONTS=0
MODE="install"
PURGE=0

usage() {
  cat <<'EOF'
用法：./install.sh [选项]

选项：
  --skip-extensions   跳过 GNOME 扩展安装（仍会应用已安装扩展的设置）
  --skip-fonts        不下载 SF Pro 字体（界面会回退到系统默认字体）
  --restore           回滚美化前备份的桌面设置
  --purge             与 --restore 一起使用：同时删除本技能安装的主题/字体/壁纸/扩展
  -h, --help          显示本帮助

环境变量（可选）：
  LIGHT_WALLPAPER=/path/to/light.jpg   使用本地浅色壁纸替代下载
  DARK_WALLPAPER=/path/to/dark.jpg     使用本地深色壁纸替代下载
  SKIP_FONTS=1                         同 --skip-fonts
  MACOS_THEME_CACHE=/path              自定义下载缓存目录
  MACOS_THEME_BACKUP=/path             自定义备份目录（默认 ~/.config/macos-theme-backup）
EOF
}

while (($# > 0)); do
  case "$1" in
    --skip-extensions) SKIP_EXTENSIONS=1; shift ;;
    --skip-fonts)      SKIP_FONTS=1; shift ;;
    --restore)         MODE="restore"; shift ;;
    --purge)           PURGE=1; shift ;;
    -h|--help)         usage; exit 0 ;;
    *) die "未知参数：$1（使用 --help 查看用法）" ;;
  esac
done

if [[ "$MODE" == "restore" ]]; then
  if ((PURGE == 1)); then
    bash "$ROOT/scripts/restore.sh" --purge
  else
    bash "$ROOT/scripts/restore.sh"
  fi
  exit 0
fi

log "开始安装 macOS 15 Sequoia 风格桌面（全部安装在用户目录，无需 sudo）"

bash "$ROOT/scripts/00-check.sh"
bash "$ROOT/scripts/01-backup.sh"
bash "$ROOT/scripts/02-install-deps.sh"
bash "$ROOT/scripts/03-install-theme.sh"

if ((SKIP_FONTS == 1)); then
  SKIP_FONTS=1 bash "$ROOT/scripts/04-install-fonts.sh"
else
  bash "$ROOT/scripts/04-install-fonts.sh"
fi

bash "$ROOT/scripts/05-install-wallpaper.sh"

if ((SKIP_EXTENSIONS == 1)); then
  log "按要求跳过扩展安装。"
else
  bash "$ROOT/scripts/06-install-extensions.sh"
fi

bash "$ROOT/scripts/07-apply-settings.sh"

# 等待 Shell 主题、图标与 Blur 刷新后截一张验证图（保存到缓存目录，不污染图片文件夹）
sleep 5
PREVIEW="$CACHE_DIR/preview-light.png"
if python3 "$ROOT/scripts/screenshot.py" "$PREVIEW" >/dev/null 2>&1; then
  log "验证截图已保存：$PREVIEW"
fi

cat <<EOF

$(ok "全部完成！当前为 macOS 15 Sequoia 浅色风格。")
  切换深色：  ~/.local/bin/macos-theme-mode dark
  切换浅色：  ~/.local/bin/macos-theme-mode light
  恢复原样：  bash "$ROOT/scripts/restore.sh"
  彻底清理：  bash "$ROOT/scripts/restore.sh" --purge
  备份目录：  $BACKUP_DIR
EOF
