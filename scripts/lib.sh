#!/usr/bin/env bash
# 共享函数与路径定义 —— macOS Sequoia Desktop Theme skill
# 只在用户目录安装，不需要 sudo。

# 仓库/技能根目录（本文件位于 <root>/scripts/lib.sh）
SKILL_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# 用户目录（可用环境变量覆盖）
CACHE_DIR="${MACOS_THEME_CACHE:-$HOME/.cache/macos-sequoia-desktop}"
DEPS_DIR="${MACOS_THEME_DEPS:-$HOME/.local/share/macos-sequoia-desktop/deps}"
DATA_DIR="$HOME/.local/share/macos-sequoia-desktop"
BACKUP_DIR="${MACOS_THEME_BACKUP:-$HOME/.config/macos-theme-backup}"
WALLPAPER_DIR="$HOME/.local/share/backgrounds/macos-sequoia"
FONT_DIR="$HOME/.local/share/fonts/SF-Pro"
APPLE_ICON_DIR="$HOME/.local/share/macos-theme"
GTK4_DIR="$HOME/.config/gtk-4.0"

# 固定上游版本（commit SHA），保证可复现；可用环境变量覆盖为其他分支/commit
WHITESUR_GTK_REPO="vinceliuice/WhiteSur-gtk-theme"
WHITESUR_ICON_REPO="vinceliuice/WhiteSur-icon-theme"
WHITESUR_CURSOR_REPO="vinceliuice/WhiteSur-cursors"
WHITESUR_GTK_REF="${WHITESUR_GTK_REF:-d5782652d412137e26fb8ff55b55a5572e4c6995}"
WHITESUR_ICON_REF="${WHITESUR_ICON_REF:-73d8040da51a9ed74e47c7366e7e9ff437601a5c}"
WHITESUR_CURSOR_REF="${WHITESUR_CURSOR_REF:-e190baf618ed95ee217d2fd45589bd309b37672b}"
SF_FONTS_REPO="sahibjotsaggu/San-Francisco-Pro-Fonts"
SF_FONTS_REF="${SF_FONTS_REF:-8bfea09aa6f1139479f80358b2e1e5c6dc991a58}"
WALLPAPERS_REPO="LAYTAT/macOS-Wallpapers"
WALLPAPERS_REF="${WALLPAPERS_REF:-fae15d0c4fc58790bc93de33699e0adbb0ca987f}"

# 本技能会用到的 GNOME 扩展（已测试版本）
EXTENSIONS=(
  "user-theme@gnome-shell-extensions.gcampax.github.com"
  "blur-my-shell@aunetx"
  "rounded-window-corners@fxgn"
  "just-perfection-desktop@just-perfection"
  "logomenu@aryan_k"
)

log()  { printf '\033[1;36m[macos-theme]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[完成]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[警告]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[错误]\033[0m %s\n' "$*" >&2; exit 1; }

have() { command -v "$1" >/dev/null 2>&1; }

ensure_dir() { mkdir -p "$@"; }

require_cmd() {
  local c
  for c in "$@"; do
    have "$c" || die "缺少命令：$c"
  done
}

# 下载到缓存文件（已存在且非空则跳过）
download() {
  local url="$1" dest="$2"
  ensure_dir "$(dirname "$dest")"
  if [[ -s "$dest" ]]; then
    log "使用缓存：$(basename "$dest")"
    return 0
  fi
  log "下载：$url"
  local tmp="${dest}.part.$$"
  if ! curl -fL --retry 3 --retry-delay 2 --connect-timeout 20 -o "$tmp" "$url"; then
    rm -f "$tmp"
    die "下载失败：$url"
  fi
  mv -f "$tmp" "$dest"
}

# 总是重新下载（用于覆盖已有文件）
download_fresh() {
  local url="$1" dest="$2"
  rm -f "$dest"
  download "$url" "$dest"
}

# 把 02-install-deps.sh 生成的本地工具加入 PATH
use_local_deps() {
  if [[ -d "$DEPS_DIR/bin" ]]; then
    export PATH="$DEPS_DIR/bin:$PATH"
  fi
}

# ---------- GNOME 扩展辅助函数（GNOME 50 语法） ----------

ext_schema_dir() {
  echo "$HOME/.local/share/gnome-shell/extensions/$1/schemas"
}

ext_installed() {
  gnome-extensions info "$1" >/dev/null 2>&1
}

ext_state() {
  # 强制英文输出，取 "State: ACTIVE" 中的值（用 Bash 解析避免 pipefail 下 sed|head 的 SIGPIPE 问题）
  local out line
  out="$(LC_ALL=C gnome-extensions info "$1" 2>/dev/null || true)"
  while IFS= read -r line; do
    if [[ "$line" =~ ^[[:space:]]*State:[[:space:]]*(.+)$ ]]; then
      printf '%s\n' "${BASH_REMATCH[1]}"
      return 0
    fi
  done <<< "$out"
  return 0
}

ext_enabled() {
  local list
  list="$(gnome-extensions list --enabled 2>/dev/null || true)"
  grep -qxF "$1" <<< "$list"
}

# 带扩展私有 schema 的 gsettings：ext_gsettings <uuid> <schema> <key> <value>
ext_gsettings() {
  local uuid="$1" schema="$2" key="$3" value="$4"
  local sd
  sd="$(ext_schema_dir "$uuid")"
  if [[ ! -f "$sd/gschemas.compiled" ]]; then
    warn "找不到扩展 schema（是否未安装 $(basename "$uuid")？）：$sd"
    return 1
  fi
  GSETTINGS_SCHEMA_DIR="$sd" gsettings set "$schema" "$key" "$value"
}

# 在当前 dconf 的 enabled-extensions 列表中追加一个 UUID（保留原有顺序）
enabled_extensions_add() {
  local uuid="$1"
  local cur
  cur="$(gsettings get org.gnome.shell enabled-extensions)"
  local new
  new="$(python3 - "$cur" "$uuid" <<'PY'
import ast, sys
lst = ast.literal_eval(sys.argv[1])
u = sys.argv[2]
if u not in lst:
    lst.append(u)
print("[" + ", ".join("'%s'" % x for x in lst) + "]")
PY
)"
  gsettings set org.gnome.shell enabled-extensions "$new"
}

# 从 enabled-extensions 中移除一个 UUID
enabled_extensions_remove() {
  local uuid="$1"
  local cur
  cur="$(gsettings get org.gnome.shell enabled-extensions)"
  local new
  new="$(python3 - "$cur" "$uuid" <<'PY'
import ast, sys
lst = ast.literal_eval(sys.argv[1])
u = sys.argv[2]
lst = [x for x in lst if x != u]
print("[" + ", ".join("'%s'" % x for x in lst) + "]")
PY
)"
  gsettings set org.gnome.shell enabled-extensions "$new"
}
