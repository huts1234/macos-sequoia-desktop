# 故障排查与原理说明

本文记录在 **Ubuntu 26.04.1 / GNOME Shell 50.1 / Wayland / 无免密 sudo** 上封装与验证本技能时遇到的坑和排查方法。

## 0. 快速定位

```bash
# 当前是否 Wayland / 什么 GNOME 版本
echo "$XDG_SESSION_TYPE $WAYLAND_DISPLAY $XDG_CURRENT_DESKTOP"
gnome-shell --version

# 查看各步日志
ls -la ~/.cache/macos-sequoia-desktop/logs/
tail -n 50 ~/.cache/macos-sequoia-desktop/logs/whitesur-gtk.log

# 扩展状态与最近报错
for u in user-theme@gnome-shell-extensions.gcampax.github.com blur-my-shell@aunetx \
         rounded-window-corners@fxgn just-perfection-desktop@just-perfection logomenu@aryan_k; do
  printf '%s -> ' "$u"
  LC_ALL=C gnome-extensions info "$u" 2>&1 | grep -E 'State|Enabled' | tr '\n' ' '; echo
done
journalctl --user -n 80 --no-pager
```

> 运行中的 GNOME Shell 不会原地重启；不要尝试 `killall gnome-shell`、`gnome-shell --replace` 或注销当前会话。

## 1. 环境与权限

### `sudo: a terminal is required` / `apt-get install` 要密码

本技能**不需要 sudo**。`scripts/02-install-deps.sh` 用：

```bash
cd ~/.cache/macos-sequoia-desktop/debs
apt-get download sassc libsass1 libgio-2.0-dev-bin libxml2-utils
for deb in *.deb; do dpkg-deb -x "$deb" ~/.local/share/macos-sequoia-desktop/deps/root; done
```

`apt-get download` 只下载 `.deb` 到当前目录，不需要 root；再用 `dpkg-deb -x` 解包到用户目录。千万不要让脚本或智能体改用 `sudo apt-get install`。

### 缺少 `glib-compile-resources`

Ubuntu 26.04 上它在 **`libgio-2.0-dev-bin`** 包里；不要下 `libglib2.0-dev-bin`（只含 GIR 相关工具）。检查：

```bash
ls -la ~/.local/share/macos-sequoia-desktop/deps/root/usr/bin/glib-compile-resources
~/.local/share/macos-sequoia-desktop/deps/bin/glib-compile-resources --version
```

### `sassc` 报错找不到 `libsass.so.1`

`scripts/02-install-deps.sh` 生成的 `deps/bin/sassc` 包装脚本会导出 `LD_LIBRARY_PATH` 指向 `deps/root/usr/lib/x86_64-linux-gnu`。如果你手动运行 `install.sh`，请确保：

```bash
export PATH="$HOME/.local/share/macos-sequoia-desktop/deps/bin:$PATH"
sassc --version   # 应正常输出版本
```

`scripts/03-install-theme.sh` 已经在内部设置 `PATH="...deps/bin:$PATH"`。

### `apt-get download` 下载失败

- 检查网络和 `/etc/apt/sources.list*`；先运行 `apt-get update`（不需要 sudo 也可更新本地索引？若权限不足则跳过，直接重试 `apt-get download`）。
- 也可以手动在 packages.ubuntu.com 下载上述 4 个 `.deb`，依次 `dpkg-deb -x` 到 `deps/root`，再重新运行 `scripts/02-install-deps.sh`（它会跳过已齐全的工具或重新生成 wrapper）。
- 如果系统本身已经有 `sassc`、`glib-compile-resources`、`xmllint`，`02` 会直接跳过。

## 2. 主题构建与外观

### WhiteSur 构建失败

查看 `~/.cache/macos-sequoia-desktop/logs/whitesur-gtk.log`。常见原因：

- 依赖 PATH 没有包含 `deps/bin` → 重跑 `scripts/02-install-deps.sh` 再跑 `03`。
- 下载 GitHub tarball 超时 → 重跑 `03`（会复用已下载的缓存，只重下缺失的）。
- 卡在 ImageMagick / 缺 `convert` → 本技能**不传 `-b`**，默认 `background="blank"`，不需要 ImageMagick；不要手动加 `-b`。

