# Fcitx5 Rime Wanxiang for Omarchy

Fcitx5 + 中州韵（Rime）+ 万象拼音的 Omarchy 顶栏控制面板。顶栏显示当前输入法，
一次点击完成切换、主题应用、方案切换、重新部署与更新检查。

![Fcitx5 Rime Wanxiang panel](preview.png)

## 功能

- **当前输入法**：顶栏显示键盘图标和短名（英文 `EN`、中州韵 `ㄓ`），随切换实时更新。
- **悬浮提示**：当前输入法名称和快捷键 `Super+I`。
- **左键面板**
  - 当前分组内的输入法列表，点击即切换；多分组时切换分组
  - 中州韵：重新部署 Rime、同步用户词典，以及万象内置拼音方案切换（全拼、小鹤、微软、自然码等，切换后自动重新部署）
  - **主题预览**：左键点击主题即在右侧预览框展示该主题 `theme.conf` 的真实配色（背景、边框、文字、高亮），确认后点「应用此主题」才通过 D-Bus 实时生效；鼠标悬浮不再改动 Fcitx5
  - 依赖未就绪时显示「安装依赖并配置」，在终端中检查并安装缺失软件
  - 一键在终端启动 `rime-wanxiang-updater`
  - 打开 `fcitx5-configtool`
- **滚轮**：循环切换输入法。右键和中键不参与控制。
- **国际化**：英文、简体中文、繁体中文、日语、韩语、法语、德语、西班牙语（墨西哥）、葡萄牙语（巴西）、俄语，随 Omarchy 的语言设置实时切换。

## 依赖与初始化

必需：

- `fcitx5`、`fcitx5-rime`（提供中州韵）、`fcitx5-configtool`
- `rime-wanxiang-base-bin`（万象拼音方案；Arch 上来自 AUR）
- `rime-wanxiang-updater`（AUR）
- `python-gobject`（提供 `gi`，Arch 上通常随 Fcitx5 装好）

Omarchy 的插件系统没有安装钩子，所以在启用本插件**之前**显式运行一次初始化脚本：

```bash
git clone https://github.com/SorataAragaki/omarchy-fcitx5-rime-wanxiang.git
cd omarchy-fcitx5-rime-wanxiang
./setup.sh            # 检查、确认后安装缺失依赖，配置输入法，重新部署 Rime
./setup.sh --check    # 只检查，不改动系统
```

`setup.sh` 会把 `~/.config/fcitx5/profile` 配置为单一分组：

```
[Groups/0]
Name=Default
Default Layout=us
DefaultIM=rime

[Groups/0/Items/0]
Name=keyboard-us     # 英语（美国）

[Groups/0/Items/1]
Name=rime            # 中州韵（万象拼音）
```

已有配置会先备份为 `profile.bak.<时间戳>`；如果 `keyboard-us` 和 `rime`
都已存在则不会覆盖。运行后若输入法未立即出现，重启 Fcitx5 或重新登录即可。
面板里的「安装依赖并配置」入口做的事完全相同，只是用终端打开脚本方便确认。

## 安装

```bash
omarchy plugin add https://github.com/SorataAragaki/omarchy-fcitx5-rime-wanxiang.git --enable
```

放到顶栏右侧（manifest 的默认位置）：

```bash
omarchy bar put fcitx5-rime-wanxiang --section right
```

本插件替代了内置的 `omarchy.keyboard-layout`，避免顶栏出现两个相同读数：

```bash
omarchy plugin disable omarchy.keyboard-layout
```

想恢复内置组件：

```bash
omarchy plugin enable omarchy.keyboard-layout --section right --index 2
```

## 使用

- 左键点击顶栏图标打开面板，滚轮切换输入法。
- 主题页左键点击主题 → 右侧预览 → 「应用此主题」。
- 拼音方案页选择一个万象方案，Rime 会自动重新部署。

## 卸载

```bash
omarchy plugin remove fcitx5-rime-wanxiang --yes
omarchy plugin enable omarchy.keyboard-layout --section right --index 2
```

卸载插件不会删除 `setup.sh` 安装的软件包或 Fcitx5 配置；如需还原，请从
`~/.config/fcitx5/profile.bak.<时间戳>` 恢复并手动移除软件包。

## 结构

| 文件 | 作用 |
| --- | --- |
| `manifest.json` | 插件清单（`bar-widget` / `right`） |
| `BarWidget.qml` | 顶栏按钮、弹出面板与右侧主题预览 |
| `MenuRow.qml` | 面板行：图标、标题、副标题、勾选/箭头/加载动画 |
| `bin/fcitx5-panel` | 通过 D-Bus 读取状态、执行切换、主题读取/应用、Rime 与拼音方案操作，输出 JSON |
| `setup.sh` | 依赖检查安装、输入法初始化、Rime 重新部署 |
| `i18n/*.json` | 10 种语言的界面文案 |
| `LICENSE` | MIT 许可证 |

## 安全

所有写操作都会先校验参数：输入法必须存在于当前分组；主题必须是 `themes/` 下带
`theme.conf` 的真实目录；拼音方案必须来自万象内置方案表；颜色只接受 `#rrggbb`。
全程使用 D-Bus 与原子文件替换，不拼接 shell 命令。`setup.sh` 只包含固定包名，
不下载也不执行远程代码；安装前会逐项确认。
