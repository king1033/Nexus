# Nexus 安装包

[Windows installer](../.github/workflows/release.yml) 是手动触发的 GitHub Actions 工作流。它为同一提交构建 Windows x64 客户端和各平台的 SSH 服务端，并将安装包及服务端上传为工作流构建产物。

1. 在已配置的 GitHub 仓库中，核对默认分支上的工作流以及 `windows-latest`、`windows-11-arm` 和 `macos-15` Runner 的可用性。
2. 在 Actions 中选中 **Windows installer**，选择候选提交所在分支并触发。核对运行实际使用的提交 SHA 与候选提交一致。
3. 成功后从同一次运行下载 `nexus-windows-x64` 和 `ssh-servers`。安装包文件名为 `Nexus-<version>-setup.exe`。记录运行链接、提交 SHA 和解压后 EXE 的 SHA-256，再用该 EXE 及同次 SSH 产物完成实机验收。[Windows 候选包验收](development-workflow.md#windows-候选包验收)

本地构建命令见 [项目 README](../README.md#构建与安装)。本地安装包内置当前工具链能够编译的 SSH 服务端。完整工作流内置 Windows x64、Windows Arm64、macOS x64、macOS Arm64、Linux x64、Linux Arm64 和 Linux RISC-V 64 的服务端。这里的平台是 SSH 目标主机的系统和架构。

Nexus 用固定的 Windows 安装标识支持覆盖安装。用户获取新版本的安装包后可直接安装更新。