已验证的 GTK/Shell 构建命令（脚本里就是这一条）：

```bash
cd ~/.cache/macos-sequoia-desktop/src/WhiteSur-gtk-theme
PATH="$HOME/.local/share/macos-sequoia-desktop/deps/bin:$PATH" bash install.sh \
  -c light -c dark -t default -o normal -a normal -s standard \
  --black -l --shell -i apple -p 30
```

### 浅色主题下顶栏右上角状态图标是白色 / 看不清

WhiteSur-Light 默认的面板状态图标样式在浅色顶栏上可能仍为浅色。`scripts/03-install-theme.sh` 会向 `~/.themes/WhiteSur-Light/gnome-shell/gnome-shell.css` 末尾追加（带唯一标记，幂等）：

```css
/* macOS Sequoia skill: dark status icons on light panel */
#panel .system-status-icon, #panel .panel-button .system-status-icon { -st-icon-style: symbolic !important; color: #363636 !important; }
```

如果没生效：

```bash
tail -n 3 ~/.themes/WhiteSur-Light/gnome-shell/gnome-shell.css
# 强制 User Themes 重新加载：
UT="$HOME/.local/share/gnome-shell/extensions/user-theme@gnome-shell-extensions.gcampax.github.com/schemas"
GSETTINGS_SCHEMA_DIR="$UT" gsettings set org.gnome.shell.extensions.user-theme name "''"
GSETTINGS_SCHEMA_DIR="$UT" gsettings set org.gnome.shell.extensions.user-theme name 'WhiteSur-Light'
```

或者直接重跑 `bash scripts/07-apply-settings.sh`（当当前 Shell 主题已是 `WhiteSur-Light` 时，脚本会先设为空串再设回以强制刷新）。

### 部分第三方应用图标变成“禁止符号”/缺失图标

原因：部分应用把图标装在 `hicolor/1024x1024/apps`、`hicolor/1104x1104/apps` 等非标准尺寸目录，这些目录不在系统 `/usr/share/icons/hicolor/index.theme` 的 `Directories=` 列表中，GTK/Shell 查不到；或者 `~/.local/share/applications/*.desktop` 覆盖文件的 `Icon=` 名在图标主题中不存在（系统同名 `.desktop` 用的是另一个有效名字）。

`scripts/07-apply-settings.sh` 会在重载 Shell 主题前调用 `scripts/repair-app-icons.py`：

- 扫描系统、用户、snap、flatpak 的 `.desktop` 文件；
- 对无法解析的 `Icon=`，先在 `hicolor` / `/usr/share/icons` / `/usr/share/pixmaps` 中按文件名查找真实图标（包括未登记尺寸目录）；
- 找不到时回退到同名系统 `.desktop` 或同 `StartupWMClass` 的 `.desktop` 的 Icon；
- 复制到 `~/.local/share/icons/hicolor/512x512/apps/<Icon名>.png`（SVG 放 `scalable/apps/`），必要时用 GdkPixbuf 把 `.ico` 转成 PNG，然后执行 `gtk4-update-icon-cache -f -t ~/.local/share/icons/hicolor`；
- 复制过的文件路径记录在 `~/.local/share/macos-sequoia-desktop/repaired-app-icons.txt`，`restore.sh --purge` 会一并删除。

修复后如果 Shell 仍缓存旧图标，执行：

```bash
bash scripts/07-apply-settings.sh
~/.local/bin/macos-theme-mode dark && ~/.local/bin/macos-theme-mode light
```

检查某个图标是否已被解析：

```bash
/usr/bin/python3 - <<'PY'
import gi
gi.require_version('Gtk','4.0')
from gi.repository import Gtk
t = Gtk.IconTheme.new(); t.set_theme_name('WhiteSur-light')
for name in ('deepseek-harness', 'panda-desktop', 'ai.opencode'):
    p = t.lookup_icon(name, None, 64, 1, Gtk.TextDirection.NONE, 0)
    print(name, '->', p.get_file().get_path() if p and p.get_file() else None)
PY
```

