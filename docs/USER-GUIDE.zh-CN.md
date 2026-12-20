# 用户操作指南（Ubuntu GNOME → macOS 15 Sequoia 浅色风格）

本指南面向想自己动手或想看懂每一步在做什么的用户。所有操作都只写入当前用户目录（`$HOME`），**不需要 sudo、不修改系统文件、不需要注销/登出桌面会话**。

- 已测试：Ubuntu 26.04.1 LTS、GNOME Shell 50.1、Wayland（`wayland-0`）、2560×1600@240Hz、无免密 sudo。
- 需要联网：GitHub（主题、字体、壁纸）和 extensions.gnome.org（GNOME 扩展）。
- 需要的基础命令：`bash`、`curl`、`tar`、`gsettings`、`dconf`、`gdbus`、`gnome-extensions`、`python3`（含 PyGObject，用于门户截图）、`apt-get` + `dpkg-deb`（用于无 sudo 下载构建依赖）、`fc-cache`/`fc-list`。

> 所有下面的 `bash scripts/...` 和 `python3 scripts/...` 命令都在本仓库/技能根目录执行；`install.sh` 可以在任意路径用绝对/相对路径调用。

## 0. 先了解会发生什么

1. **备份**：把当前全部 dconf 设置、本地壁纸、已启用扩展列表、`gtk-4.0` 链接状态存到 `~/.config/macos-theme-backup/`（已有备份不会被覆盖）。
2. **安装构建依赖**：`apt-get download` 下载 `sassc`、`libsass1`、`libgio-2.0-dev-bin`、`libxml2-utils` 的 `.deb`，用 `dpkg-deb -x` 解包到 `~/.local/share/macos-sequoia-desktop/deps/`，完全不需要 root 密码。
3. **安装主题**：从固定 commit 下载 WhiteSur-gtk-theme / icon-theme / cursors 源码到 `~/.cache/macos-sequoia-desktop/src`，构建安装到 `~/.themes`、`~/.local/share/icons`，并修正 libadwaita 链接、浅色顶栏状态图标 CSS 与 Dock 的 macOS Launchpad 风格图标。
4. **字体与壁纸**：SF Pro 字体装到 `~/.local/share/fonts/SF-Pro`；Sequoia 浅/深色壁纸装到 `~/.local/share/backgrounds/macos-sequoia`。
5. **扩展**：通过 GNOME Shell 安装对话框在线安装 5 个扩展；必要时用门户截图自动确认，失败则 zip 兜底（需重新登录一次）。
6. **应用外观**：写入 GTK/图标/光标/字体/顶栏时钟、窗口按钮、壁纸、Shell 主题、Dock、Blur my Shell、窗口圆角、Logo Menu 等设置，自动修复缺失的第三方应用图标，并安装 `~/.local/bin/macos-theme-mode` 切换脚本。
7. **验收**：5 秒后用 `xdg-desktop-portal` 截一张预览图到 `~/.cache/macos-sequoia-desktop/preview-light.png`。

## 1. 一键安装（推荐）

```bash
cd macos-sequoia-desktop
bash install.sh
```

可选参数：

```bash
bash install.sh --skip-extensions   # 不安装扩展（仍配置已安装的扩展）
bash install.sh --skip-fonts        # 不下载 SF Pro，使用系统字体
bash install.sh --restore           # 只恢复美化前的 dconf 设置
bash install.sh --restore --purge   # 恢复并清理本技能安装的文件/扩展
bash install.sh --help
```

若自动安装扩展时桌面弹出了“安装扩展 / Install Extension”确认框：

- 通常脚本在弹窗约 3 秒后调用门户截图，GNOME 50.1 会自动按下“安装”，无需手动操作；
- 如果 15 秒后终端提示等待确认，请直接在桌面点击“安装”；
- 如果最终走的是 zip 兜底路径，终端会提示“重新登录后生效”；重新登录一次后运行 `bash scripts/06-install-extensions.sh` 或 `bash scripts/07-apply-settings.sh` 即可。

## 2. 分步手动执行

