# macOS Sequoia Desktop Theme（Ubuntu GNOME / OpenCode Skill）

把 Ubuntu GNOME 桌面美化成 **macOS 15 Sequoia 浅色风格**，并把完整流程封装成可被 OpenCode（以及兼容 Agent Skills 的智能体）加载的 **skill**。

- 全部文件安装在用户目录：**不需要 sudo，不修改系统文件，不注销当前图形会话**。
- 已测试环境：Ubuntu 26.04.1 LTS、GNOME Shell 50.1、Wayland、2560×1600 屏幕、无免密 sudo。
- 适配范围：GNOME Shell 42–50（WhiteSur 主题支持范围，扩展按 GNOME 50.1 验证）。
- 附带：浅色/深色一键切换、门户截图验证、原桌面设置备份与回滚/清理脚本。

## 效果预览

| 项目 | 效果 |
| --- | --- |
| 主题 | WhiteSur-Light / WhiteSur-Dark（GTK3 + GTK4/libadwaita + GNOME Shell） |
| 图标 | WhiteSur-light / WhiteSur-dark / WhiteSur（macOS 风格文件夹与应用图标）；自动修复缺失的第三方应用图标 |
| 光标 | WhiteSur-cursors |
| 字体 | SF Pro / SF Pro Display / SF Pro Text / SF Pro Rounded（界面文字 + 窗口标题栏） |
| 壁纸 | macOS 15 Sequoia 浅色 / 深色 6K 光束壁纸（随模式切换） |
| 顶栏 | 半透明磨砂玻璃（Blur my Shell）、居中时钟、深色状态图标、左上角单个 Apple 菜单（Logo Menu） |
| 窗口 | 圆角窗口（Rounded Window Corners Reborn），左侧红黄绿交通灯按钮 |
| Dock | 底部居中浮动圆角 Dock（Ubuntu Dock / Dash to Dock），半透明磨砂，“显示应用程序”按钮位于最左侧，使用 macOS Launchpad 风格图标（银灰圆角方块 + 3×3 彩色圆角小方块） |
| 浅/深切换 | `~/.local/bin/macos-theme-mode [light|dark|toggle]` |

> 截图见你本机 `~/.cache/macos-sequoia-desktop/preview-light.png`（安装结束时会自动生成一张验证图，不放进仓库以免带入个人桌面内容）。

## 仓库结构

```text
macos-sequoia-desktop/
├── SKILL.md                        # 技能入口（OpenCode skill 必读，frontmatter + 完整工作流与坑点）
├── README.md                       # 本文件：总览、用法、上传 GitHub
├── LICENSE                         # 脚本/文档 MIT + 第三方资产（SVG 为 GPL-3.0）声明
├── install.sh                      # 一键安装 / --restore / --restore --purge
├── assets/
│   ├── apple-logo-light.svg        # 浅色模式 Apple 图标（#363636）
│   ├── apple-logo-dark.svg         # 深色模式 Apple 图标（#ffffff）
│   ├── dock-launchpad.svg          # Dock“显示应用程序”图标（macOS Launchpad 风格）
│   └── empty-symbolic.svg          # 透明符号图标（避免叠加 view-app-grid 圆点）
├── scripts/
│   ├── lib.sh                      # 公共函数、固定上游版本（commit SHA）、扩展辅助
│   ├── 00-check.sh                 # 环境检查（只读）
│   ├── 01-backup.sh                # 备份 dconf / 原壁纸 / 原扩展列表 / gtk4 状态
│   ├── 02-install-deps.sh          # 无 sudo 准备 sassc、glib-compile-resources、xmllint
│   ├── 03-install-theme.sh         # 下载源码并构建安装 WhiteSur 主题/图标/光标
│   ├── 04-install-fonts.sh         # 下载并安装 SF Pro 字体
│   ├── 05-install-wallpaper.sh     # 下载 Sequoia 浅/深色壁纸
│   ├── 06-install-extensions.sh    # 安装并启用 5 个 GNOME 扩展（含对话框自动确认）
│   ├── 07-apply-settings.sh        # 应用全部 gsettings 外观设置 + 修复缺失应用图标
│   ├── repair-app-icons.py         # 修复第三方应用图标缺失（非标准 hicolor 尺寸 / 失效 Icon 名）
│   ├── macos-theme-mode.sh         # 浅色/深色一键切换（安装为 ~/.local/bin/macos-theme-mode）
│   ├── restore.sh                  # 回滚设置 / --purge 彻底清理
│   └── screenshot.py               # 通过 xdg-desktop-portal 截图并自动清理临时文件
└── docs/
    ├── USER-GUIDE.zh-CN.md         # 手动操作步骤与使用说明
    ├── AGENT-PROMPT.zh-CN.md       # 可直接发给智能体的提示词 / 后续指令
    └── TROUBLESHOOTING.zh-CN.md    # 故障排查与原理说明
```

