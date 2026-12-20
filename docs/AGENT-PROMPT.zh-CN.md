# 发给智能体的提示词

把下面代码块里的内容直接复制发给 OpenCode / Claude / 其他智能体即可。请把 `<...>` 占位符替换成你的实际路径或仓库地址。

## 1. 标准提示词（已安装 skill）

前提：本仓库已放到 `~/.config/opencode/skills/macos-sequoia-desktop`（或项目 `.opencode/skills/macos-sequoia-desktop`）。

```text
请使用 macos-sequoia-desktop skill，把当前 Ubuntu GNOME 桌面美化为 macOS 15 Sequoia 浅色风格。

要求：
1. 不 sudo、不修改系统文件；依赖用 apt-get download + dpkg-deb -x 装到用户目录。
2. 不注销、不登出、不重启图形会话（Wayland 下无法原地重启 gnome-shell）。
3. 保留我原有的 GNOME 扩展（如 macos-stats-pos、sixuan-candidates、Ubuntu Dock、Tiling Assistant、DING）、Dock 固定应用和 favorite-apps，不要停用或覆盖它们。
4. 按 skill 的流程执行：00 检查 → 01 备份 → 02 依赖 → 03 主题/图标/光标 → 04 字体 → 05 壁纸 → 06 扩展 → 07 应用设置 → 截图验证。
5. 安装扩展时如出现确认对话框，按 skill 说明处理（门户截图自动确认；必要时提示我手动点击“安装”或走 zip 兜底并告知我重新登录）。
6. 完成后检查 5 个扩展均为 ACTIVE，确认浅色磨砂顶栏、单个 Apple 菜单、深色状态图标、圆角窗口及左侧红黄绿按钮、底部浮动 Dock 且最左侧为 macOS Launchpad 风格图标（银灰圆角方块 + 3×3 彩色圆角小方块，无叠加圆点）、所有应用图标正常无缺失/禁止符号，并清理 ~/图片 中本次生成的临时 Screenshot*.png 截图。
7. 用中文汇报：完成了什么、验证截图路径、如何切深色/回滚，以及任何需要我手动处理的步骤。
```

## 2. 未安装 skill 时（直接读仓库执行）

前提：仓库已克隆到本地，或你提供了可访问的 GitHub 地址。

```text
请克隆/打开 https://github.com/huts1234/macos-sequoia-desktop ，阅读其中的 SKILL.md、README.md 和 docs/USER-GUIDE.zh-CN.md，
然后按里面的流程把当前 Ubuntu GNOME 桌面美化为 macOS 15 Sequoia 浅色风格。

约束：
- 不 sudo、不修改系统文件、不注销/登出当前会话；
- 保留我原有的扩展、Dock 固定应用和 favorite-apps；
- 先把仓库放到 ~/.config/opencode/skills/macos-sequoia-desktop（如果尚未安装为 skill），再按 SKILL.md 执行；
- 完成后截图验证并中文汇报结果。
```

## 3. 后续常用指令

把当前桌面切到深色模式：

```text
请把桌面切换到 macOS 深色模式（运行 ~/.local/bin/macos-theme-mode dark 并确认 Shell 主题、GTK/图标主题、壁纸和 Apple 图标都已切换为深色），然后截图确认。
```

切回浅色 / 来回切换：

```text
请运行 ~/.local/bin/macos-theme-mode light（或 toggle），并截图确认当前状态。
```

把 Dock 的九宫格按钮放回右侧：

```text
请把 Dock 的“显示应用程序”九宫格按钮移回最右侧：gsettings set org.gnome.shell.extensions.dash-to-dock show-apps-at-top false，并确认生效。
```

（想放回最左侧则设为 `true`。）

修复 Dock 最左侧“显示应用程序”图标（若仍是灰底彩色圆点）：

```text
请重新运行 macos-sequoia-desktop 里的 scripts/07-apply-settings.sh，把 Dock 的“显示应用程序”图标恢复为 macOS Launchpad 风格并刷新主题，然后截图确认。
```

修复部分第三方应用图标显示为禁止符号/缺失图标：

```text
请重新运行 macos-sequoia-desktop 里的 scripts/07-apply-settings.sh（会调用 repair-app-icons.py 修复缺失的应用图标），再切换一次深浅色刷新图标缓存，然后确认所有应用图标正常。
```

只恢复我原来的桌面设置（保留已下载的主题文件）：

```text
请运行 macos-sequoia-desktop 里的 scripts/restore.sh，恢复美化前的 dconf 设置、壁纸和 gtk-4.0 链接状态，然后告诉我结果。
```

彻底恢复并删除本技能安装的所有文件、扩展和设置：

```text
请运行 macos-sequoia-desktop 里的 scripts/restore.sh --purge 彻底清理，并在完成后列出还保留在用户目录的内容（备份目录会保留）。
```

重新应用外观设置（改了脚本或手动改乱设置后）：

```text
请重新运行 ~/.config/opencode/skills/macos-sequoia-desktop/scripts/07-apply-settings.sh，然后截图验证桌面外观是否恢复为 macOS 15 Sequoia 浅色风格。
```

## 4. 给智能体的额外说明（可选，随问题一起发送）

- 如果用户机器上没有免密 sudo，**不要尝试** `sudo apt-get install`；按 `scripts/02-install-deps.sh` 的 `apt-get download` + `dpkg-deb -x` 方式处理。
- 不要用 `wtype`（Wayland 不支持 virtual keyboard）或 `xdotool`（只能操作 XWayland 窗口）去点 GNOME Shell 顶栏/安装对话框；截图与自动确认使用 `scripts/screenshot.py`（`org.freedesktop.portal.Screenshot`）。
- 不要用 `org.gnome.Shell.Screenshot`（会报 AccessDenied）。
- 如果某个扩展状态不是 `ACTIVE`，先看 `LC_ALL=C gnome-extensions info <uuid>` 的 State，再查看 `journalctl --user -n 80 --no-pager` 或 `~/.cache/macos-sequoia-desktop/logs/`；必要时提示用户重新登录。