```bash
# 00 环境检查（只读，不影响桌面）
bash scripts/00-check.sh

# 01 备份当前设置（dconf、壁纸、扩展列表、gtk4 链接状态）
bash scripts/01-backup.sh

# 02 无需 sudo 准备 sassc / glib-compile-resources / xmllint
bash scripts/02-install-deps.sh

# 03 下载并构建安装 WhiteSur GTK/Shell 主题、图标、光标
bash scripts/03-install-theme.sh

# 04 安装 SF Pro 字体（下载约 49MB 仓库 tarball，仅复制 .otf/.ttf）
bash scripts/04-install-fonts.sh

# 05 下载 macOS 15 Sequoia 浅/深色壁纸
bash scripts/05-install-wallpaper.sh

# 06 安装并启用 5 个 GNOME 扩展
bash scripts/06-install-extensions.sh

# 07 应用所有外观设置
bash scripts/07-apply-settings.sh

# 08 截图验证（可选）
python3 scripts/screenshot.py /tmp/macos-desktop-preview.png
```

每一步都是幂等的，可以重复运行。日志与源码缓存都在 `~/.cache/macos-sequoia-desktop/`：

- `logs/whitesur-gtk.log`、`logs/whitesur-icons.log`、`logs/whitesur-cursors.log`
- `logs/install-<uuid>.out`（扩展安装对话框 D-Bus 返回）
- `logs/dialog-<uuid>.png`（自动确认时截取的桌面图）
- `preview-light.png`（安装结束验证图）

### 使用本地壁纸 / 跳过字体

```bash
LIGHT_WALLPAPER="$HOME/图片/my-light.jpg" \
DARK_WALLPAPER="$HOME/图片/my-dark.jpg" \
  bash scripts/05-install-wallpaper.sh

LIGHT_WALLPAPER="$HOME/图片/my-light.jpg" \
DARK_WALLPAPER="$HOME/图片/my-dark.jpg" \
  bash install.sh
```

壁纸会被复制成 `~/.local/share/backgrounds/macos-sequoia/macos-sequoia-light.jpg` 与 `macos-sequoia-dark.jpg`，之后由 `07` 设置为桌面与屏保壁纸。

## 3. 手动安装扩展（脚本失败时）

5 个扩展的 extensions.gnome.org 页面编号与 UUID：

| e.g.o 页面 | UUID | 名称 |
| --- | --- | --- |
| <https://extensions.gnome.org/extension/19/user-themes/> | `user-theme@gnome-shell-extensions.gcampax.github.com` | User Themes |
| <https://extensions.gnome.org/extension/3193/blur-my-shell/> | `blur-my-shell@aunetx` | Blur my Shell |
| <https://extensions.gnome.org/extension/7048/rounded-window-corners-reborn/> | `rounded-window-corners@fxgn` | Rounded Window Corners Reborn |
| <https://extensions.gnome.org/extension/3843/just-perfection/> | `just-perfection-desktop@just-perfection` | Just Perfection |
| <https://extensions.gnome.org/extension/4451/logo-menu/> | `logomenu@aryan_k` | Logo Menu |

方法 A（推荐，立即生效）：在浏览器打开上表链接打开 ON 开关；或者运行：

```bash
gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell \
  --method org.gnome.Shell.Extensions.InstallRemoteExtension "logomenu@aryan_k"
```

弹出确认框后点“安装”，然后对另外 4 个 UUID 重复。装完后重新运行 `bash scripts/07-apply-settings.sh` 应用配置。

方法 B（zip 安装，需重新登录）：下载对应扩展 zip 后：

```bash
gnome-extensions install --force /path/to/<uuid>.shell-extension.zip
# 重新登录 GNOME 会话后：
gnome-extensions enable <uuid>
bash scripts/07-apply-settings.sh
```

注意：运行中的 GNOME Shell 不会扫描新解压到 `~/.local/share/gnome-shell/extensions/` 的扩展，`ReloadExtension` 在 GNOME 50 也不可用；所以 zip 方式必须重新登录一次。

## 4. 安装后验收清单

