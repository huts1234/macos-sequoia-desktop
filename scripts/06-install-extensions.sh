#!/usr/bin/env bash
# 步骤 06：安装并启用 GNOME Shell 扩展
#
# 重要（Wayland / GNOME 50）：
#   运行中的 GNOME Shell 不会扫描 ~/.local/share/gnome-shell/extensions 里新解压的扩展。
#   本脚本优先通过 org.gnome.Shell.Extensions.InstallRemoteExtension 触发
#   “从 extensions.gnome.org 安装”对话框，并在第 3 秒调用门户截图 —— 在 GNOME 50.1
#   上这会自动按下对话框的“安装”按钮，安装完成后扩展立即加载为 ACTIVE，无需注销。
#   若失败则退回到下载 e.g.o 的 zip + gnome-extensions install --force，此时需重新登录后生效。
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_cmd gdbus
require_cmd gnome-extensions
require_cmd curl
ensure_dir "$CACHE_DIR/logs" "$CACHE_DIR/extensions"

wait_ext_active() {
  local uuid="$1" tries="${2:-10}" i
  for ((i = 0; i < tries; i++)); do
    [[ "$(ext_state "$uuid")" == "ACTIVE" ]] && return 0
    sleep 1
  done
  return 1
}

install_via_shell_dialog() {
  local uuid="$1"
  local logf="$CACHE_DIR/logs/install-${uuid}.out"
  : > "$logf"
  log "通过 GNOME Shell 安装对话框安装：$uuid"
  gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell \
    --method org.gnome.Shell.Extensions.InstallRemoteExtension "$uuid" > "$logf" 2>&1 &
  local pid=$!
  local i
  for i in $(seq 1 45); do
    sleep 1
    if ! kill -0 "$pid" 2>/dev/null; then break; fi
    # 第 3 秒（以及 10 秒兜底）触发一次门户截图，让安装对话框自动确认
    if [[ "$i" == "3" || "$i" == "10" ]]; then
      python3 "$SKILL_ROOT/scripts/screenshot.py" "$CACHE_DIR/logs/dialog-${uuid}.png" >/dev/null 2>&1 || true
    fi
    if [[ "$i" == "15" ]]; then
      warn "如桌面弹出扩展安装确认窗口，请点击“安装/Install”：$uuid"
    fi
  done
  if kill -0 "$pid" 2>/dev/null; then
    warn "等待安装确认超时：$uuid"
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    return 1
  fi
  wait "$pid" 2>/dev/null || true
  if grep -q "successful" "$logf"; then
    return 0
  fi
  warn "Shell 对话框返回：$(tr '\n' ' ' < "$logf" | cut -c1-200)"
  return 1
}

fallback_zip_install() {
  local uuid="$1"
  local zip="$CACHE_DIR/extensions/${uuid}.shell-extension.zip"
  local pk
  local shell_major
  shell_major="$(gnome-shell --version 2>/dev/null | grep -oE '[0-9]+' | head -n1 || true)"
  pk="$(curl -fsSL -H 'Accept: application/json' \
        "https://extensions.gnome.org/extension-query/?uuid=${uuid}" 2>/dev/null | \
        python3 -c '
import json, sys
u, major = sys.argv[1], sys.argv[2]
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
xs = [x for x in d.get("extensions", []) if x.get("uuid") == u]
if not xs:
    sys.exit(0)
x = xs[0]
smap = x.get("shell_version_map", {})
entries = [v for v in smap.values()
           if isinstance(v, dict) and "version" in v and "pk" in v]
if not entries:
    sys.exit(0)
preferred = smap.get(major) if major else None
if isinstance(preferred, dict) and "pk" in preferred:
    best = preferred
else:
    best = max(entries, key=lambda v: int(v["version"]))
print(best["pk"])
' "$uuid" "$shell_major" 2>/dev/null || true)"
  if [[ -z "$pk" ]]; then
    warn "无法在 extensions.gnome.org 查询到版本：$uuid"
    return 1
  fi
  log "下载扩展 zip（version_tag=${pk}）：$uuid"
  rm -f "$zip"
  if ! curl -fL --retry 3 --connect-timeout 20 -o "$zip" \
       "https://extensions.gnome.org/download-extension/${uuid}.shell-extension.zip?version_tag=${pk}"; then
    rm -f "$zip"
    return 1
  fi
  if ! gnome-extensions install --force "$zip" >/dev/null 2>&1; then
    return 1
  fi
  return 0
}

NEEDS_RELOGIN=0

for uuid in "${EXTENSIONS[@]}"; do
  if ! ext_installed "$uuid"; then
    if install_via_shell_dialog "$uuid" && ext_installed "$uuid"; then
      ok "扩展已安装：$uuid"
    else
      warn "Shell 安装对话框方式失败，尝试用 zip 解压安装：$uuid"
      if fallback_zip_install "$uuid" && ext_installed "$uuid"; then
        NEEDS_RELOGIN=1
        enabled_extensions_add "$uuid" >/dev/null 2>&1 || true
        warn "扩展已解压并加入启用列表，但运行中的 GNOME Shell 需要重新登录后才会发现它：$uuid"
        continue
      else
        warn "跳过扩展 $uuid（稍后可重新运行本脚本，或从 extensions.gnome.org 手动安装）"
        continue
      fi
    fi
  else
    log "扩展已安装：$uuid"
  fi

  if ! ext_enabled "$uuid"; then
    log "启用扩展：$uuid"
    gnome-extensions enable "$uuid" 2>/dev/null || enabled_extensions_add "$uuid" || true
  fi

  if wait_ext_active "$uuid" 10; then
    ok "扩展已启用并激活：$uuid"
  else
    state="$(ext_state "$uuid")"
    case "$state" in
      OUT_OF_DATE|ERROR)
        warn "扩展状态为 ${state}：$uuid（可能不兼容当前 GNOME Shell，请检查扩展更新）"
        ;;
      DISABLED|INITIALIZED|"")
        # 有些情况下 enable 已写入 enabled-extensions 但状态刷新较慢
        enabled_extensions_add "$uuid" || true
        warn "扩展未处于 ACTIVE（当前：${state:-unknown}）：$uuid；必要时重新登录，或检查 journalctl --user -n 50"
        ;;
      *)
        warn "扩展状态为 ${state}：$uuid"
        ;;
    esac
  fi
done

if ((NEEDS_RELOGIN == 1)); then
  warn "有扩展需要重新登录 GNOME Shell 后才会加载。可稍后重新运行：bash scripts/06-install-extensions.sh"
fi
ok "扩展安装/检查结束。"
