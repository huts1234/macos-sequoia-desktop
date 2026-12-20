---
name: macos-sequoia-desktop
description: 将 Ubuntu GNOME（尤其是 Wayland、无 sudo 权限的环境）美化为 macOS 15 Sequoia 浅色风格：WhiteSur 主题/图标/光标、SF Pro 字体、Sequoia 壁纸、Apple 菜单、圆角窗口、磨砂顶栏与浮动 Dock，并保留原有扩展与工作流。Use when asked to make an Ubuntu/GNOME desktop look like macOS Sequoia (WhiteSur, Apple logo menu, macOS dock, SF Pro) without sudo or logout.
license: MIT
compatibility: opencode
---

# macOS Sequoia Desktop Theme（Ubuntu GNOME）

把当前 Ubuntu GNOME 桌面美化为 **macOS 15 Sequoia 浅色风格**。全部安装在用户目录，不需要 sudo，也不注销当前图形会话。附带浅色/深色一键切换与回滚。

- 已测试环境：Ubuntu 26.04.1 LTS、GNOME Shell 50.1、Wayland（`wayland-0`）、`2560x1600` 屏幕。
- 支持范围：GNOME 42–50（WhiteSur 主题支持范围）；扩展按 GNOME 50.1 验证。
- 本文件所在目录（技能根目录）在 OpenCode 加载技能时会给出；以下 `scripts/...` 与 `assets/...` 均相对于该目录。

## 何时使用

- 用户要求“美化桌面”“把桌面改成 macOS / macOS 15 / Sequoia 风格”。
- 用户要求安装 WhiteSur 主题、SF Pro 字体、Apple 风格顶栏、macOS Dock、圆角窗口或模糊效果。
- 用户要求切换 macOS 风格的浅色/深色外观。

## 快速开始

> 以下命令都在**技能根目录**（`SKILL.md` 所在目录）执行；若当前不在该目录，先 `cd "<技能根目录>"`。

```bash
# 一键安装（推荐先读“环境约束”，并确保用户知道屏幕可能短暂弹出扩展安装确认框）
bash scripts/00-check.sh          # 只读检查
bash install.sh                   # 完整安装（会先自动备份）
```

或者按步骤执行（便于排查）：

```bash
bash scripts/00-check.sh          # 00 环境检查
bash scripts/01-backup.sh         # 01 备份 dconf / 原壁纸 / 原扩展列表
bash scripts/02-install-deps.sh   # 02 无 sudo 准备 sassc 等构建依赖
bash scripts/03-install-theme.sh  # 03 构建安装 WhiteSur GTK/Shell/图标/光标
bash scripts/04-install-fonts.sh  # 04 下载安装 SF Pro 字体
bash scripts/05-install-wallpaper.sh  # 05 下载 Sequoia 浅/深色壁纸
bash scripts/06-install-extensions.sh # 06 安装并启用 5 个 GNOME 扩展
bash scripts/07-apply-settings.sh # 07 应用全部外观设置
# 08 验证（可选）：用门户截图检查最终效果
python3 scripts/screenshot.py /tmp/macos-desktop-preview.png
```

可用选项/环境变量：

- `./install.sh --skip-extensions`、`--skip-fonts`、`--restore`、`--restore --purge`。
- `LIGHT_WALLPAPER=/path/light.jpg DARK_WALLPAPER=/path/dark.jpg ./install.sh`：使用本地壁纸，避免下载版权素材。
- `MACOS_THEME_CACHE=/path`、`MACOS_THEME_BACKUP=/path`：自定义缓存/备份目录。
- `SKIP_FONTS=1`：不使用 SF Pro，回退系统字体。

## 环境约束（重要）

1. **不要使用 sudo**：系统没有免密 sudo；`apt-get install` 需要密码。依赖通过 `apt-get download` + `dpkg-deb -x` 解包到用户目录（见 02）。
2. **不要注销、登出或重启图形会话**：用户通常还有其他窗口/会话在运行。Wayland 下无法原地重启 gnome-shell，所有步骤均可在线生效（除 06 的 zip 兜底路径需要下次登录）。
3. **保留用户原有内容**：不要停用或覆盖用户已有扩展（如 `macos-stats-pos@huts`、`sixuan-candidates@sixuan.dev`、Ubuntu Dock、DING、Tiling Assistant），不要改 `favorite-apps` 列表，不要清理用户自己的文件/截图之外的目录。
4. **不要用 `wtype` / `xdotool` 操作系统 Shell 界面**：Wayland 下 `wtype` 报 virtual keyboard 不支持；`xdotool` 只能操作 XWayland 窗口。Shell 截图用 `org.freedesktop.portal.Screenshot`，不要用 `org.gnome.Shell.Screenshot`（AccessDenied）。
5. **字体与壁纸通过脚本从公开仓库下载**，不要把它们提交进仓库（版权原因，见 README）。