## 快速开始

> 以下 `bash scripts/...` 命令需在技能根目录（本仓库目录）下执行；`install.sh` 可任意路径调用。

```bash
git clone https://github.com/huts1234/macos-sequoia-desktop.git
cd macos-sequoia-desktop

bash scripts/00-check.sh          # 可选：只读环境检查
bash install.sh                   # 一键安装（自动先备份，再安装并应用设置）
```

安装脚本会依次执行 `00` → `07`，结束时等待 5 秒并调用门户截图保存验证图到 `~/.cache/macos-sequoia-desktop/preview-light.png`。

### 安装时的扩展确认弹窗

扩展安装优先走 GNOME Shell 官方对话框（`InstallRemoteExtension`），这样扩展可以**立即生效、无需注销**：

- 脚本调用 `gdbus ... InstallRemoteExtension <uuid>` 后桌面可能弹出“安装扩展”确认框。
- 脚本在第 3 秒（以及第 10 秒兜底）通过 `xdg-desktop-portal` 截取一张桌面图，在 GNOME 50.1 上这会**自动确认弹窗**并完成安装，D-Bus 调用返回 `('successful',)`。
- 如果没自动成功，第 15 秒会打印提示，此时在桌面点击“安装 / Install”即可。
- 若对话框方式整体失败，脚本会回退到下载 e.g.o 的 zip 并 `gnome-extensions install --force`；这条回退路径需要**重新登录一次**让运行中的 Shell 发现扩展，脚本会提示你稍后重跑 `scripts/06-install-extensions.sh` 或直接重新登录。

### 常用选项与环境变量

```bash
./install.sh --help

./install.sh --skip-extensions     # 不安装扩展（仍应用已安装扩展的配置）
./install.sh --skip-fonts          # 不下载 SF Pro 字体（回退系统默认字体）
./install.sh --restore             # 只恢复美化前的 dconf 设置（文件保留）
./install.sh --restore --purge     # 额外清理本技能安装的主题/字体/壁纸/扩展/脚本
```

| 环境变量 | 作用 |
| --- | --- |
| `LIGHT_WALLPAPER=/path/light.jpg`、`DARK_WALLPAPER=/path/dark.jpg` | 使用本地壁纸替代在线下载（避免下载版权素材） |
| `SKIP_FONTS=1` | 同 `--skip-fonts` |
| `MACOS_THEME_CACHE=/path` | 自定义下载/源码缓存目录（默认 `~/.cache/macos-sequoia-desktop`） |
| `MACOS_THEME_BACKUP=/path` | 自定义备份目录（默认 `~/.config/macos-theme-backup`） |
| `WHITESUR_GTK_REF` / `WHITESUR_ICON_REF` / `WHITESUR_CURSOR_REF` / `SF_FONTS_REF` / `WALLPAPERS_REF` | 覆盖默认固定的上游 commit SHA（默认值见 `scripts/lib.sh`，已测试可复现） |

## 手动分步操作

详见 [`docs/USER-GUIDE.zh-CN.md`](docs/USER-GUIDE.zh-CN.md)。核心步骤：

