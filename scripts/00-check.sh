#!/usr/bin/env bash
# 步骤 00：检查环境（只读，不修改任何设置）
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

log "检查环境……"
[[ "$(uname -s)" == "Linux" ]] || die "此技能仅支持 Linux 桌面。"
require_cmd gsettings
use_local_deps
require_cmd gdbus
require_cmd curl
require_cmd tar
require_cmd python3

if [[ -n "${XDG_CURRENT_DESKTOP:-}" && "${XDG_CURRENT_DESKTOP}" != *GNOME* && "${XDG_CURRENT_DESKTOP}" != *Unity* ]]; then
  warn "当前桌面为 ${XDG_CURRENT_DESKTOP}，本技能面向 GNOME Shell / Ubuntu。"
fi

if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" && -z "${XDG_RUNTIME_DIR:-}" ]]; then
  warn "未检测到 D-Bus 会话环境；请在桌面图形会话的终端中运行本技能。"
fi

SHELL_VERSION="$(gnome-shell --version 2>/dev/null || echo 'unknown')"
log "GNOME Shell：${SHELL_VERSION}"
case "${SHELL_VERSION}" in
  *" 50."*|*" 49."*|*" 48."*|*" 47."*|*" 46."*|*" 45."*|*" 44."*|*" 43."*|*" 42."*)
    ;;
  *)
    warn "本技能在 GNOME Shell 50.1 上测试通过；其他版本可能需要调整 WhiteSur 主题或扩展版本。"
    ;;
esac

if [[ "${XDG_SESSION_TYPE:-}" == "wayland" ]]; then
  log "会话类型：Wayland${WAYLAND_DISPLAY:+（$WAYLAND_DISPLAY）}"
else
  log "会话类型：${XDG_SESSION_TYPE:-unknown}"
fi

if have sudo && sudo -n true 2>/dev/null; then
  log "检测到免密 sudo，但本技能仍然只往用户目录安装（更安全，不污染系统）。"
else
  log "未检测到免密 sudo：将以纯用户目录方式安装，无需系统包管理器权限。"
fi

for tool in sassc glib-compile-resources xmllint gtk-update-icon-cache fc-cache; do
  if have "$tool"; then
    log "已存在命令：$tool"
  else
    warn "缺少命令：$tool（步骤 02 会尝试用 apt-get download 下载到用户目录）"
  fi
done

if have apt-get && have dpkg-deb; then
  log "apt-get / dpkg-deb 可用，可以在不输入密码的情况下下载并解包构建依赖。"
else
  warn "没有 apt-get 或 dpkg-deb：请自行准备 sassc、glib-compile-resources、xmllint。"
fi

ok "环境检查完成。提醒：Wayland 下美化过程中无需也不能原地重启 GNOME Shell，请勿注销/登出。"
