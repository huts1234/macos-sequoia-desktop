#!/usr/bin/env bash
# 回滚：恢复备份的 dconf 设置；可选 --purge 删除本技能安装的主题/字体/壁纸/扩展
# 用法：restore.sh [--purge]
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

PURGE=0
for arg in "$@"; do
  case "$arg" in
    --purge) PURGE=1 ;;
    -h|--help)
      echo "用法: $(basename "$0") [--purge]"
      echo "  默认只恢复 dconf 设置（主题、字体等文件保留，可随时再切回来）。"
      echo "  --purge 额外删除本技能安装的 WhiteSur 主题/图标/光标、SF Pro 字体、Sequoia 壁纸、扩展和脚本。"
      exit 0 ;;
    *) die "未知参数：$arg（可用 --purge）" ;;
  esac
done

require_cmd dconf
require_cmd gsettings
[[ -s "$BACKUP_DIR/dconf-before.ini" ]] || die "找不到备份：$BACKUP_DIR/dconf-before.ini（请先运行 01-backup.sh，且不要覆盖旧备份）"

# 1. 如果原壁纸文件已经不在原路径，尝试用备份文件恢复
if [[ -f "$BACKUP_DIR/background.original-uri.txt" && -s "$BACKUP_DIR/background.orig" ]]; then
  orig_uri="$(cat "$BACKUP_DIR/background.original-uri.txt")"
  orig_path="$(python3 - "$orig_uri" <<'PY'
import sys, urllib.parse
print(urllib.parse.unquote(urllib.parse.urlparse(sys.argv[1]).path))
PY
)"
  if [[ -n "$orig_path" && ! -e "$orig_path" ]]; then
    ensure_dir "$(dirname "$orig_path")"
    rm -f "$orig_path"
    cp -f "$BACKUP_DIR/background.orig" "$orig_path"
    log "已恢复原壁纸文件：$orig_path"
  fi
fi

# 2. 恢复全部 dconf 设置（外观、主题、Dock、扩展启用列表、壁纸 URI 等）
log "正在恢复 dconf 备份：$BACKUP_DIR/dconf-before.ini"
dconf load / < "$BACKUP_DIR/dconf-before.ini"
ok "dconf 设置已恢复。"

# 3. 恢复 gtk-4.0 下 gtk.css / gtk-dark.css 的原始状态
if [[ -f "$BACKUP_DIR/gtk4-symlinks-before.txt" ]]; then
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    f="${line%% *}"
    case "$line" in
      *" -> "*)
        target="${line#* -> }"
        ensure_dir "$GTK4_DIR"
        rm -f "$GTK4_DIR/$f"
        ln -sfn "$target" "$GTK4_DIR/$f"
        ;;
      *" missing")
        rm -f "$GTK4_DIR/$f"
        ;;
      *" regular-file")
        if [[ -f "$BACKUP_DIR/gtk4-$f.orig" ]]; then
          ensure_dir "$GTK4_DIR"
          # 先删除可能存在的（悬空）符号链接，避免 cp 跟随链接写到别处
          rm -f "$GTK4_DIR/$f"
          cp -f "$BACKUP_DIR/gtk4-$f.orig" "$GTK4_DIR/$f"
          log "已恢复原有普通文件：$GTK4_DIR/$f"
        else
          log "旧版备份未保存 $f 的内容，保留现有文件：$GTK4_DIR/$f"
        fi
        ;;
    esac
  done < "$BACKUP_DIR/gtk4-symlinks-before.txt"
  log "已恢复 $GTK4_DIR/gtk.css 与 gtk-dark.css。"
fi

if ((PURGE == 0)); then
  ok "外观设置已恢复为美化前的状态。主题文件、字体、壁纸仍保留在用户目录，可随时再次启用。"
  echo "提示：如需彻底清理文件，运行：bash scripts/restore.sh --purge"
  exit 0
fi

# ---------- 以下仅在 --purge 时执行 ----------
log "--purge：清理本技能安装的文件与扩展……"

# 4. 卸载本技能安装且美化前不存在的扩展
# 判断依据：user-extensions-before.txt（用户扩展）、enabled-extensions-before.txt，
# 以及旧版备份里的 dconf-before.ini 的 enabled-extensions 行（兼容没有前两个文件的情况）。
before_has_extension() {
  local uuid="$1"
  if [[ -f "$BACKUP_DIR/user-extensions-before.txt" ]] && grep -qxF "$uuid" "$BACKUP_DIR/user-extensions-before.txt"; then
    return 0
  fi
  if [[ -f "$BACKUP_DIR/enabled-extensions-before.txt" ]] && grep -qF "'$uuid'" "$BACKUP_DIR/enabled-extensions-before.txt"; then
    return 0
  fi
  if [[ -s "$BACKUP_DIR/dconf-before.ini" ]] && \
     grep -m1 '^enabled-extensions=' "$BACKUP_DIR/dconf-before.ini" | grep -qF "'$uuid'"; then
    return 0
  fi
  return 1
}

for uuid in "${EXTENSIONS[@]}"; do
  if before_has_extension "$uuid"; then
    log "保留美化前已存在的扩展：$uuid"
    continue
  fi
  gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell \
    --method org.gnome.Shell.Extensions.UninstallExtension "$uuid" >/dev/null 2>&1 || true
  rm -rf "$HOME/.local/share/gnome-shell/extensions/$uuid"
  enabled_extensions_remove "$uuid" >/dev/null 2>&1 || true
  log "已卸载扩展：$uuid"
done

# 5. 删除主题/图标/光标/字体/壁纸/图标资源/切换脚本
rm -rf "$HOME/.themes/WhiteSur-Light" "$HOME/.themes/WhiteSur-Dark" \
       "$HOME/.themes/WhiteSur-Light-hdpi" "$HOME/.themes/WhiteSur-Dark-hdpi" \
       "$HOME/.themes/WhiteSur-Light-xhdpi" "$HOME/.themes/WhiteSur-Dark-xhdpi"
rm -rf "$HOME/.local/share/icons/WhiteSur" \
       "$HOME/.local/share/icons/WhiteSur-light" \
       "$HOME/.local/share/icons/WhiteSur-dark" \
       "$HOME/.local/share/icons/WhiteSur-cursors"
rm -rf "$FONT_DIR"
if have fc-cache; then fc-cache -f >/dev/null 2>&1 || true; fi
rm -rf "$WALLPAPER_DIR" "$APPLE_ICON_DIR"
rm -f "$HOME/.local/bin/macos-theme-mode"
rm -f "$GTK4_DIR/gtk-Light.css" "$GTK4_DIR/gtk-Dark.css"

# 5.1 删除为修复第三方应用图标而复制的用户 hicolor 图标
ICON_MANIFEST="$DATA_DIR/repaired-app-icons.txt"
if [[ -f "$ICON_MANIFEST" ]]; then
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    case "$f" in
      "$HOME/.local/share/icons/hicolor/"*) rm -f "$f" ;;
    esac
  done < "$ICON_MANIFEST"
  if have gtk4-update-icon-cache && [[ -d "$HOME/.local/share/icons/hicolor" ]]; then
    gtk4-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" >/dev/null 2>&1 || true
  fi
  log "已清理修复第三方应用图标时复制的用户图标。"
fi

# 6. 清理缓存与临时解包依赖（保留备份目录）
rm -rf "$CACHE_DIR" "$DEPS_DIR" "$DATA_DIR"

ok "清理完成。备份仍保留在：$BACKUP_DIR"