```bash
bash scripts/00-check.sh             # 00 环境检查（只读）
bash scripts/01-backup.sh            # 01 备份
bash scripts/02-install-deps.sh      # 02 无 sudo 准备构建依赖
bash scripts/03-install-theme.sh     # 03 构建安装 WhiteSur 主题/图标/光标
bash scripts/04-install-fonts.sh     # 04 安装 SF Pro 字体
bash scripts/05-install-wallpaper.sh # 05 安装 Sequoia 壁纸
bash scripts/06-install-extensions.sh# 06 安装并启用 5 个扩展
bash scripts/07-apply-settings.sh    # 07 应用外观设置
python3 scripts/screenshot.py /tmp/macos-desktop-preview.png   # 08 截图验证
```

所有步骤都是幂等的：可以重复运行，已存在的缓存/备份/主题会复用或跳过；修改脚本后可单独重跑某一步。

## 安装扩展列表

| UUID | 名称 | 用途 |
| --- | --- | --- |
| `user-theme@gnome-shell-extensions.gcampax.github.com` | User Themes | 加载 WhiteSur GNOME Shell 主题 |
| `blur-my-shell@aunetx` | Blur my Shell | 顶栏、Dock、概览、弹窗、文件夹磨砂模糊 |
| `rounded-window-corners@fxgn` | Rounded Window Corners Reborn | 窗口圆角（`borderRadius=15`，跳过 libadwaita 应用） |
| `just-perfection-desktop@just-perfection` | Just Perfection | 保留默认配置（GNOME Shell 定制备用） |
| `logomenu@aryan_k` | Logo Menu | 左上角 Apple 菜单，使用自制浅/深色 Apple SVG |

> 脚本**不会停用或删除**你原有的扩展（如 `macos-stats-pos@huts`、`sixuan-candidates@sixuan.dev`、Ubuntu Dock、Tiling Assistant、DING），也不会改动 `favorite-apps` 列表。

## 作为 OpenCode Skill 安装

OpenCode 会自动扫描以下位置（每个含 `SKILL.md` 的目录就是一个技能，目录名即技能 ID）：

- 全局：`~/.config/opencode/skills/<skill-id>/SKILL.md`
- 兼容路径：`~/.claude/skills/`、`~/.agents/skills/`
- 项目：`.opencode/skills/<skill-id>/SKILL.md`

推荐把仓库克隆或软链到全局 skills 目录：

```bash
git clone https://github.com/huts1234/macos-sequoia-desktop.git \
  ~/.config/opencode/skills/macos-sequoia-desktop

# 或者已克隆到别处时建软链：
ln -s /path/to/macos-sequoia-desktop ~/.config/opencode/skills/macos-sequoia-desktop
```

之后在 OpenCode 中可直接 `@macos-sequoia-desktop` 调用，或直接把 [`docs/AGENT-PROMPT.zh-CN.md`](docs/AGENT-PROMPT.zh-CN.md) 里的提示词发给智能体。

## 发给智能体的提示词

完整提示词（含约束条件与验收标准）见 [`docs/AGENT-PROMPT.zh-CN.md`](docs/AGENT-PROMPT.zh-CN.md)。最简版本：

```text
请使用 macos-sequoia-desktop skill，把当前 Ubuntu GNOME 桌面美化为 macOS 15 Sequoia 浅色风格。
要求：不 sudo、不修改系统文件、不注销/登出当前会话；保留我原有的扩展、Dock 固定应用与 favorite-apps；
按 skill 的脚本流程执行并处理扩展安装确认弹窗；完成后截图验证并汇报结果。
```

## 日常使用

```bash
# 浅色 / 深色 / 在两者间切换
~/.local/bin/macos-theme-mode light
~/.local/bin/macos-theme-mode dark
~/.local/bin/macos-theme-mode toggle

# 截图验证（通过 xdg-desktop-portal，自动清理 ~/图片 中生成的临时 Screenshot*.png）
python3 scripts/screenshot.py /tmp/macos-preview.png

# 把 Dock “显示应用程序”九宫格按钮放回右侧（默认本技能放在最左侧）
gsettings set org.gnome.shell.extensions.dash-to-dock show-apps-at-top false

# 如果 Dock 图标仍显示旧的“灰底彩色圆点”样式，重跑 07 即可重新应用 Launchpad 图标并刷新主题
bash scripts/07-apply-settings.sh

# 如果部分第三方应用图标显示为“禁止/缺失”图标，重跑 07 会自动修复（复制真实图标到用户 hicolor 并刷新缓存）
bash scripts/07-apply-settings.sh
```

