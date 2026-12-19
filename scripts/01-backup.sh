#!/usr/bin/env bash
# 步骤 01：备份当前桌面设置，供 restore.sh 回滚
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_cmd dconf
require_cmd gsettings
require_cmd python3

ensure_dir "$BACKUP_DIR"

if [[ ! -s "$BACKUP_DIR/dconf-before.ini" ]]; then
  dconf dump / > "$BACKUP_DIR/dconf-before.ini"
  ok "已备份全部 dconf 设置：$BACKUP_DIR/dconf-before.ini"
else
  log "已存在备份 $BACKUP_DIR/dconf-before.ini，保留旧备份不覆盖。"
fi

if [[ ! -s "$BACKUP_DIR/enabled-extensions-before.txt" ]]; then
  gsettings get org.gnome.shell enabled-extensions > "$BACKUP_DIR/enabled-extensions-before.txt"
  gnome-extensions list --user 2>/dev/null > "$BACKUP_DIR/user-extensions-before.txt" || true
  log "已记录原有已启用扩展与用户扩展列表。"
fi

# 备份当前壁纸文件（只备份本地 file:// 壁纸）
if [[ ! -s "$BACKUP_DIR/background.orig" ]]; then
  uri="$(gsettings get org.gnome.desktop.background picture-uri | tr -d "'")"
  if [[ "$uri" == file://* ]]; then
    path="$(python3 - "$uri" <<'PY'
import sys, urllib.parse
print(urllib.parse.unquote(urllib.parse.urlparse(sys.argv[1]).path))
PY
)"
    if [[ -f "$path" ]]; then
      cp -f "$path" "$BACKUP_DIR/background.orig"
      printf '%s\n' "$uri" > "$BACKUP_DIR/background.original-uri.txt"
      ok "已备份原壁纸到：$BACKUP_DIR/background.orig"
    else
      log "原壁纸不是本地文件或文件不存在：$uri"
    fi
  fi
fi

# 备份 gtk-4.0 目录里 gtk.css / gtk-dark.css 的状态（可能是符号链接）
if [[ ! -f "$BACKUP_DIR/gtk4-symlinks-before.txt" ]]; then
  : > "$BACKUP_DIR/gtk4-symlinks-before.txt"
  for f in gtk.css gtk-dark.css; do
    p="$GTK4_DIR/$f"
    if [[ -L "$p" ]]; then
      printf '%s -> %s\n' "$f" "$(readlink "$p")" >> "$BACKUP_DIR/gtk4-symlinks-before.txt"
    elif [[ -f "$p" ]]; then
      cp -f "$p" "$BACKUP_DIR/gtk4-$f.orig"
      printf '%s regular-file\n' "$f" >> "$BACKUP_DIR/gtk4-symlinks-before.txt"
    else
      printf '%s missing\n' "$f" >> "$BACKUP_DIR/gtk4-symlinks-before.txt"
    fi
  done
  log "已记录 $GTK4_DIR 下 gtk.css / gtk-dark.css 的原始状态。"
fi

ok "备份完成：$BACKUP_DIR"
