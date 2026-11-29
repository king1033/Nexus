# Nexus 安装包

## 构建 CI 候选包

[Windows checks](../.github/workflows/checks.yml) 执行静态分析和 Windows 定向测试。[Windows installer](../.github/workflows/release.yml) 由手动触发，为同一提交构建 Windows x64 客户端和各平台 SSH 服务端，并上传构建产物。候选源码的检查证据见 [Windows 候选包验收](development-workflow.md#windows-候选包验收)。

1. 核对目标 GitHub 仓库、默认分支上的工作流以及 `windows-latest`、`windows-11-arm` 和 `macos-15` Runner 的可用性。
2. 获得构建授权后，在 Actions 中选中 **Windows installer**，选择候选提交所在分支并触发。确认运行成功，且实际使用的完整提交 SHA 与候选一致。
3. 从同一次运行下载 `nexus-windows-x64` 和 `ssh-servers`。解压后记录运行链接、完整提交 SHA、`Nexus-<version>-setup.exe` 的大小及 SHA-256。核对 SSH 产物的 `VERSION`、`servers.json`、七种压缩包的大小和 SHA-256，以及解压内容与对应原始二进制一致。
4. 用校验通过的 EXE 完成实机验收，并比对实际安装目录内的 SSH 服务端与同次产物。发布时使用该 EXE。

本地构建命令见 [项目 README](../README.md#构建与安装)。本地安装包内置当前工具链能够编译的 SSH 服务端。完整工作流内置 Windows x64、Windows Arm64、macOS x64、macOS Arm64、Linux x64、Linux Arm64 和 Linux RISC-V 64 的服务端。这里的平台是 SSH 目标主机的系统和架构。

## 创建私有预发布草稿

1. 核对仓库为私有、已满足 [合并与发布门禁](development-workflow.md#合并与发布门禁)，并确认将要上传的 EXE 与验收记录的 SHA-256 一致。记录 `Get-AuthenticodeSignature` 返回的签名状态，未签名记为 `NotSigned`。
2. 查验目标标签。若标签已存在，确认它最终指向候选包的原构建提交，指向其他提交则暂停。若标签尚不存在，创建草稿时使用原构建的完整 SHA 作为目标。
3. 获授权后，用 GitHub CLI 的 `gh release create` 指定目标仓库、版本标签、已验收 EXE 和发布说明，使用 `--draft --prerelease --latest=false`。标签尚不存在时用 `--target` 指定原构建的完整 SHA。复用现有标签时用 `--verify-tag` 确认远端标签存在。发布说明应包含改动、验收范围、CI 运行链接、构建 SHA、EXE 的 SHA-256 和签名状态。
4. 通过 GitHub 的 Release 元数据核对 `draft`、`prerelease`、目标标签和附件上传状态。标签尚不存在时查验 `target_commitish` 与构建 SHA 一致，并检查远端标签仍未创建。用草稿页面的附件下载入口或 GitHub 的附件 API 重新下载 EXE，与已验收包比对 SHA-256。在路线图记录草稿、原构建提交、校验结果和本机证据入口。

## 发布预发布版本

获得实际发布的独立授权后，从已校验的草稿发布，并保持仓库原有可见性。确认 GitHub 元数据中 `draft` 为 `false`、`prerelease` 为 `true`，标签最终指向原构建提交，仓库仍为私有。从发布页下载实际附件并核对 SHA-256，记录发布地址和校验结果，保留已验证的旧包及其校验记录作为恢复入口。

Nexus 通过安装包手动交付和升级，用户获取新版 EXE 后可直接覆盖安装。BaoCode 的 [自动更新设计](auto-update.md) 为上游资料。