### Dock“显示应用程序”图标是灰底彩色圆点 / 不是 macOS Launchpad

原因：WhiteSur Shell 主题的 `.show-apps .show-apps-icon` 用 `background-image: url("assets/view-app-grid.svg")` 绘制九宫格背景，同时 Ubuntu Dock 还会把图标主题里的 `view-app-grid-symbolic.svg`（9 个圆点）画在前景；两者叠加后看起来就是“灰底圆角方块 + 9 个带白点的彩色圆点”。

本技能的 `install_dock_launchpad_icon`（`scripts/lib.sh`）会：

- 把 `assets/dock-launchpad.svg` 复制到 `~/.themes/WhiteSur-{Light,Dark}/gnome-shell/assets/view-app-grid.svg`；
- 把 `~/.local/share/icons/{WhiteSur,WhiteSur-dark}/actions/symbolic/view-app-grid-symbolic.svg` 替换为 `assets/empty-symbolic.svg`（透明，避免圆点叠加）。

如果图标仍显示旧样式（例如升级/重装 WhiteSur 后），重跑：

```bash
bash scripts/07-apply-settings.sh
```

脚本会重新写入图标、更新图标缓存，并把 User Themes 主题名设为空再设回 `WhiteSur-Light` 以重载样式；若 Shell 仍缓存旧纹理，执行 `~/.local/bin/macos-theme-mode dark && ~/.local/bin/macos-theme-mode light` 或重新登录一次。检查文件：

```bash
head -c 80 ~/.themes/WhiteSur-Light/gnome-shell/assets/view-app-grid.svg
wc -c ~/.local/share/icons/WhiteSur/actions/symbolic/view-app-grid-symbolic.svg  # 应为 ~85 字节的透明 SVG
```

### 浅色模式下 libadwaita / GTK4 应用仍是深色

WhiteSur 的 `install.sh -l` 默认把 `~/.config/gtk-4.0/gtk.css` 指向 `gtk-Dark.css`。正确链接：

```bash
ln -sfn ~/.config/gtk-4.0/gtk-Light.css ~/.config/gtk-4.0/gtk.css
ln -sfn ~/.config/gtk-4.0/gtk-Dark.css ~/.config/gtk-4.0/gtk-dark.css
```

`03` 和 `macos-theme-mode` 都会维护这两个链接。检查：

```bash
ls -la ~/.config/gtk-4.0/gtk.css ~/.config/gtk-4.0/gtk-dark.css
```

### 左上角出现两个 Apple / 两个图标

Logo Menu 的 `show-activities-button` 默认可能显示 Activities 图标，而 WhiteSur Shell 主题（`-i apple`）自带 Apple 图标。设置：

```bash
LMS="$HOME/.local/share/gnome-shell/extensions/logomenu@aryan_k/schemas"
GSETTINGS_SCHEMA_DIR="$LMS" gsettings set org.gnome.shell.extensions.logo-menu show-activities-button false
GSETTINGS_SCHEMA_DIR="$LMS" gsettings set org.gnome.shell.extensions.logo-menu use-custom-icon true
GSETTINGS_SCHEMA_DIR="$LMS" gsettings set org.gnome.shell.extensions.logo-menu custom-icon-path "$HOME/.local/share/macos-theme/apple-logo-light.svg"
GSETTINGS_SCHEMA_DIR="$LMS" gsettings set org.gnome.shell.extensions.logo-menu symbolic-icon false
```

### Apple 图标颜色不对 / 深色模式下看不见

- 图标源文件是 `~/.local/share/macos-theme/apple-logo-light.svg`（`#363636`）和 `apple-logo-dark.svg`（`#ffffff`）。
- 注意 WhiteSur `activities.svg` 的 `<path>` 带内联 `style="display:inline;fill:#333;..."`，只改 `<svg fill=...>` 不生效；必须替换路径里的 `fill:#333`。本仓库 `assets/` 里的 SVG 已处理好。
- Logo Menu 的 `custom-icon-path` 在深色模式下必须指向 `apple-logo-dark.svg`；`macos-theme-mode dark` 会自动切换。如果手动改了主题没换图标路径，深色顶栏上的深色 Apple 会“消失”。
- 检查当前值：

