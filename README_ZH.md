# OpenIDEA Launcher

[English](README.md) | 简体中文

**从 IntelliJ IDEA 切换到 [OpenIDEA](https://github.com/l0ng-ai/openidea)，不必重新整理旧 Java 项目的入口。**

OpenIDEA Launcher 是一款轻量级 macOS 原生菜单栏启动器，将 OpenIDEA、IntelliJ IDEA 和 JetBrains Toolbox 中已有的项目历史汇总到同一个搜索列表中。通过全局快捷键即可搜索并用 OpenIDEA 打开项目，不用反复翻找本地目录或手动维护收藏列表。

**[下载 macOS 版本](https://github.com/fish1345jy/openidea-launcher/releases/latest)** · [从源码编译](#方式二从源码编译安装) · [问题反馈](https://github.com/fish1345jy/openidea-launcher/issues)

macOS 13+ · Apple Silicon 与 Intel · Swift + AppKit · 无第三方依赖 · MIT 开源

## 10 秒演示

![全局快捷键唤出、搜索示例项目并用 OpenIDEA 打开](docs/demo.gif)

*流程示意，使用虚构项目，并非实机录屏。* [MP4 视频版](docs/demo.mp4)

## 快速开始

1. 按照下方说明下载预编译包或从源码编译安装。
2. 在任意应用中按 `⇧⌘Y`，呼出搜索窗口。
3. 输入项目名或缩写（例如输入 `oa` 找到 `order-api-service`），按回车即可用 OpenIDEA 打开。

启动器会自动读取现有的项目历史。如果项目未出现在 IDE 历史中，可将对应代码根目录添加到扫描目录。启动器只读取已有项目记录，不迁移项目文件、不修改 IDE 配置。

## 运行环境

- **系统**：macOS 13.0 及以上（同时支持 Apple Silicon 与 Intel Universal 通用二进制）
- **依赖软件**：已安装 [OpenIDEA](https://github.com/l0ng-ai/openidea)

## 安装方式

### 方式一：下载预编译包

1. 打开 [最新版本](https://github.com/fish1345jy/openidea-launcher/releases/latest)，在 Assets 中下载 macOS Universal ZIP（不要误选 Source code 源码压缩包）。
2. 如需验证下载文件的完整性，可对照 Release 中发布的 SHA-256 校验值。
3. 解压后，将 `OpenIDEA Launcher.app` 拖入 `/Applications`（应用程序）目录，然后启动。

> **签名及首次启动：** 当前发布包使用 ad-hoc 签名，尚未经过 Apple 公证（notarization），首次启动时 macOS 可能阻止打开。请先确认源码及下载来源，再参考 [Apple 官方安全打开应用指南](https://support.apple.com/en-us/102445)；也可选择下方的源码编译方式。

### 方式二：从源码编译安装

无需安装完整 Xcode，只需 macOS 自带的 Xcode Command Line Tools（如未安装，先执行 `xcode-select --install`）：

```bash
git clone https://github.com/fish1345jy/openidea-launcher.git
cd openidea-launcher
./build.sh
cp -R "build/OpenIDEA Launcher.app" /Applications/
open "/Applications/OpenIDEA Launcher.app"
```

> 使用 SSH 克隆可将第一行替换为 `git clone git@github.com:fish1345jy/openidea-launcher.git`。

## 功能特性

- **全局快捷键唤起**：默认 `⇧⌘Y`，支持在搜索面板右上角或菜单栏自定义组合键，支持冲突保护与恢复默认。
- **自动汇聚历史项目**：无需繁琐配置，默认自动读取以下来源的最近项目记录，并在本地持久化以防 IDE 最近列表滚动丢失：
  - OpenIDEA（`recent.json`、`recent-groups.json`、`history`）
  - IntelliJ IDEA（Ultimate / Community 各版本 `recentProjects.xml`）
  - JetBrains Toolbox（仅导入关联 IntelliJ IDEA 的项目，自动跳过已隐藏项和其他 IDE 项目）
- **自定义扫描目录**：可通过菜单栏或面板底部「扫描目录」添加一个或多个代码根目录（向下扫描 3 层，自动识别 Maven / Gradle / `.idea` Java 项目，遇到多模块构建根目录自动停止，跳过 `target`、`build`、`node_modules` 等目录）。
- **模糊与多关键词搜索**：支持按项目名、别名、缩写子序列、多关键词及路径搜索（例如输入 `order api` 或 `oa` 定位 `order-api-service`），同名项目清晰展示路径区分，优先按最近打开时间排序。
- **失效路径管理**：已删除或移动的项目会标记为「路径失效」，可一键从启动器移除（仅隐藏记录，不删本地文件、不修改 IDE 历史；路径恢复后会自动重新出现）。
- **原生登录自启**：通过 macOS `SMAppService` 一键开关登录时自动启动。
- **100% 本地隐私安全**：不联网、无遥测，仅在本地读写启动器自身的偏好与历史记录。

## 使用说明

| 操作 | 说明 |
| --- | --- |
| `⇧⌘Y` | 呼出 / 隐藏搜索窗口（默认快捷键） |
| 输入关键字 | 按项目名、别名、首字母子序列或路径模糊搜索 |
| `↑` / `↓` | 切换选中项 |
| `Enter` / 单击 | 用 OpenIDEA 打开选中项目（已打开则切换窗口） |
| `Esc` / 失去焦点 | 关闭搜索窗口 |

### 常用设置

- **修改快捷键**：点击搜索框右上角当前快捷键，或点击菜单栏图标 → `修改快捷键…`，直接按下新组合键（需包含 `⌘`、`⌃` 或 `⌥` 中至少一个）并回车保存。
- **添加 / 移除扫描目录**：点击搜索框底部 `扫描目录 ▾`，或点击菜单栏图标 → `扫描目录`。首次扫描 `文稿` / `下载` 等受保护目录时，请允许 macOS 授予目录访问权限。
- **移除失效记录**：点击「路径失效」条目右侧的垃圾桶图标即可移除。
- **开机自启**：点击菜单栏图标 → 勾选 `登录时启动`。

## 开发与测试

项目结构非常精简：

- `main.swift`：应用入口（以 `.accessory` 模式启动，不显示 Dock 图标）
- `Projects.swift`：IDE / Toolbox 历史聚合、目录扫描、搜索排序与失效记录管理
- `Launcher.swift`：菜单栏、全局快捷键、原生 `NSPanel` 搜索界面与快捷键录入
- `Icon.swift`：纯代码生成应用 `.icns` 图标
- `build.sh`：编译 `arm64 + x86_64` Universal `.app` 并进行本地签名校验
- `tests/main.swift`：隔离临时目录与独立 `UserDefaults` 的核心逻辑测试

运行单元测试（不会影响本机任何真实配置）：

```bash
swiftc Projects.swift tests/main.swift -o /tmp/openidea-launcher-tests \
  && /tmp/openidea-launcher-tests \
  && rm -f /tmp/openidea-launcher-tests
```

## 数据位置与卸载

应用仅在本地保存以下数据：

- 历史记录：`~/Library/Application Support/OpenIDEA Launcher/history.json`
- 偏好设置（快捷键、扫描目录、已移除失效项摘要）：`~/Library/Preferences/io.github.openidea-launcher.plist`

如需完全卸载：

1. 在菜单栏取消勾选 `登录时启动`，然后点击 `退出 OpenIDEA Launcher`。
2. 删除 `/Applications/OpenIDEA Launcher.app` 及上述两个本地数据文件即可。

## 开源协议

本项目基于 [MIT License](LICENSE) 开源。
