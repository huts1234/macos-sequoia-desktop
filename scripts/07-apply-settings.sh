#!/usr/bin/env bash
# 步骤 07：应用 macOS 15 Sequoia 浅色外观的所有 gsettings 设置
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_cmd gsettings
require_cmd python3

# ---------- 0. 复制 Apple 图标（供 Logo Menu 使用） ----------
ensure_dir "$APPLE_ICON_DIR"
cp -f "$SKILL_ROOT/assets/apple-logo-light.svg" "$APPLE_ICON_DIR/apple-logo-light.svg"
cp -f "$SKILL_ROOT/assets/apple-logo-dark.svg"  "$APPLE_ICON_DIR/apple-logo-dark.svg"
cp -f "$SKILL_ROOT/assets/apple-logo-light.svg" "$APPLE_ICON_DIR/apple-logo.svg"
chmod 644 "$APPLE_ICON_DIR"/apple-logo*.svg

# ---------- 1. 基础外观 ----------
gsettings set org.gnome.desktop.interface color-scheme 'default'
gsettings set org.gnome.desktop.interface gtk-theme 'WhiteSur-Light'
gsettings set org.gnome.desktop.interface icon-theme 'WhiteSur-light'
gsettings set org.gnome.desktop.interface cursor-theme 'WhiteSur-cursors'
gsettings set org.gnome.desktop.interface cursor-size 24
gsettings set org.gnome.desktop.interface font-name 'SF Pro Text 11'
gsettings set org.gnome.desktop.interface document-font-name 'SF Pro Text 11'
gsettings set org.gnome.desktop.interface clock-show-weekday true
gsettings set org.gnome.desktop.interface clock-show-date true
gsettings set org.gnome.desktop.interface clock-show-seconds false
gsettings set org.gnome.desktop.interface clock-format '24h'
gsettings set org.gnome.desktop.interface show-battery-percentage true

# 窗口：左侧红黄绿交通灯按钮 + SF Pro Display 标题栏字体
gsettings set org.gnome.desktop.wm.preferences titlebar-font 'SF Pro Display Bold 11'
gsettings set org.gnome.desktop.wm.preferences button-layout 'close,minimize,maximize:'

# ---------- 2. 壁纸 ----------
if [[ -s "$WALLPAPER_DIR/macos-sequoia-light.jpg" && -s "$WALLPAPER_DIR/macos-sequoia-dark.jpg" ]]; then
  BG_LIGHT="$(python3 -c 'import pathlib,sys; print(pathlib.Path(sys.argv[1]).as_uri())' "$WALLPAPER_DIR/macos-sequoia-light.jpg")"
  BG_DARK="$(python3 -c 'import pathlib,sys; print(pathlib.Path(sys.argv[1]).as_uri())' "$WALLPAPER_DIR/macos-sequoia-dark.jpg")"
  gsettings set org.gnome.desktop.background picture-options 'zoom'
  gsettings set org.gnome.desktop.background picture-uri "$BG_LIGHT"
  gsettings set org.gnome.desktop.background picture-uri-dark "$BG_DARK"
  gsettings set org.gnome.desktop.screensaver picture-uri "$BG_DARK"
else
  warn "未找到 Sequoia 壁纸（$WALLPAPER_DIR），跳过壁纸设置；请先运行 scripts/05-install-wallpaper.sh。"
fi

# ---------- 3. libadwaita（GTK4）主题链接 ----------
if [[ -f "$GTK4_DIR/gtk-Light.css" ]]; then
  ln -sfn "$GTK4_DIR/gtk-Light.css" "$GTK4_DIR/gtk.css"
else
  warn "缺少 $GTK4_DIR/gtk-Light.css，请先运行 scripts/03-install-theme.sh。"
fi
if [[ -f "$GTK4_DIR/gtk-Dark.css" ]]; then
  ln -sfn "$GTK4_DIR/gtk-Dark.css" "$GTK4_DIR/gtk-dark.css"
fi

# 修复第三方应用图标缺失（非标准 hicolor 尺寸目录 / 用户 .desktop 覆盖 Icon 名）
repair_missing_app_icons

