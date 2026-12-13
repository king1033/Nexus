# Nexus 安装包

Nexus 通过公开的 GitHub Releases 交付 Windows x64 安装包。安装、候选构建和发布操作见下文，双语官网的同步和部署见 [官网维护说明](../site/README.md#github-pages-项目站点)。

## 安装与升级

Windows x64 当前正式版为 Nexus `v2.0.13`（`2.0.13+46`）。该版本的发布说明提供安装包 SHA-256、签名状态和验收范围。[正式版下载与校验](https://github.com/king1033/Nexus/releases/tag/v2.0.13)

1. 打开 [Releases](https://github.com/king1033/Nexus/releases)，选择所需正式版，从 **Assets** 下载 `Nexus-<version>-setup.exe`。以该版本发布说明为准，不依赖 **Latest** 标记。
2. 在下载目录打开 PowerShell，执行以下命令，将示例文件名换成实际下载的文件。比对发布说明中的 SHA-256 和签名状态。不一致时停止安装。`NotSigned` 表示未签名，SHA-256 仅用于比对文件，不能证明发布者身份。

   ```powershell
   $installer = '.\Nexus-2.0.13-setup.exe'
   Get-FileHash -LiteralPath $installer -Algorithm SHA256
   Get-AuthenticodeSignature -LiteralPath $installer | Select-Object Status, SignerCertificate
   ```

3. 运行安装包，建议选择当前用户安装。默认安装位置为 `%LOCALAPPDATA%\Programs\Nexus`，完成后从开始菜单启动。升级时先关闭 Nexus，再用新版安装包手动覆盖安装。[首次启动](../README.md#首次启动) · [上游自动更新设计](auto-update.md)

如果覆盖升级后任务栏仍显示旧图标，右键点击原 Nexus 图标，选择「从任务栏取消固定」。退出 Nexus，再从开始菜单打开 Nexus，右键点击任务栏上的运行图标，选择「固定到任务栏」。原固定入口在覆盖升级后仍可启动新版，重新固定只用于刷新图标。

## 构建 CI 候选包

[Windows checks](../.github/workflows/checks.yml) 执行静态分析和 Windows 定向测试。[Windows installer](../.github/workflows/release.yml) 由手动触发，为同一提交构建 Windows x64 客户端和各平台 SSH 服务端，并上传构建产物。候选源码的检查证据见 [Windows 候选包验收](../workflows/development-workflow.md#windows-候选包验收)。

1. 确认 Nexus 发布版本和构建号，核对候选提交中 `pubspec.yaml` 的 `version`。`+` 前的版本用于安装包文件名和安装器 `AppVersion`。查验计划使用的发布标签及 Release，若已被其他构建占用，先确定新的发布版本，保留原标签和附件。
2. 核对目标 GitHub 仓库、默认分支上的工作流以及 `windows-latest`、`windows-11-arm` 和 `macos-15` Runner 的可用性。获得构建授权后，在 Actions 中选中 **Windows installer**，选择候选提交所在分支并触发。确认运行成功，且实际使用的完整提交 SHA 与候选一致。
3. 从同一次运行下载 `nexus-windows-x64` 和 `ssh-servers`。解压后记录运行链接、完整构建提交 SHA、版本、EXE 文件名、大小、SHA-256 和 Authenticode 状态。核对 SSH 产物的 `VERSION`、`servers.json`、七种压缩包的大小和 SHA-256，以及解压内容与对应原始二进制一致。
4. 用校验通过的 EXE 完成实机验收，并比对实际安装目录内的 SSH 服务端与同次产物。验收记录绑定构建 SHA 和 EXE 的 SHA-256。发布时使用该 EXE。

本地预验包和正式候选包可能使用相同的文件名。用构建 SHA、EXE 的 SHA-256 和 CI 运行链接辨识正式候选。完整工作流为 Windows x64 客户端随包提供七种 SSH 服务端，覆盖 Windows x64／Arm64、macOS x64／Arm64 和 Linux x64／Arm64／RISC-V 64。本地包的服务端范围取决于实际构建输入。构建命令见 [项目 README](../README.md#构建与安装)。

## 本地生成含虚拟显示驱动归档的预验包

从发布方的 [Virtual Display Driver 25.7.23](https://github.com/VirtualDrivers/Virtual-Display-Driver/releases/tag/25.7.23) 获取与目标 Windows 原生架构对应的 Driver Only ZIP。使用原始 ZIP。Inno Setup 在编译时按架构验证 SHA-256。

```powershell
# 使用已有 x64 Release 和 SSH 构建产物
dart run tool/build_windows.dart --skip-build --remote-built --bundle-remote --arch x64 --vdd-archive C:\path\to\VirtualDisplayDriver-x86.Driver.Only.zip
```

输出文件名以 `-vdd.exe` 结尾。安装器将 ZIP 和 MIT 许可证存入 `virtual-display` 目录。构建脚本同时在安装包旁输出 `Nexus-<version>-virtual-display.exe`。Arm64 及 Channel 产物的文件名带相应后缀。管理员从受控目录单独启动该工具。

新建 Arm64 Release 需使用原生 Arm64 的 Dart 和 Flutter。已有 Arm64 Release 时，可用 `--skip-build --arch arm64` 进入打包步骤，并传入对应的 Arm64 驱动 ZIP。

本机虚拟显示预验工具由 Windows 工程的 `nexus-virtual-display` 目标构建，供隔离环境中的管理员使用。`lease <device-instance-id> <seconds>` 只接受指定实例的已安装且禁用的 `Root\MttVDD` 显示设备，以及活动的本机控制台。租期为 1 到 3,600 秒。租期结束、按下 Ctrl+C 或检测到会话失效时，工具尝试将该设备设为跨重启禁用。强制终止进程或驱动拒绝禁用时，需要用设备管理器核对状态。驱动安装留待实机验收。RDP 断开后，由用户通过 Windows 恢复会话。

手机设置已移除手动激活入口。隔离预验使用上述管理员工具的 `lease` 命令。

## 公开发布 Windows 安装包

### 创建预发布草稿

1. 核对目标仓库及其公开状态、当前 Latest、目标标签与同名 Release（包括草稿）。确认 [合并与发布门禁](../workflows/development-workflow.md#合并与发布门禁) 中的主线检查和候选适用性。上传的 EXE 需匹配实机验收记录中的 SHA-256 和 Authenticode 状态。
2. 按授权用 `gh release create` 创建草稿，指定目标仓库、版本标签、验收通过的 EXE 和发布说明，并使用 `--draft --prerelease --latest=false`。新标签用 `--target` 指向原构建的完整 SHA。若标签已存在，先核对其最终指向同一构建提交，再用 `--verify-tag`。发现标签或 Release 已由其他构建占用时暂停。
3. 发布说明列出改动、实测及未测范围、CI 运行链接、完整构建 SHA、EXE 文件名、大小、SHA-256、签名状态、对应源码及许可证入口。确认草稿的目标和附件元数据，从草稿回下载 EXE 并比对 SHA-256。记录 Release ID 和附件 ID。

### 发布预发布版本

获得公开发布授权后，发布已校验的草稿并保留预发布标记。确认 `draft=false`、`prerelease=true`、标签指向原构建提交，Latest 仍指向原正式版。从未登录的公开入口回下载 EXE，复核 SHA-256 和 Authenticode 状态。保留上一正式版及其校验记录作为回退下载入口。

### 转为正式版

1. 核对当前 `main` 的 Windows checks、候选适用性、标签和验收件。获得转正式版的授权并明确哪个版本应为 Latest。
2. 编辑现有 Release，取消预发布标记并更新发布说明中的版本状态。沿用原标签、附件和验收信息。使用 GitHub CLI 时，以 `gh release edit` 的 `--prerelease=false` 转为正式版，并按授权明确 Latest 设置。
3. 通过 GitHub 核对 `draft=false`、`prerelease=false`、标签指向、附件 ID 和 `/releases/latest` 的实际结果。通过未登录入口再次下载 EXE，核对 SHA-256 与 Authenticode 状态，将结果记入 [路线图](../ROADMAP.md)。

正式版下载入口和双语更新日志的同步、部署及核验见 [官网维护说明](../site/README.md#github-pages-项目站点)。