```bash
LMS="$HOME/.local/share/gnome-shell/extensions/logomenu@aryan_k/schemas"
GSETTINGS_SCHEMA_DIR="$LMS" gsettings get org.gnome.shell.extensions.logo-menu custom-icon-path
```

### `gsettings` 报 “No such schema ...”

扩展的 schema 是各扩展私有编译的，必须把 `GSETTINGS_SCHEMA_DIR` 指向扩展的 `schemas` 目录：

```bash
# 例：User Themes
GSETTINGS_SCHEMA_DIR="$HOME/.local/share/gnome-shell/extensions/user-theme@gnome-shell-extensions.gcampax.github.com/schemas" \
  gsettings get org.gnome.shell.extensions.user-theme name

# 例：Blur my Shell 子 schema
GSETTINGS_SCHEMA_DIR="$HOME/.local/share/gnome-shell/extensions/blur-my-shell@aunetx/schemas" \
  gsettings get org.gnome.shell.extensions.blur-my-shell.panel blur
```

### gsettings schema / key 名称对应表

| 扩展 / 组件 | 目录 | schema | 备注 |
| --- | --- | --- | --- |
| User Themes | `user-theme@gnome-shell-extensions.gcampax.github.com` | `org.gnome.shell.extensions.user-theme` | `name` |
| Blur my Shell | `blur-my-shell@aunetx` | `org.gnome.shell.extensions.blur-my-shell` | 子 schema：`.panel`、`.dash-to-dock`、`.overview`、`.popup`、`.appfolder`、`.applications` |
| Rounded Window Corners Reborn | `rounded-window-corners@fxgn` | `org.gnome.shell.extensions.rounded-window-corners-reborn` | 带 `-reborn`；键 `global-rounded-corner-settings`（类型 `a{sv}`）、`skip-libadwaita-app` |
| Just Perfection | `just-perfection-desktop@just-perfection` | `org.gnome.shell.extensions.just-perfection` | 保持默认配置 |
| Logo Menu | `logomenu@aryan_k` | `org.gnome.shell.extensions.logo-menu` | schema 是 `logo-menu`，不是 `logomenu` |
| Ubuntu Dock / Dash to Dock | 系统扩展 | `org.gnome.shell.extensions.dash-to-dock` | 不需要额外 `GSETTINGS_SCHEMA_DIR` |

### Rounded Window Corners Reborn 的 `global-rounded-corner-settings` 怎么改

这是一个 `a{sv}` 字典，逐项 `gsettings set` 不方便，可整体设置：

```bash
RWC="$HOME/.local/share/gnome-shell/extensions/rounded-window-corners@fxgn/schemas"
GSETTINGS_SCHEMA_DIR="$RWC" gsettings set \
  org.gnome.shell.extensions.rounded-window-corners-reborn global-rounded-corner-settings \
  "{'padding': <{'left': <uint32 1>, 'right': <uint32 1>, 'top': <uint32 1>, 'bottom': <uint32 1>}>, 'keepRoundedCorners': <{'maximized': <false>, 'fullscreen': <false>}>, 'borderRadius': <uint32 15>, 'smoothing': <0>, 'borderColor': <[0.5, 0.5, 0.5, 1.0]>, 'enabled': <true>}"
```

## 3. GNOME 扩展安装（最常踩坑）

### 为什么 `gnome-extensions install fs.zip` 后扩展没出现？

运行中的 GNOME Shell 不会重新扫描 `~/.local/share/gnome-shell/extensions/`。在 GNOME 50 上：

- `org.gnome.Shell.Extensions.ReloadExtension` 不可用/无法刷新；
- `Eval` 被禁用；
- 因此本地 `gnome-extensions install` 解压后必须**重新登录**，Shell 才能发现扩展。

本技能的 `scripts/06-install-extensions.sh` 优先使用 Shell 官方远程安装对话框：

```bash
gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell \
  --method org.gnome.Shell.Extensions.InstallRemoteExtension "<uuid>"
```