## 流程细节与关键实现

### 00–01 检查与备份

- 检查 `XDG_CURRENT_DESKTOP`、`XDG_SESSION_TYPE`、GNOME Shell 版本、DBus 会话、工具链。
- 备份到 `~/.config/macos-theme-backup/`：`dconf-before.ini`（全量 dconf）、`enabled-extensions-before.txt`、`user-extensions-before.txt`、`background.orig`、`gtk4-symlinks-before.txt`（原 `gtk.css` 为普通文件时另存 `gtk4-gtk.css.orig`）。已有备份不覆盖。
- 回滚：`bash scripts/restore.sh`（只恢复设置）或 `--purge`（额外删除本技能安装的文件/扩展）。

### 02 本地构建依赖（无需 sudo）

```bash
mkdir -p ~/.cache/macos-sequoia-desktop/debs
cd ~/.cache/macos-sequoia-desktop/debs
apt-get download sassc libsass1 libgio-2.0-dev-bin libxml2-utils
for deb in *.deb; do dpkg-deb -x "$deb" "$DEPS_DIR/root"; done
```

- `glib-compile-resources` 在 `libgio-2.0-dev-bin` 里（不是 `libglib2.0-dev-bin`，后者在 26.04 只含 girepository 工具）。
- 为 `sassc` / `glib-compile-resources` / `xmllint` 生成 wrapper 脚本放到 `$DEPS_DIR/bin`，并在 wrapper 里导出：
  `LD_LIBRARY_PATH="$DEPS_DIR/root/usr/lib/x86_64-linux-gnu:$DEPS_DIR/root/usr/lib:${LD_LIBRARY_PATH:-}"`。
- 之后所有步骤 `export PATH="$DEPS_DIR/bin:$PATH"`（`lib.sh` 的 `use_local_deps`）。
- 不依赖 ImageMagick：03 不向 WhiteSur `install.sh` 传 `-b`（默认 `blank` 背景），壁纸由 gsettings 设置。

### 03 WhiteSur 主题 / 图标 / 光标

从固定 commit 下载 tarball 到缓存并解压到 `~/.cache/macos-sequoia-desktop/src/`：

- `vinceliuice/WhiteSur-gtk-theme`（ref `d5782652d412137e26fb8ff55b55a5572e4c6995`）
- `vinceliuice/WhiteSur-icon-theme`（ref `73d8040da51a9ed74e47c7366e7e9ff437601a5c`）
- `vinceliuice/WhiteSur-cursors`（ref `e190baf618ed95ee217d2fd45589bd309b37672b`，仓库自带预编译 `dist/`，直接 `install.sh` 复制即可，不需要 xcursorgen/rsvg-convert）

GTK/Shell 主题实际构建命令（已验证）：

```bash
PATH="$DEPS_DIR/bin:$PATH" bash install.sh \
  -c light -c dark -t default -o normal -a normal -s standard \
  --black -l --shell -i apple -p 30
```

- `--black`：浅色主题顶栏文字用深色（`#363636`）；深色主题仍为白字。
- `-i apple -p 30`：Shell 主题自带 Apple 图标作兜底；顶栏透明度 30%。
- `-l`：安装 libadwaita（GTK4）主题配置。
- 构建后**必须**修正 libadwaita 符号链接（WhiteSur 默认把 `gtk.css` 指向深色）：
  ```bash
  ln -sfn ~/.config/gtk-4.0/gtk-Light.css ~/.config/gtk-4.0/gtk.css
  ln -sfn ~/.config/gtk-4.0/gtk-Dark.css ~/.config/gtk-4.0/gtk-dark.css
  ```
- `~/.themes/WhiteSur-Light/gnome-shell/gnome-shell.css` 需在末尾追加（幂等，带唯一 marker）以让浅色顶栏的右上状态图标变深色：
  ```css
  /* macOS Sequoia skill: dark status icons on light panel */
  #panel .system-status-icon, #panel .panel-button .system-status-icon { -st-icon-style: symbolic !important; color: #363636 !important; }
  ```
