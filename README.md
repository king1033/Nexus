# Nexus

Nexus 是基于 BaoCode 的开源 Agent 编程工作台，定位为 Agent 控制面。Windows 客户端在同一工作区集成 Agent 对话、代码编辑器、终端、Git 和浏览器工具，支持通过 SSH 打开远程项目。[上游项目](https://github.com/baocode-dev/baocode)

## 构建与安装

在 Windows x64 上准备 Flutter 3.47.5（含 Dart 3.13.4）、Visual Studio 的「使用 C++ 的桌面开发」工作负载、Windows SDK、Rustup 和 Inno Setup 6。从项目根目录运行以下命令。

```bash
flutter pub get
dart run tool/build_windows.dart --arch x64 --bundle-remote
```

在 `build/installers/` 中运行 `Nexus-<version>-setup.exe`。默认安装到 `%LOCALAPPDATA%\Programs\Nexus`，可从开始菜单启动。升级时运行新版安装包。完整 SSH 服务端的 CI 构建方式见 [安装包文档](docs/release.md)。

当前用户卸载时，卸载器会移除仍指向本安装的 `nexus.cmd` 和对应的用户 `PATH` 条目，并保留应用数据。全用户安装的命令入口由各账户在「设置 → 常规」中移除。

## 使用

- **工作区与对话**　在 Nexus 中打开本地项目或连接 SSH 主机，通过编辑器、终端和 Git 操作项目。在设置中配置模型供应商后即可开始 Agent 对话。[SSH 远程项目](docs/ssh-remote.md)
- **文件定位**　在「设置 → 常规」安装 `nexus.cmd`，再从新终端使用 `nexus -g "<文件>:<行>:<列>"`。系统文件链接格式为 `nexus://file/<绝对路径>:<行>:<列>`。
- **浏览器共享**　在 Chrome 或 Edge 的扩展页启用开发者模式，选择「加载已解压的扩展程序」，打开 Nexus 安装目录中的 `browser_extension`。连接后点击扩展按钮共享当前页。Agent 只能访问精确命名为「Nexus」的黄色标签组。改色、改名或将标签移出组即可撤销共享。
- **应用数据**　默认保存在 `%APPDATA%\nexus`。可用 `NEXUS_DATA_DIR` 指向已有的可写目录。

## 参与开发

开发与验证步骤见 [贡献指南](CONTRIBUTING.md)，当前进度见 [路线图](ROADMAP.md)。

## 同步 BaoCode 上游

BaoCode 的源码来源与基线见 [路线图](ROADMAP.md#上游基线)。Nexus 使用独立的 Git 历史。同步时按已记录的上游基线对照并移植变更，复核 Nexus 自有的标识、安装入口和数据隔离。

## 许可证

应用按 [GPL-3.0-only](LICENSE) 授权。独立组件和第三方代码的许可证见各组件目录。
