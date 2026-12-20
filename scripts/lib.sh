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

# ---------- Dock“显示应用程序”图标（macOS Launchpad 风格） ----------
# WhiteSur 的 Shell 主题通过 .show-apps-icon 的 background-image 绘制该图标，
# 但图标主题里的 view-app-grid-symbolic.svg 会再叠加 9 个圆点，导致看起来像
# “灰底彩色圆点”。这里把 Shell 主题背景图换成 Launchpad SVG，并把对应的
# 符号图标置空，避免叠加。浅色/深色主题与图标目录都会处理。
install_dock_launchpad_icon() {
  local asset="$SKILL_ROOT/assets/dock-launchpad.svg"
  local blank="$SKILL_ROOT/assets/empty-symbolic.svg"
  if [[ ! -f "$asset" || ! -f "$blank" ]]; then
    warn "缺少 Dock Launchpad 图标资源：$asset / $blank"
    return 1
  fi

  local changed=0
  local theme dir
  for theme in WhiteSur-Light WhiteSur-Dark; do
    dir="$HOME/.themes/$theme/gnome-shell/assets"
    if [[ -d "$dir" ]]; then
      cp -f "$asset" "$dir/view-app-grid.svg"
      changed=1
    fi
  done

  local icon
  for icon in WhiteSur WhiteSur-dark; do
    dir="$HOME/.local/share/icons/$icon/actions/symbolic"
    if [[ -d "$dir" ]]; then
      cp -f "$blank" "$dir/view-app-grid-symbolic.svg"
      changed=1
    fi
  done
  # WhiteSur-light 通常是指向 WhiteSur 的符号链接；若它是独立目录也一并处理
  dir="$HOME/.local/share/icons/WhiteSur-light/actions/symbolic"
  if [[ -d "$dir" && ! -L "$HOME/.local/share/icons/WhiteSur-light/actions" ]]; then
    cp -f "$blank" "$dir/view-app-grid-symbolic.svg"
    changed=1
  fi

  if [[ "$changed" -eq 1 ]]; then
    if have gtk4-update-icon-cache; then
      gtk4-update-icon-cache -f -t "$HOME/.local/share/icons/WhiteSur-light" >/dev/null 2>&1 || true
      gtk4-update-icon-cache -f -t "$HOME/.local/share/icons/WhiteSur-dark" >/dev/null 2>&1 || true
    fi
    log "已将 Dock“显示应用程序”图标替换为 macOS Launchpad 风格。"
  else
    warn "未找到 WhiteSur 主题/图标目录，跳过 Dock Launchpad 图标替换。"
  fi
}

# ---------- 修复部分第三方应用图标缺失 ----------
# 某些应用把图标装在 hicolor 的非标准尺寸目录（如 1024x1024/apps、
# 1104x1104/apps），这些目录不在系统 hicolor/index.theme 中；或用户目录的
# .desktop 覆盖文件写了不存在的 Icon 名。结果在切换图标主题后这些应用会
# 显示 image-missing（禁止符号）。此函数调用 repair-app-icons.py，把真实
# 图标复制到 ~/.local/share/icons/hicolor 的标准目录并刷新缓存。
repair_missing_app_icons() {
  local script="$SKILL_ROOT/scripts/repair-app-icons.py"
  [[ -f "$script" ]] || { warn "缺少脚本：$script"; return 0; }
  local py=""
  local cand
  for cand in /usr/bin/python3 python3; do
    if have "$cand" && "$cand" -c 'import gi; gi.require_version("Gtk", "4.0"); from gi.repository import Gtk' >/dev/null 2>&1; then
      py="$cand"
      break
    fi
  done
  if [[ -z "$py" ]]; then
    warn "未找到带 GTK4 PyGObject 的 Python，跳过第三方应用图标修复。"
    return 0
  fi
  local out
  if out="$("$py" "$script" 2>&1)"; then
    if [[ -n "$out" ]]; then
      while IFS= read -r line; do
        [[ -n "$line" ]] && log "图标修复：${line#repair-app-icons: }"
      done <<< "$out"
    fi
  else
    warn "修复第三方应用图标失败：$out"
  fi
}