- 图标主题执行 `bash install.sh`（默认生成 `WhiteSur` / `WhiteSur-light` / `WhiteSur-dark`）。光标执行 `bash install.sh` 复制到 `~/.local/share/icons/WhiteSur-cursors`。
- **Dock“显示应用程序”图标**：WhiteSur Shell 主题通过 `.show-apps-icon` 的 `background-image: url("assets/view-app-grid.svg")` 绘制九宫格，但图标主题里的 `view-app-grid-symbolic.svg` 会再叠加 9 个白色圆点，看起来像“灰底彩色圆点”。`install_dock_launchpad_icon`（`lib.sh`）会把 `assets/dock-launchpad.svg`（银灰圆角方块 + 3×3 彩色圆角小方块，macOS Launchpad 风格）复制到 `~/.themes/WhiteSur-{Light,Dark}/gnome-shell/assets/view-app-grid.svg`，并把 `~/.local/share/icons/{WhiteSur,WhiteSur-dark}/actions/symbolic/view-app-grid-symbolic.svg` 替换为 `assets/empty-symbolic.svg`（透明），避免圆点叠加；浅色/深色模式都生效。

### 04 SF Pro 字体

- 来源：`sahibjotsaggu/San-Francisco-Pro-Fonts` tarball（ref `8bfea09aa6f1139479f80358b2e1e5c6dc991a58`），复制所有 `.otf` / `.ttf` 到 `~/.local/share/fonts/SF-Pro/`，然后 `fc-cache -f "$FONT_DIR"`。
- 验证：`fc-list : family | grep -i "SF Pro"`（不要用 `fc-list <目录>`，该形式不按目录过滤）。
- 字体可用族：`SF Pro`、`SF Pro Text`、`SF Pro Display`、`SF Pro Rounded`。

### 05 Sequoia 壁纸

- 来源：`LAYTAT/macOS-Wallpapers`（ref `fae15d0c4fc58790bc93de33699e0adbb0ca987f`），文件 `15-Sequoia-Light-6K.jpg` 与 `15-Sequoia-Dark-6K.jpg`。
- 保存为 `~/.local/share/backgrounds/macos-sequoia/macos-sequoia-light.jpg` 与 `macos-sequoia-dark.jpg`。
- 支持 `LIGHT_WALLPAPER` / `DARK_WALLPAPER` 覆盖。

### 06 GNOME 扩展（Wayland 下的关键技巧）

需要安装的 UUID：

- `user-theme@gnome-shell-extensions.gcampax.github.com`（User Themes）
- `blur-my-shell@aunetx`（Blur my Shell）
- `rounded-window-corners@fxgn`（Rounded Window Corners Reborn）
- `just-perfection-desktop@just-perfection`（Just Perfection，默认配置即可）
- `logomenu@aryan_k`（Logo Menu）

**坑**：运行中的 GNOME Shell 不会发现用 `gnome-extensions install` 新解压到 `~/.local/share/gnome-shell/extensions/` 的扩展（`org.gnome.Shell.Extensions.ReloadExtension` 在 GNOME 50 已不可用；`Eval` 被禁用）。因此优先走 e.g.o 安装对话框：

```bash
gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell \
  --method org.gnome.Shell.Extensions.InstallRemoteExtension "<uuid>"
```

- 该 D-Bus 调用会一直挂起并弹出“安装扩展”确认框。
- 已验证技巧：后台启动该调用，**约 3 秒后调用一次门户截图** `python3 scripts/screenshot.py ...`，GNOME 50.1 会自动按下对话框的“安装”按钮，调用返回 `('successful',)`，扩展立即加载并自动启用。`06` 脚本会在第 3 秒/第 10 秒各截一次，最多等待 45 秒；第 15 秒时会提示用户可手动点击弹窗按钮。
- 安装后显式检查 `gnome-extensions info <uuid>`（用 `LC_ALL=C` 解析 `State: ACTIVE`）；未启用则 `gnome-extensions enable <uuid>`。
- 若对话框方式失败，兜底：查询 `https://extensions.gnome.org/extension-query/?uuid=<uuid>`（需 `Accept: application/json`），取 `shell_version_map` 中 version 最大项的 `pk`，下载 `https://extensions.gnome.org/download-extension/<uuid>.shell-extension.zip?version_tag=<pk>`，再 `gnome-extensions install --force zip`；这条路径需要用户重新登录后才由 Shell 发现。
- 扩展的 schema 是私有编译的，读取/设置时必须指定 `GSETTINGS_SCHEMA_DIR`：
  `GSETTINGS_SCHEMA_DIR=~/.local/share/gnome-shell/extensions/<uuid>/schemas gsettings ...`（`lib.sh` 的 `ext_gsettings`）。
