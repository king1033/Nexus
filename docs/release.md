# Nexus 安装包

Nexus 当前通过 GitHub 私有仓库交付 Windows x64 安装包。正式版与预发布版都只对具备仓库访问权限的用户可见。Release 的版本状态和仓库可见性分别管理。

## 安装与升级

Windows x64 当前私有正式版为 Nexus `v2.0.12`（`2.0.12+45`）。该版本的发布说明提供安装包 SHA-256、签名状态和验收范围。[正式版下载与校验](https://github.com/king1033/Nexus/releases/tag/v2.0.12)

1. 用有仓库访问权限的 GitHub 账号打开 [Releases](https://github.com/king1033/Nexus/releases)，选择所需正式版，从 **Assets** 下载 `Nexus-<version>-setup.exe`。以该版本发布说明为准，不依赖 **Latest** 标记。
2. 在下载目录打开 PowerShell，执行以下命令，将示例文件名换成实际下载的文件。比对发布说明中的 SHA-256 和签名状态。不一致时停止安装。`NotSigned` 表示未签名，SHA-256 仅用于比对文件，不能证明发布者身份。

   ```powershell
   $installer = '.\Nexus-2.0.12-setup.exe'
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

也可以在同一 Windows 账号的管理员控制台运行 `arm <device-instance-id> <seconds>`，然后在 60 秒内从 Nexus 的手机设置点击「请求启用」。工具弹出管理员确认窗口，须在 30 秒内确认，随后再次检查设备实例和会话。等待期间，同账号同会话的本机进程可以发出弹窗请求。设备启用以管理员确认及控制台结果为准。

## 创建私有预发布草稿

1. 核对仓库为私有、已满足 [合并与发布门禁](../workflows/development-workflow.md#合并与发布门禁)，并确认将要上传的 EXE 与验收记录的 SHA-256 一致。记录 `Get-AuthenticodeSignature` 返回的签名状态，未签名记为 `NotSigned`。
2. 查验目标标签。若标签已存在，确认它最终指向候选包的原构建提交，指向其他提交则暂停。若标签尚不存在，创建草稿时使用原构建的完整 SHA 作为目标。
3. 获授权后，用 GitHub CLI 的 `gh release create` 指定目标仓库、版本标签、已验收 EXE 和发布说明，使用 `--draft --prerelease --latest=false`。标签尚不存在时用 `--target` 指定原构建的完整 SHA。复用现有标签时用 `--verify-tag` 确认远端标签存在。发布说明应包含改动、验收范围、CI 运行链接、构建 SHA、EXE 的 SHA-256 和签名状态。
4. 通过 GitHub 的 Release 元数据核对 `draft`、`prerelease`、目标标签和附件上传状态。标签尚不存在时查验 `target_commitish` 与构建 SHA 一致，并检查远端标签仍未创建。用草稿页面的附件下载入口或 GitHub 的附件 API 重新下载 EXE，与已验收包比对 SHA-256。在路线图记录草稿、原构建提交、校验结果和本机证据入口。

## 发布预发布版本

获得实际发布的独立授权后，从已校验的草稿发布，并保持仓库原有可见性。确认 GitHub 元数据中 `draft` 为 `false`、`prerelease` 为 `true`，标签最终指向原构建提交，仓库仍为私有。从发布页下载实际附件并核对 SHA-256，记录发布地址和校验结果，保留已验证的旧包及其校验记录作为恢复入口。

## 转为私有正式版

1. **转换前核对。** 确认仓库仍为私有，已有预发布满足 [发布门禁](../workflows/development-workflow.md#合并与发布门禁)。核对标签指向原构建提交，附件是同一份已验收的 EXE。若提交、哈希或签名与验收记录不符，暂停转换。
2. **在现有 Release 上编辑。** 获授权后，在指定版本的发布页选择 **Edit**，取消预发布标记，更新发布说明中的版本状态，再选择 **Update release**。保留原构建 SHA、SHA-256、签名状态和实测范围，区分随包服务端与已实连目标。发布说明提供与该 EXE 对应的源码及适用的许可证声明入口。不要移动标签、重传同一文件或更改仓库可见性，是否设为 **Latest** 单独决定。
3. **转换后复核。** 确认 `draft=false`、`prerelease=false`、仓库仍为私有，标签和附件 ID 未变。用有权限的账号从正式版回下载 EXE，对照验收记录核对 SHA-256 与 Authenticode 状态，并在路线图登记结果。若需要签名、重新构建或更换安装包，先按新产物重新验收，不覆盖既有验收记录。
