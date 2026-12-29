# OpenIDEA Launcher

简体中文 | [English](README_EN.md)

轻量级 macOS 原生项目启动器，让你像使用 Spotlight / JetBrains Toolbox 一样，通过全局快捷键快速模糊搜索并使用 [OpenIDEA](https://github.com/l0ng-ai/openidea) 打开 Java 项目。

纯 Swift + AppKit 开发，无任何第三方依赖，常驻菜单栏且不占用 Dock，完全离线运行。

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

## 运行环境

- **系统**：macOS 13.0 及以上（同时支持 Apple Silicon 与 Intel Universal 通用二进制）
- **依赖软件**：已安装 [OpenIDEA](https://github.com/l0ng-ai/openidea)

## 安装方式

### 方式一：从源码一键编译安装（推荐）

无需安装完整 Xcode，只需 macOS 自带的 Xcode Command Line Tools（如未安装，先执行 `xcode-select --install`）：

```bash
git clone https://github.com/fish1345jy/openidea-launcher.git
cd openidea-launcher
./build.sh
cp -R "build/OpenIDEA Launcher.app" /Applications/
open "/Applications/OpenIDEA Launcher.app"
```

> 使用 SSH 克隆可将第一行替换为 `git clone git@github.com:fish1345jy/openidea-launcher.git`。

### 方式二：下载预编译包（GitHub Releases）

如果仓库的 [Releases](https://github.com/fish1345jy/openidea-launcher/releases) 页面提供了压缩包：

1. 下载并解压，将 `OpenIDEA Launcher.app` 拖入 `/Applications`（应用程序）目录。
2. 由于本开源应用采用本地 ad-hoc 签名（无付费 Apple Developer ID 公证证书），首次打开如遇到 macOS 安全提示，可采用以下任一方式放行：
   - **右键** `OpenIDEA Launcher.app` → 点击「打开」→ 在弹窗中确认打开；或
   - 在终端执行：
     ```bash
     xattr -cr "/Applications/OpenIDEA Launcher.app"
     open "/Applications/OpenIDEA Launcher.app"
     ```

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
