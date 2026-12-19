#!/usr/bin/env bash
# 步骤 02：准备主题构建依赖（sassc / glib-compile-resources / xmllint）
# 无需 sudo：apt-get download 只下载 .deb 到当前目录，再用 dpkg-deb 解包到用户目录。
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
use_local_deps

missing=()
for tool in sassc glib-compile-resources xmllint; do
  have "$tool" || missing+=("$tool")
done

if ((${#missing[@]} == 0)); then
  ok "构建依赖已齐全：sassc、glib-compile-resources、xmllint"
  exit 0
fi

log "缺少：${missing[*]}；准备在用户目录安装……"
require_cmd apt-get
require_cmd dpkg-deb
require_cmd curl

ensure_dir "$CACHE_DIR/debs" "$DEPS_DIR/root" "$DEPS_DIR/bin"
rm -f "$CACHE_DIR/debs"/*.deb

log "下载构建依赖 .deb（不需要 sudo）……"
if ! (cd "$CACHE_DIR/debs" && apt-get download sassc libsass1 libgio-2.0-dev-bin libxml2-utils); then
  die "apt-get download 失败。请检查网络/apt 源；或手动安装 sassc、libglib2.0-dev-bin（提供 glib-compile-resources）、libxml2-utils。"
fi

for deb in "$CACHE_DIR/debs"/*.deb; do
  dpkg-deb -x "$deb" "$DEPS_DIR/root"
done

for tool in sassc glib-compile-resources xmllint; do
  real="$DEPS_DIR/root/usr/bin/$tool"
  [[ -x "$real" ]] || die "解包后未找到可执行文件：$real"
  wrapper="$DEPS_DIR/bin/$tool"
  {
    echo '#!/usr/bin/env bash'
    echo "export LD_LIBRARY_PATH=\"$DEPS_DIR/root/usr/lib/x86_64-linux-gnu:$DEPS_DIR/root/usr/lib\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}\""
    echo "exec \"$real\" \"\$@\""
  } > "$wrapper"
  chmod +x "$wrapper"
done

# gtk-update-icon-cache 缺失时提供空操作占位，避免图标主题安装脚本中断
if ! have gtk-update-icon-cache; then
  printf '#!/usr/bin/env bash\nexit 0\n' > "$DEPS_DIR/bin/gtk-update-icon-cache"
  chmod +x "$DEPS_DIR/bin/gtk-update-icon-cache"
  warn "系统缺少 gtk-update-icon-cache，已创建占位脚本（图标仍可使用，只是暂不更新缓存）。"
fi

use_local_deps
sassc --version >/dev/null 2>&1 || die "sassc 无法运行，请检查依赖解包。"
glib-compile-resources --version >/dev/null 2>&1 || die "glib-compile-resources 无法运行，请检查依赖解包。"
xmllint --version >/dev/null 2>&1 || die "xmllint 无法运行，请检查依赖解包。"

ok "构建依赖已安装到用户目录：$DEPS_DIR/bin"
