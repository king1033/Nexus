# Nexus 路线图

## 上游基线

BaoCode `main` 提交 [`e71fe9fce1f5ba0734212461e0f0edcdaff6007f`](https://github.com/baocode-dev/baocode/commit/e71fe9fce1f5ba0734212461e0f0edcdaff6007f)。初始下载目录与该提交的受跟踪文件一致。同步操作见 [README](README.md#同步-baocode-上游)。

## 进行中

1. **用新 CI 候选包复验卸载。** 本地修复包已通过离线沙盒的干净安装和同版本覆盖安装后卸载。下次锁定 CI 包后复验清理 `nexus.cmd` 和对应用户 `PATH`，并保留无关命令、BaoCode 与两款应用数据。[本地卸载核对](.tmp/windows-uninstall-fix/results/uninstall-checks.json)
2. **代表性 SSH 连接待验收。** 七种已安装服务端与同次 CI 产物逐一匹配。实际连接需在可访问获授权 SSH 测试主机的隔离环境中进行。[Windows 候选包验收](docs/development-workflow.md#windows-候选包验收)

## 最近完成

- 2026-11-29 04:30 修复当前用户卸载后残留 `nexus.cmd` 及用户 `PATH` 的问题。卸载器确认脚本属于当前安装后清理命令和匹配路径，保留用户数据和无关命令。本地新包通过干净安装及原 CI 包同版本覆盖后卸载。[卸载实现](tool/baocode.iss) · [覆盖安装证据](.tmp/windows-uninstall-fix/results/uninstall-overlay.log)
- 2026-11-29 02:27 完成候选提交 `c1acadb` 的 [Windows 安装包构建](https://github.com/king1033/Nexus/actions/runs/46172174761)。同次运行的 Windows x64 EXE 和七种 SSH 服务端已下载并校验，可进入实机验收。
- 2026-11-29 01:30 创建私有 GitHub 仓库并推送首次提交。确认仓库可见性为私有，远端 `main` 指向本地候选提交 `c1acadb`。
- 2026-11-29 00:57 建立 Nexus 独立 `main` 的首次提交，纳入 Windows 客户端、SSH 服务端、浏览器扩展、构建配置、测试和文档，作为后续 CI 构建的源码基线。
- 2026-11-29 00:47 更新开发工作流、项目约定和安装包文档，明确本地预验与首次提交顺序、同次 CI 产物的核对方式及浏览器共享边界的验收条件。[AI 开发工作流](docs/development-workflow.md) · [安装包文档](docs/release.md)
- 2026-11-29 00:37 修复扩展共享边界。只有精确命名为「Nexus」的黄色标签组可共享。组改色、改名或标签移出后撤销共享，并清理调试和录制状态。新本地安装包已通过离线实测。
- 2026-11-28 23:19 完成 Windows 自动化回归。修复长历史复制和会话切换语义树问题、SSH 主机移除时的项目隐藏状态和 Windows 调试状态保存，并校正本机路径、界面交互和异步测试夹具。交付候选完成全量回归、静态分析和 Windows 定向检查。
- 2026-11-28 17:21 修复便签合并顺序。创建时间相同的便签按编号升序合并，仍以最小编号的便签为目标。
- 2026-11-28 16:45 修复 Windows 便签并发保存和代理探测误报。便签仍先写完整临时文件，仅在替换短暂受阻时重试；最终失败保留旧内容并抛出错误。代理探测将 Win32 错误码 `1225` 归类为「拒绝连接」，保留系统错误详情。
- 2026-11-28 16:12 更新 Windows 开发、安装包、SSH、供应商导入、便签和手机连接说明。标注 BaoCode 上游 Goal、自动更新和商店资料的适用范围，并在 README 增加 SSH 使用入口。[Windows 开发](docs/windows.md) · [SSH 远程项目](docs/ssh-remote.md) · [供应商导入](docs/upstream-import.md)
- 2026-11-28 15:43 精简 [README](README.md)、[贡献指南](CONTRIBUTING.md) 和 [项目约定](AGENTS.md)，同步 PR 模板，移除旧的 BaoCode 贡献门禁说明。
- 2026-11-28 14:45 将项目目录更名为 `Nexus`，同步工作区首页的项目入口。
- 2026-11-28 14:14 更新 [本地项目初始化](docs/development-workflow.md#本地项目初始化)，补充按锁文件恢复依赖、按 Git 状态执行初始化及核对忽略规则的步骤。通过源码检查后，在项目根目录对现有空 `main` 重跑 `git init`。
- 2026-11-28 14:08 复核源码后更新 [AI 开发工作流](docs/development-workflow.md)，明确本地初始化、本地预验和 CI 包验收的通过条件，纳入真实对话、双向协议、扩展隔离和卸载复验。确认原 Git 元数据在本轮开始时已不存在，在项目根目录重新初始化独立 `main`。
- 2026-11-28 12:45 按授权删除旧的本地 Git 元数据并独立初始化 `main`。保留源码、安装包和验收证据；未暂存、提交或配置远端。原 BaoCode 源码基线保留为来源记录，不再作为 Git 共同祖先。
- 2026-11-28 12:36 清理 17 处历史验收 Emoji 缓存、根目录 Flutter 诊断日志和两份无工作流调用的旧 PR 门禁脚本。四份旧沙盒配置及验证脚本改用同一套只读 Chrome／Node 运行时，移除逐文件哈希一致的重复副本，合计清理约 1.31 GiB。保留双语更新记录、历史验收证据和候选安装包。
- 2026-11-28 11:46 实测当时的 Nexus 2.0.9 本地候选包，覆盖离线 Windows Sandbox 首次安装、开始菜单启动、默认数据目录、编辑保存与重开、系统协议、Chrome 扩展握手，以及 Nexus 会话驱动的浏览器工具调用。
- 2026-11-28 02:21 移除根目录下旧 Linux、macOS 桌面插件注册产物，以及两个无调用方的旧 CI Action。Windows 客户端与跨平台 SSH 服务端的构建入口保持不变。
- 2026-11-28 01:57 完成 Nexus 独立的 Windows 安装、数据、启动和扩展身份，不迁移旧版。用同一套「N + 连接节点」图形更新应用、Windows 可执行文件与安装器、浏览器扩展；保留 BaoCode 上游参考素材。安装器明确列出打包入口，且不修改 PATH；`nexus.cmd` 由设置安装。[生成脚本](tool/make_nexus_icons.py)
- 2026-11-28 00:05 完成本地 Windows Release 启动参数验收，修正独立窗口的 ReasonCode 标题。旧冒烟只检查窗口恢复文件，漏掉了默认主窗口模式的 IDE 工程状态。

## 最近验证

- 2026-11-29 04:34 用隔离 Release 和同次 CI 的七种 SSH 服务端编译本地 x64 修复包，核对 1,600 个打包输入及 EXE SHA-256 `dbb719e2978f5ccec2bd0448160ed70a25d66094469b4371e637a58948064878`。离线 Windows Sandbox 实测新包干净安装、UI 启用命令及 CLI 定位，再卸载通过；原 CI 包经命令面板启用后，同版本覆盖安装并卸载通过。10 个边界用例通过，覆盖其他安装、未启用、符号链接、空或缺失 `PATH`、不支持或格式异常的 `PATH`；核对其余条目、原值类型及机器 `PATH` 保留。BaoCode 冷启动、协议定位和浏览器握手复验通过；两款应用的数据标记及 BaoCode 入口保留。Windows 产品标识测试 2 项通过。[候选校验](.tmp/windows-uninstall-fix/installers/final/candidate.json) · [卸载核对](.tmp/windows-uninstall-fix/results/uninstall-checks.json) · [覆盖安装与边界回归](.tmp/windows-uninstall-fix/results/regression.log) · [BaoCode 握手](.tmp/windows-uninstall-fix/results/coexist-browser-after-retry.json)
- 2026-11-29 03:02 在禁网 Windows Sandbox 验收 [CI 运行 46172174761](https://github.com/king1033/Nexus/actions/runs/46172174761) 的 Nexus 2.0.9 x64 EXE。当前用户干净安装、开始菜单启动、默认数据目录、命令面板安装 `nexus.cmd`、行列定位、单文件冷启动和无效路径恢复、独立窗口 `-n`／`-r`、编辑落盘与重开通过。重复启动的验收脚本曾报非全新状态；先启动的实例独立完成安装并通过核验。七种已安装 SSH 服务端与同次 CI 产物匹配，未连接 SSH 主机。真实 Edge 的共享条件、撤销与恢复通过；Nexus 实际对话经环回测试模型列出共享页、读取其正文并拒绝未共享页，未调用真实模型供应商。[安装与 SSH](.tmp/windows-ci-acceptance/results/browser-staged.log) · [共享边界](.tmp/windows-ci-acceptance/results/boundary-staged-result.json) · [对话](.tmp/windows-ci-acceptance/results/chat-result.png)
- 2026-11-29 03:02 同一 CI 包与官方 BaoCode 2.0.9 在沙盒并存。双向 URI 均到达正确实例并打开文件至第 3 行第 5 列；BaoCode 首次未自动置前，复测通过，Nexus 卸载后也观察到未自动置前但文件已定位。同一 Edge 中两款扩展各自握手并拒绝访问对方的测试页。Nexus 卸载器返回 0，应用、快捷方式、右键菜单、协议及原生宿主注册均移除，但 `nexus.cmd` 和用户 `PATH` 仍残留，卸载验收未通过。两款应用数据标记保留，BaoCode 的安装文件和注册入口未改变，冷启动、URI 定位及浏览器握手复验通过。[协议和阶段日志](.tmp/windows-ci-acceptance/results/coexist.log) · [双扩展](.tmp/windows-ci-acceptance/results/coexist-browser-dual.json) · [卸载核对](.tmp/windows-ci-acceptance/results/uninstall-checks.json) · [卸载后握手](.tmp/windows-ci-acceptance/results/coexist-browser-after.json)
- 2026-11-29 02:27 核对 [Windows installer](https://github.com/king1033/Nexus/actions/runs/46172174761) 与 Windows 检查使用同一提交 `c1acadb`。下载同次运行的 `nexus-windows-x64` 和 `ssh-servers`，核对服务端版本 `2.0.9.42-c5df50aad5b5`、七种压缩包的大小和 SHA-256，以及解压内容与对应二进制一致。EXE 的 SHA-256 为 `862dd9c852260c1b15c8f38ce91bcb494f349689d0d1319473ae514ad105ff3d`。尚未安装或验证 SSH 连接。[产物校验记录](.tmp/github-ci-candidate/run-46172174761/verification.json)
- 2026-11-29 01:45 候选提交 `c1acadb` 的 [Windows checks](https://github.com/king1033/Nexus/actions/runs/46170803546) 通过，覆盖静态分析及 Windows 产品标识、浏览器集成和 SSH 服务端选择的定向测试。
- 2026-11-29 00:57 按 Git 忽略规则核对 4,928 个首次提交候选文件，与全量回归的冻结清单逐文件对比 SHA-256。浏览器共享边界回归 5 项通过，修复后的本地安装包和扩展脚本哈希与离线验收记录一致。
- 2026-11-29 00:47 对照源码、现有 CI 配置、Git 状态和沙盒证据核对文档。相对链接及章节锚点检查通过，文档新增的 Node 扩展回归命令 5 项通过，现有本地候选包的 SHA-256 与记录一致。
- 2026-11-29 00:37 扩展边界回归在旧脚本上 4 项失败，修复后 5 项通过。Flutter 浏览器定向测试 14 项通过、6 项跳过，静态分析通过。复用已验证的 x64 Release，核对 1,597 个随包输入中仅扩展后台脚本发生变化，重新生成 EXE。离线 Windows Sandbox 完成干净安装和开始菜单启动，核对已安装扩展哈希一致。Edge 分步复验通过原生握手、有效组读取、拒绝蓝色同名组和小写黄色组及未分组标签。改色或改名后清理调试和录制状态，恢复资格后重新可读。新 EXE SHA-256 为 `6ca3238878f8d6c33594961ef7a3dda5aa311a2f9cc046d3b1d3aed0d674e0a2`。[回归用例](test/browser/extension_sharing_test.cjs) · [构建记录](.tmp/browser-sharing-boundary/input/candidate.json) · [沙盒复验结果](.tmp/browser-sharing-boundary/results/boundary-staged-result.json)
- 2026-11-29 00:03 用同一安装包的随包扩展，在隔离 Edge 中用空白页复验组名和颜色。黄色「Nexus」组可共享、无组和小写「nexus」黄组被排除，但蓝色「Nexus」组仍会被列入并判定为可共享，不符合「组名精确匹配且为黄色」的要求。源码确认共享枚举与判定只检查名称。首次提交和 CI 候选包暂缓。[边界结果](.tmp/windows-regression/installer-acceptance/results/browser-group-boundary.json)
- 2026-11-29 00:01 在干净的离线 Windows Sandbox（10.0.26100）实测 SHA-256 为 `06e4fae49b4e9fd466634acfc75376a2e470f169cecbb8d36f7ee0c4fd22ffc9` 的 Nexus 2.0.9 安装包。当前用户安装、开始菜单启动、默认数据目录、用户 PATH 上的 `nexus.cmd -g`、`nexus://` 转发和定位均通过。初次自动操作命令面板超时，随后从设置安装命令并实测。单文件冷启动和缺失文件报错后打开有效文件通过；独立 IDE 窗口中 `-n` 打开新窗口，`-r` 在同一窗口句柄打开另一文件，均与界面光标位置一致。通过编辑器修改并保存测试文件，核对磁盘内容与关闭标签后重开的界面一致。Edge 随包扩展完成原生握手，默认创建黄色「Nexus」组，拒绝未分组测试页。其他组色见后续复验。隔离测试切换配置时，两次自动关闭窗口未在 8 秒内结束进程，脚本仅终止对应沙盒测试进程，未判定正常手动退出行为。[安装日志](.tmp/windows-regression/installer-acceptance/results/install.log) · [命令](.tmp/windows-regression/installer-acceptance/results/palette.log) · [协议](.tmp/windows-regression/installer-acceptance/results/protocol.png) · [单文件冷启动](.tmp/windows-regression/installer-acceptance/results/cold-file-first.png) · [独立窗口](.tmp/windows-regression/installer-acceptance/results/separate.log) · [保存重开](.tmp/windows-regression/installer-acceptance/results/editor-reopened.png) · [浏览器结果](.tmp/windows-regression/installer-acceptance/results/sandbox-browser.json)
- 2026-11-28 23:19 离线构建 Windows x64 Release 和 Inno Setup 安装包。使用锁定依赖和经 SHA-256 核验的 WebView2 SDK。4,927 个构建输入与回归候选一致，核对了本地四种 SSH 服务端的架构、随包二进制及压缩包校验值。安装包 SHA-256 为 `06e4fae49b4e9fd466634acfc75376a2e470f169cecbb8d36f7ee0c4fd22ffc9`。隔离数据目录下，Release 直接打开工作区、带工作区与文件的命令冷启动、`-g` 行列定位及运行中转发通过。单文件冷启动未取得定位证据；Windows Sandbox 启动后未产生安装日志，实际安装入口和独立窗口仍待验收。[构建日志](.tmp/windows-regression/delivery-release-cached-sdk.log) · [打包日志](.tmp/windows-regression/delivery-pack-cached-sdk.log) · [产物校验](.tmp/windows-regression/delivery-local-artifacts.json) · [运行证据](.tmp/windows-regression/release-cold-cli/smoke.log)
- 2026-11-28 22:44 使用同一冻结源码在 Windows 串行执行 19 批全量测试，覆盖 582 个套件，28 个因宿主约束排除。8,037 项通过、72 项跳过、零失败，无未注册、未结束或空套件。源码 SHA-256 清单前后一致。静态分析无问题，6 个 Windows 定向套件 92 项通过、6 项跳过。[全量证据](.tmp/windows-regression/delivery-full) · [静态分析](.tmp/windows-regression/delivery-analyze.log) · [Windows 定向检查](.tmp/windows-regression/delivery-windows-checks.jsonl)
- 2026-11-28 22:12 第三轮 Windows 全量覆盖 581 个套件，8,033 项通过、72 项跳过、2 项失败，运行前后源码一致。SSH 主机增删用例复现了单独隐藏的项目被错误恢复，改为记录由移除主机关联隐藏的项目，并验证重载后仍区分两种隐藏来源。主题测试中的 Windows 调试状态替换失败，改用唯一临时目录，短暂拒绝访问时有界重试。修复后，主机、主题、落盘和调试相关 5 个套件共 28 项通过。[第三轮日志](.tmp/windows-regression/candidate-full) · [定向复验](.tmp/windows-regression/host-theme-retry.jsonl)
- 2026-11-28 21:28 第二轮全量的第 2 批出现输入延迟测试间歇失败，Windows 实际帧耗时使本应快速的输入触发了 113 ms 日志。确认失败后停止该轮。改用可控时钟验证 99 ms 不记录、100 ms 记录，以及分段耗时和合并记录。生产代码继续使用 Stopwatch。输入诊断及相邻组件的 4 个套件共 27 项通过。[失败日志](.tmp/windows-regression/final-full/batch-02.jsonl) · [修复复验](.tmp/windows-regression/input-lag-after.jsonl)
- 2026-11-28 21:20 Windows 首轮全量分 19 批覆盖 581 个可运行套件，28 个套件因宿主约束排除。源码清单前后一致，8,030 项通过、72 项跳过、6 个错误终态，涉及语言模式、SVG 图标和 Antigravity 用量记录。静态分析无问题，Windows 定向检查 92 项通过、6 项跳过。独立复现了 SVG 图标测试的栈溢出，改用异步读取随包资源后，连同语言模式、Antigravity 和用量代理，4 个套件共 26 项通过。[全量证据](.tmp/windows-regression/approved-full) · [静态分析](.tmp/windows-regression/approved-final-analyze.log) · [Windows 定向检查](.tmp/windows-regression/approved-windows-checks.jsonl) · [修复复验](.tmp/windows-regression/three-fixes.jsonl)
- 2026-11-28 20:47 Windows 定向复跑中，旁支会话 9 项和嵌套仓库 4 项通过。聊天查找栏仅在显示时挂载其浮层，旁支切换及返回通过桌面语义树检查。[定向回归](.tmp/windows-regression/approved-overlay.jsonl)
- 2026-11-28 20:44 Windows 定向复验中，输入框、源码管理仓库切换及 CLI 发现相关的 4 个套件通过 230 项、跳过 8 项。侧栏归档、工作区路径和终端文件链接等 5 个套件通过 107 项。手机连接、模型选择、通知、搜索、设置和模型代理的相关用例已复验。长会话跨轮复制用例在本机的定向诊断中从约 8 秒降到约 0.8 秒，复制内容的完整性断言通过。触控板和滚动条用例通过。旁支会话切换的独立复跑仍触发语义树节点漏提交，待定位。[输入框与内核](.tmp/windows-regression/approved-first.jsonl) · [路径](.tmp/windows-regression/approved-paths.jsonl) · [复制与界面](.tmp/windows-regression/approved-chat-retry.jsonl) · [旁支会话](.tmp/windows-regression/approved-aside-node.jsonl)
- 2026-11-28 17:21 使用固定时钟与倒序编号复现便签合并乱序。修复后，Windows 便签存储和落盘测试共 22 项通过，覆盖附件重定位、重载后编号指向和并发保存。[复现日志](.tmp/windows-regression/stash-merge-before.log) · [回归日志](.tmp/windows-regression/stash-merge-after.log)
- 2026-11-28 16:45 在 Windows 定向运行便签落盘、代理探测及网络设置测试，33 项通过。覆盖 150 轮双实例并发保存、持续拒绝时保留原文件和清理临时文件、真实环回端口拒连和中文系统错误。`flutter analyze --no-pub --fatal-infos` 无问题。含便签存储的组合测试 45 项通过、1 项失败，唯一失败是本轮未改的同时间戳合并排序；未重跑全量测试或重建安装包。[定向测试](.tmp/windows-save-proxy-fix.Jpd8fS/targeted.log) · [静态分析](.tmp/windows-save-proxy-fix.Jpd8fS/analyze.log) · [组合测试](.tmp/windows-save-proxy-fix.Jpd8fS/after.log)
- 2026-11-28 16:31 在 Windows 上分批复跑上轮 81 个具名失败套件，1,067 项通过、10 项跳过、220 项失败；上轮 227 个具名失败中有 219 个复现。独立探针确认代理拒绝连接错误码为 `1225`，便签同目标并发替换 150 轮中失败 12 次，最终文件内容均完整。确认部分路径、CRLF、品牌和扩展分发断言与当前行为不一致。未修改应用或测试源码，未重跑全部 609 个根测试文件。[复跑清单](.tmp/windows-test-triage.qF5OYr/rerun-suite-results.tsv) · [排查报告](.tmp/windows-test-triage.qF5OYr/findings.md)
