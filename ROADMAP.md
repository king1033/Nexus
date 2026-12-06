# Nexus 路线图

> 当前移植和候选交付状态维护在 `sync/baocode-2.0.12` 分支的本路线图。阶段取舍及验证证据见[移植台账](docs/plans/2026-12-02-baocode-full-port.md)。

## 当前阶段

Nexus v2.0.9 私有正式版已交付。BaoCode v2.0.12 的本轮源码移植已收口，固定于 `sync/baocode-2.0.12` 的 `2914598a4180819e18d31f08a83fdabdf01f008e`。当前处于正式候选准备阶段。[移植台账与本地候选记录](docs/plans/2026-12-02-baocode-full-port.md#第-7-批--nexus-适配与候选交付)

2026-12-06 23:59 核对 Git 工作树登记，仅保留项目根目录。正式候选从根目录检出的 `sync/baocode-2.0.12` 接续，归并时的分支顶端为 `79ae442`。已有本地预验包的构建提交为 `2914598`。旧集成树的本机证据及构建产物已独立备份。

## 上游基线

BaoCode `main` 提交 [`e71fe9fce1f5ba0734212461e0f0edcdaff6007f`](https://github.com/baocode-dev/baocode/commit/e71fe9fce1f5ba0734212461e0f0edcdaff6007f)。初始下载目录与该提交的受跟踪文件一致。同步操作见 [README](README.md#同步-baocode-上游)。

## 进行中

- **正式候选准备。** 确定 Nexus 发布版本号并核对打包元数据。本地预验沿用 `2.0.9+42`。正式构建后登记实际提交 SHA、安装包 SHA-256 和签名状态。[CI 候选构建说明](docs/release.md#构建-ci-候选包)

## 待开始

- **Windows 候选包验收。** 使用固定哈希的 CI 安装包，验证干净安装、从 v2.0.9 覆盖升级、新品牌和升级后入口、BaoCode 并存、卸载及数据保留。复验 `nexus.cmd`、`nexus://`、浏览器握手与黄色「Nexus」组的共享和撤销。[Windows 候选包验收流程](workflows/development-workflow.md#windows-候选包验收)
- **合并与私有发布。** 候选验收通过后按授权合入 `main`，检查合并结果，再走私有预发布草稿、预发布和正式版流程。[合并与发布门禁](workflows/development-workflow.md#合并与发布门禁)
- **后续迭代。** #016 远端 ACP 自动下载安装后置。官网和正式版说明按候选实测结果定稿。[ACP 移植范围](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm) · [候选文案](docs/plans/2026-12-02-baocode-full-port.md#7a--官网说明与来源版本)
- **长会话热切换优化（后续迭代）。** 4B 已完成同场景复测与耗时定位，未测得热切换提速。首帧历史列表构建与布局是已定位的热点。后续用当前源码的 Windows Profile 构建复测热点并验证优化收益，独立于本轮源码移植和发布验收。[已完成的耗时定位](docs/upstream-sync-2.0.11.md#热切换耗时定位) · [后续复测口径](docs/plans/2026-12-02-baocode-full-port.md#第-4-批--会话索引性能与工作台)
- **官网分支清理。** `site/nexus-website` 的未提交改动已保存到本机 stash `547930f4bdcce5dba152902b4c20b37de30b95dd`。接续时先确认工作树干净并切回该分支，再按 SHA 恢复。24 项删除的归属已核对，其中 3 份旧素材通过移除预演，14 个官网构建文件的哈希一致。文件删除须按路径确认，旧 Issue 模板单独处理。候选继续沿用已验证的集成依赖锁。[官网分支核对记录](docs/plans/2026-12-02-baocode-full-port.md#7b--私有更新入口与候选验证)

## 阻塞

- **正式 CI 候选构建。** 等待候选分支推送及 CI 构建授权。正式包须从同一提交生成 Windows x64 安装包和七平台 SSH 服务端。本地尚缺 Windows Arm64、macOS x64 和 macOS Arm64 三种服务端。[CI 候选构建说明](docs/release.md#构建-ci-候选包)
- **真实 SSH／ACP 联验。** 需要获授权的隔离 SSH 主机、预装受支持的 CLI 和可登录的测试账号。验证首次部署、断线重连、ACP 登录、凭据归属和会话续接。[SSH 首次连接验收](workflows/development-workflow.md#windows-候选包验收)
- **手机、RDP 和虚拟显示联验。** 需要真实手机和跨网环境、RDP 会话及获授权的隔离 Windows 驱动测试机。验证手机跨网重连、屏幕预览与控制、断开撤权、重连重新授权及驱动启停。驱动内核策略校验此前未通过，实机需核对 Secure Boot 下的安装结果。[屏幕与虚拟显示验收范围](docs/plans/2026-12-02-baocode-full-port.md#6c--屏幕输入与虚拟显示的验收门槛)
- **Windows Arm64 桌面预验包。** 需要原生 Arm64 Dart 和 Flutter 工具链。本轮正式桌面候选为 Windows x64。[Arm64 构建说明](docs/release.md#本地生成含虚拟显示驱动归档的预验包)

## 最近完成

- 2026-12-06 21:18 本轮移植源码在 `sync/baocode-2.0.12` 提交为 `2914598`，涵盖本轮约定的 Windows、SSH、工作台、ACP 和手机链路。范围取舍和各批验证归移植台账，正式候选验收待做。[移植台账与候选记录](docs/plans/2026-12-02-baocode-full-port.md#第-7-批--nexus-适配与候选交付)
- 2026-12-04 03:13 #139 和 #148 通过 Windows 离线验证。本机 ACP 设置可见账号并支持模型缓存和显式刷新。2 项测试通过，已目检设置截图。真实 Google 账号和 CLI 待验。[5F ACP 账号与模型缓存](docs/plans/2026-12-02-baocode-full-port.md#5f--acp-账号与模型缓存)
- 2026-12-04 03:03 #086 ACP 搜索来源通过 Windows 定向回归。当前回合的搜索来源按查询补齐，保持工具结果和回复的顺序。118 项通过，1 项因 Windows 符号链接权限要求跳过。真实 CLI 和实际 SSH 待验。[5F ACP 搜索来源](docs/plans/2026-12-02-baocode-full-port.md#5f--acp-搜索来源)
- 2026-12-04 02:12 #015 ACP 自动记忆通过本机与 SSH 回环离线验证。新会话读取所属主机的项目记忆索引，写入遵循现有工具审批。99 项通过，1 项因 Windows 符号链接权限要求跳过。[5E ACP 自动记忆](docs/plans/2026-12-02-baocode-full-port.md#5e--acp-自动记忆)
- 2026-12-04 01:58 #025 的内核切换提示、跨页折叠和图片刷新通过 Windows 定向验收。对话历史可还原切换方向，翻页保留正在阅读的内容。本次扩展回归发现 1 项既有窄侧栏溢出，真实 CLI、SSH 与候选包待验。[5E 内核切换与查看器](docs/plans/2026-12-02-baocode-full-port.md#5e--内核切换与查看器)
- 2026-12-04 01:24 5E 跨内核移交通过 118 项 Windows 定向测试。Antigravity ACP 接手只补未同步历史，长预览保留最新结论，原记录不改写，失败可重试。本机和 SSH 回环已验；真实 CLI、SSH 和候选包未验。[5E 跨内核移交](docs/plans/2026-12-02-baocode-full-port.md#5e--跨内核移交)
- 2026-12-04 00:48 5E 的 ACP 自动压缩识别通过 Windows 离线验收。成功回合只对所属会话的新完成摘要显示自动压缩分隔线；用量下降本身不触发，回复仍保留。[5E 自动压缩](docs/plans/2026-12-02-baocode-full-port.md#5e--自动压缩识别)
- 2026-12-04 00:24 5E 的 ACP 实时用量和手动压缩后恢复通过 Windows 离线验收。回复未结束时已能更新上下文指示和明细；重开会话时仍可恢复保存的压缩后用量。[5E 实时用量](docs/plans/2026-12-02-baocode-full-port.md#5e--回合内实时用量)
- 2026-12-03 22:21 5D ACP 模型入口通过 Windows 离线验收。原生 ACP 隐藏窗口设置；SSH「检查 ACP」返回的目录可在同一连接选择模型做流式连通性测试，不自动登录。[5D 施工台账](docs/plans/2026-12-02-baocode-full-port.md#5d--施工顺序与验收)
- 2026-12-03 18:41 5C 接入运行中普通子 Agent 续流。主回合结束后仍能在原任务卡看到新增步骤；能确认一致的 ACP 工具不重复显示。[5C 施工与取舍](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 18:08 5C 接入独立后台任务输出。所属主机读取日志末尾，桌面任务卡和终端原位更新，支持复制；预览不写入历史。[5C 施工与取舍](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 17:45 5C 接入从主会话日志识别后台命令。仅在当前主会话的记录与正在运行的命令唯一匹配时推进队列；不读取独立任务输出。[5C 施工与取舍](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 16:18 5B 已接入 SSH 设置「登录 ACP」。用户确认后打开浏览器，成功后刷新当前主机的模型，断线或离开设置页会结束尝试。[第 5 批施工台账](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 15:41 5B 在已连接的 SSH 主机行提供「ACP 配额」，显示各配额窗口的剩余比例与本机重置时间。断线或离开设置页会取消查询。[第 5 批施工台账](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 11:07 5B 首个检查点通过离线验收。ACP 会话由项目主机启动、保存和回收，同项目联接可以恢复，审批沿用桌面。远端模型选择器未开放。[第 5 批施工台账](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 10:34 5A 在独立集成工作树完成主机内核与模型隔离。SSH 配置别名的内核选择不改写 OpenSSH 配置；已连接的主机可刷新 CLI，旧服务端提示更新。[第 5 批施工台账](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 10:00 4E Windows x64 本地候选通过干净安装和关键入口验收。已安装应用显示只读插件标签，CLI 与协议可定位文件，原生剪贴板跨进程、跨项目保留富文件引用。[第 4 批施工记录](docs/plans/2026-12-02-baocode-full-port.md#第-4-批--会话索引性能与工作台)
- 2026-12-03 08:59 完成 4D 工作台与设置。空项目重启后可恢复，重复用量行切换主题可保留展开项，供应商操作移到标题区，支持 Git 提交信息规则和显式开启的文件自动保留。[第 4 批施工记录](docs/plans/2026-12-02-baocode-full-port.md#第-4-批--会话索引性能与工作台)
- 2026-12-03 08:28 完成 4C 对话交互验收。最近关注跨主机排名，发送快捷键可即时切换，聊天支持跨日时间、任务里程碑、富内容复制与可取消润色。[第 4 批施工记录](docs/plans/2026-12-02-baocode-full-port.md#第-4-批--会话索引性能与工作台)
- 2026-12-03 07:45 完成第 4 批 4B 定向验收。行内编辑开合不跳位，视口上方折叠不再产生尾部空白；工作区状态编码和 SSH 随包首装压缩移到后台，保留刷盘及原有上传路径。[第 4 批施工记录](docs/plans/2026-12-02-baocode-full-port.md#第-4-批--会话索引性能与工作台)

## 最近验证

- 2026-12-06 22:46 `2914598` 本地预验复核安装包 SHA-256，Windows x64 服务端通过初始化、正常读文件、缺失路径报错后恢复及 EOF 退出。浏览器共享 5 项测试通过。官网移除 3 份旧素材的隔离预演中，14 个产物哈希一致。正式安装与远程连接待验。[本地预验产物记录](docs/plans/2026-12-02-baocode-full-port.md#7c--本地候选提交与产物)
- 2026-12-06 21:57 `2914598` 离线重建 Windows x64 Release，并用 Inno Setup 生成 `Nexus-2.0.9-setup.exe`。随包四种 SSH 服务端及其压缩包哈希已校验，安装包签名为 `NotSigned`。本次覆盖构建和打包输入核对，实机安装待验。[本地预验产物记录](docs/plans/2026-12-02-baocode-full-port.md#7c--本地候选提交与产物)
- 2026-12-06 17:48 #103 接入活动 RDP 会话的 GDI 只读预览。31 项 Flutter 定向测试、2 项 CTest、严格分析和 Windows x64 Release 构建通过，涵盖显示器绑定、采集断开与重新授权。真实 RDP 待验，断开的会话由用户通过 Windows 恢复。[第 6 批施工台账](docs/plans/2026-12-02-baocode-full-port.md#6c--屏幕输入与虚拟显示的验收门槛)
- 2026-12-06 17:38 #101 新增桌面虚拟显示请求和独立管理员确认，33 项 Flutter 定向测试、4 项 CTest、严格分析和 x64 Release 通过，已目检中文设置并实跑工具帮助入口。跨权限弹窗联验、真实驱动和 RDP 待做。[第 6 批施工台账](docs/plans/2026-12-02-baocode-full-port.md#6c--屏幕输入与虚拟显示的验收门槛)
- 2026-12-06 17:08 #103 补齐 Windows 屏幕共享的活动会话及普通桌面检查。模拟 RDP 断开与重连通过，旧会话保持失效。30 项 Flutter 定向测试、两组原生 CTest、本机普通桌面查询及 x64 Release 通过。RDP 实机待验。[第 6 批施工台账](docs/plans/2026-12-02-baocode-full-port.md#6c--屏幕输入与虚拟显示的验收门槛)
- 2026-12-06 12:45 #101／#103 的虚拟输出发现和独立管理员工具通过 30 项 Dart 定向测试、3 项 CTest、严格分析及 x64 Release 构建。普通安装包与可选驱动归档包均编译通过，配套工具的 `--help` 实测通过。真实驱动、手机和 Arm64 包待验。[第 6 批施工台账](docs/plans/2026-12-02-baocode-full-port.md#6c--屏幕输入与虚拟显示的验收门槛)
- 2026-12-04 20:07，#049 的本地 Inno Setup 安装包编译通过，构建日志确认收录屏幕采集助手。安装实机按原决定暂缓。[第 6 批施工台账](docs/plans/2026-12-02-baocode-full-port.md#6c--屏幕输入与虚拟显示的验收门槛)
- 2026-12-04 00:10 ACP 手动压缩用量恢复通过 89 项 Windows 定向测试及 7 个 Dart 文件的严格分析与格式检查。本机和回环 RPC 替身覆盖重开、续接失败、模型窗口隔离与历史回放；真实 CLI、SSH 和候选包未验。[5E 施工台账](docs/plans/2026-12-02-baocode-full-port.md#5e--冷启动压缩用量)
- 2026-12-03 22:53 ACP `/plan` 的 Windows 扩展回归 132 项通过、1 项组件夹具失败；修正夹具后单独复跑通过，已目检命令菜单。5 个 Dart 文件通过严格分析与格式检查。覆盖裸命令、附件、排队、拒绝与取消、旧请求不重放及 SSH 回环；真实 CLI 与 SSH 未验。[5D 施工台账](docs/plans/2026-12-02-baocode-full-port.md#5d--施工顺序与验收)
- 2026-12-03 22:21 ACP 模型连通性通过 111 项 Windows 定向回归、22 个 Dart 文件严格分析与格式检查。替身和 SSH 回环覆盖正确选模、拒绝、取消、断线及回收；已目检 SSH 选模与测试结果。真实供应商、真实 SSH 和候选包未验。[5D 施工台账](docs/plans/2026-12-02-baocode-full-port.md#5d--施工顺序与验收)
- 2026-12-03 22:13 ACP 上下文窗口通过 167 项 Windows 定向回归、7 个 Dart 文件严格分析和设置页截图目检。切换、拒绝及主机模型目录失效时不会沿用旧窗口。上一轮 Sonnet 200K 显示错误已修复并复验。真实 CLI 与 SSH 待验。[5D 施工台账](docs/plans/2026-12-02-baocode-full-port.md#5d--施工顺序与验收)
- 2026-12-03 21:15 ACP 手动 `/compact` 通过 74 项 Windows 定向回归及 5 个 Dart 文件严格分析，覆盖摘要延迟、日志改写、取消、断线、恢复和 SSH 回环回归。真实 CLI 与 SSH 待验。[5D 施工台账](docs/plans/2026-12-02-baocode-full-port.md#5d--施工顺序与验收)
- 2026-12-03 21:01 ACP Plan 通过 22 项 Windows 定向用例与 6 个 Dart 文件严格分析，覆盖旧 CLI 拒绝、取消、计划退回与明确开始，以及 SSH 回环先切换再发送。当时扩大回归暴露 Claude 模型选择器 200K 误显示为 1M，已在后续模型入口回归中修复并复验。[5D 施工台账](docs/plans/2026-12-02-baocode-full-port.md#5d--施工顺序与验收)
- 2026-12-03 18:41 5C 普通子 Agent 实时续流通过 79 项 Windows 定向回归及 13 个 Dart 文件的严格分析和格式检查。回环 RPC 验证所属主机读盘与原卡更新，已目检子视图；真实 CLI、SSH 和候选包未验。[5C 施工与取舍](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 18:08 5C 独立后台任务输出通过 73 项 Windows 定向用例、12 个 Dart 文件严格分析和格式检查，已目检任务终端。回环 RPC 验证输出来自服务端隔离目录，真实 CLI、SSH 和候选包未验。[5C 施工与取舍](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 17:45 5C 主会话日志后台任务补判通过 64 项 Windows 定向回归及 6 个 Dart 文件的严格分析和格式检查。离线夹具覆盖同名并发、双报、日志重写、取消／断线和队列交接，回环 RPC 通过；真实 CLI、SSH 和候选包未验。[5C 施工与取舍](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 17:18 普通 ACP 子 Agent 冷开／分页恢复通过 241 项 Windows 定向回归，8 项跳过，12 个文件通过严格分析与格式检查。回环 RPC 覆盖服务端旧记录恢复及兼容降级；真实 CLI 与 SSH 未验。[5C 施工与取舍](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 16:58 5C 已接入部分通过 347 项 Windows 定向测试，8 项跳过；29 个 Dart 文件通过严格分析和格式检查。已目检 Swarm 工作者视图；回环 RPC 验证历史从服务端隔离目录读取。真实 CLI、SSH 和 Windows 候选包未验。[5C 施工与取舍](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 16:18 5B 登录通过 61 项 Windows 定向测试、15 个 Dart 文件的严格静态分析与格式检查，并完成入口与授权弹窗目检。真实 CLI、供应商账号、凭据归属、实际 SSH 和候选包待验。[第 5 批施工台账](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
- 2026-12-03 15:41 5B 的 SSH 配额界面通过 41 项 Windows 定向测试、严格分析、格式检查和界面目检。回环 RPC 验证请求归属及取消，窄窗口可滚动查看长结果。真实供应商、真实 SSH 和候选包待验。[第 5 批施工台账](docs/plans/2026-12-02-baocode-full-port.md#第-5-批--远端内核antigravity-acp-与-swarm)
