#!/usr/bin/env bash
# 在 macOS 风格浅色（Light）/ 深色（Dark）外观之间切换（WhiteSur 主题 + Sequoia 壁纸）
# 用法：macos-theme-mode [light|dark|toggle]
set -euo pipefail

mode="${1:-toggle}"
cur="$(gsettings get org.gnome.desktop.interface color-scheme | tr -d "'")"
case "$mode" in
  light|Light|day)   target=light ;;
  dark|Dark|night)   target=dark ;;
  toggle|"")
    if [[ "$cur" == "prefer-dark" ]]; then target=light; else target=dark; fi ;;
  *) echo "用法: $(basename "$0") [light|dark|toggle]" >&2; exit 2 ;;
esac

UT_SCHEMA_DIR="$HOME/.local/share/gnome-shell/extensions/user-theme@gnome-shell-extensions.gcampax.github.com/schemas"
shell_theme() {
  if [[ -f "$UT_SCHEMA_DIR/gschemas.compiled" ]]; then
    GSETTINGS_SCHEMA_DIR="$UT_SCHEMA_DIR" gsettings set org.gnome.shell.extensions.user-theme name "$1"
  fi
}

LOGO_SCHEMA_DIR="$HOME/.local/share/gnome-shell/extensions/logomenu@aryan_k/schemas"
logo_menu_icon() {
  if [[ -f "$LOGO_SCHEMA_DIR/gschemas.compiled" && -f "$HOME/.local/share/macos-theme/$1" ]]; then
    GSETTINGS_SCHEMA_DIR="$LOGO_SCHEMA_DIR" gsettings set \
      org.gnome.shell.extensions.logo-menu custom-icon-path "$HOME/.local/share/macos-theme/$1"
  fi
}

file_uri() {
  python3 -c 'import pathlib,sys; print(pathlib.Path(sys.argv[1]).as_uri())' "$1"
}

GTK4="$HOME/.config/gtk-4.0"
BG="$HOME/.local/share/backgrounds/macos-sequoia"

if [[ "$target" == light ]]; then
  gsettings set org.gnome.desktop.interface color-scheme 'default'
  gsettings set org.gnome.desktop.interface gtk-theme 'WhiteSur-Light'
  gsettings set org.gnome.desktop.interface icon-theme 'WhiteSur-light'
  if [[ -f "$BG/macos-sequoia-light.jpg" ]]; then
    gsettings set org.gnome.desktop.background picture-uri "$(file_uri "$BG/macos-sequoia-light.jpg")"
  fi
  shell_theme 'WhiteSur-Light'
  logo_menu_icon 'apple-logo-light.svg'
else
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
  gsettings set org.gnome.desktop.interface gtk-theme 'WhiteSur-Dark'
  gsettings set org.gnome.desktop.interface icon-theme 'WhiteSur-dark'
  if [[ -f "$BG/macos-sequoia-dark.jpg" ]]; then
    gsettings set org.gnome.desktop.background picture-uri "$(file_uri "$BG/macos-sequoia-dark.jpg")"
    gsettings set org.gnome.desktop.screensaver picture-uri "$(file_uri "$BG/macos-sequoia-dark.jpg")"
  fi
  shell_theme 'WhiteSur-Dark'
  logo_menu_icon 'apple-logo-dark.svg'
fi

# libadwaita：gtk.css 指向浅色样式，gtk-dark.css 指向深色样式
if [[ -f "$GTK4/gtk-Light.css" ]]; then ln -sfn "$GTK4/gtk-Light.css" "$GTK4/gtk.css"; fi
if [[ -f "$GTK4/gtk-Dark.css" ]]; then ln -sfn "$GTK4/gtk-Dark.css" "$GTK4/gtk-dark.css"; fi

echo "已切换到 macOS 风格${target}模式"