- 注意 schema 名：
  - `blur-my-shell@aunetx` → `org.gnome.shell.extensions.blur-my-shell` 及其子 schema `.panel`、`.dash-to-dock`、`.overview`、`.popup`、`.appfolder`
  - `rounded-window-corners@fxgn` → `org.gnome.shell.extensions.rounded-window-corners-reborn`（带 `-reborn`；不是 `...rounded-window-corners`）
  - `logomenu@aryan_k` → `org.gnome.shell.extensions.logo-menu`（不是 `logomenu`）

### 07 应用外观设置（浅色 macOS 15 Sequoia）

- 基础：`color-scheme 'default'`、`gtk-theme 'WhiteSur-Light'`、`icon-theme 'WhiteSur-light'`、`cursor-theme 'WhiteSur-cursors'`、`cursor-size 24`、`font-name 'SF Pro Text 11'`、`document-font-name 'SF Pro Text 11'`、显示星期/日期、24 小时制、电量百分比。
- 窗口：`titlebar-font 'SF Pro Display Bold 11'`、`button-layout 'close,minimize,maximize:'`（macOS 左侧红黄绿按钮）。
- 壁纸：`picture-options 'zoom'`，`picture-uri` 浅色、`picture-uri-dark` 深色、屏保 `picture-uri` 深色。
- Shell 主题：`GSETTINGS_SCHEMA_DIR=<user-theme>/schemas gsettings set org.gnome.shell.extensions.user-theme name 'WhiteSur-Light'`（若值已经是 `WhiteSur-Light`，可设成 `''` 再设回以强制重载）。
- Dock（`org.gnome.shell.extensions.dash-to-dock`）：`dock-position 'BOTTOM'`、`extend-height false`、`dock-fixed true`、`autohide false`、`intellihide false`、`autohide-in-fullscreen true`、`always-center-icons true`、`dash-max-icon-size 48`、`icon-size-fixed true`、`apply-custom-theme false`、`custom-theme-shrink true`、`force-straight-corner false`、`transparency-mode 'FIXED'`、`background-opacity 0.35`、`show-trash true`、`show-mounts false`、`show-favorites true`、`running-indicator-style 'DOTS'`、`click-action 'focus-or-appspread'`、`hide-tooltip false`、`show-apps-at-top true`（九宫格“显示应用程序”在 Dock 最左侧）。
- 重载 Shell 主题前会先调用 `repair_missing_app_icons`（来自 `scripts/repair-app-icons.py`）和 `install_dock_launchpad_icon`，因此单独重跑 `07` 也能修复缺失的第三方应用图标并把 Dock 图标恢复为 macOS Launchpad 风格；随后把 User Themes 名称设为 `WhiteSur-Light` 触发样式/资源刷新。
- **第三方应用图标缺失修复**：部分应用把图标装在 `hicolor/1024x1024/apps`、`hicolor/1104x1104/apps` 等不在系统 `hicolor/index.theme` 中的目录，或用户 `~/.local/share/applications/*.desktop` 覆盖文件里的 `Icon=` 名不存在，切换图标主题后会显示 `image-missing`（禁止符号）。`repair-app-icons.py` 会扫描桌面文件，找出真实图标（必要时回退到同名/同 `StartupWMClass` 的系统 `.desktop` 的 Icon），复制到 `~/.local/share/icons/hicolor/512x512/apps/`（SVG 放 `scalable/apps/`）并刷新用户 hicolor 缓存；修复记录写入 `~/.local/share/macos-sequoia-desktop/repaired-app-icons.txt`，`restore.sh --purge` 会清理这些复制的图标。
- Blur my Shell：
  - `.panel`：`blur true`、`pipeline-auto-mode true`、`override-background true`、`style-panel 4`、`rounded-corners 0`、`contrast-panel false`
  - `.dash-to-dock`：`blur true`、`pipeline-auto-mode true`、`style-dash-to-dock 2`（浅色磨砂）
  - `.overview`：`blur true`、`override-overview-component-style true`、`style-components 3`
  - `.popup`：`blur true`、`style-popup 2`、`rounded-corners 0`
  - `.appfolder`：`blur true`、`override-background true`
