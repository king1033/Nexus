# Nexus 项目约定

- **项目边界**　Nexus 是基于 BaoCode 的 Windows Agent 编程工作台。Windows 是客户端的交付平台。SSH 服务端继续支持跨平台目标主机。
- **代码入口**　`lib/` 是 Flutter 客户端，`windows/` 是 Windows 原生启动与系统集成，`packages/` 包含共享组件及 SSH 服务端，`browser_extension/` 是 Chromium 扩展。安装包入口为 `tool/build_windows.dart`。
- **产品隔离**　保持 Nexus 的安装 ID、扩展公钥稳定。Windows 协议、启动命令、默认数据目录和浏览器原生宿主使用 Nexus 自有标识。浏览器扩展仅共享精确命名为「Nexus」的黄色标签组，组改色、改名或标签移出时撤销共享。
- **上游维护**　按记录的 BaoCode 基线移植变更。优先在应用展示、Windows 标识和发布入口实现差异，保留上游许可证及第三方声明，根 README 使用简体中文。同步后复核安装、数据隔离、更新源和浏览器身份。[同步说明](README.md#同步-baocode-上游)
- **分支删除**　默认保留本地和 GitHub 分支。删除须由用户或有权限的维护者明确授权，指定分支名和删除范围。分支删除是独立操作。禁止把分支删除配置为合并、CI 或定时任务的一部分。[分支操作](docs/development-workflow.md#分支合并与清理)
- **构建与验收**　同一工作区内串行运行 Flutter 测试和构建。Windows 交付须验证 Release、Inno Setup 安装包和最终安装包的关键入口。临时文件放在 `.tmp/` 的任务子目录。[AI 开发工作流](docs/development-workflow.md) · [路线图](ROADMAP.md)
