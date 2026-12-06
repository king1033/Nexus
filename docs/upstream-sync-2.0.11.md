# BaoCode v2.0.11 选择性移植

以 Nexus `3a0abac` 为施工起点，保留 BaoCode `e71fe9fce1` 为原始引入基线。对照正式版 `8dbe1e69f1`，SSH 批次额外纳入正式版后的 `e498df40df`。按任务记录上游来源、实际改动和验证证据。[上游版本差异](https://github.com/baocode-dev/baocode/compare/e71fe9fce1f5ba0734212461e0f0edcdaff6007f...v2.0.11)

| 任务 | 施工范围 | 验收 |
|---|---|---|
| Windows 文件定位 | 链接解析、本地路径、资源管理器调用及对应测试。保留 Nexus 协议与启动命令。[上游补丁](https://github.com/baocode-dev/baocode/commit/b254dc28d0) | 中文、空格和 `#` 路径，验证光标行列、冷启动、已运行实例转发及资源管理器定位。 |
| Windows 托盘 | Windows 原生通道注册和 Dart 托盘、窗口处理及测试。[上游补丁](https://github.com/baocode-dev/baocode/commit/c8542caeb3) | 有历史窗口位置的冷启动、托盘恢复最后窗口、托盘失败时最小化。 |
| SSH 稳定性 | 跳板机与 OTP、通道确认与流合并、Windows 转发与 PowerShell 探测。客户端与服务端成套构建，保留现有远端目录和服务端版本。[转发与保活](https://github.com/baocode-dev/baocode/commit/9fb5f47930) · [通道溢出](https://github.com/baocode-dev/baocode/commit/e26038a55a) · [PowerShell 探测](https://github.com/baocode-dev/baocode/commit/e498df40df) | Linux x64 和默认 Shell 为 `cmd.exe` 的 Windows x64 首次部署与读取，跳板机 OTP、拒绝转发回退、断线恢复、主机密钥变化拒绝。 |
| 远程会话 | 符号链接项目匹配与会话分页。[路径匹配](https://github.com/baocode-dev/baocode/commit/31267082f5) · [分页修复](https://github.com/baocode-dev/baocode/commit/baaad630d4) | 同一项目多路径可找回原会话，超长单轮可分页。 |
| 最近关注 | 侧栏本地和远程会话的待处理入口。[上游实现](https://github.com/baocode-dev/baocode/commit/fb4269f9b2) | 待审批、待回答、未读与完成状态正确，能跳到目标会话并批量标记已读。 |
| 界面响应 | Windows Shell 操作和会话切换中的可复现阻塞点。[Windows Shell](https://github.com/baocode-dev/baocode/commit/7937e91010) · [会话切换](https://github.com/baocode-dev/baocode/commit/4c3eb4250a) | 使用相同环境、长会话和操作比较前后耗时。 |

首批为 Windows 文件定位、托盘、SSH。先做本地回归，再以同一候选提交的 Windows 安装包和七种 SSH 服务端做验证。固定 EXE 哈希，验证干净安装、v2.0.9 覆盖安装、BaoCode 并存与卸载，并分别记录 SSH 实连和随包校验的平台。批准候选后沿现有私有发布流程交付。[候选包验收](../workflows/development-workflow.md#windows-候选包验收) · [发布门禁](../workflows/development-workflow.md#合并与发布门禁)

## 本地提交与验收边界

2026-12-02，`site/nexus-website` 的 `c304fb5` 提交了文件链接解析、Windows 路径规范化、启动时原生通道的注册顺序和托盘调用失败后的重试状态。使用仓库锁定依赖的隔离快照，文件链接、通知服务、通知设置和 Windows 产品标识合计 26 项定向测试通过。`fc7dad8` 单独提交回复建议的解析与显示，23 项定向测试通过。

在 2026-12-02 的拆分检查点，原生托盘恢复与品牌改动共用文件，Windows Shell 工作线程待补异步完成消息分发，SSH 与远程历史分页共用服务端，远程文件引用及「最近关注」与其他功能共用工作台入口或双语文案。后续适配及验收范围见第 1 至 3 批台账，源码已随 `sync/baocode-2.0.12` 的 `2914598` 收口。[v2.0.12 移植台账](plans/2026-12-02-baocode-full-port.md#范围与状态)

下文的 Windows Sandbox 和 OpenSSH 记录对应此前各次构建与测试。本轮验证覆盖上述提交的定向测试。基于最终提交重新构建安装包、复验 Windows 实机入口以及验证真实 2FA 跳板机和七平台同源候选，均列入候选包验收。

## 首批移植记录

- Windows 文件定位采用 `b254dc28d0`，并引入 `7937e91010` 中 Windows 原生 Shell 工作线程部分，因为资源管理器补丁依赖其原生调用结构。数据目录的调用适配参考 `1f315431f9`。[Shell 工作线程](https://github.com/baocode-dev/baocode/commit/7937e91010) · [调用适配](https://github.com/baocode-dev/baocode/commit/1f315431f9)
- 托盘采用 `c8542caeb3` 的 Windows、Dart 实现和共享测试。
- SSH 依次采用 `f2aeb75df0`、`ee67aeb879`、`c935544b5b`、`e26038a55a`、`685fdb7711` 中的 SSH 部分、`9fb5f47930` 和 `e498df40df`。Windows 探测用例放入 Nexus 的现有远程测试套件。[跳板机与 OTP](https://github.com/baocode-dev/baocode/commit/f2aeb75df0) · [过期提示和会话恢复](https://github.com/baocode-dev/baocode/commit/ee67aeb879) · [服务端异常处理](https://github.com/baocode-dev/baocode/commit/c935544b5b) · [跳板机凭据](https://github.com/baocode-dev/baocode/commit/685fdb7711)

远端旧构建自动清理需先确定目录归属和回退策略。新增供应商、ACP 能力、手机远控和虚拟显示由对应产品需求驱动。

## 第二批移植记录

- 会话找回采用 `31267082f5` 的 Claude Code 部分。同一项目从符号链接或实际路径打开时，合并会话列表、保留重复 ID 的最新记录，并继续使用原会话文件读取历史。
- 远程分页采用 `baaad630d4` 及 `66ae1ebaf` 中单轮大小上限与分页边界的逻辑，不引入持久化会话索引或搜索功能。优先保持整轮；单轮过大时按消息边界拆分，保留工具调用与结果。[分页前置改动](https://github.com/baocode-dev/baocode/commit/66ae1ebaff655420230c84b9f4b92fa31fdf69c5)
- 「最近关注」采用 `fb4269f9b2`。入口汇总本地和 SSH 会话，不受侧栏当前的主机筛选限制；批量标记已读不会清除待处理事项。Nexus 额外处理会话重新加载后的序号重置，保证下一轮仍能更新完成时间和未读状态。

## 本地验证

- 锁定依赖的静态分析通过。Flutter 定向回归 198 项通过、8 项跳过。浏览器共享边界 5 项通过。旧实现复现了 2 项 `#` 路径失败，移植后均通过。[定向回归](../.tmp/upstream-sync-2.0.11/regressions-locked.log)
- Windows x64 Release 和 Inno Setup 本地构建通过。沙盒使用的 EXE 的 SHA-256 为 `04badebf452fc8b67b69396dc73006b02efe7ed9da39fec5d0287a0268306782`，签名状态为 `NotSigned`。实际安装的 4 种 SSH 服务端与本地构建一致，版本为 `2.0.9.42-0a67632d1566`。[构建日志](../.tmp/upstream-sync-2.0.11/build-locked.log) · [已安装服务端](../.tmp/upstream-sync-2.0.11/sandbox/output/installed-ssh.json)
- 离线 Windows Sandbox 实测当前用户干净安装、开始菜单启动、默认数据目录和浏览器原生宿主注册。中文、空格和 `#` 路径通过 `nexus://` 和 `nexus.cmd -g` 指定行列，文件资源管理器选中了目标文件。命令面板自动化超时，经「设置 → 通用」启用 CLI 后复验通过。有历史窗口位置时冷启动，关闭最后窗口后可从托盘恢复同一进程。[启动与定位](../.tmp/upstream-sync-2.0.11/sandbox/output/smoke.log) · [CLI](../.tmp/upstream-sync-2.0.11/sandbox/output/palette.log) · [资源管理器选中项](../.tmp/upstream-sync-2.0.11/sandbox/output/explorer-selection.txt) · [托盘记录](../.tmp/upstream-sync-2.0.11/sandbox/output/tray.log)
- 从 Nexus v2.0.9 正式包覆盖到本地构建，随后卸载。保留 Nexus 数据，BaoCode 程序哈希、协议和浏览器原生宿主注册均通过核对。[覆盖与卸载](../.tmp/upstream-sync-2.0.11/sandbox/output/upgrade.log)
- Windows 端以新客户端组件和新构建 Linux x64 服务端，经实际 OpenSSH SOCKS5 连接隔离主机。首次上传成功并读取预置文件。[Linux SSH 实连](../.tmp/upstream-sync-2.0.11/ssh/client.log)
- Windows OpenSSH 沙盒实连发现随包 OpenSSH 缺少 Windows 首次部署需要的 `sftp.exe`。补包后核对已安装文件哈希，使用该客户端及随包 Windows x64 服务端实测 `cmd.exe` 环境的 PowerShell 探测、SFTP 部署和远端文件读取。补包 EXE 的 SHA-256 为 `3760f446555fc481d53f8c0edf22dc176e5485a6cfeb290828bd2f731ecbe382`。[补包构建](../.tmp/upstream-sync-2.0.11/build-sftp.log) · [Windows SSH 实连](../.tmp/upstream-sync-2.0.11/sandbox/output/windows-client-subsystem.log)
- 第二批在 Windows 串行运行侧栏、会话扫描、远端会话找回及分页套件，80 项通过，整库静态分析通过。远端项目通过进程内 RPC 验证。重新加载后完成时间不更新的问题在修复前已复现，修复后回归通过。[定向回归](../.tmp/upstream-sync-2.0.11/phase2-final-tests.log) · [静态分析](../.tmp/upstream-sync-2.0.11/phase2-analyze.log) · [修复前复现](../.tmp/upstream-sync-2.0.11/phase2-reload-before.log)

## SSH 回退修复与本地候选

- Windows 客户端组件连接真实隔离 Linux x64 OpenSSH。主机关闭端口转发后，原实现进入标准输入输出回退，RPC 初始化在 30 秒后超时。服务端收到回退指令后暂停输入订阅，待环回连接建立、转发令牌及首块尾部字节并接管订阅后再恢复输入。修复版实测以 `stdio_fallback` 在 2243 ms 内建连，首次部署并读到预置文件。[修复前](../.tmp/nexus-sync-candidate/linux-ssh/component-fallback.log) · [修复后](../.tmp/nexus-sync-candidate/linux-ssh/component-fallback-fixed.log)
- Windows 上的 51 项定向回归及整库静态分析通过，覆盖输入交接、通道重连、Windows 引导、产品标识和远程历史。输入交接用例用可控拨号验证分段指令、同一输入块的尾部字节和等待期间到达的后续数据。同一用例在原实现丢失拨号期间到达的字节，修复后逐字节一致。[回归](../.tmp/nexus-sync-candidate/final-regressions.log) · [修复前](../.tmp/nexus-sync-candidate/fallback-test-before.log) · [修复后](../.tmp/nexus-sync-candidate/fallback-test-final.log) · [静态分析](../.tmp/nexus-sync-candidate/final-analyze.log)
- Windows x64 Release 和 Inno Setup 本地候选构建通过，包含第二批和回退修复。EXE 的 SHA-256 为 `10ccb3eeed7a65e64eba6b8cc1df458edcdaf95093f22acdc18d16acfd9e4da9`，签名状态为 `NotSigned`。四种随包服务端版本为 `2.0.9.42-445dd45ac99f`，Linux x64、Arm64、RISC-V 64 和 Windows x64 的原始文件、gzip、清单及解压结果均与打包输入一致。[构建日志](../.tmp/nexus-sync-candidate/build-fixed.log) · [候选校验](../.tmp/nexus-sync-candidate/candidate-fixed.json)

## 修复版安装验收

- 离线 Windows Sandbox 干净安装上述 EXE，核对安装包及 13 个安装文件的 SHA-256，通过开始菜单启动并检查 `nexus://`、Edge 原生宿主和命令面板安装的 `nexus.cmd`。包含中文、空格及 `#` 的路径可定位到指定行列。CLI 初次自动校验查的是本地工作区，随后的界面及持久状态确认在当前 SSH 工作区打开本地文件，光标位于第 2 行第 5 列。[已安装文件](../.tmp/nexus-sync-candidate/sandbox-output-fixed/installed-checks.json) · [协议定位](../.tmp/nexus-sync-candidate/sandbox-output-fixed/editor.png) · [CLI 定位](../.tmp/nexus-sync-candidate/sandbox-output-fixed/step-24.png)
- 已安装应用连接隔离 Windows x64 OpenSSH，首次部署的服务端 SHA-256 与随包文件一致，IDE 打开预置文件。应用拒绝不匹配的主机密钥并显示指纹变化。中断客户端 SSH 传输后，同一会话 324 ms 内自动重连，IDE 成功读取另一份预置文件。[首次读取](../.tmp/nexus-sync-candidate/sandbox-output-fixed/step-16.png) · [指纹拒绝](../.tmp/nexus-sync-candidate/sandbox-output-fixed/step-4.png) · [重连日志](../.tmp/nexus-sync-candidate/sandbox-output-fixed/events.log) · [重连后读取](../.tmp/nexus-sync-candidate/sandbox-output-fixed/step-20.png)
- 从 Nexus v2.0.9 正式版覆盖到修复包，再卸载，Nexus 的数据标记和 BaoCode 的可执行文件、协议、浏览器原生宿主均保留。卸载清除了 Nexus 的协议、浏览器原生宿主、`nexus.cmd` 和对应用户 `PATH` 条目。宿主轮询超时后，来宾完成了覆盖和卸载，最终日志均通过。[覆盖与卸载](../.tmp/nexus-sync-candidate/sandbox-output-fixed/upgrade.log) · [CLI 清理](../.tmp/nexus-sync-candidate/sandbox-output-fixed/uninstall-cli.json)
- 真实 2FA 跳板机缺少测试环境。完整七平台同源候选缺 macOS x64、macOS Arm64 和 Windows Arm64 构建。

## 第三批移植记录

- 远端 `@` 文件引用从当前项目主机的握手读取主目录。路径查询沿用所属主机的文件服务，工作区内仍插入相对引用。显式根路径无法解析或读取时返回空候选。目录可用 `Tab` 下钻，`Enter` 插入引用。含空格的目录可插入引用，连续下钻仍受输入框空白分词规则限制。文件候选菜单按内容增宽，空间不足时保留末级路径和完整引用的悬停提示。[主目录与下钻](https://github.com/baocode-dev/baocode/commit/a13fba9cac) · [路径边界](https://github.com/baocode-dev/baocode/commit/fb69d2f06e) · [长路径菜单](https://github.com/baocode-dev/baocode/commit/92f13e235b)
- 回复建议仅从当轮最后一段助手文本的合法尾部提取。正文独立标签从显示文本中移除，行内示例及代码原样显示。兼容旧 XML、全角冒号和流式尾部。Nexus 采用尾部提取规则，上游补丁还会回查正文和同轮更早的助手文本。[上游标签补丁](https://github.com/baocode-dev/baocode/commit/d3b1ed54c9)

最终 Windows x64 Release 在隔离 Windows Sandbox 中连接真实 Linux x64 和 Windows x64 OpenSSH。两端均从 `@~/` 看到了对应主机的目录，用 `Tab` 进入目录并用 `Enter` 将预置文件插入输入框。悬停引用显示对应主机上的完整路径。用 Windows 远端的长路径连续下钻两层，核对菜单在窗口边缘增宽、路径截短和文件引用插入。沙盒中的可执行文件与 Dart AOT 产物哈希与构建输出一致。56 项定向测试和整库静态分析均通过。测试覆盖窄窗口菜单、回复建议解析、流式隐藏和按钮栏行为。

## 长历史会话切换基线

Windows Profile、Skia、60 Hz，3 个独立进程测量 4 个各含 240 轮的本地 JSONL 会话。冷打开按正常路径加载最近 10 轮，热切换复用这一页。从选择会话到该页就绪并完成下一帧，冷打开中位数 143.7 ms（12 次），热切换中位数 113.7 ms（36 次）。首帧场景构建延迟的逐轮 p90 中位数为 66.6 ms 和 95.6 ms。此数据用于定位热切换中的耗时。上游提交同时改动 Markdown、Git、工作区、存储和 ACP 等路径，保留为后续定位的参考，暂缓整批移植。[场景](../.tmp/nexus-sync-candidate/profile-src/tool/perf/perf_scenarios.dart) · [实测报告](../.tmp/nexus-sync-candidate/profile-results/report.md) · [上游提交](https://github.com/baocode-dev/baocode/commit/4c3eb4250a46a5dda9adeb9d75bfd1bd83eb3e6c)

### 热切换耗时定位

沿用同一台 Windows 主机、四个各 240 轮的会话及 Profile、Skia、60 Hz 配置。原程序和加计时探针的程序各运行 3 个独立进程，每组 12 次冷打开、36 次热切换。原程序复测热切换中位数为 117.4 ms。探针记录的热切换会话选择耗时中位数为 0.302 ms、历史页绑定 0.017 ms。目标会话在 36 次热切换中均复用历史页，无 JSONL 重放。首帧历史列表构建与布局耗时中位数为 45.9 ms（20.95–117.07 ms），逐样本占首帧 `drawFrame` 耗时比例中位数为 66.5%。光栅化耗时中位数为 4.2 ms。[逐次样本](../.tmp/nexus-phase3-perf/results/samples.csv) · [汇总](../.tmp/nexus-phase3-perf/results/aggregate.log)

另取 12 次热切换做细粒度追踪。段落布局及固有尺寸测量的中位数分别为 20.9 ms 和 6.6 ms，追踪开销与上面的常规计时分开记录。后续可用同一场景验证历史行布局改动的效果，计时终点是 Flutter 帧回调，实际显示器呈现时间未测量。[详细追踪](../.tmp/nexus-phase3-perf/results/trace-aggregate.log)