- Rounded Window Corners Reborn：`skip-libadwaita-app true`；`global-rounded-corner-settings` 为 `a{sv}`，可整体设置：
  `{'padding': <{'left': <uint32 1>, 'right': <uint32 1>, 'top': <uint32 1>, 'bottom': <uint32 1>}>, 'keepRoundedCorners': <{'maximized': <false>, 'fullscreen': <false>}>, 'borderRadius': <uint32 15>, 'smoothing': <0>, 'borderColor': <[0.5, 0.5, 0.5, 1.0]>, 'enabled': <true>}`
- Logo Menu（Apple 菜单）：`show-activities-button false`（隐藏 WhiteSur 的 Activities 苹果，避免出现两个苹果图标）、`use-custom-icon true`、`custom-icon-path ~/.local/share/macos-theme/apple-logo-light.svg`、`symbolic-icon false`、`menu-button-icon-size 18`。
  - `assets/apple-logo-light.svg`（`#363636`）和 `assets/apple-logo-dark.svg`（`#ffffff`）取自 WhiteSur `activities.svg` 并修正了 path 内联的 `style="fill:#333"`。
  - 深色模式下必须换成 `apple-logo-dark.svg`，否则深色苹果在深色顶栏上看不见；`macos-theme-mode` 会自动处理切换。
- 启用检查：`gsettings set org.gnome.shell disable-user-extensions false`，逐个确保扩展在 `enabled-extensions` 中。
- 安装 `~/.local/bin/macos-theme-mode`（来自 `scripts/macos-theme-mode.sh`）：`light` / `dark` / `toggle` 一键切换 GTK 主题、图标、壁纸、Shell 主题、libadwaita 链接和 Apple 图标配色。

### 08 验证与清理

- 截图：`python3 scripts/screenshot.py <out.png>` 通过 `org.freedesktop.portal.Screenshot`（交互式=false、模态=true）截图；会自动删掉门户保存到 `~/图片/Screenshot*.png` / `~/Pictures/Screenshot*.png` 的副本，所以不会留下垃圾文件。
- 应用设置后 3–5 秒再截图（Shell 主题和 Blur 刷新需要一点时间），避免截到切换中的旧主题。
- 验证点：浅色磨砂顶栏、右上深色状态图标、左上单个 Apple 菜单、居中时钟、圆角窗口 + 左侧红黄绿按钮、底部浮动圆角 Dock、Dock 最左为 macOS Launchpad 风格图标（银灰圆角方块 + 3×3 彩色圆角小方块，无叠加圆点）、浅色 Sequoia 壁纸、所有应用图标正常（无禁止/缺失图标）。
- 可选：`nautilus "$HOME/文档"` 打开一个 libadwaita 窗口验证浅色 GTK4 主题，随后 `nautilus --quit` 关闭。注意不要关闭用户的其它窗口。
- 结束后确认 `~/图片` 中本次生成的 `Screenshot*.png` 已清理；临时进程（`gdbus call ... InstallRemoteExtension`、nautilus、预览应用）不要残留。

## 常见坑速查

