#!/usr/bin/env bash
# 步骤 03：构建并安装 WhiteSur 主题（GTK3/4 + GNOME Shell）、图标和光标
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

use_local_deps
for tool in sassc glib-compile-resources xmllint; do
  have "$tool" || die "缺少 $tool，请先运行 scripts/02-install-deps.sh"
done

ensure_dir "$CACHE_DIR/src" "$CACHE_DIR/logs"

fetch_source() {
  local repo="$1" ref="$2" name="$3"
  local dir="$CACHE_DIR/src/${name}-${ref}"
  if [[ -d "$dir" && -n "$(ls -A "$dir" 2>/dev/null)" ]]; then
    log "复用已解压源码：$name"
    return 0
  fi
  local tgz="$CACHE_DIR/src/${name}-${ref}.tar.gz"
  download "https://github.com/${repo}/archive/${ref}.tar.gz" "$tgz"
  ensure_dir "$dir"
  tar xzf "$tgz" -C "$dir" --strip-components=1
}

fetch_source "$WHITESUR_GTK_REPO"    "$WHITESUR_GTK_REF"    "WhiteSur-gtk-theme"
fetch_source "$WHITESUR_ICON_REPO"   "$WHITESUR_ICON_REF"   "WhiteSur-icon-theme"
fetch_source "$WHITESUR_CURSOR_REPO" "$WHITESUR_CURSOR_REF" "WhiteSur-cursors"

# ---------- 1. GTK / GNOME Shell 主题 ----------
# 说明：
#   -c light -c dark        同时安装浅色与深色
#   -t default -o normal -a normal -s standard  标准外观
#   --black                 浅色主题顶栏文字/图标使用深色
#   --shell -i apple -p 30  安装 GNOME Shell 主题，Apple 图标（未安装 Logo Menu 时作为兜底），面板透明度 30%
#   -l                      安装 libadwaita（GTK4）主题配置
#   不传 -b，避免依赖 ImageMagick；壁纸由步骤 05 + 07 单独设置
log "构建 WhiteSur GTK + GNOME Shell 主题（可能需要几分钟）……"
(
  cd "$CACHE_DIR/src/WhiteSur-gtk-theme-${WHITESUR_GTK_REF}"
  PATH="$DEPS_DIR/bin:$PATH" bash install.sh \
    -c light -c dark -t default -o normal -a normal -s standard \
    --black -l --shell -i apple -p 30
) > "$CACHE_DIR/logs/whitesur-gtk.log" 2>&1 || {
  tail -n 40 "$CACHE_DIR/logs/whitesur-gtk.log" >&2 || true
  die "WhiteSur GTK 主题安装失败，完整日志：$CACHE_DIR/logs/whitesur-gtk.log"
}
ok "WhiteSur GTK / Shell 主题安装完成。"

# WhiteSur 的 libadwaita 安装默认把 gtk.css 指向深色；浅色模式下需要指向 gtk-Light.css
if [[ -f "$GTK4_DIR/gtk-Light.css" ]]; then
  ln -sfn "$GTK4_DIR/gtk-Light.css" "$GTK4_DIR/gtk.css"
fi
if [[ -f "$GTK4_DIR/gtk-Dark.css" ]]; then
  ln -sfn "$GTK4_DIR/gtk-Dark.css" "$GTK4_DIR/gtk-dark.css"
fi
ok "已修正 libadwaita 的 gtk.css -> gtk-Light.css。"

# 浅色 Shell 主题的顶栏状态图标默认可能保持白色；用 CSS 变量色覆盖为深灰（#363636）
LIGHT_CSS="$HOME/.themes/WhiteSur-Light/gnome-shell/gnome-shell.css"
[[ -f "$LIGHT_CSS" ]] || die "未找到主题文件：$LIGHT_CSS"
MARKER="macOS Sequoia skill: dark status icons on light panel"
if ! grep -qF "$MARKER" "$LIGHT_CSS"; then
  {
    printf '\n/* %s */\n' "$MARKER"
    printf '%s\n' '#panel .system-status-icon, #panel .panel-button .system-status-icon { -st-icon-style: symbolic !important; color: #363636 !important; }'
  } >> "$LIGHT_CSS"
  log "已为 WhiteSur-Light 顶栏状态图标追加深色样式。"
else
  log "WhiteSur-Light 顶栏深色图标样式已存在，跳过。"
fi

# ---------- 2. 图标主题 ----------
log "安装 WhiteSur 图标主题……"
(
  cd "$CACHE_DIR/src/WhiteSur-icon-theme-${WHITESUR_ICON_REF}"
  bash install.sh
) > "$CACHE_DIR/logs/whitesur-icons.log" 2>&1 || {
  tail -n 30 "$CACHE_DIR/logs/whitesur-icons.log" >&2 || true
  die "WhiteSur 图标主题安装失败，完整日志：$CACHE_DIR/logs/whitesur-icons.log"
}
ok "WhiteSur 图标主题安装完成（WhiteSur / WhiteSur-light / WhiteSur-dark）。"

# 用 macOS Launchpad 风格图标替换 Dock 的“显示应用程序”按钮，并去掉叠加的 9 个圆点
install_dock_launchpad_icon

# ---------- 3. 光标主题 ----------
log "安装 WhiteSur 光标主题……"
(
  cd "$CACHE_DIR/src/WhiteSur-cursors-${WHITESUR_CURSOR_REF}"
  bash install.sh
) > "$CACHE_DIR/logs/whitesur-cursors.log" 2>&1 || {
  tail -n 30 "$CACHE_DIR/logs/whitesur-cursors.log" >&2 || true
  die "WhiteSur 光标主题安装失败，完整日志：$CACHE_DIR/logs/whitesur-cursors.log"
}
ok "WhiteSur-cursors 安装完成。"

# ---------- 检查产物 ----------
for d in "$HOME/.themes/WhiteSur-Light" "$HOME/.themes/WhiteSur-Dark" \
         "$HOME/.local/share/icons/WhiteSur-light" "$HOME/.local/share/icons/WhiteSur-dark" \
         "$HOME/.local/share/icons/WhiteSur-cursors"; do
  [[ -d "$d" ]] || warn "未找到预期目录：$d"
done
ok "主题、图标、光标安装完成。"