它会阻塞并弹出“安装扩展”确认框。GNOME 50.1 上已验证：后台启动该调用后，约第 3 秒用 `xdg-desktop-portal` 截一张桌面图，会自动触发对话框的“安装”按钮，D-Bus 返回 `('successful',)`，扩展立即安装并加载为 ACTIVE，无需注销。`06` 会在第 3 秒、第 10 秒各截一次；第 15 秒打印提示让用户可手动点击；最多等 45 秒。

排查：

```bash
cat ~/.cache/macos-sequoia-desktop/logs/install-<uuid>.out
ls -la ~/.cache/macos-sequoia-desktop/logs/dialog-*.png
```

如果终端一直挂起且桌面没有弹窗：按 `Ctrl+C` 或等脚本超时；确保你在**当前图形会话**的终端中运行（`DBUS_SESSION_BUS_ADDRESS`、`XDG_RUNTIME_DIR` 正确），`gnome-extensions info <uuid>` 能看到扩展。

### zip 兜底后扩展仍不是 ACTIVE

`06` 的兜底流程会：

1. 调用 `https://extensions.gnome.org/extension-query/?uuid=<uuid>`（必须带 `Accept: application/json`）；
2. 优先取 `shell_version_map` 中当前主版本（如 `"50"`）的 `pk`，没有则取 `version` 最大值对应的 `pk`；
3. 下载 `https://extensions.gnome.org/download-extension/<uuid>.shell-extension.zip?version_tag=<pk>`；
4. `gnome-extensions install --force <zip>` 并写入 `enabled-extensions`。

此路径必须**重新登录 GNOME 会话**后 Shell 才会扫描到扩展；重新登录后运行：

```bash
bash scripts/06-install-extensions.sh   # 或
bash scripts/07-apply-settings.sh
```

### 扩展状态为 OUT_OF_DATE 或 ERROR

- `OUT_OF_DATE`：扩展声明的 GNOME Shell 版本不兼容。到 extensions.gnome.org 查看该扩展是否已更新支持 GNOME 50；或更新 `lib.sh` 中固定 ref 后重跑（`WHITESUR_*` 只影响主题，扩展由 e.g.o 最新版决定）。
- `ERROR`：看 `journalctl --user -n 80 --no-pager`，通常是扩展自身 bug 或缺依赖。

### `gnome-extensions list --installed` 报未知选项

GNOME 50 的 `gnome-extensions` 没有 `--installed` 选项；可用：

```bash
gnome-extensions list --user         # 用户安装的扩展
gnome-extensions list --enabled      # 已启用
LC_ALL=C gnome-extensions info <uuid>
```

`scripts/lib.sh` 通过 `LC_ALL=C gnome-extensions info <uuid>` 的 `State:` 行判断状态（解析前强制 `LC_ALL=C`，否则中文环境输出“状态”会导致匹配失败）。

### 扩展装好后屏幕没变化

运行 `bash scripts/07-apply-settings.sh`。它会给每个扩展的私有 schema 写入配置，并把 5 个 UUID 加入 `org.gnome.shell enabled-extensions`（保留原有扩展顺序）。不要直接覆盖 `enabled-extensions` 列表。

## 4. 字体、壁纸与截图

### 安装字体后 `fc-list <目录>` 数量为 0

`fc-list <目录>` 不是按目录过滤的正确用法。请用：

```bash
fc-list : family | grep -i 'SF Pro' | sort -u
fc-list | grep -ic 'SF Pro'        # 应 > 0
```

缓存刷新可以直接针对目录：

```bash
fc-cache -f "$HOME/.local/share/fonts/SF-Pro"
```

如果 `fc-list : family` 还没有 SF Pro，重新登录会话后再检查；`~/.local/share/fonts` 是 fontconfig 默认扫描目录。`scripts/04-install-fonts.sh` 判断是否已安装时也只看 `$FONT_DIR` 里有没有 `.otf`/`.ttf` 文件。

### 壁纸下载失败

GitHub raw 地址：