# ---------- 4. GNOME Shell 主题 ----------
# 重载 Shell 主题前先更新 Dock 的 Launchpad 图标（幂等，可单独重跑本脚本修复）
install_dock_launchpad_icon
UT_UUID='user-theme@gnome-shell-extensions.gcampax.github.com'
UT_SCHEMA='org.gnome.shell.extensions.user-theme'
if ext_installed "$UT_UUID"; then
  UT_SD="$(ext_schema_dir "$UT_UUID")"
  if [[ -f "$UT_SD/gschemas.compiled" ]]; then
    cur_shell_theme="$(GSETTINGS_SCHEMA_DIR="$UT_SD" gsettings get "$UT_SCHEMA" name 2>/dev/null || true)"
    if [[ "$cur_shell_theme" == "'WhiteSur-Light'" ]]; then
      # 已经是 WhiteSur-Light 时设成空串再设回，强制 User Themes 重新加载样式
      # （重跑本脚本后需要重新读取 gnome-shell.css 里的深色状态图标补丁）
      GSETTINGS_SCHEMA_DIR="$UT_SD" gsettings set "$UT_SCHEMA" name "''"
      sleep 0.5
    fi
    GSETTINGS_SCHEMA_DIR="$UT_SD" gsettings set "$UT_SCHEMA" name 'WhiteSur-Light'
    log "GNOME Shell 主题已设置为 WhiteSur-Light。"
  else
    warn "User Themes 扩展缺少 schema 编译文件，无法设置 Shell 主题：$UT_SD"
  fi
else
  warn "User Themes 扩展未安装，暂时无法设置 Shell 主题；请先运行 scripts/06-install-extensions.sh 后重新运行本脚本。"
fi

# ---------- 5. Ubuntu Dock / Dash to Dock（macOS 浮动 Dock） ----------
log "配置 Ubuntu Dock……"
DOCK=org.gnome.shell.extensions.dash-to-dock
gsettings set $DOCK dock-position 'BOTTOM'
gsettings set $DOCK extend-height false
gsettings set $DOCK dock-fixed true
gsettings set $DOCK autohide false
gsettings set $DOCK intellihide false
gsettings set $DOCK autohide-in-fullscreen true
gsettings set $DOCK always-center-icons true
gsettings set $DOCK dash-max-icon-size 48
gsettings set $DOCK icon-size-fixed true
gsettings set $DOCK apply-custom-theme false
gsettings set $DOCK custom-theme-shrink true
gsettings set $DOCK force-straight-corner false
gsettings set $DOCK transparency-mode 'FIXED'
gsettings set $DOCK background-opacity 0.35
gsettings set $DOCK show-trash true
gsettings set $DOCK show-mounts false
gsettings set $DOCK show-favorites true
gsettings set $DOCK running-indicator-style 'DOTS'
gsettings set $DOCK click-action 'focus-or-appspread'
gsettings set $DOCK hide-tooltip false
# “显示应用程序”九宫格按钮放到 Dock 最左侧（true=靠前/左侧，false=最右侧）
gsettings set $DOCK show-apps-at-top true

# ---------- 6. Blur my Shell（浅色磨砂玻璃） ----------
if ext_installed 'blur-my-shell@aunetx'; then
  log "配置 Blur my Shell……"
  BMS=blur-my-shell@aunetx
  BMS_SCHEMA=org.gnome.shell.extensions.blur-my-shell
  ext_gsettings $BMS $BMS_SCHEMA.panel blur true
  ext_gsettings $BMS $BMS_SCHEMA.panel pipeline-auto-mode true
  ext_gsettings $BMS $BMS_SCHEMA.panel override-background true
  ext_gsettings $BMS $BMS_SCHEMA.panel style-panel 4
  ext_gsettings $BMS $BMS_SCHEMA.panel rounded-corners 0
  ext_gsettings $BMS $BMS_SCHEMA.panel contrast-panel false

  ext_gsettings $BMS $BMS_SCHEMA.dash-to-dock blur true
  ext_gsettings $BMS $BMS_SCHEMA.dash-to-dock pipeline-auto-mode true
  ext_gsettings $BMS $BMS_SCHEMA.dash-to-dock style-dash-to-dock 2

  ext_gsettings $BMS $BMS_SCHEMA.overview blur true
  ext_gsettings $BMS $BMS_SCHEMA.overview override-overview-component-style true
  ext_gsettings $BMS $BMS_SCHEMA.overview style-components 3

  ext_gsettings $BMS $BMS_SCHEMA.popup blur true
  ext_gsettings $BMS $BMS_SCHEMA.popup style-popup 2
  ext_gsettings $BMS $BMS_SCHEMA.popup rounded-corners 0

  ext_gsettings $BMS $BMS_SCHEMA.appfolder blur true
  ext_gsettings $BMS $BMS_SCHEMA.appfolder override-background true