```bash
# 主题/图标/字体/壁纸
gsettings get org.gnome.desktop.interface gtk-theme        # 'WhiteSur-Light'
gsettings get org.gnome.desktop.interface icon-theme       # 'WhiteSur-light'
gsettings get org.gnome.desktop.interface cursor-theme     # 'WhiteSur-cursors'
gsettings get org.gnome.desktop.interface font-name        # 'SF Pro Text 11'
gsettings get org.gnome.desktop.interface color-scheme     # 'default'
gsettings get org.gnome.desktop.background picture-uri     # file://.../macos-sequoia-light.jpg
fc-list : family | grep -i 'SF Pro' | sort -u              # SF Pro / SF Pro Display / SF Pro Text / SF Pro Rounded

# 扩展状态（应全部 ACTIVE）
LC_ALL=C gnome-extensions info logomenu@aryan_k | grep -E 'Enabled|State'
for u in user-theme@gnome-shell-extensions.gcampax.github.com blur-my-shell@aunetx \
         rounded-window-corners@fxgn just-perfection-desktop@just-perfection logomenu@aryan_k; do
  printf '%s: ' "$u"; LC_ALL=C gnome-extensions info "$u" 2>/dev/null | sed -n 's/^ *State: *//p'
done

# 截图
python3 scripts/screenshot.py /tmp/macos-desktop-preview.png
```

肉眼检查：

- [ ] 浅色 Sequoia 壁纸；顶栏是半透明磨砂玻璃效果
- [ ] 顶栏右上状态图标（网络/音量/电池等）是深灰/深色，而不是白色
- [ ] 顶栏左上角**只有一个** Apple 菜单图标，点击弹出 Logo Menu
- [ ] 顶栏中间是星期 + 日期 + 24 小时时间
- [ ] 打开 Nautilus 或其他 GTK4 应用：浅色主题、macOS 风格图标、圆角窗口、左上角红黄绿按钮
- [ ] 底部居中浮动 Dock：圆角、半透明磨砂，最左侧是 macOS Launchpad 风格图标（银灰圆角方块 + 3×3 彩色圆角小方块，没有叠加的白色圆点）
- [ ] 应用列表（点击 Dock 最左侧 Launchpad 图标）中所有应用图标正常，没有禁止符号或缺失图标
- [ ] 原有扩展、Dock 固定应用、`favorite-apps` 没有被删除或改动

## 5. 日常使用

### 切换浅色/深色

```bash
~/.local/bin/macos-theme-mode dark    # 深色
~/.local/bin/macos-theme-mode light   # 浅色
~/.local/bin/macos-theme-mode toggle  # 切换
```

切换会同时更新：`color-scheme`、GTK 主题（WhiteSur-Light/Dark）、图标主题（WhiteSur-light/dark）、GTK4 链接、Shell 主题、桌面与屏保壁纸（浅色用 light 图，深色用 dark 图）、Logo Menu 的 Apple 图标（浅色 #363636，深色 #ffffff）。

### 调整 Dock 九宫格按钮位置

本技能把“显示应用程序”九宫格按钮放在 Dock 最左侧（`show-apps-at-top true`）。想放回最右侧：

```bash
gsettings set org.gnome.shell.extensions.dash-to-dock show-apps-at-top false
```

### 修复 Dock“显示应用程序”图标

本技能会把 WhiteSur Shell 主题的 `assets/view-app-grid.svg` 替换为 `assets/dock-launchpad.svg`，并把图标主题里会叠加 9 个圆点的 `view-app-grid-symbolic.svg` 置空，因此浅色/深色模式下 Dock 最左侧显示的都是 macOS Launchpad 风格图标（银灰圆角方块 + 3×3 彩色圆角小方块）。

如果升级主题或重装 WhiteSur 后图标又变回“灰底彩色圆点”，重新应用即可（幂等）：

```bash
bash scripts/07-apply-settings.sh
```

该脚本会重新复制图标并重载 Shell 主题；必要时执行 `~/.local/bin/macos-theme-mode dark && ~/.local/bin/macos-theme-mode light` 刷新缓存。

### 修复部分第三方应用图标缺失/异常

有些第三方应用（常见于 Electron 应用）会把图标放在 `hicolor/1024x1024/apps`、`hicolor/1104x1104/apps` 等目录，而系统的 `hicolor/index.theme` 并未登记这些尺寸；也有用户目录的 `.desktop` 覆盖文件写了不存在的 `Icon=` 名。切换图标主题后，这些应用就会显示为“禁止符号/缺失图标”。

`scripts/07-apply-settings.sh` 会自动调用 `scripts/repair-app-icons.py`：扫描所有桌面文件，找出真实图标（必要时回退到系统同名 `.desktop` 或同 `StartupWMClass` 的图标），复制到 `~/.local/share/icons/hicolor/512x512/apps/`（SVG 放 `scalable/apps/`）并刷新用户 hicolor 缓存。修复是幂等的，记录保存在 `~/.local/share/macos-sequoia-desktop/repaired-app-icons.txt`。