| 现象 | 原因 / 解决 |
|---|---|
| `上一轮 gnome-extensions install` 后扩展没出现 | 运行中的 Shell 不重扫扩展目录；用 `InstallRemoteExtension` 对话框 + 第 3 秒门户截图自动确认，或重新登录 |
| `gsettings set org.gnome.shell.extensions.user-theme name ...` 报“没有这个架构” | 需要 `GSETTINGS_SCHEMA_DIR=.../user-theme@.../schemas` |
| 浅色主题顶栏右上图标还是白色 | 追加 `#panel .system-status-icon ... { color: #363636 !important; }` 到 `~/.themes/WhiteSur-Light/gnome-shell/gnome-shell.css` 并重载 Shell 主题 |
| 浅色 libadwaita 应用仍是深色 | `~/.config/gtk-4.0/gtk.css` 被 `install.sh -l` 指向了 `gtk-Dark.css`；改指向 `gtk-Light.css` |
| 深色模式下 Apple 图标看不见 | Logo Menu `custom-icon-path` 改用 `apple-logo-dark.svg`（白色） |
| 出现两个苹果/两个左上角图标 | Logo Menu 的 `show-activities-button` 设为 `false` |
| `InstallRemoteExtension` 卡住不返回 | 说明确认弹窗没人点；脚本会提示用户点击，或等超时后走 zip 兜底（需要重新登录） |
| 截图报 AccessDenied | 不要用 `org.gnome.Shell.Screenshot`，改用 `org.freedesktop.portal.Screenshot`（`scripts/screenshot.py`） |
| 想把九宫格按钮放回右侧 | `gsettings set org.gnome.shell.extensions.dash-to-dock show-apps-at-top false` |
| Dock“显示应用程序”图标还是灰底彩色圆点/旧图标 | 重跑 `bash scripts/07-apply-settings.sh`（会替换 `view-app-grid.svg` 并置空 `view-app-grid-symbolic.svg` 后重载 Shell 主题）；若仍被缓存，运行 `~/.local/bin/macos-theme-mode dark && ~/.local/bin/macos-theme-mode light` 或重新登录 |
| 部分第三方应用图标变成禁止符号 / 缺失图标 | 图标装在非标准 hicolor 尺寸目录或用户 `.desktop` 的 `Icon=` 名不存在；重跑 `bash scripts/07-apply-settings.sh` 会自动复制真实图标到 `~/.local/share/icons/hicolor/512x512/apps/` 并刷新缓存，再切换一次深浅色刷新 Shell 图标缓存 |
| 想恢复原样 | `bash scripts/restore.sh`；彻底清理加 `--purge` |

## 文件结构

```
.
├── SKILL.md                     # 本文件（OpenCode/Claude 技能入口）
├── README.md                    # 项目说明与使用指南
├── LICENSE                      # 脚本/文档 MIT + 第三方资产（SVG 为 GPL-3.0）声明
├── .gitignore
├── install.sh                   # 一键安装/恢复入口
├── assets/
│   ├── apple-logo-light.svg     # 浅色模式 Apple 图标 (#363636)
│   ├── apple-logo-dark.svg      # 深色模式 Apple 图标 (#ffffff)
│   ├── dock-launchpad.svg       # Dock 显示应用程序图标（macOS Launchpad 风格）
│   └── empty-symbolic.svg       # 透明符号图标（避免叠加 view-app-grid 圆点）
├── scripts/
│   ├── lib.sh                   # 共享函数、固定上游 ref、扩展辅助
│   ├── 00-check.sh              # 环境检查（只读）
│   ├── 01-backup.sh             # 备份
│   ├── 02-install-deps.sh       # 无 sudo 准备 sassc 等
│   ├── 03-install-theme.sh      # 主题/图标/光标
│   ├── 04-install-fonts.sh      # SF Pro 字体
│   ├── 05-install-wallpaper.sh  # Sequoia 壁纸
│   ├── 06-install-extensions.sh # 扩展安装（对话框自动确认 + zip 兜底）
│   ├── 07-apply-settings.sh     # gsettings 应用 + 修复缺失应用图标
│   ├── repair-app-icons.py      # 修复第三方应用图标缺失
│   ├── screenshot.py            # xdg-desktop-portal 截图
│   ├── macos-theme-mode.sh      # 浅/深色切换
│   └── restore.sh               # 回滚 / --purge 清理
└── docs/
    ├── USER-GUIDE.zh-CN.md      # 用户操作指南
    ├── AGENT-PROMPT.zh-CN.md    # 可直接发给智能体的提示词
    └── TROUBLESHOOTING.zh-CN.md # 故障排查
```

## 版权说明

本仓库只包含脚本、文档与 `assets/` 下的 SVG 资源（其中 Apple 图标修改自 GPL-3.0 的 WhiteSur-gtk-theme，因此按 GPL-3.0 授权，见 LICENSE；`dock-launchpad.svg` 与 `empty-symbolic.svg` 为本项目原创，按 MIT 授权）；其余脚本与文档为 MIT。WhiteSur 主题、SF Pro 字体、macOS Sequoia 壁纸均不在仓库中，由脚本从公开第三方仓库下载；版权归各自权利人所有，仅供个人学习/美化使用，请勿再分发字体或壁纸。
