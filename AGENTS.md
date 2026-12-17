# Nexus 项目规范

## 项目定位与核心功能

Nexus 是基于 BaoCode 的 Windows Agent 编程工作台，定位为 Agent 控制面。Windows 是客户端的交付平台；Flutter 客户端在同一工作区集成 Agent 对话、代码编辑器、终端、Git 和浏览器工具，SSH 服务端继续支持跨平台目标主机。

- **本地工作台**：对话、编辑器、终端、Git、文件搜索、Markdown 预览、Stash 便签和最近关注。
- **远程项目**：通过 SSH 打开远端目录，Claude Code、文件与终端在目标主机执行。
- **Windows 交付**：Release、Inno Setup 安装包、`nexus://` 协议、`nexus.cmd` 文件定位和随包 Chromium 扩展。

## 核心目录结构

```text
Nexus/
├── lib/                 # Flutter 客户端：工作台、对话、编辑器、远程、通知
├── packages/            # 共享 Dart 包；bao_remote 为 SSH 服务端与远程协议
├── windows/             # Windows 原生启动、窗口与系统集成
├── browser_extension/   # Chromium 扩展（开发者模式加载）
├── site/                # 静态网站源码和构建入口，产物位于 build/site/
├── web/                 # 独立的 Flutter Web 入口，当前未交付
├── test/                # Flutter 与端到端测试
├── tool/                # 构建、安装包、图标与发布工具
├── docs/                # 现行产品、架构与交付文档
├── workflows/           # 项目专属 AI 开发与交付流程
└── .tmp/                # 本机临时证据与构建缓存，不入 Git
```

## 关键模块如何协作

- `lib/main.dart` 初始化应用。`lib/workbench.dart` 组装对话和 IDE 两种工作区视图。`lib/workspace/` 管理打开的项目和会话，按项目所属主机选择本地或远程服务。
- `lib/chat/` 通过 `AgentKernel` 接收对话事件。`lib/kernel/` 注册 Claude Code 适配器，`lib/remote/remote_claude.dart` 为启动、恢复及历史读取选择本地实现或 SSH RPC。远端文件、终端等请求通过 `packages/bao_remote` 的 Dart 客户端发往目标主机上的服务端。
- IDE 每个窗口拥有一个 `WorkbenchServices` 容器。`WorkspaceBinding` 在切换项目时重新绑定服务，命令、快捷键和面板由各功能注册。实现入口见 [IDE 工作台架构](docs/workbench-architecture.md)。
- `windows/runner/` 负责原生窗口与系统入口并接入 Flutter。`browser_extension/` 通过 Chromium Native Messaging 连接 `windows/BrowserBridge/`，再由 `lib/browser/` 接入桌面端。改协议、扩展身份或随包文件时，同时核对 Windows runner、原生宿主与安装器。

## 核心工作流

```text
[1] 需求梳理与任务规划（确认可观察结果与改动边界）
 |
 v
[2] 实施与审查（先复现、最小改动、定向测试）
 |
 v
[3] 本地预验与提交（Release 或安装包复跑入口）
 |
 v
[4] CI 候选包与实机验收（固定 EXE 哈希，Windows 干净环境）
 |
 v
[5] 合并与公开发布（草稿 → 预发布 → 正式版，核对 Latest）
 |
 v
[6] 同步下载入口与官网部署（双语页面、README、安装指南）
```

完整步骤、授权门禁和证据要求见 [AI 开发工作流](workflows/development-workflow.md)。上游移植用阶段台账维护逐项状态与验收证据，路线图维护阶段摘要和上游截点。[上游移植与台账](workflows/development-workflow.md#上游移植与台账)

## 文档入口

- 项目说明与使用手册：`README.md`
- 当前进度与验证快照：`ROADMAP.md`
- AI 开发与交付流程：`workflows/development-workflow.md`
- 安装包与发布：`docs/release.md`
- SSH 远程项目：`docs/ssh-remote.md`
- Windows 客户端开发：`docs/windows.md`
- 双语网站构建与预览：[网站维护说明](site/README.md)
- 工作台架构：`docs/workbench-architecture.md`
- 贡献指南：`CONTRIBUTING.md`

## 约定与注意事项

- **上游维护**　按记录的 BaoCode 基线移植变更。Dart 根包沿用 `baocode` 包名。优先在应用展示、Windows 标识和发布入口实现产品差异，保留上游 GPL-3.0 许可证及第三方声明，根 README 使用简体中文。同步后复核安装、数据隔离、更新源和浏览器身份。[同步说明](README.md#同步-baocode-上游)
- **文档目录**　现行文档从 `docs/` 进入，新增阶段方案放在 `docs/plans/`。`docs/archive/` 中的上游记录仅供追溯。项目专属 AI 流程从 `workflows/` 进入。
- **构建与验收**　同一工作区内串行运行 Flutter 测试和构建。Windows 交付须验证 Release、Inno Setup 安装包和最终安装包的关键入口。[AI 开发工作流](workflows/development-workflow.md#windows-候选包验收)
- **项目文件清理**　测试和夹具按项目输入核对。缓存、交付包与验收证据按用途和可恢复性处理。[项目文件清理](workflows/development-workflow.md#项目文件清理)

## 项目红线

- **产品隔离**　稳定保留 Nexus 安装 ID 和扩展公钥。Windows 协议、启动命令、默认数据目录和浏览器原生宿主采用 Nexus 自有标识。浏览器扩展仅共享精确命名为「Nexus」的黄色标签组，组改色、改名或标签移出时撤销共享。
- **分支删除**　默认保留本地和 GitHub 分支。删除是独立操作，须由用户或有权限的维护者明确授权并指定分支名和删除范围。禁止把分支删除配置为合并、CI 或定时任务的一部分。[分支操作](workflows/development-workflow.md#分支合并与清理)
- 回传上游的问题与改动不得混入 Nexus 的私有安装、数据和发布配置。

## 常用命令与验证

在仓库根目录执行。Windows 工具链见 [README](README.md#构建与安装)。本地开发从恢复依赖和启动调试版开始。

```bash
flutter pub get
flutter run -d windows
```

用下面的命令检查格式、静态分析、运行单个测试文件及其中一个用例。按改动范围替换文件或用例名称。

```bash
dart format --output=none --set-exit-if-changed test/platform/windows_product_identity_test.dart
flutter analyze --no-pub --fatal-infos
flutter test --no-pub test/platform/windows_product_identity_test.dart
flutter test --no-pub test/platform/windows_product_identity_test.dart --plain-name 'Nexus handles its own file links only'
```

修改扩展的标签组共享行为时，运行 `node --test test/browser/extension_sharing_test.cjs`。Windows CI 的定向集合见 [Windows checks](.github/workflows/checks.yml)。

跨模块核心改动或发布前按需串行运行全量测试和构建。下方两条构建命令分别生成 Windows Release 和随包分发 SSH 服务端的 Inno Setup 安装包。交付验收见 [安装包文档](docs/release.md)。

```bash
flutter test --no-pub
dart run tool/build_windows.dart --arch x64 --build-only
dart run tool/build_windows.dart --arch x64 --bundle-remote
```