`macos-theme-mode` 切换时会同步更新：GTK 主题、图标主题、GTK4/libadwaita 链接、Shell 主题、浅/深色壁纸与屏保壁纸、Logo Menu 的 Apple 图标（浅色 `#363636` / 深色 `#ffffff`）。

## 回滚与清理

```bash
# 恢复全部 dconf 设置（外观设置、Dock、扩展启用列表、壁纸 URI 等）以及 gtk4 链接状态
bash scripts/restore.sh

# 恢复设置 + 删除本技能安装的主题、图标、光标、字体、壁纸、Apple 图标、切换脚本和新增扩展
bash scripts/restore.sh --purge
```

- 备份位于 `~/.config/macos-theme-backup/`：`dconf-before.ini`、`enabled-extensions-before.txt`、`user-extensions-before.txt`、`background.orig`、`gtk4-symlinks-before.txt`（如原 `gtk.css` 为普通文件还会备份为 `gtk4-gtk.css.orig` 等）。
- `restore.sh` 恢复的是**备份时刻的全部 dconf 设置**，之后你手动改过的其他设置也会回到备份时刻；`--purge` 只会卸载美化前不存在的 5 个扩展（按备份记录判断），不会动你原有的扩展。
- `--purge` 后备份目录会保留，可手动删除。

## 仓库与更新

本仓库已发布在 GitHub：<https://github.com/huts1234/macos-sequoia-desktop>

修改文档或脚本后同步更新：

```bash
cd macos-sequoia-desktop
git status                                  # 确认没有误带个人文件/截图/字体
git add .
git commit -m "docs: update README"
git push
```

首次从本地发布到 GitHub 时的参考命令（仓库已创建，一般无需再执行）：

```bash
git init -b main
git add .
git commit -m "feat: macOS Sequoia desktop theme skill for Ubuntu GNOME"
gh repo create macos-sequoia-desktop --public --source=. --remote=origin --push
```

提交前可检查是否意外带入了个人文件：

```bash
git status
find . -name '__pycache__' -o -name '*.part.*'
```

本仓库内没有任何字体、壁纸、下载缓存或桌面截图；它们都在 `.gitignore`/缓存目录之外或按需下载。

## 版权与免责声明

- 仓库内的脚本、文档：MIT License（见 [`LICENSE`](LICENSE)）。
- `assets/apple-logo-light.svg`、`assets/apple-logo-dark.svg`：修改自 [WhiteSur-gtk-theme](https://github.com/vinceliuice/WhiteSur-gtk-theme) 的 `activities.svg`（GPL-3.0），同样按 GPL-3.0 授权。
- WhiteSur 主题/图标/光标、SF Pro 字体、macOS Sequoia 壁纸**不在本仓库中分发**，由脚本从以下公开仓库下载到你的本地用户目录，版权归各自权利人所有：
  - `vinceliuice/WhiteSur-gtk-theme`、`vinceliuice/WhiteSur-icon-theme`、`vinceliuice/WhiteSur-cursors`（GPL-3.0）
  - `sahibjotsaggu/San-Francisco-Pro-Fonts`、`LAYTAT/macOS-Wallpapers`
- Apple、macOS、Sequoia、SF Pro 等名称与标识是 Apple Inc. 的商标或受版权保护的作品；本项目为非官方社区项目，与 Apple Inc. 无关。请仅用于个人学习与本地美化，不要重新分发字体或壁纸。

## 相关文档

- [手动操作指南 USER-GUIDE.zh-CN.md](docs/USER-GUIDE.zh-CN.md)
- [智能体提示词 AGENT-PROMPT.zh-CN.md](docs/AGENT-PROMPT.zh-CN.md)
- [故障排查 TROUBLESHOOTING.zh-CN.md](docs/TROUBLESHOOTING.zh-CN.md)
- [技能入口 SKILL.md](SKILL.md)