else
  warn "Blur my Shell 未安装，跳过模糊设置。"
fi

# ---------- 7. Rounded Window Corners Reborn（窗口圆角） ----------
if ext_installed 'rounded-window-corners@fxgn'; then
  log "配置 Rounded Window Corners Reborn……"
  RWC_UUID=rounded-window-corners@fxgn
  RWC_SCHEMA=org.gnome.shell.extensions.rounded-window-corners-reborn
  # 注意 schema 名是 ...-reborn，不是 ...-corners
  ext_gsettings $RWC_UUID $RWC_SCHEMA skip-libadwaita-app true
  ext_gsettings $RWC_UUID $RWC_SCHEMA global-rounded-corner-settings \
    "{'padding': <{'left': <uint32 1>, 'right': <uint32 1>, 'top': <uint32 1>, 'bottom': <uint32 1>}>, 'keepRoundedCorners': <{'maximized': <false>, 'fullscreen': <false>}>, 'borderRadius': <uint32 15>, 'smoothing': <0>, 'borderColor': <[0.5, 0.5, 0.5, 1.0]>, 'enabled': <true>}"
else
  warn "Rounded Window Corners Reborn 未安装，跳过窗口圆角设置。"
fi

# ---------- 8. Logo Menu（左上角 Apple 菜单） ----------
if ext_installed 'logomenu@aryan_k'; then
  log "配置 Logo Menu（Apple 菜单）……"
  LM_UUID=logomenu@aryan_k
  LM_SCHEMA=org.gnome.shell.extensions.logo-menu
  # 注意 schema 名是 logo-menu，不是 logomenu
  ext_gsettings $LM_UUID $LM_SCHEMA show-activities-button false
  ext_gsettings $LM_UUID $LM_SCHEMA use-custom-icon true
  ext_gsettings $LM_UUID $LM_SCHEMA custom-icon-path "$APPLE_ICON_DIR/apple-logo-light.svg"
  ext_gsettings $LM_UUID $LM_SCHEMA symbolic-icon false
  ext_gsettings $LM_UUID $LM_SCHEMA menu-button-icon-size 18
else
  warn "Logo Menu 未安装，左上角将显示 Shell 主题自带的 Apple 图标（点击为“活动”概览）。"
fi

# ---------- 9. 启用所有扩展 ----------
gsettings set org.gnome.shell disable-user-extensions false
for uuid in "${EXTENSIONS[@]}"; do
  if ext_installed "$uuid"; then
    if ! ext_enabled "$uuid"; then
      gnome-extensions enable "$uuid" 2>/dev/null || enabled_extensions_add "$uuid" || true
    fi
  else
    warn "扩展尚未安装：$uuid（可运行 scripts/06-install-extensions.sh）"
  fi
done

# ---------- 10. 安装浅/深色一键切换脚本 ----------
ensure_dir "$HOME/.local/bin"
install -m 0755 "$SKILL_ROOT/scripts/macos-theme-mode.sh" "$HOME/.local/bin/macos-theme-mode"
case ":${PATH:-}:" in
  *":$HOME/.local/bin:"*) ;;
  *) warn "$HOME/.local/bin 不在 PATH 中；可使用完整路径 ~/.local/bin/macos-theme-mode，或把 export PATH=\"\$HOME/.local/bin:\$PATH\" 加入 ~/.bashrc。" ;;
esac

ok "外观设置已应用（浅色 macOS 15 Sequoia 风格）。可用 ~/.local/bin/macos-theme-mode dark 切换深色。"