- `https://raw.githubusercontent.com/LAYTAT/macOS-Wallpapers/fae15d0c4fc58790bc93de33699e0adbb0ca987f/15-Sequoia-Light-6K.jpg`
- `https://raw.githubusercontent.com/LAYTAT/macOS-Wallpapers/fae15d0c4fc58790bc93de33699e0adbb0ca987f/15-Sequoia-Dark-6K.jpg`

下载失败时可直接用本地图片覆盖：

```bash
LIGHT_WALLPAPER=/path/to/light.jpg DARK_WALLPAPER=/path/to/dark.jpg \
  bash scripts/05-install-wallpaper.sh
python3 - <<'PY'
import pathlib
print(pathlib.Path.home().joinpath('.local/share/backgrounds/macos-sequoia/macos-sequoia-light.jpg').as_uri())
PY
```

然后重跑 `bash scripts/07-apply-settings.sh` 把壁纸写入 gsettings。也可以把 `LIGHT_WALLPAPER` / `DARK_WALLPAPER` 传给 `install.sh`。

### 截图报错 / 截不到当前桌面

- 本技能使用 `org.freedesktop.portal.Screenshot`（`~/图片` 或 `~/Pictures` 保存临时文件后复制并自动删除）。**不要**用 `org.gnome.Shell.Screenshot`，在 Wayland 下会报 `AccessDenied`。
- 不要用 `wtype`：GNOME Wayland 报 `Compositor does not support the virtual keyboard protocol`。
- 不要用 `xdotool` 点 GNOME Shell 面板/对话框：它只能操作 XWayland 窗口，无法操作系统 Shell 界面。
- `screenshot.py` 需要 `python3-gi`（PyGObject）以及可用的 `xdg-desktop-portal` 会话服务；报 `screenshot portal call failed` 时先 `systemctl --user status xdg-desktop-portal xdg-desktop-portal-gnome` 或 `journalctl --user -n 50`。
- 如果 `~/图片` 里残留了 `Screenshot*.png`，检查是否是本次截图生成的；`screenshot.py` 只会删除位于 `~/图片` 或 `~/Pictures` 且文件名以 `Screenshot` 开头的文件，不要手动删除其它文件。
- 应用设置后等 3–5 秒再截图，避免截到 Shell 主题/模糊刷新中的中间状态。

## 5. 回滚相关

### `restore.sh` 做了什么

1. 若 `background.original-uri.txt` 和 `background.orig` 存在且原路径壁纸已丢失，则把原壁纸复制回原路径；
2. `dconf load / < ~/.config/macos-theme-backup/dconf-before.ini` 恢复全部 dconf 设置；
3. 根据 `gtk4-symlinks-before.txt` 恢复 `gtk.css` / `gtk-dark.css`：符号链接恢复目标，普通文件从 `gtk4-<name>.orig` 复制回来，原本不存在则删除。

注意第 2 步是全量恢复，备份之后你改过的其他 dconf 设置也会恢复。

### `--purge` 会不会删掉我原有的扩展？

不会。它只处理 `EXTENSIONS` 里的 5 个 UUID，并且先判断它们是否在美化前就存在：

- 先看 `user-extensions-before.txt`（`01-backup.sh` 记录的 `gnome-extensions list --user`）
- 再看 `enabled-extensions-before.txt`
- 最后兼容旧版备份目录：看 `dconf-before.ini` 里的 `enabled-extensions=` 行

三者中任一包含该 UUID 即视为原有扩展并保留。你原有的 `macos-stats-pos`、`sixuan-candidates`、Ubuntu Dock、Tiling Assistant、DING 等都不在待卸载列表中。

### 我误删了备份目录怎么办

`restore.sh` 依赖 `~/.config/macos-theme-backup/dconf-before.ini`；如果它丢失，脚本会直接报错退出，不会乱改设置。此时只能手动恢复：重新设置 `gtk-theme`、`icon-theme`、`cursor-theme`、`background picture-uri`，或重装系统默认主题。因此**不要删除** `~/.config/macos-theme-backup/`。

### 卸载扩展时 D-Bus 返回 false

可能扩展已不存在或路径已删除；`restore.sh` 忽略该错误并继续 `rm -rf` 扩展目录，随后从 `enabled-extensions` 中移除 UUID。