如果仍有图标异常，重跑并切换一次深浅色刷新 Shell 缓存：

```bash
bash scripts/07-apply-settings.sh
~/.local/bin/macos-theme-mode dark && ~/.local/bin/macos-theme-mode light
```

### 截图验证

```bash
python3 scripts/screenshot.py /tmp/preview.png
```

脚本通过 `org.freedesktop.portal.Screenshot` 截图，会自动把门户保存到 `~/图片` 或 `~/Pictures` 的临时 `Screenshot*.png` 副本删除，终端只输出目标文件路径。

## 6. 回滚与彻底清理

```bash
# 只恢复设置（主题/字体/壁纸文件仍保留在用户目录，可随时重新运行 07 再启用）
bash scripts/restore.sh

# 恢复设置并删除本技能安装的主题/图标/光标/字体/壁纸/Apple 图标/切换脚本/新增扩展/缓存
bash scripts/restore.sh --purge
```

说明：

- `restore.sh` 先恢复原壁纸文件（如果原路径文件已不存在），然后 `dconf load / < dconf-before.ini`，再恢复 `~/.config/gtk-4.0/gtk.css` 与 `gtk-dark.css` 的原始状态（符号链接指向、普通文件内容或原本不存在）。
- dconf 恢复是**全量恢复**到备份时刻，备份之后你手动改过的其他 dconf 设置也会一并回到备份时的值。
- `--purge` 只会卸载美化前不存在的扩展（根据 `user-extensions-before.txt` / `enabled-extensions-before.txt` / `dconf-before.ini` 中的 `enabled-extensions` 判断，通常会清理本技能的 5 个扩展）；你原有的扩展会保留。
- 备份目录 `~/.config/macos-theme-backup/` 不会被删除，确认无误后可自行 `rm -rf` 删除。

## 7. 作为 OpenCode Skill 使用

把本仓库放到 OpenCode 的技能目录（目录名就是技能 ID，本仓库为 `macos-sequoia-desktop`）：

```bash
git clone https://github.com/huts1234/macos-sequoia-desktop.git \
  ~/.config/opencode/skills/macos-sequoia-desktop

# 或软链已有克隆：
ln -s /path/to/macos-sequoia-desktop ~/.config/opencode/skills/macos-sequoia-desktop
```

- 全局路径：`~/.config/opencode/skills/<skill-id>/SKILL.md`
- 项目路径：`.opencode/skills/<skill-id>/SKILL.md`
- 兼容路径：`~/.claude/skills/`、`~/.agents/skills/`

在 OpenCode 中可以直接输入 `@macos-sequoia-desktop`，或发送 [`AGENT-PROMPT.zh-CN.md`](AGENT-PROMPT.zh-CN.md) 里的提示词。智能体加载 `SKILL.md` 后会知道完整流程、所有关键坑点以及如何验证。

## 8. 环境变量速查

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `MACOS_THEME_CACHE` | `~/.cache/macos-sequoia-desktop` | 下载缓存、解压源码、日志、预览图 |
| `MACOS_THEME_BACKUP` | `~/.config/macos-theme-backup` | 备份目录 |
| `MACOS_THEME_DEPS` | `~/.local/share/macos-sequoia-desktop/deps` | 无 sudo 构建依赖解包位置 |
| `LIGHT_WALLPAPER` / `DARK_WALLPAPER` | 空（在线下载） | 指定本地浅/深色壁纸文件 |
| `SKIP_FONTS=1` | 0 | 跳过 SF Pro 下载与安装 |
| `WHITESUR_GTK_REF` | `d5782652d412137e26fb8ff55b55a5572e4c6995` | WhiteSur-gtk-theme commit |
| `WHITESUR_ICON_REF` | `73d8040da51a9ed74e47c7366e7e9ff437601a5c` | WhiteSur-icon-theme commit |
| `WHITESUR_CURSOR_REF` | `e190baf618ed95ee217d2fd45589bd309b37672b` | WhiteSur-cursors commit |
| `SF_FONTS_REF` | `8bfea09aa6f1139479f80358b2e1e5c6dc991a58` | SF Pro 字体仓库 commit |
| `WALLPAPERS_REF` | `fae15d0c4fc58790bc93de33699e0adbb0ca987f` | macOS-Wallpapers commit |
