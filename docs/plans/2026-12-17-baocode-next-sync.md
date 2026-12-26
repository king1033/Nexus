# BaoCode 下一轮同步工作台账

**状态：首轮 15 项全部完成本地实现与定向/夹具验证，第 4 批 28 项（T-14、T-15、T-16、T-17、T-18、T-19、T-20、T-21、T-38、T-39、T-41、T-42、T-43、T-44、T-45、T-46、T-47、T-48、T-49、T-50、T-51、T-52、T-53、T-54、T-55、T-56、T-57、T-58）全部完成本地实现与定向/夹具验证，第 5 批 8 项（T-22、T-23、T-24、T-25、T-26、T-27、T-40、T-59）完成本地实现与定向/夹具验证并按审核意见修正，累计 45 项已勾选完成（含部分验证范围）；按状态分为已完成 45 项、部分完成 6 项（待固定候选包或实机验收，见各任务）、待开始 0 项、暂缓 9 项；第 5 批已完成，第 6 批 9 项按恢复条件暂缓。** 2026-12-19 完成首次增量评估，2026-12-25 完成第二次增量评估（新增 C-124 至 C-322），保留原 6 批方案、首轮 15 项任务和既有编号；新增任务 T-41 至 T-60 分别归入第 4、5、6 批。首轮按第 1 至 3 批推进，第 4、5 批跟踪后续适配，第 6 批列出恢复条件。2026-12-26 完成 T-01 至 T-13、T-36、T-37 的本地实现与定向/夹具验证；第 2、3 批审核通过（无阻断），T-06 至 T-09、T-11、T-13 的候选包、实机、真实 CLI 或隔离 SSH 验收待后续完成；同日完成第 4 批 8 项的本地实现与定向/夹具验证（分片 1/4 审核修正后通过）；2026-12-26 第 4 批分片 2/4 的 T-18、T-38、T-41、T-42、T-43、T-44、T-45 完成本地实现与定向/夹具验证（审核修正后通过，补齐 C-320 PHP snippet 高亮与 C-316 首击聚焦回归测试，并按 7.3.1 适配说明回写 C-235 偏差），未验范围保留在各任务 V 条；2026-12-26 第 4 批分片 3/4 的 T-46 至 T-58 完成本地实现与定向/夹具验证（审核修正后通过：补齐 BC01 多 costUsd 同 chunk 往返测试并修复 writeFloat64 拷贝、修正 bao_iroh hook 预置库注释与台账说明、同步 ssh-remote 渠道文档并保留 Nexus 协议版本 13、恢复 pubspec.lock、记录 C-263 两处正当跳过），未验范围保留在各任务 V 条；2026-12-26 第 5 批分片 4/4 的 T-22 至 T-27、T-40、T-59 完成本地实现与定向/夹具验证，并按审核意见修正（恢复 side_panel macOS rail 平台补偿，补齐 C-084 scrollSection 分区限高内滚与 3 个用例并记录滑动选中层不移植依据，调整 T-23 SHOTS 画布消除右列溢出，补回 Stash 批量操作语义，补齐 T-59 截图 harness、窄窗截图与 V-24/V-26 明暗/窄窗/全宽截图矩阵，适配 T-50/T-57 两处基线测试，删除 workbench 重复注释），未验范围保留在各任务 V 条；60 项任务状态为已完成 45 项、部分完成 6 项、待开始 0 项、暂缓 9 项，任务总数、322 条逐提交台账与处置统计口径不变。

## 上游来源

- 固定范围从 `70af725c73980ed3be46ca9c5ab6dd76142fbe3c` 到 `f126feb0db2b5d16776906bc453e2aef89bcd362`，共 322 条提交，其中 39 条为合并提交。提交序号按 Compare 顺序。C-023、C-097、C-133、C-161、C-211 分别是上游 v2.0.13 至 v2.0.17 的发布提交，C-272 与 C-273 为发布后撤回的 2.0.18 提交对，C-284 为正式 v2.0.18；C-098 至 C-322 为后续提交，其中 C-124 至 C-322 为本次新增；部分分支提交经合并进入 main，按 Compare 拓扑顺序排列，作者日期可能早于相邻条目或前段发布。截至 2026-12-25，最新正式版为 v2.0.18。以上数据于 2026-12-25 22:31 至 22:49（UTC+8）通过 GitHub REST API、网页发布列表与逐提交补丁核对。核对期间上游继续前进：2026-12-25 22:49（UTC+8）main 已到 `fbda4658c12db2ed382094c5191c52744466353b`，较固定截点新增 6 条单父提交（`3dba245f` 至 `fbda4658`，最新为 `feat(chat): simplify reply suggestions format to pure brackets (#1772)`），未纳入本次固定范围，下一轮核对。[上游比较](https://github.com/baocode-dev/baocode/compare/70af725c73980ed3be46ca9c5ab6dd76142fbe3c...f126feb0db2b5d16776906bc453e2aef89bcd362) · [正式版](https://github.com/baocode-dev/baocode/releases/tag/v2.0.18)
- 原评估截点为 `6bcca7c233f4af9979b87860dc8233137b988107`，共 105 条提交。上一轮截点 `1be35ce1ecf48ba534255c69ca4199bb5d698bdb` 新增 C-106 至 C-123 共 18 条，其中 1 条合并提交；本次新增 C-124 至 C-322 共 199 条，其中 20 条合并提交；原编号不变。[原比较](https://github.com/baocode-dev/baocode/compare/70af725c73980ed3be46ca9c5ab6dd76142fbe3c...6bcca7c233f4af9979b87860dc8233137b988107) · [上一轮增量](https://github.com/baocode-dev/baocode/compare/6bcca7c233f4af9979b87860dc8233137b988107...1be35ce1ecf48ba534255c69ca4199bb5d698bdb) · [本次增量](https://github.com/baocode-dev/baocode/compare/1be35ce1ecf48ba534255c69ca4199bb5d698bdb...f126feb0db2b5d16776906bc453e2aef89bcd362)
- Nexus 当前核对基线为 `bcfa9441dbc9c2c6db6731e9ebe64550547762ad`，上一轮核对基线为 `8a7930111ee68a814fa935b3f0413198f4106ea2`，原评估基线为 `45c170e961397e10ff57d466de9876ee3d7df9f4`。2026-12-19 的提交仅更新本轮台账，未完成移植任务。上一轮整轮核对截点仍为 `70af725c`，`725b1d68` 仅作为手机远控专项对照。Nexus 与 BaoCode 各自定版。[上游基线](../../ROADMAP.md#上游基线) · [上一轮台账](2026-12-02-baocode-full-port.md#上游来源)

## 执行与验收

- 共 60 项施工任务，其中首轮（第 1 至 3 批）15 项，覆盖 18 条上游提交及 Nexus 版本一致性修复；第 4 批 28 项，跟踪 93 条功能或可靠性改动；第 5 批 8 项，跟踪 36 条产品适配；第 6 批 9 项，89 条提交以暂缓为主要处置；其余 86 条按不移植、归并或跳过处理。提交数量按主要处置去向统计，跨任务引用和部分暂缓范围不重复计数。2026-12-25 第二次增量评估新增任务 T-41 至 T-60，其余新增提交并入既有任务。2026-12-26 首轮 15 项全部完成本地实现与定向/夹具验证：T-01 至 T-05、T-36、T-37、T-10、T-12 已勾选完成（其中 T-05、T-36、T-37、T-10 为部分验证），T-06 至 T-09、T-11、T-13 保持未勾选，待固定候选包、实机、真实 CLI 或隔离 SSH 验收；任务总数与处置统计口径不变。2026-12-26 第 4 批 8 项（T-14、T-15、T-16、T-17、T-19、T-20、T-21、T-39）完成本地实现与定向验证并勾选完成（均保留部分验证范围）；2026-12-26 第 4 批分片 2/4 的 T-18、T-38、T-41、T-42、T-43、T-44、T-45 完成本地实现与定向/夹具验证并勾选完成（均保留部分验证范围，分片 2/4 审核修正后通过）；当前状态为已完成 37 项、部分完成 6 项、待开始 8 项、暂缓 9 项，第 4 批 28 项全部完成，第 5 批尚未开始；60 项任务、322 条逐提交台账与处置统计口径不变。2026-12-26 第 4 批分片 3/4 的 T-46 至 T-58 完成本地实现与定向/夹具验证并勾选完成（均保留部分验证范围，分片 3/4 审核修正后通过，修正 BC01 多 costUsd 同 chunk 拷贝缺陷并补回归测试、修正旧 prebuilt 库注释、同步 SSH 渠道文档与协议版本 13、恢复 pubspec.lock、记录 C-263 跳过说明）；第 4 批全部完成；2026-12-26 第 5 批 8 项（T-22、T-23、T-24、T-25、T-26、T-27、T-40、T-59）完成本地实现与定向/夹具验证并按审核意见修正后勾选完成（均保留部分验证范围；包含 C-084 scrollSection 补齐、side_panel rail 回归修复、T-23 SHOTS 溢出修复、Stash 批量操作语义补齐、T-59/V-24/V-26 截图 harness 与矩阵补齐、T-50/T-57 基线测试适配）；当前状态为已完成 45 项、部分完成 6 项、待开始 0 项、暂缓 9 项，第 4、5 批全部完成，第 6 批 9 项暂缓；60 项任务、322 条逐提交台账与处置统计口径不变。
- `C` 指上游提交，`T` 指施工任务，`V` 指验收任务。提交条目反链至所属施工批次，可按编号定位。状态优先原位更新，带日期的进展与验收结果追加在原任务下，记录环境、对象、通过与未验范围、证据链接。复选框在任务完成时勾选，仅给完成标题加删除线。
- 首轮 Windows 候选核对安装 ID、`nexus://`、`nexus.cmd`、默认数据目录、扩展公钥与黄色「Nexus」标签组的共享和撤销。安装包验收绑定构建 SHA 与 EXE 哈希，SSH 和手机记录实际测试环境。[移植工作流](../../workflows/development-workflow.md#上游移植与台账) · [Windows 候选包验收](../../workflows/development-workflow.md#windows-候选包验收)
- 原评估时已复现版本一致性测试失败，manifest 为 `2.0.13+46`，运行时常量为 `2.0.12+45`。原回复建议和图片引用定向测试共 29 项通过。2026-12-19 与 2026-12-25 两次增量评估核对了 GitHub 提交补丁及当前 Nexus 源码，版本不一致仍存在；两次增量的评估均未开展移植或复跑工程测试。2026-12-26 完成第 1 批 7 项与第 2、3 批 8 项本地实现与定向/夹具验证（第 2、3 批审核通过），逐项结果、未验范围和待固定候选包／实机项见各任务。上游自动轮次看门狗方案在引入后次日由 C-277 整体撤回，不作为施工目标；插件宿主与 Obsidian Indigo 后续改动按暂缓跟踪。施工后的验证结果随各任务回写。2026-12-26 第 4 批分片 1/4 完成 T-14 至 T-17、T-19 至 T-21、T-39 的本地实现与定向验证，审核修正后补齐 C-003/C-025 transport 凭证同步与 `account_switch` 消费链，并补跑此前漏检的 6 个格式化文件（`rpc_error_test`、`side_panel_test`、`terminal_panel_test`、`explorer_workspace_test`、`steps_test` 合 138 项通过；`kernel_test`、`workspace_bridge_test` 合 221 项通过、8 项跳过）；全仓改动 Dart 文件 `dart format --output=none --set-exit-if-changed` 0 改动，`flutter analyze --no-pub --fatal-infos` 无问题。[版本测试](../../test/update/version_test.dart) · [回复建议测试](../../test/chat/reply_suggestions_test.dart) · [图片引用测试](../../test/chat/image_references_test.dart) 2026-12-26 第 4 批分片 2/4 完成 T-18、T-38、T-41、T-42、T-43、T-44、T-45 的本地实现与定向/夹具验证，审核修正后补齐 C-320 PHP 无开标签代码块高亮及其测试、C-316 侧栏首击聚焦回归测试（两条）、T-38 浏览器多路由条件等待与 mason Windows 复制代理等价用例；受影响测试：T-43 根批次 135 项通过，`side_panel_test.dart` 77 项通过，`mason_server_provider_test.dart` 30 项通过、4 项跳过，浏览器批次 47 项通过、7 项跳过，扩展 Node 夹具 10 项通过；全仓改动 Dart 文件 `dart format --output=none --set-exit-if-changed` 0 改动，`flutter analyze --no-pub --fatal-infos` 无问题。

## 按批次查看任务

[1](#第-1-批--首轮局部修复) · [2](#第-2-批--windows-候选兼容) · [3](#第-3-批--模型与远端兼容) · [4](#第-4-批--后续功能与可靠性) · [5](#第-5-批--产品体验适配) · [6](#第-6-批--暂缓与独立试点) · [逐提交台账](#逐提交台账)

### 第 1 批 · 首轮局部修复

- [x] 【已完成】~~SSH 订阅错误分类~~ · T-01 · 来源 [C-024](https://github.com/baocode-dev/baocode/commit/01ed213de48b5b09f3234ae1ef0e04017bd524a9)\
  2026-12-26 Windows 本机 SSH 隔离夹具通过 2 项定向用例：403 组织停用保留原错误，普通未登录 403 仍追加登录提示，permission_error 与其他 403 不误判。[kernel_test.dart](../../test/kernel_test.dart) · V-01-01【已验证】

- [x] 【已完成】~~内置代理停止原因~~ · T-02 · 来源 [C-043](https://github.com/baocode-dev/baocode/commit/2dba83303fd4206cb1b0327d0f536c5d7dcbc421)\
  2026-12-26 Windows 本机夹具：`edges_test.dart` 20 项通过，refusal 与 model_context_window_exceeded 分别提示并跳过工具，正常完成与未知 stop_reason 兼容；`responses_response_test.dart` 100 项通过，流式与非流式均锁定 refusal、model_context_window_exceeded 透传。[edges_test.dart](../../packages/bao_agent/test/engine/edges_test.dart) · [responses_response_test.dart](../../test/models/proxy/translate/responses_response_test.dart) · V-02-01【已验证】

- [x] 【已完成】~~回复建议嵌套方括号~~ · T-03 · 来源 [C-055](https://github.com/baocode-dev/baocode/commit/3dcc46bea75c9c1a1d26c523fbec21fe8ff8710c) · [C-301](https://github.com/baocode-dev/baocode/commit/dc4e97d3dc52fe762b8e623bb339dfb596468a97)\
  2026-12-26 Windows 本机夹具通过 30 项：覆盖嵌套方括号、行内代码孤立括号、未闭合流式输入、fenced code 保留、空 `[next-button]` 与 legacy XML 标签回归。实现保留 Nexus 尾部识别架构（`_tailOf`／`_matchTailFrom`），引入上游 C-055／C-301 的平衡括号扫描与空 token 处理；中段独立按钮行只剥离不出建议，是有意保留的既有行为差异并由测试锁定。[reply_suggestions_test.dart](../../test/chat/reply_suggestions_test.dart) · V-03-01【已验证】

- [x] 【已完成】~~输入框草稿图片~~ · T-04 · 来源 [C-098](https://github.com/baocode-dev/baocode/commit/8fbc7f50577bc4b74a66c91ed95dab783ae4d707)\
  2026-12-26 Windows 本机测试夹具通过 7 项（沿用文件既有 `TargetPlatform.macOS` 变体）：粘贴、撤销、重做及关闭重开后草稿只保存仍被引用图片，撤销栈可恢复图片。[image_references_test.dart](../../test/chat/image_references_test.dart) · V-04-01【已验证】

- [x] 【已完成】~~Nexus 版本显示一致性~~ · T-05 · 来源 [版本一致性测试](../../test/update/version_test.dart) · [版本声明](../../pubspec.yaml)\
  2026-12-26 `appVersionString` 已按 `pubspec.yaml` 修正为 `2.0.13+46`（此前为 `2.0.12+45`），关于页经 `currentAppVersion.marketing/build` 显示该版本；`version_test.dart` 5 项通过。未实机启动 GUI 截图核对关于页，仅核对源码引用。[version.dart](../../lib/update/version.dart) · [about_page.dart](../../lib/settings/pages/about_page.dart) · [version_test.dart](../../test/update/version_test.dart) · V-05-01【部分验证】

- [x] 【已完成】~~Windows 文件与 Shell 权限边界加固~~ · T-36 · 来源 [C-111](https://github.com/baocode-dev/baocode/commit/5def965b94f80783daaf66947abf0a57e74e5f3d)（权限部分）\
  2026-12-26 先复现双引号反斜杠被吞及越界盘符／盘符相对路径被放行，再移植 `_findOutsidePath` 与 `ShellCommand` 双引号转义修复；保留 `PermissionEngine` 的 deny→ask→工具检查→模式→allow 规则优先级，未以无规则表启发式替换引擎。`checkBashAutoAllow` 保持上游行为并强化文档，明确只镜像 `checkBash` 内置检查、不含规则表与 `isProtectedPath`、不得作为唯一权限门禁。[permission_engine.dart](../../packages/bao_agent/lib/src/permissions/permission_engine.dart) · [permissions_units_test.dart](../../packages/bao_agent/test/units/permissions_units_test.dart)\
  2026-12-26 Windows 本机 `permissions_units_test.dart` 16 项通过：`checkBashAutoAllow` 的 POSIX／Windows 两组以显式参数覆盖工作目录、重定向、盘符、反斜杠、盘符相对路径、UNC 与 `NUL`；`PermissionEngine` 用例在本机执行通用断言及 Windows 分支（盘符相对、反斜杠、UNC、`NUL`、allow／ask／deny 优先级），其 POSIX allow 规则分支未在本机执行。NUL 实际覆盖形态：测试覆盖大写 `NUL`（helper 只读命令与引擎只读／`acceptEdits` 命令）；小写 `nul` 因 `ShellCommand.redirectsOnlyToNull` 只认大写，在只读分支不放行（引擎判 Ask），helper 的 `isNullDevice` 分支大小写不敏感，此上游既有不一致仅记录、未改行为。\
  2026-12-26 另复跑 `permissions_test.dart`：16 项通过、1 项跳过（hook 用例）、1 项失败（`permissions_test.dart:250` 从 `jsonEncode` 字符串正则提取路径得双反斜杠，`:272` 与原始 input 比较，属既有测试缺陷，与本次改动无关，未改该测试文件）。[permissions_test.dart](../../packages/bao_agent/test/engine/permissions_test.dart) · V-36-01【部分验证】

- [x] 【已完成】~~内置 Bot 用户 MCP 工具发现~~ · T-37 · 来源 [C-123](https://github.com/baocode-dev/baocode/commit/1be35ce1ecf48ba534255c69ca4199bb5d698bdb)\
  2026-12-26 受限工具列表且启用用户服务器时追加 `mcp__`，关闭用户服务器仍只提供 `mcp__<sdkServer>`，无工具列表限制保持 `null`，`strictMcpConfig` 语义不变。Windows 本机 `mcp_content_test.dart` 5 项通过（本地 MCP 夹具：发现并调用获准工具，拒绝规则过滤 `mcp__media__broken`，无 `mcp__` 前缀不提供用户工具）；`dart_core_mcp_tools_test.dart` 1 项通过（纯 Dart `DartCoreTransport.engineOptions` 边界，已从 `@TestOn('mac-os || linux')` 的 `claude_core_setting_test.dart` 迁至无平台注解文件，Windows 直接执行）；`bots_test.dart` 61 项通过（既有聊天专用 Bot 分支）。`claude_core_setting_test.dart` 原文件在 Windows 因平台注解仍整文件跳过，其 macOS／Linux 用例未在 Windows 执行；T-12 网关工具发现另行验收。[mcp_content_test.dart](../../packages/bao_agent/test/engine/mcp_content_test.dart) · [dart_core_mcp_tools_test.dart](../../test/kernel/dart_core_mcp_tools_test.dart) · V-37-01【部分验证】

### 第 2 批 · Windows 候选兼容

- [ ] 【部分完成】编辑器和对话的像素对齐 · T-06 · 来源 [C-017](https://github.com/baocode-dev/baocode/commit/287982040b3d2f2363ca7eddf3fd50c47d262560)\
  2026-12-26 Windows 本机定向测试 57 项通过：`pixel_snapped_text_scaler_test.dart`、`smooth_scroll_test.dart`、`history_scroll_test.dart` 与 `viewport_layout_test.dart` 覆盖 0.9、1.125、1.25、1.5 物理像素比例下的字号、行高、偏移取整及滚动夹具。移植内容：`PixelSnappedTextScaler` 按设备像素取整字号、行高与偏移并提供 `snapToDevicePixel`／`snappedEditorStrut`；编辑器视口布局与绘制按物理像素对齐；对话历史底部锚定与滚轮残留按像素取整，引用胶囊、Markdown 与思考区段同步适配。\
  【待验证】V-06-01 · Windows 在不同 DPI 以及跨屏切换时检查滚动、选区和文字对齐，覆盖分数缩放。仅完成本地实现与像素比例夹具验证；不同 DPI、分数缩放与跨屏切换待固定候选包实机人工／截图核对。[pixel_snapped_text_scaler.dart](../../lib/theme/pixel_snapped_text_scaler.dart) · [viewport_layout.dart](../../packages/bao_editor/lib/monaco/flutter/viewport_layout.dart) · [pixel_snapped_text_scaler_test.dart](../../test/theme/pixel_snapped_text_scaler_test.dart) · [viewport_layout_test.dart](../../packages/bao_editor/test/monaco/flutter/viewport_layout_test.dart)

- [ ] 【部分完成】手动覆盖升级的桌面快捷方式 · T-07 · 来源 [C-045](https://github.com/baocode-dev/baocode/commit/6fb7ae2ee5a0ae8dffd7623908fa857fc96d3bfb)\
  2026-12-26 Windows 本机 `installer_test.dart` 10 项通过、2 项跳过（静默更新参数含 `/MERGETASKS=!desktopicon` 已断言）。移植内容：`windowsInstallerArguments` 增加 `/MERGETASKS=!desktopicon`；`tool/baocode.iss` 按 Nexus 标识适配，新增 `NeedsDesktopIcon`（`/RELAUNCH` 更新跳过重建；手动覆盖安装时已有指向当前安装目录的同名快捷方式跳过重建，快捷方式不存在时按勾选创建；按 `NexusUninstallKey` 比较 `Inno Setup: App Path`），桌面图标 `Check` 组合为 `NeedsDesktopIcon and CanWriteShortcut('{autodesktop}\Nexus.lnk', '{app}\nexus.exe')`，保留同名第三方快捷方式保护；`docs/auto-update.md` 已同步 `/MERGETASKS=!desktopicon` 与手动覆盖行为，并将卸载键示例修正为 Nexus 实际键 `{75006c9e-79a1-404b-8581-36c0c78bc1bf}_is1`。\
  【待验证】V-07-01 · 用固定候选包测已有快捷方式的迁移、用户未创建快捷方式的升级和同名第三方快捷方式保留。本机无 Inno Setup（`ISCC.exe`），`tool/baocode.iss` 未编译、未执行安装或升级；上述场景及桌面位置保持待固定候选包实机验收。[installer_io.dart](../../lib/update/installer_io.dart) · [baocode.iss](../../tool/baocode.iss) · [installer_test.dart](../../test/update/installer_test.dart) · [auto-update.md](../auto-update.md)

- [ ] 【部分完成】Windows 键盘启动竞态 · T-08 · 来源 [C-059](https://github.com/baocode-dev/baocode/commit/3be52900fecdf528b3363c6ee6bd78ff7b2d2750)\
  2026-12-26 Windows 本机 `key_watch_test.dart` 与 `held_keys_test.dart` 共 17 项通过，覆盖延迟安装键盘事件处理器、左右 Win 键 scancode 归一、合成 Meta 按下与孤立抬起过滤、`heldModifiers` 回退与诊断字段夹具。移植内容：`key_watch` 延迟键盘事件处理器直到 `onKeyData` 安装；`held_keys` 在 Windows 过滤合成的 Meta 按下与孤立抬起并清理 RawKeyboard 状态，`heldModifiers` 支持按 viewId 查询并附带诊断；runner 侧扩展 Win 键 scancode 归一、清理陈旧按键状态，`heldModifiers` 返回 `diag`。runner C++ 仅完成源码与语法级编译（审核记录），本机无 Windows C++ 工具链与 `build/windows`，未做功能构建或运行。\
  【待验证】V-08-01 · 冷启动、窗口切换和原生键盘事件顺序正常，核对左右 Win 键及合成事件过滤。Dart 层夹具已通过，runner 原生链路与实机键盘事件顺序待固定 Windows 候选包验收。[key_watch.dart](../../lib/diagnostics/key_watch.dart) · [held_keys.dart](../../lib/platform/held_keys.dart) · [view_window.cpp](../../windows/runner/view_window.cpp) · [window_channel.cpp](../../windows/runner/window_channel.cpp) · [held_keys_test.dart](../../test/platform/held_keys_test.dart)

- [ ] 【部分完成】Windows 主窗口恢复与缩放 · T-09 · 来源 [C-066](https://github.com/baocode-dev/baocode/commit/b5edcd8a0cffcf3c1a050897c76b9acb7ab1cf25)\
  2026-12-26 按上游补丁移植 runner 5 个文件：`app_windows` 记录主窗口显隐处理并让 `MainShowCommand` 避免恢复时取消最大化；`flutter_window` 首帧回调在窗口已可见或已处理时跳过；`win32_window`／`view_window` 增加非重入恢复保护与 SwapChain resize 后画面 resync。仅完成 C++ 源码与语法级编译（审核记录），本机无 Windows C++ 工具链与 `build/windows`，未做功能构建或运行。\
  【待验证】V-09-01 · 覆盖托盘恢复、连续恢复请求以及缩放期间的画面更新。在固定候选包检查焦点和窗口状态。全部实机场景待固定 Windows 候选包验收。[app_windows.cpp](../../windows/runner/app_windows.cpp) · [flutter_window.cpp](../../windows/runner/flutter_window.cpp) · [win32_window.cpp](../../windows/runner/win32_window.cpp) · [view_window.cpp](../../windows/runner/view_window.cpp)

### 第 3 批 · 模型与远端兼容

- [x] 【已完成】~~Claude Code 模型、上下文与设置缓存~~ · T-10 · 来源 [C-005](https://github.com/baocode-dev/baocode/commit/31c4f7c4b5b201e0720c23c0f3a803200160c505) · [C-067](https://github.com/baocode-dev/baocode/commit/c4ca55c3b90dc8e25015d4977f87633f1547e2f8) · [C-101](https://github.com/baocode-dev/baocode/commit/90bdeba4bf01bf6ead819caaa74c90abdb4df658) · [C-312](https://github.com/baocode-dev/baocode/commit/4a7b9c4c1c54b35a1d3acb97373f5edd016e3860)\
  2026-12-26 Windows 本机夹具：`kernel_models_test.dart` 38 项通过（1M 模型启动与 `[1m]` 标记、上下文选择保持、`get_context_usage` 顺序、合成 `Custom model` 去重）；`models_test.dart` 与 `model_catalog_test.dart` 合计 69 项通过（Fable 档位映射与 allowed／inherited 环境变量）；`claude_settings_guard_test.dart` 11 项通过（脱敏审计、覆盖来源展示、备份清理、静默不写、模型页横幅、缓存指纹失效、探针刷新、FABLE 环境规则）；`workspace_test.dart` 45 项通过（含 200k 上下文不覆盖全局 `context@` 用例）。移植内容：C-005 保留 `[1m]` 启动、新会话按模型恢复上下文窗口且不覆盖 Agy 窗口、上下文选项按已报告／启动窗口选择、工作区仅在上下文变化且非空时持久化 `context@`；C-067 新增 `claude_settings_guard`（只读审计 `~/.claude/settings.json`、脱敏展示文件／进程环境覆盖来源、备份后清理覆盖字段）与设置页横幅及对话框；C-101 增加模型目录缓存指纹与设置同步、配置变化时缓存失效并后台探针刷新且释放旧 CLI、检测 OS 环境覆盖；C-312 增加 Fable 档位 `ANTHROPIC_DEFAULT_FABLE_MODEL` 映射与设置守护规则。偏差与限制：新增文案仅补英文与简体中文并按 Nexus 品牌改写（Nexus 当前无越南语文件）；`restoreDefaults` 固定写入 `<settings.json>.bak`，会覆盖既有 `.bak` 备份，属上游既有行为；内核构造函数以 microtask 触发后台模型刷新，顺序安全但依赖事件循环时序，后续改动需注意。\
  V-10-01【部分验证】 · 本地夹具与只读诊断覆盖 1M 模型启动、上下文选择、目录缓存刷新、文件／环境覆盖与 Fable 映射；未实机启动 GUI 截图核对模型设置页横幅与覆盖对话框，未以真实 Claude Code CLI 验证 1M 模型启动、上下文恢复与设置备份清理。[claude_code_kernel.dart](../../lib/kernel/claude_code/claude_code_kernel.dart) · [claude_settings_guard.dart](../../lib/kernel/claude_code/claude_settings_guard.dart) · [claude_settings_guard_dialog.dart](../../lib/settings/pages/claude_settings_guard_dialog.dart) · [kernel_models_test.dart](../../test/models/kernel_models_test.dart) · [claude_settings_guard_test.dart](../../test/kernel/claude_settings_guard_test.dart) · [model_catalog_test.dart](../../packages/bao_agent/test/api/model_catalog_test.dart)

- [ ] 【部分完成】SSH 会话删除的主机归属与失败反馈 · T-11 · 来源 [C-036](https://github.com/baocode-dev/baocode/commit/aa438c358a62254fb975fb69d0440beaa7b43e4c)\
  2026-12-26 Windows 本机验证：`workspace_test.dart` 45 项通过（含按 `DeletesSessionIn` 路由、删除失败记录日志、5 秒等待超时缩短夹具）；`claude_sessions_test.dart`、`remote_delete_test.dart` 与 `agy_transport_test.dart` 合计 69 项通过、2 项跳过（含 POSIX 权限用例）；新增 `remote_delete_test.dart` 内存服务器夹具覆盖畸形 UTF-8 会话记录与嵌套 agy 产物删除。移植内容：新增 `DeletesSessionIn` 接口，工作区归档／删除按 `thread.record?.cwd ?? project.path` 调用 `deleteIn`，失败记录 `Session <id> not deleted` 日志，并在退出关闭 SSH 主机前由 `finishPendingDeletes()` 最多等待 5 秒；远端 `ClaudeCatalog` 在 fork 时记录主机、`deleteIn` 按 cwd 主机或记录主机路由，删除后清理映射；`AgyTransportCore.forget` 容忍畸形 UTF-8；Antigravity 删除先收集可删项再删除并容忍文件系统异常。适配偏差：Nexus `ServerAgy` 尚无上游的 `defaultRuntime`／`AgyRuntime`，改为新增 `ServerAgy.forget` 与 `ServerAgyRuntime.deleteSession`，`AgyTransportCore.forget` 以 `deleteSession` 回调代替 runtime 参数；`RemoteServer.claudeDelete` 先以正则校验会话 ID，在 try/catch 内调用 `_agy.forget(id)`，随后删除 Claude 会话。安全性：仅删除目标主机上的服务端会话与会话产物，不复制或覆盖本机凭据；会话 ID 先经白名单正则校验，`ServerAgyRuntime.deleteProbeSession` 仅接受 UUID 并在 ACP 探针退出后清理产物；agy 清理失败不阻断会话删除，失败统一记录日志，不静默篡改其他会话。\
  【部分验证】V-11-01 · 用隔离 SSH、同名本地会话、缺少历史映射和断线失败场景验证路由、错误反馈及数据仍可恢复。测试仅使用专门创建的会话。当前仅由内存服务器与 workspace／传输夹具覆盖路由、畸形记录、失败日志与超时；真实隔离 SSH、同名本地会话、缺少历史映射、断线失败未真实覆盖，`remote_project_test.dart` 的 `deleteIn` 新用例位于 `@TestOn('mac-os || linux')` 文件，Windows 整文件跳过未执行。[agent_kernel.dart](../../lib/kernel/agent_kernel.dart) · [workspace.dart](../../lib/workspace/workspace.dart) · [remote_claude.dart](../../lib/remote/remote_claude.dart) · [server_agy.dart](../../packages/bao_remote/lib/src/server/server_agy.dart) · [remote_server.dart](../../packages/bao_remote/lib/src/server/remote_server.dart) · [workspace_test.dart](../../test/workspace_test.dart) · [remote_delete_test.dart](../../test/remote/remote_delete_test.dart)

- [x] 【已完成】~~MCP Streamable HTTP 工具发现~~ · T-12 · 来源 [C-073](https://github.com/baocode-dev/baocode/commit/b5ba5df2821f05c7807f874e737cbfc8f5f5eb1c)\
  2026-12-26 Windows 本机本地网关夹具：`packages/bao_agent/test/engine/mcp_test.dart` 与 `test/customize/mcp_probe_test.dart` 合计 10 项通过（其中 `mcp_probe_test.dart` 4 项覆盖诊断探针，其余覆盖实际 MCP 会话），覆盖会话 ID 头、初始化后列出工具及失败区分与诊断提示。移植内容：Streamable HTTP 网关支持 `mcp-session-id` 与 `mcp-protocol-version` 请求头、纯 `application/json` 初始化响应、SSE 解码以及 `tools/list` 失败诊断；诊断探针与实际会话共用传输层处理。\
  V-12-01【已验证】 · 本地网关夹具分别核对诊断探针与实际会话的会话 ID、初始化后列出工具和失败提示，未连接真实远端 MCP 网关。[mcp_probe_io.dart](../../lib/customize/mcp_probe_io.dart) · [transports.dart](../../packages/bao_agent/lib/src/mcp/transports.dart) · [mcp_probe_test.dart](../../test/customize/mcp_probe_test.dart) · [mcp_test.dart](../../packages/bao_agent/test/engine/mcp_test.dart)

- [ ] 【部分完成】本机 Antigravity ACP 登录兼容 · T-13 · 来源 [C-096](https://github.com/baocode-dev/baocode/commit/6e5c4d286916397d77fe5adfc859fdfa8938f0ea)\
  2026-12-26 Windows 本机夹具：`agy_sign_in_browser_test.dart` 与 `agy_sign_in_test.dart` 合计 8 项通过、2 项跳过（POSIX shim 与 `LocalAgyRuntime` POSIX 用例在 Windows 跳过），覆盖 onboarding URL 追加 `useWebSocket=false`、日志 URL 提取、版本回归判定、HTTP 探针与 Windows 日志监听。移植内容：新增 `bao_remote` `agy_sign_in_browser.dart` 并导出，包含 URL 补丁、日志 URL 提取、版本回归判定、POSIX `open`／`xdg-open` shim 与 Windows 日志监听；`LocalAgyRuntime.signIn` 在 Windows 检测到回归版本时以 `--log-file` 启动会话并监听日志，将登录 URL 补丁后再打开，POSIX 使用 shim，结束时释放监听，保留 `_clearAccount()`；新增 `openUrl` 测试钩子。独立 SSH 未改：Nexus `ServerAgyRuntime.signIn` 采用自身 `acp --login` 与 `AgyAuthorization` HTTPS 授权入口，不走上游 ACP authenticate RPC 的 onboarding URL 模型，上游 `server_agy` 的对应 hunk 不适用；与 V-13-01 所述边界一致。\
  【部分验证】V-13-01 · 先用受支持的真实 CLI 复现 Windows 登录，再检查回调和取消。独立 SSH 使用自身授权入口验证，按证据记录 Windows 与真实远端的覆盖范围。本机未安装真实 Antigravity CLI（PATH 与托管安装中均无可用 `antigravity`／`agy`），无法真实复现 Windows 登录、回调与取消；POSIX 用例跳过；独立 SSH 入口未改动也未实机验证。当前仅由 URL 补丁、日志监听与探针夹具覆盖。[agy_sign_in_browser.dart](../../packages/bao_remote/lib/src/acp/agy_sign_in_browser.dart) · [agy_runtime_io.dart](../../lib/kernel/antigravity/agy_runtime_io.dart) · [agy_sign_in_browser_test.dart](../../test/remote/agy_sign_in_browser_test.dart) · [agy_sign_in_test.dart](../../test/kernel/agy_sign_in_test.dart)

### 第 4 批 · 后续功能与可靠性

- [x] 【已完成】~~SSH 账户显示、用量与静默配额查询~~ · T-14 · 来源 [C-002](https://github.com/baocode-dev/baocode/commit/fadf769a85001694e7881cd286687afe76dac55b) · [C-003](https://github.com/baocode-dev/baocode/commit/e9d5e4bd06604d5a47bb7222f88c3fafc71fb95c) · [C-025](https://github.com/baocode-dev/baocode/commit/02ea1f6a9d0bf07e0ccf653ef64d833bca61affe) · [C-026](https://github.com/baocode-dev/baocode/commit/e485c9d11ef9443945e0249fd4945a8e0ded6eb4) · [C-037](https://github.com/baocode-dev/baocode/commit/7f2566fd888a5bd162377f8474a9e7a725bd836b) · [C-041](https://github.com/baocode-dev/baocode/commit/9292a7025eb285725379114ffdb7f8b39fdfe226) · [C-107](https://github.com/baocode-dev/baocode/commit/0e9552430299dd1d305830a087baa1e4e700f870)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 1/4 审核后补齐 C-003/C-025 transport 凭证同步）：C-107 静默配额改用 `usage --json` 与旧 CLI 回退、网络 token 错误分类（网络故障不清有效账号、不弹登录）；C-026 在 Plan usage 标题旁显示脱敏账户（`UsageStats.account`），Nexus 以 `_localAgy => _onAgy && _remoteHost == null` 门控，SSH 主机暂不显示远端账户属有意偏差（上游 `_onAgy` 即显示，Nexus 远端 RPC 尚未暴露账户）；C-025 新增本地凭据读取（gemini 文件、Windows Credential Manager、macOS Keychain mdat 解析与 JWT 邮箱）及按指纹的缓存失效，transport 在每轮提示前按会话比较 `_credentialFingerprint`，外部切账号后断开活连接、清 `_agySession`/`_synced`，多会话共享单例 runtime 时各自独立感知切换；C-037 记录 swarm/subagent token 用量并去重；C-041 看门狗 `backgroundStallAfter` 45 分钟、后台活动续期且 daemon 命令不拖住。偏差与未移植：C-107 的 macOS 客户端 HOME/Keychain 修复按台账不移植；C-002 的 KernelSwitchItem/AgyAccountCache 与 C-001 SSH token 复制不引入，`account_switch` 事件改由 `NoticeItem(NoticeKind.accountSwitch)` 分隔条消费（翻译器、NoticeRow 本地化与 ChatCodec 往返）；ServerAgyRuntime 未实现 AgyCredentialSync，SSH 远端切账号同步不在本次范围。
  测试证据：`agy_transport_test.dart` 72 项通过、1 项跳过（含路途中外部切账号下一轮重置连接与脱敏分隔条、新会话首轮不误报、共享 runtime 多会话独立感知、翻译 notice 4 个新用例）；`agy_subagent_log_test.dart` 2 项通过；`agy_account_test.dart`、`remote_agy_transport_test.dart`、`agy_local_credentials_test.dart`、`agy_usage_meter_test.dart`、`swarm_backend_test.dart`、`usage_panel_test.dart` 合计 71 项通过；`flutter analyze --no-pub --fatal-infos` 无问题。未验范围：真实 SSH 主机与远端账户切换、真实 Antigravity CLI 登录/配额、真实 GUI 截图、macOS Keychain 实机；Windows Credential Manager 仅测无目标路径，未用真实凭据目录运行。
  【部分验证】V-14-01 · 采用目标主机的脱敏身份，验证本机切换、登录撤销、按主机清缓存、子任务用量与前后台 watchdog 生命周期。复用显式授权流程。本机夹具覆盖脱敏身份、外部切账号中途切下一轮重置、子任务用量与 watchdog；真实 SSH 主机切换与真实 CLI 未验。[agy_transport_core.dart](../../packages/bao_remote/lib/src/acp/agy_transport_core.dart) · [agy_runtime_io.dart](../../lib/kernel/antigravity/agy_runtime_io.dart) · [agy_local_credentials_io.dart](../../lib/kernel/antigravity/agy_local_credentials_io.dart) · [server_agy_runtime.dart](../../packages/bao_remote/lib/src/acp/server_agy_runtime.dart) · [claude_code_translator.dart](../../lib/kernel/claude_code/claude_code_translator.dart) · [notice_row.dart](../../lib/chat/widgets/notice_row.dart) · [agy_transport_test.dart](../../test/kernel/agy_transport_test.dart) · [remote_agy_transport_test.dart](../../test/remote/remote_agy_transport_test.dart) · [agy_local_credentials_test.dart](../../test/kernel/agy_local_credentials_test.dart)
  【部分验证】V-14-02 · 优先提取静默配额查询及登录错误分类，核对本机和 SSH CLI 使用 `usage --json` 及旧 CLI 参数兼容，验证网络故障不清除有效账号状态、后台轮询不弹出登录浏览器、真正需要登录时保留显式授权入口。用夹具及 Windows、实际 SSH 主机分别验证，配额展示与 T-27 联验。C-107 的 macOS 客户端 Keychain 与 HOME 重定向修复不移植。本机夹具与 fake_agent 覆盖本机与 SSH 运行时参数、旧 CLI 回退及错误分类；实际 SSH 主机未验。

- [x] 【已完成】~~对话延续与任务展示~~ · T-15 · 来源 [C-006](https://github.com/baocode-dev/baocode/commit/628cc03f2b3c6c9ad57ec54f96023605526ba537) · [C-007](https://github.com/baocode-dev/baocode/commit/21c7b9c9b4380ea5b3a06252495395b455003239) · [C-020](https://github.com/baocode-dev/baocode/commit/7df65fc9305a0162def5af2da2c862ecadd75038)（非视觉部分） · [C-050](https://github.com/baocode-dev/baocode/commit/d320b04cbf064a8fcfbf08f3eabc9fe2bc67ca50) · [C-051](https://github.com/baocode-dev/baocode/commit/832805167ad80e29a490b1d3b4915367037818a9) · [C-079](https://github.com/baocode-dev/baocode/commit/a9b7fe8f3eb290a8745b8b1afb3ea4f43a98b36f)\
  2026-12-26 Windows 本机实现与定向测试：C-006/C-007 `task_notification` 延续回复合并边界与生命周期收紧；C-020 提取现有样式可复用的步骤图标/跳过与失败状态及 Todo 快照折叠；C-050 刷新过期图片缓存并保持复制图片同步（`content_image.dart`、`composer_embeds.dart`、`file_open.dart`、`workspace_bridge.dart`、`window_controls.dart`）；C-051 终端任务尊重 `task.stoppable`，不可停止任务显示悬停提示并禁用停止；C-079 上下文面板新增「压缩上下文」按钮并接入 `/compact`。偏差与未验：C-020 的 TodoDock 视觉外观并入 T-23；`windows/runner/clipboard_images.cpp` 本机无 Windows C++ 工具链未编译；未做真实 GUI 截图。
  测试证据：`message_times_test.dart`、`step_folds_test.dart`、`turn_footer_test.dart`、`transcript_test.dart`、`content_image_test.dart`、`terminal_deck_test.dart`、`todo_step_icons_test.dart` 合计 116 项通过；`terminal_panel_test.dart`、`side_panel_test.dart` 等 UI 批次 138 项通过（与 T-17 共用批次）；`kernel_test.dart` 批次 221 项通过、8 项跳过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-15-01 · 验证延续回复的合并边界、重新加载、图片刷新、任务能否停止和上下文压缩结果。TodoDock 外观并入下一批 Plan 进度条。本机定向测试覆盖合并/生命周期、图片缓存、任务停止与压缩入口；TodoDock 外观待 T-23，真实 GUI 与 C++ 剪辑板未验。[chat_history_view.dart](../../lib/chat/chat_history_view.dart) · [chat_screen.dart](../../lib/chat/chat_screen.dart) · [context_usage_panel.dart](../../lib/chat/panels/context_usage_panel.dart) · [terminal_preview.dart](../../lib/chat/side_panel/terminal_preview.dart) · [content_image.dart](../../lib/chat/widgets/content_image.dart) · [workspace_bridge.dart](../../lib/link/workspace_bridge.dart) · [todo_step_icons_test.dart](../../test/chat/todo_step_icons_test.dart)

- [x] 【已完成】~~Plan 审批与 Swarm 会话边界~~ · T-16 · 来源 [C-057](https://github.com/baocode-dev/baocode/commit/8259512ac4afec4e6d0b15d5d1ff8165ea4953cb) · [C-058](https://github.com/baocode-dev/baocode/commit/f83cd28e355ee1525f0332444a4834acde11b87b)\
  2026-12-26 Windows 本机实现与定向测试：C-057 把 Plan 模式工作区编辑转发到权限检查并展示编辑拒绝/失败状态（`agy_transport_core.dart`、`tool_call_row.dart`、`chat_item_view.dart`、翻译器与 l10n）；C-058 Plan 模式按会话隔离，进入 `/swarm` 时自动退出 Plan（`claude_code_kernel.dart`、`workspace.dart`、`agy_transport_core.dart`）；保留待审批与严格写入检查，未改变显式授权边界。
  测试证据：`agy_transport_test.dart` 72 项通过、1 项跳过（含 Plan 审批/权限转发与 Swarm 退出用例）；UI/步骤批次（`steps_test.dart`、`terminal_panel_test.dart`、`side_panel_test.dart` 等）138 项通过；`workspace_test.dart` 46 项通过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-16-01 · 按会话隔离 Plan 状态，显示编辑拒绝与失败，保留待审批及严格的写入检查。验证进入 Swarm 时权限仍符合显式授权。本机夹具与传输层覆盖按会话 Plan、拒绝/失败展示、`/swarm` 退出与权限转发；真实 GUI 与真实 CLI 未验。[agy_transport_core.dart](../../packages/bao_remote/lib/src/acp/agy_transport_core.dart) · [claude_code_kernel.dart](../../lib/kernel/claude_code/claude_code_kernel.dart) · [workspace.dart](../../lib/workspace/workspace.dart) · [tool_call_row.dart](../../lib/chat/widgets/tool_call_row.dart) · [agy_transport_test.dart](../../test/kernel/agy_transport_test.dart) · [workspace_test.dart](../../test/workspace_test.dart)

- [x] 【已完成】~~仓库发现与安全提示~~ · T-17 · 来源 [C-016](https://github.com/baocode-dev/baocode/commit/2b0806ab7885f0c5c29f970510a7693fd2a5d471) · [C-080](https://github.com/baocode-dev/baocode/commit/15902061567e3f2891008f504711350cb2583a97)\
  2026-12-26 Windows 本机实现与定向测试：C-016 选 Git 仓库时跳过非仓库工作区文件夹（`repository_scan.dart`、`scm_service.dart`、`ide_workspace.dart`、`side_panel_view.dart`）；C-080 Git 拒绝读取的仓库显示原因并支持就地精确目录标记安全（`git_repository.dart`、`git_service*.dart`、`ide_git_commit_panel.dart`、`git_runner.dart`、`git_types.dart`、`rpc_error.dart`，`gitUnavailable` 映射与 `IdeGitUnavailableException`），信任动作由用户确认精确目录并保留 Git 所有权检查；新增 `test/remote/rpc_error_test.dart` 覆盖 RPC 错误脱敏与往返。未验：`test/remote/remote_server_test.dart` 位于 `@TestOn('mac-os || linux')`，本机 Windows 整文件跳过；真实 SSH 主机与真实 GUI 未验。
  测试证据：Git 与侧栏夹具批次（`repository_scan_test.dart`、`git_repository_test.dart`、`git_service_test.dart`、`scm_view_test.dart`、`claude_sessions_test.dart`、`rpc_error_test.dart`、`side_panel_workspace_test.dart`、`browser_steps_test.dart`、`magpie_test.dart`）113 项通过、2 项跳过；UI/步骤批次（`rpc_error_test.dart`、`side_panel_test.dart`、`terminal_panel_test.dart`、`explorer_workspace_test.dart`、`steps_test.dart`）138 项通过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-17-01 · 核对多根项目、非仓库目录和 Git 拒绝访问的诊断，信任动作由用户确认精确目录，保留 Git 所有权检查。本机夹具覆盖多根/非仓库跳过、拒绝原因、精确目录信任与所有权提示；`remote_server_test.dart` 在 Windows 未执行，真实 SSH 与真实 GUI 未验。[repository_scan.dart](../../lib/ide/git/repository_scan.dart) · [git_repository.dart](../../lib/ide/git/git_repository.dart) · [git_service.dart](../../lib/ide/git/git_service.dart) · [rpc_error.dart](../../packages/bao_remote/lib/src/rpc/rpc_error.dart) · [rpc_error_test.dart](../../test/remote/rpc_error_test.dart) · [repository_scan_test.dart](../../test/ide/git/repository_scan_test.dart) · [explorer_workspace_test.dart](../../test/ide/workbench/explorer_workspace_test.dart)

- [x] 【已完成】~~IDE、终端及文件导航~~ · T-18 · 来源 [C-027](https://github.com/baocode-dev/baocode/commit/a543c47a4049e218ffb6d25e6661d320677f2f13) · [C-028](https://github.com/baocode-dev/baocode/commit/eb86bcab1bbb975fa519e1c59f21e47b940514a4) · [C-047](https://github.com/baocode-dev/baocode/commit/a5b831bd8cecaa6daef4e6102498c21a1750cd94) · [C-048](https://github.com/baocode-dev/baocode/commit/8ba4fc48d7b766c93445d3f74bb4729bae3a5abf) · [C-062](https://github.com/baocode-dev/baocode/commit/913f4665112be700300b27086bf9d46e98ad8fa0) · [C-075](https://github.com/baocode-dev/baocode/commit/2ea6e061a4c3ba41350be9a0b0a1ef90f3ef8613) · [C-090](https://github.com/baocode-dev/baocode/commit/c9bcbef46ff76497f8628cf37481575db6ad6363)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 2/4）：C-027 只读日志尾随（`file_preview.dart`、`ide_editor.dart`、`ide_workspace.dart`）；C-028 Java 库定义以只读虚拟文档打开（`jdt_language_tools.dart`、`jdtls_virtual_documents_test.dart`）；C-047/C-048 TOML 语言与随包 Even Better TOML 语法（`packages/bao_editor/assets/textmate/grammars/toml/`、`manifest.json`、`LICENSE.txt`、`language_configuration_assets.dart`，`bao_editor/pubspec.yaml` 仅新增资产路径，未改依赖；随包资产与夹具取自上游补丁，未在本机重跑 generator）；C-062 页内搜索命中垂直居中（`ide_code_find.dart`、`ide_editor.dart`）；C-075 文件行揭示平滑滚动与脉冲高亮（`file_preview.dart`、`markdown_preview.dart`、`ide_code_editor.dart`）；C-090 资源管理器上下文菜单「Add to Chat」仅向当前对话添加所选文件（`ide_explorer.dart`、`services/chat.dart`、`explorer_view.dart`）。
  测试证据：根测试 15 个文件（`editor_tail_test.dart`、`jdt_language_tools_test.dart`、`jdtls_virtual_documents_test.dart`、`lsp_client_test.dart`、`lsp_ui/{context_menu,editing,navigation,problems_panel}_test.dart`、`textmate_editor_test.dart`、`native_editor_integration_test.dart`、`language_mode_test.dart`、`explorer_ops_test.dart`、`tabs_explorer_test.dart`、`ide_workspace_model_test.dart`、`services/editors_test.dart`）143 项通过；`packages/bao_editor/test/textmate` 554 项通过、2 项跳过；`packages/bao_editor/test/monaco/flutter/{editor_cursor,editor_surface_view,viewport_layout}_test.dart` 123 项通过；`flutter analyze --no-pub --fatal-infos` 无问题，全部改动 Dart 文件 `dart format --output=none --set-exit-if-changed` 通过。
  【部分验证】V-18-01 · 验证只读日志跟随、Java 库只读跳转、TOML 语法、页内搜索定位和文件行揭示；测试资源菜单只向当前对话添加所选文件。本机定向夹具覆盖上述路径、TOML 语言模式与资源管理器操作；真实 jdtls/LSP/rustup 进程、真实 SSH 远端和真实 Windows GUI 交互未验。证据：[jdt_language_tools.dart](../../lib/ide/lsp/jdt_language_tools.dart) · [manifest.json](../../packages/bao_editor/assets/textmate/manifest.json) · [explorer_view.dart](../../lib/ide/workbench/parts/explorer_view.dart) · [editor_tail_test.dart](../../test/ide/editor_tail_test.dart) · [language_mode_test.dart](../../test/ide/language_mode_test.dart) · [explorer_ops_test.dart](../../test/ide/workbench/explorer_ops_test.dart)

- [x] 【已完成】~~浏览器截图与会话过滤~~ · T-19 · 来源 [C-030](https://github.com/baocode-dev/baocode/commit/0b0bf77193f491b815a7897579285c0c756a47dd) · [C-031](https://github.com/baocode-dev/baocode/commit/b4b6fd6894b5eab522694b058c730960441726bf)\
  2026-12-26 Windows 本机实现与定向测试：C-030 浏览器截图保存到磁盘并返回文件元数据（`browser_actions.dart`、`browser_tools.dart`、`browser_watch.dart`、翻译器与 `browser_steps_test.dart`）；C-031 会话列表排除 Magpie 桥接会话（`magpie_io.dart`、`claude_sessions.dart`、`app_paths.dart`）。保留 Nexus 浏览器扩展身份、精确命名且为黄色的「Nexus」标签组共享与撤销逻辑未改动；截图目录沿用上游 `baocode-screenshots` 命名（与既有 `baocode-coverage`、`memory`、`traces` 一致）。未验：隔离 Chrome/Edge 多 Profile、真实扩展联验与固定候选包待后续；本机仅夹具覆盖。
  测试证据：`browser_steps_test.dart`、`claude_sessions_test.dart`、`magpie_test.dart` 在夹具批次中通过（该批次合计 113 项通过、2 项跳过，见 T-17 记录）；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-19-01 · 用隔离页面核对截图产物与文件元数据，并用混合历史验证 Magpie 桥接会话过滤。复用现有标签组共享边界。本机夹具核对截图文件元数据与混合历史过滤；隔离 Chrome/Edge、多 Profile 与真实扩展随固定候选包待验。[browser_actions.dart](../../lib/browser/browser_actions.dart) · [browser_tools.dart](../../lib/browser/browser_tools.dart) · [browser_watch.dart](../../lib/browser/browser_watch.dart) · [magpie_io.dart](../../lib/models/magpie_io.dart) · [claude_sessions.dart](../../packages/bao_remote/lib/src/claude/claude_sessions.dart) · [browser_steps_test.dart](../../test/browser/browser_steps_test.dart) · [claude_sessions_test.dart](../../test/remote/claude_sessions_test.dart)

- [x] 【已完成】~~浏览器多配置与并行工具路由~~ · T-38 · 来源 [C-106](https://github.com/baocode-dev/baocode/commit/d4d579c2386e0e25150d3911605f4cfb9ce678eb) · [C-113](https://github.com/baocode-dev/baocode/commit/5761979b65ae1b161f52fb5afe654a98b8beef17)\
  2026-12-26 Windows 本机实现与夹具验证（分片 2/4）：C-106 零权限 Profile 识别（Local State/Preferences 名称与 LevelDB token/probe，不读取或输出账号邮箱）、每 Profile 偏好选择、跨连接标签列表、指定目标打开页面与按标签归属并行路由；C-113 加固 probe 去重、连接替换、冲突/断线拒绝；扩展 `background.js` 持久 `nexus-profile` token/probe、组锁合并同窗口重复「Nexus」黄组、`tabs.remove`/`windows.remove` 先取消共享，保留精确命名黄色「Nexus」组及组改名/改色撤销共享规则；`manifest.json` 版本 `0.2.2`，Nexus 自有 key 与宿主路径未变。身份不明确、标签 ID 冲突或连接失效时拒绝操作而不回退默认连接；适配偏差为完全剔除上游账号邮箱字段，`_resolveTab` 遇无确认归属即拒绝（上游回退默认连接的行为不采用）。
  测试证据：`browser_bridge_test.dart`、`browser_multi_routing_test.dart`、`browser_steps_test.dart`、`browser_welcome_test.dart`、`browser_numbers_test.dart`、`browser_analysis_test.dart`、`bundled_extension_test.dart`、`source_map_test.dart`、`browser_page_test.dart` 合计 47 项通过、7 项跳过；`node --test test/browser/extension_sharing_test.cjs` 10 项通过（含并发创建、重复 Nexus 组合并、双扩展并存、旧扩展降级、持久 token/新 probe、组改名改色）；`node --check browser_extension/background.js` 通过。
  【部分验证】V-38-01 · 覆盖 Profile 识别、默认配置选择、跨连接标签列表、指定目标打开页面、按标签归属并行路由，并保留 Nexus 扩展身份、黄色精确命名「Nexus」标签组与撤销共享规则。本机以 mock loopback bridge 与扩展 VM 夹具覆盖并发、克隆配置、重复标签组、断线重连、旧扩展降级、组改名改色及双扩展并存；真实 Chrome/Edge 多 Profile、真实 Native Messaging 宿主与随包扩展联验属固定候选包实机验收，未验。证据：[browser_bridge.dart](../../lib/browser/browser_bridge.dart) · [browser_tools.dart](../../lib/browser/browser_tools.dart) · [background.js](../../browser_extension/background.js) · [manifest.json](../../browser_extension/manifest.json) · [browser_multi_routing_test.dart](../../test/browser/browser_multi_routing_test.dart) · [extension_sharing_test.cjs](../../test/browser/extension_sharing_test.cjs)

- [x] 【已完成】~~Claude Plan 用量和 MCP 命令入口~~ · T-20 · 来源 [C-077](https://github.com/baocode-dev/baocode/commit/53e28774cb5d84fd6044eab524e43a8494df972e) · [C-081](https://github.com/baocode-dev/baocode/commit/68ae9704f849eeab213cd7b07909a997e861f96e) · [C-162](https://github.com/baocode-dev/baocode/commit/b5b291667cce7ff75696578eccd5ca093ef22804)\
  2026-12-26 Windows 本机实现与定向测试：C-077 用量页显示 Claude Plan 下次重置时间（缺失重置时间与时区显示由夹具覆盖；`claude_usage_meter.dart`、`usage_dashboard.dart`、`usage_quota_section.dart`、`usage_quota.dart`、`usage_record.dart`）；C-081 `/mcp` 打开 MCP 服务器面板（`chat_screen.dart`、`kernel_ui_test.dart`）；C-162 加宽额度弹层与标签栏间距（`chat_quota_bar.dart`）。未验：真实 GUI 截图与真实账户 Plan 响应未做；`usage_shots_test.dart` 等截图用例在无 `SHOTS` 时跳过。
  测试证据：`claude_usage_meter_test.dart`、`usage_shots_test.dart`、`kernel_ui_test.dart`、`chat_quota_bar_test.dart` 合计 64 项通过、13 项跳过；`kernel_test.dart` 与 `workspace_bridge_test.dart` 批次 221 项通过、8 项跳过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-20-01 · 覆盖缺少重置时间、时区显示、额度弹层宽度与标签栏间距、空 MCP 配置及路由到服务器面板。本机逻辑与界面夹具覆盖缺重置时间、时区、弹层宽度、标签栏间距与 `/mcp` 入口；真实 GUI 截图与真实账户 Plan 数据未验。[usage_quota_section.dart](../../lib/usage/ui/usage_quota_section.dart) · [usage_quota.dart](../../lib/usage/usage_quota.dart) · [chat_screen.dart](../../lib/chat/chat_screen.dart) · [chat_quota_bar.dart](../../lib/workspace/chat_quota_bar.dart) · [claude_usage_meter_test.dart](../../test/usage/claude_usage_meter_test.dart) · [usage_shots_test.dart](../../test/usage/usage_shots_test.dart) · [chat_quota_bar_test.dart](../../test/workspace/chat_quota_bar_test.dart)

- [x] 【已完成】~~通用视觉缺陷修复~~ · T-21 · 来源 [C-094](https://github.com/baocode-dev/baocode/commit/58afe6f34ab289cf2766069c456ab010be783669) · [C-122](https://github.com/baocode-dev/baocode/commit/782ee12ca51f71bb6230f484d3c864453966c05d) · [C-184](https://github.com/baocode-dev/baocode/commit/7a53c11a9e8986c7ad378e7ee19652c4c107b1e4)\
  2026-12-26 Windows 本机实现与定向测试：C-122 仅提取 `usage_filters.dart` 半透明基色 alpha 计算（`AppColors.border.a * 0.6`），Nexus 的 `remote_host_dialog.dart`/`stash_view.dart` 无对应状态点/Stash 行代码不适用；C-094 提取 minimap 轨道防闪烁/首帧定位与 `ValueKey` 稳定挂载（`chat_minimap.dart`、`chat_column.dart`、`chat_history_view.dart`），上游 `theme_optical_widgets`/`theme_surface_style`/`ide_tab_bar`/`window_header`/`islands` 光学层在 Nexus 不存在未移植；C-184 移植 `WorkbenchColors` 的 `_EffectiveColorTheme`（focusBorder 回退、列表选中填充/对比度保护）、`IdeMenuColors` 菜单悬停与高对比边框、Stash 选中填充保持（`workbench_theme.dart`、`project_icon_picker.dart`、`sidebar_attention.dart`、`sidebar_menu.dart`、`stash_panel_view.dart`、`header_menu_bar.dart`），`sidebar.dart` 的 ThemeSurfaceStyle 片段不适用、`ide_list.dart` 仅注释改动未改。未验：未做真实 GUI 明暗主题截图核对，视觉待人工验收；`chat_minimap_test.dart` 中 `the pointer is drawn to a message of the user's...` 1 项在 HEAD 887c2c0 基线即失败，已由审核确认既有问题，与本次改动无关。
  测试证据：`workbench_theme_test.dart` 19 项通过（含新增 3 项颜色解析测试）；`sidebar_test.dart`、`stash_view_test.dart`、`window_header_test.dart` 合计 109 项通过；`chat_minimap_test.dart` 30 项中 29 项通过（含新增 2 项 minimap 轨道测试）、1 项 HEAD 基线既有失败；`flutter analyze --no-pub --fatal-infos` 无问题；全仓改动 Dart 文件 `dart format --output=none --set-exit-if-changed` 0 改动（补正此前仅检查 46 个文件而漏检的 6 个文件）。
  【部分验证】V-21-01 · 只提取可在现有样式复现的窗口背景、标签栏接缝、minimap 闪烁、列表选中填充、焦点回退与菜单悬停修复；对照 SSH 状态点、Stash 悬停与用量筛选等半透明色值，保留基色原有透明度。以明暗主题截图核对变化，随 T-26 验收新版 Stash 的适用部分。本机覆盖 minimap 挂载、颜色解析、侧栏/Stash/标题菜单测试；真实明暗主题 GUI 截图未做，待 T-26 及人工视觉验收。[workbench_theme.dart](../../lib/theme/workbench_theme.dart) · [chat_minimap.dart](../../lib/chat/widgets/chat_minimap.dart) · [stash_panel_view.dart](../../lib/stash/stash_panel_view.dart) · [usage_filters.dart](../../lib/usage/ui/usage_filters.dart) · [workbench_theme_test.dart](../../test/theme/workbench_theme_test.dart) · [chat_minimap_test.dart](../../test/chat/chat_minimap_test.dart)

- [x] 【已完成】~~模型缓存与后台动画性能~~ · T-39 · 来源 [C-115](https://github.com/baocode-dev/baocode/commit/ae54b38ad566358847d8e49301ce282d3aeae1ba) · [C-158](https://github.com/baocode-dev/baocode/commit/661d8b3d5c61c4d8cd7b45662eedf08ff9c406c6)\
  2026-12-26 Windows 本机实现与定向测试：C-115 提取 `ModelBrand.ofModel` 有界缓存（4096 上限、匹配前统一小写）、`ClaudeCodeKernel._modelOptions` 键控缓存（providers/agy/SSH 目录/选中模型/`emitInfoChanged` 失效）、`ChatSession.models` 选择缓存与 `chat_screen` 使用 `selected(KernelChoiceKind.model)`；插件图标缓存按台账留待 T-35，`session_model_picker.dart` 上游分区缓存不适用（Nexus 为 `ComposerPicker` 薄封装）。C-158 最终行为：`StepClock` 可见（含 inactive）30 Hz、hidden/paused/detached 暂停并在恢复后继续，步长变更不抛异常；流式对话 `_watched` 含 inactive（66 ms），hidden 降为 250 ms；相关测试同步对齐。未验：性能数据来自进程内微基准（20 供应商×50 模型：`model.options` 单次约 362.8→1.75 us，`ChatSession.models` 约 281.1→5.95 us，`ModelBrand` 缓存命中 208 ns、首次查找 5.75–17.43 us），未做真实 GUI CPU／帧活动采样，需后续同场景测量确认收益。
  测试证据：`step_clock_test.dart`、`streamed_words_test.dart`、`model_brand_test.dart`、`kernel_models_test.dart` 合计 52 项通过；`remote_model_selection_test.dart` 10 项通过（SSH 主机切换失效）；`usage_limit_ui_test.dart` 5 项通过；`flutter analyze --no-pub --fatal-infos` 无问题；微基准输出见 `.tmp/executor-4-batches-4-5/bench_39_output.txt`。
  【部分验证】V-39-01 · 在 T-10 模型目录及设置修复后核对模型选项、品牌查找的缓存，覆盖配置刷新、切换模型或内核、SSH 主机切换及失效路径；插件图标等依赖插件架构的缓存留待 T-35。按 C-158 最终行为验证 `StepClock` 前台与失焦约 30 Hz（原失焦约 5 Hz 的上游设定已调整）、隐藏暂停及恢复后的动画状态，流式对话刷新约 66 ms，覆盖减少动态效果设置。使用同一 Windows 场景和配置测量改动前后的模型选择器响应、空闲 CPU／帧活动，记录数据后判断收益。本机覆盖缓存失效、切换模型/内核、SSH 目录切换、StepClock 与流式节流测试及进程内微基准；真实 GUI 响应、空闲 CPU/帧活动未采样。[step_clock.dart](../../lib/base/step_clock.dart) · [chat_history_view.dart](../../lib/chat/chat_history_view.dart) · [claude_code_kernel.dart](../../lib/kernel/claude_code/claude_code_kernel.dart) · [chat_session.dart](../../lib/chat/chat_session.dart) · [model_brand.dart](../../lib/models/model_brand.dart) · [step_clock_test.dart](../../test/base/step_clock_test.dart) · [streamed_words_test.dart](../../test/chat/streamed_words_test.dart) · [kernel_models_test.dart](../../test/models/kernel_models_test.dart)

- [x] 【已完成】~~SCM 仓库重扫与提交面板操作~~ · T-41 · 来源 [C-142](https://github.com/baocode-dev/baocode/commit/c4d224d38cdf7e5dc497f1ce65e71f49ce00bea3) · [C-147](https://github.com/baocode-dev/baocode/commit/fa57323aaca7acbb31b01bf97a7ab38b67832a85) · [C-260](https://github.com/baocode-dev/baocode/commit/74e0e22a1e5f02efef34972e1c047f00b03d6feb)\
  2026-12-26 Windows 本机实现与定向测试（分片 2/4）：C-142 单仓库/多仓库/非仓库/加载中状态的仓库重扫入口、状态刷新与当前选择保留（`ide_git_log_view.dart`、`ide_workspace.dart`、`side_bar.dart`、本地化）；C-147 初始加载完成前隐藏空态重扫按钮（`ide_git_log_view.dart`、`side_bar.dart`）；C-260 提交面板行内放弃操作、确认、失败反馈与刷新后状态（`ide_git_commit_panel.dart`）。
  测试证据：`scm_view_test.dart`、`repository_rescan_menu_test.dart`、`repository_rescan_test.dart`、`nested_repositories_test.dart` 合计 45 项通过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-41-01 · 核对单仓库、多仓库、非仓库与加载中状态的重扫入口显隐、状态刷新与选择保留，以及提交面板行内放弃的确认提示、失败反馈和刷新后状态。本机夹具覆盖上述状态；真实远端 SSH push/拒绝与真实 Windows GUI 截图未验。证据：[ide_git_log_view.dart](../../lib/ide/git/ide_git_log_view.dart) · [ide_git_commit_panel.dart](../../lib/ide/git/ide_git_commit_panel.dart) · [ide_workspace.dart](../../lib/ide/ide_workspace.dart) · [repository_rescan_menu_test.dart](../../test/ide/git/repository_rescan_menu_test.dart) · [repository_rescan_test.dart](../../test/ide/workbench/repository_rescan_test.dart)

- [x] 【已完成】~~编辑器与 LSP 修复~~ · T-42 · 来源 [C-163](https://github.com/baocode-dev/baocode/commit/0466543dded23755f42465536e6f56edf68522a6) · [C-213](https://github.com/baocode-dev/baocode/commit/b24a685996aece5c6035516454d792106e422033) · [C-233](https://github.com/baocode-dev/baocode/commit/fb50223e706544b00fb5e9c7fec3c60230a0f36e) · [C-292](https://github.com/baocode-dev/baocode/commit/6aefc6c4e628a5e496fae42efff1bc5be0279de6) · [C-304](https://github.com/baocode-dev/baocode/commit/c5410e7b5acdb0c1c65269691945bddbbfd99625) · [C-316](https://github.com/baocode-dev/baocode/commit/85daa2c208bd4b143b03b9e2c1eda994ec43fd80)\
  2026-12-26 Windows 本机实现与定向测试（分片 2/4 审核修正后）：C-163 TextMate 语言配置加载与 Vue SFC 嵌入注释（`language_configuration_assets.dart`、`line_comment_command.dart`、`textmate_syntax.dart`）；C-213 PATH 中未安装组件 rustup 代理跳过（`mason_server_provider.dart` 的 symlink/硬链接/同内容识别与 Windows rustup.exe 处理）；C-233 超 5000 行文件折行不逐行 shaping（`viewport_layout.dart` 等）；C-292 点击编辑器标签取得焦点后 Ctrl+/ 等快捷键生效；C-304 暴露 `editorHasDocumentFormattingProvider` 上下文键（`ide_editor.dart`、`default_keybindings.dart`）；C-316 侧栏代码编辑器首次点击聚焦与 Ctrl+F 定位（`side_panel_view.dart` 的微任务兜底、`ide_code_find.dart` 选区多行 CRLF 归一/正则转义/524288 长度上限），并补移植上游两条回归测试。偏差：Nexus 无 `lib/theme/optical/optical_hover_rim.dart`，C-316 对该文件的命中测试调整未移植。
  测试证据：`ide_editor_keys_test.dart` + `native_workbench_test.dart` 21 项通过；`mason_server_provider_test.dart` 30 项通过、4 项跳过（跳过项为上游 macOS/Linux symlink 与既有平台用例；Windows 已用复制内容等价补充代理检测与失败调用路径）；`side_panel_test.dart` 77 项通过（含「首次点击聚焦并 Ctrl+F 预填选区」Windows 变体与非聚焦标题栏聚焦回退）；`packages/bao_editor/test/monaco/flutter/{editor_cursor,editor_surface_view,viewport_layout}_test.dart` 123 项通过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-42-01 · 核对 Vue SFC 注释加载、PATH 未安装 rustup 组件代理跳过、超 5000 行文件折行与滚动性能、编辑器标签点击快捷键焦点、格式化器上下文键与侧栏代码编辑器首次点击聚焦。本机夹具覆盖功能路径；>5000 行折行性能目前仅有结构证据（shapedLineCount<=20 与测试报告数字），真实 GUI 计时与截图待实机验收阶段补；真实 jdtls/rustup/LSP 进程与真实 SSH 远端未验。证据：[mason_server_provider.dart](../../packages/bao_remote/lib/src/lsp/install/mason_server_provider.dart) · [side_panel_view.dart](../../lib/chat/side_panel/side_panel_view.dart) · [ide_code_find.dart](../../lib/ide/ide_code_find.dart) · [viewport_layout.dart](../../packages/bao_editor/lib/monaco/flutter/viewport_layout.dart) · [mason_server_provider_test.dart](../../test/ide/lsp/install/mason_server_provider_test.dart) · [side_panel_test.dart](../../test/chat/side_panel/side_panel_test.dart)

- [x] 【已完成】~~Markdown 渲染与语法高亮~~ · T-43 · 来源 [C-176](https://github.com/baocode-dev/baocode/commit/9f0c17a0ec52530726e80b0288de5db6850ffac3) · [C-201](https://github.com/baocode-dev/baocode/commit/1cdce7d8c3088a1c138af3cd36dfd98427e1c88c) · [C-204](https://github.com/baocode-dev/baocode/commit/d52bf25e8091e9d7fdebe56a755bc47f9718caf1) · [C-231](https://github.com/baocode-dev/baocode/commit/51662c658d512ac11dc07dd63d609999a376f7a6) · [C-232](https://github.com/baocode-dev/baocode/commit/4b110968b8fb82875e2d9c92700ee5a74a7684e7) · [C-235](https://github.com/baocode-dev/baocode/commit/8f71298641bc2be2178a02b55a94a427d90698ff) · [C-246](https://github.com/baocode-dev/baocode/commit/5e0778835754f489ee94a8686d699b00c312b87b) · [C-259](https://github.com/baocode-dev/baocode/commit/3e143be446f76ffb27ce8ba3dbd92b158fcbd1c8) · [C-314](https://github.com/baocode-dev/baocode/commit/6d4614959714e6a04e062df26695441f1178436d) · [C-320](https://github.com/baocode-dev/baocode/commit/2280b14d3c1f6a11d89f4ef5f23f63424dbc9bd0)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 2/4 审核修正后）：C-176 多行代码块/引用条在 sliver 连续绘制消除亚像素接缝（`md_editor.dart`，配套 `md_code_block_seam_test.dart`）；C-201/C-204/C-231/C-232 行内代码与文件引用胶囊样式、主题内联代码色；C-246/C-314 数学公式与表格/正则修复；C-259 `composer_polish` 与 `md_blocks` 快速路径；C-320 无 `<?php`/`<?=` 开标签且非 HTML/XML 字面量的 PHP 代码块以 `source.php` scope 高亮（`workbench.dart` 的代码块入口 `snippet: true`、`textmate_syntax.dart` 的 scope 选择、`tm_grammar_factory.dart` 的 `hasScope`/`createGrammar(scopeName:)`、`textmate_worker.dart` 带 `scopeName` 的语法缓存与 `_Colored` 前缀隔离）。
  偏差与限制：C-235 未升级 `pubspec` 的 `markdown`（保持 7.3.1，未升 7.4.0）；以 `_FastLinkSyntax`/`_FastImageSyntax`（适配 7.3.1 的 `linkResolver`/`imageLinkResolver`）并在 GFM inline 语法之后追加 `md.TextSyntax(r'[A-Za-z0-9]+')` 消除长标签与链接正则二次回溯；`_SpacedLocal*` 在 Nexus 基线不存在未引入，markdown 7.4.0 及包内二次复杂度修复列为后续升级项。审核后补移植 C-320 及其 PHP snippet 测试。
  测试证据：`inline_code_test.dart`、`markdown_test.dart`、`workbench_theme_test.dart`、`composer_focus_test.dart`、`code_citation_test.dart`、`textmate_syntax_test.dart` 合计 135 项通过（含 PHP 无开标签高亮、转义 `<?php`、`<?xml` 字面量、文件引用与 `<?=` 标签保持 `text.html.php`、scope 缓存隔离）；`packages/bao_markdown/test/md_code_block_seam_test.dart` + `md_editor_test.dart` 43 项通过、3 项跳过（列均匀性检查按连续色段定位以避免 Ahem 抗锯齿单像素误判）；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-43-01 · 核对多行块级外框接缝、行内代码与文件引用胶囊样式、浅色列表选中高亮、长文链接与正则耗时、`\operatorname` 与 `\left` 组合、表格内行内公式裁剪、IME 组合层跟随及无 `<?php` 前缀的 PHP 代码块高亮。本机像素夹具与解析/性能测试覆盖上述逻辑；明暗主题真实截图未验，真实 GUI 渲染未验，markdown 7.4.0 升级未做（列为后续限制）。证据：[markdown_view.dart](../../lib/chat/widgets/markdown_view.dart) · [inline_code.dart](../../lib/chat/widgets/inline_code.dart) · [md_editor.dart](../../packages/bao_markdown/lib/src/editor/md_editor.dart) · [textmate_syntax.dart](../../packages/bao_editor/lib/textmate/textmate_syntax.dart) · [markdown_test.dart](../../test/markdown_test.dart) · [textmate_syntax_test.dart](../../test/ide/editor/textmate/textmate_syntax_test.dart)

- [x] 【已完成】~~聊天交互与消息折叠~~ · T-44 · 来源 [C-240](https://github.com/baocode-dev/baocode/commit/dc808ff95913405450aa76c737e51e0489e46dee) · [C-241](https://github.com/baocode-dev/baocode/commit/c98d734031b24f8b8a4a694ae2c54665c7456a5b) · [C-293](https://github.com/baocode-dev/baocode/commit/a309ad1c350d77c013f77c3a42e63218c5eaa133) · [C-297](https://github.com/baocode-dev/baocode/commit/c590a8d2a309bb596dd09416a722debd90216120) · [C-300](https://github.com/baocode-dev/baocode/commit/b6aefd224d73b79a4249a283df1f57ddf847732b)\
  2026-12-26 Windows 本机实现与定向测试（分片 2/4）：C-240 用户消息气泡折叠淡出遮罩缩短并移除底部箭头；C-241 思考区段流式期间默认折叠，点击展开时保持滚动（`chat_history_view.dart`、`chat_item_view.dart`、`thinking_section.dart`）；C-293 选中链接上下文菜单/选区气泡 Open 动作与解析（`selected_link.dart`、`chat_history_view.dart`、`chatOpenLink` 本地化）；C-297 代码块复制按钮悬停显隐与引用复制（`code_citation.dart`）；C-300 双击 Esc 停止运行轮次及按键时序（`chat_keys.dart`）。
  测试证据：`composer_test.dart`、`fold_view_test.dart`、`thinking_section_test.dart`、`history_selection_test.dart`、`selected_link_test.dart`、`code_citation_test.dart`、`chat_keys_test.dart` 与 T-45 的 `composer_embeds_test.dart`、`file_mentions_test.dart`、`large_paste_freeze_test.dart` 合计 244 项通过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-44-01 · 验证流式思考默认折叠及展开状态、用户气泡折叠淡出样式、选中链接打开动作与解析、纯文本代码块复制按钮悬停显隐、双击 Esc 停止运行轮次与按键时序边界。本机 widget 测试覆盖上述行为；真实 Windows GUI 交互与截图未验。证据：[chat_history_view.dart](../../lib/chat/chat_history_view.dart) · [selected_link.dart](../../lib/chat/selection/selected_link.dart) · [user_message_bubble.dart](../../lib/chat/widgets/user_message_bubble.dart) · [code_citation.dart](../../lib/chat/widgets/code_citation.dart) · [fold_view_test.dart](../../test/chat/fold_view_test.dart) · [history_selection_test.dart](../../test/chat/history_selection_test.dart) · [chat_keys_test.dart](../../test/chat/chat_keys_test.dart)

- [x] 【已完成】~~聊天输入、提及与草稿保护~~ · T-45 · 来源 [C-280](https://github.com/baocode-dev/baocode/commit/75a717e3c813e6661f90f381fc427f012a39aae7) · [C-310](https://github.com/baocode-dev/baocode/commit/698927b226c842215f5d13b0d0b667c1df757222)\
  2026-12-26 Windows 本机实现与定向测试（分片 2/4）：C-280 超大粘贴转 PasteStore 异步落盘、输入框大文本跳过 shrink-wrap 扫描、草稿恢复/历史瘦身、消息气泡/预览/查看器限制超大文本、行内代码溢出绘制与 minimap 采样提速（`composer.dart`、`composer_embeds.dart`、`composer_files.dart`、`paste_store*.dart`、`user_message_bubble.dart`、`inline_code.dart`、`chat_minimap.dart`、`preference_store_io.dart`、`md_editor.dart`、`md_blocks.dart`）；C-310 @ 提及支持 Windows 反斜杠目录、`FileSuggestion.isDirectory` 识别反斜杠、根目录实时列举未索引/隐藏目录的 5 秒缓存与并发合并、失败重试（`file_mentions.dart`、`composer_embeds.dart`、`kernel_types.dart`）。偏差：Nexus 无 `SwarmWorkerComposer`/`_LargePasteOffloadFormatter`/`plainUserMessagePreview`，对应 hunk 按 T-60 暂缓或未移植范围略过；`file_mentions_test.dart` 的失败路径用例每次新建实例以绕开目录缓存 TTL。
  测试证据：`composer_embeds_test.dart`、`file_mentions_test.dart`、`large_paste_freeze_test.dart` 41 项通过，并与 T-44 测试批次合计 244 项通过；`packages/bao_markdown/test/md_code_block_seam_test.dart` + `md_editor_test.dart` 随 T-43 批次 43 项通过、3 项跳过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-45-01 · 用超大粘贴、引用与 IME 输入验证输入框不卡顿、草稿自动转入 PasteStore 并在重开时恢复、历史超大草稿自动瘦身；核对 Windows 反斜杠目录和未索引文件夹的 @ 提及，覆盖本地与远程项目。本机 widget/单元夹具覆盖粘贴芯片、草稿恢复、提及解析与缓存并发；真实 IME、系统剪贴板、真实 SSH 远端项目与真实 GUI 未验。证据：[composer.dart](../../lib/chat/composer/composer.dart) · [paste_store.dart](../../lib/chat/composer/paste_store.dart) · [file_mentions.dart](../../lib/chat/composer/file_mentions.dart) · [large_paste_freeze_test.dart](../../test/chat/large_paste_freeze_test.dart) · [file_mentions_test.dart](../../test/chat/file_mentions_test.dart)

- [x] 【已完成】~~网络与流式响应超时防护~~ · T-46 · 来源 [C-223](https://github.com/baocode-dev/baocode/commit/9a6a96f6d02d9f382689fd7476900119dca89735) · [C-227](https://github.com/baocode-dev/baocode/commit/55d75a3cd6efa9be69dbc544722f7c3f06d1680a)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 3/4 审核修正后）：C-223 提取 HTTP TTFB/整体超时、流式 idle/first-token 超时、截断流错误与重试、keep-alive 免疫、连接池重置及账户 OAuth/WebFetch/MCP 超时修复（`lib/network/http_timeout.dart`、`model_proxy.dart`、`model_runtime_io.dart`、`image_generation_io.dart`、`anthropic_client.dart`、`engine/session.dart`、MCP/WebTool）；C-227 按任务书与 C-277 仅移植最终有效行为：header/idle 超时拆分、360s `API_TIMEOUT_MS`、firstTokenTimeout、进度感知监视、retrying/runningTool/waitingSubagent 活动状态与重试提示；自动轮次看门狗及 stalled 状态按 C-277 不纳入移植。model_proxy 保留 Nexus 的 Gemini 重定向适配。未验：真实远端网络故障与真实 SSH 会话中的超时恢复未验。
  【部分验证】V-46-01 · 本机代理与夹具已覆盖 HTTP 挂起（TTFB 504）、截断流错误与重试、keep-alive 免疫、firstTokenTimeout、取消中断后恢复及后续轮次在新传输进程重放，覆盖模型代理、内置核心与 Claude Code 内核；自动轮次看门狗按任务书不纳入移植，真实远端环境未验。证据：[http_timeout.dart](../../lib/network/http_timeout.dart) · [model_proxy.dart](../../lib/models/proxy/model_proxy.dart) · [anthropic_client.dart](../../packages/bao_agent/lib/src/api/anthropic_client.dart) · [network_stall_e2e_test.dart](../../test/network/network_stall_e2e_test.dart) · [network_resilience_e2e_test.dart](../../packages/bao_agent/test/api/network_resilience_e2e_test.dart)


- [x] 【已完成】~~内置核心、Bot 与会话工具修复~~ · T-47 · 来源 [C-145](https://github.com/baocode-dev/baocode/commit/734d89446f62aff180167224e126bedefdd48de2) · [C-207](https://github.com/baocode-dev/baocode/commit/7acb49fad883f69bd6a60481a77c31be82760d3f) · [C-308](https://github.com/baocode-dev/baocode/commit/ceb53d47f34077a1e12b798fef55bbd9b2702ed1) · [C-317](https://github.com/baocode-dev/baocode/commit/c8e765f6b1098f8a9e3de03a34a494e006bc927d)\
  2026-12-26 Windows 本机实现与定向测试（分片 3/4）：C-145 插件路径直接指向 `SKILL.md` 的技能发现（`packages/bao_agent/lib/src/config/extensions.dart`）；C-207 内置核心停止保留后台任务且不弹停止确认（`chat_session.dart`、`stop_confirmation.dart`、`agent_kernel.dart`、`claude_code_kernel.dart`、`engine/*`）；C-308 Bot 群 reload 后保留排队唤醒与 `writesFirst`/`chatOnly`/`proactive`（`bot_groups.dart`、`bots.dart`）；C-317 会话工具 todo 环境变量与 effort、goal 参数（`session_tools.dart`、三条 Claude Code 传输）；插件内核 `lib/kernel/plugins/plugin_kernel.dart` 在 Nexus 不存在，随 T-35 跳过。
  测试证据：`bot_groups_test.dart`、`bots_test.dart`、`stop_confirmation_test.dart`、`session_tools_test.dart`（与 T-58 的 `browser_steps_test.dart`、`ssh_passwords_test.dart` 同批合计 131 项通过）；`commands_test.dart` 新增「discovers skills when a plugin path points directly at SKILL.md」1 项通过；`turns_test.dart` 新增「a plain interrupt」2 项通过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-47-01 · 本机夹具已核对直接指向 SKILL.md 的插件路径技能发现、内置核心停止保留后台任务且不弹停止确认、Bot 群 reload 保留排队唤醒与 writesFirst/chatOnly/proactive，以及会话工具 todo 环境变量与 effort、goal 参数；插件内核相关部分随 T-35 未验。证据：[extensions.dart](../../packages/bao_agent/lib/src/config/extensions.dart) · [stop_confirmation.dart](../../lib/chat/stop_confirmation.dart) · [bot_groups.dart](../../lib/bots/bot_groups.dart) · [session_tools.dart](../../lib/workspace/session_tools.dart) · [bot_groups_test.dart](../../test/bots/bot_groups_test.dart) · [session_tools_test.dart](../../test/workspace/session_tools_test.dart)


- [x] 【已完成】~~存储、LSP 与远端性能优化~~ · T-48 · 来源 [C-217](https://github.com/baocode-dev/baocode/commit/237c9db20316b7839341fb7e840f3d27bd7e8142) · [C-218](https://github.com/baocode-dev/baocode/commit/1ab31768a6f951ee6a319416e138c86f98394387)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 3/4 审核修正后）：C-217 拆分二进制会话索引（`.idx` + 懒加载 `.txt.gz`、内嵌 `toolResultTokens`）、用量 per-session 分片与 BC01 `.cost`（补齐 `UsageCall.costUsd`）、`turnCostsOf` 快速定价、冷启动批量回放通知与 minimap 样本缓存；按 Nexus 的 Agy 标记重编为 32/64 并保留 `flagCompact=16`，修复 `_BinWriter.writeInt64` 与 `_CostWriter.writeFloat64` 复用 scratch 未拷贝缺陷并补多 `costUsd` 同 chunk 往返测试，接入 `ClaudeStorage.indexCacheDir`；`plugin_claude_transport` 与存储端到端 E2E3 随 T-35 跳过，缺失上游 API 的用例按 Nexus 接口适配。C-218 LSP 工作区根合并、第三方依赖/外部路径不启动、排除与构建目录隔离、诊断/悬停取消与风暴合并、进程树回收、断线重连 idle 回收、远程 LSP 注册与 watch 排除（`lsp_manager.dart`、`lsp_workspace_resolver.dart`、`remote_lsp_registry.dart`、`remote_server.dart` 等）。未验：SSH 远端性能与 LSP 真实进程回收未测；真实语言服务器/平台门控测试未在 Windows 跑。
  测试证据：`session_index_test.dart` 12 项、`tool_result_tally_test.dart` 8 项、`usage_ledger_test.dart` 25 项、`storage_refactor_e2e_test.dart` 3 项通过（E2E3 插件跳过）；`lsp_workspace_root_test.dart` 7 项通过，`lsp_lifecycle_optimization_test.dart` 在 Windows 以临时副本运行纯逻辑 12 项通过（5 根合并 + 2 依赖隔离 + 解析/懒恢复/取消/诊断合并/风暴忽略）；`flutter analyze --no-pub --fatal-infos` 与 `packages/bao_remote` `dart analyze` 无问题。性能前后（本机 Windows，33,281,978 bytes/6400 行会话，3 次重复典型值）：旧 gzip JSON 索引解码约 49–51ms + 全量 JSONL 扫描 ToolResultTally 约 335–350ms、合计约 386–398ms、RSS 增量约 74–107MB；新二进制 `.idx` 加载约 46–48ms + `toolResultTokens` 约 30–32ms、合计约 76–80ms、RSS 增量约 4.8–4.9MB；磁盘旧 `.idx.gz` 96,392 bytes 对新 `.idx` 118,253 + `.txt.gz` 14,915 bytes。用量旧日文件（12,000 调用/1,341,000 bytes）全量扫描约 240–256ms、RSS 约 21MB；新 `.cost` 分片冷补齐约 46–50ms（首次 146ms）、暖读约 7.0–7.2ms（首轮 31ms）、RSS 约 1–2MB，调用数 300 与旧扫描一致。基准输出见 `.tmp/executor-6-batches-4-5/perf_bench_test.dart`。
  【部分验证】V-48-01 · 已用大型本地会话测量二进制索引、用量分片与冷启动回放前后耗时和内存，核对历史分页与用量统计一致（12,000 调用日文件/33MB 会话）；插件传输部分随 T-35，SSH 远程场景性能未测。证据：[session_index.dart](../../packages/bao_remote/lib/src/claude/session_index.dart) · [claude_sessions.dart](../../packages/bao_remote/lib/src/claude/claude_sessions.dart) · [usage_storage_io.dart](../../lib/usage/usage_storage_io.dart) · [usage_ledger.dart](../../lib/usage/usage_ledger.dart) · [session_index_test.dart](../../test/remote/session_index_test.dart) · [usage_ledger_test.dart](../../test/usage/usage_ledger_test.dart) · [storage_refactor_e2e_test.dart](../../test/storage_refactor_e2e_test.dart)
  【部分验证】V-48-02 · 本机 Windows 纯逻辑测试覆盖 monorepo 与多语言工作区根合并（Rust 11 文件→1、Go 3 模块→1、TS/Vue 8 包→1 tsserver+1 vuels、Dart/C#/Python/Elixir/PHP 各→1）、第三方依赖/外部路径 0 次启动及排除目录隔离；依赖 POSIX `/bin/sh` 与假 LSP 进程的用例、真实 SSH 远程场景及前后延迟数据未验。证据：[lsp_manager.dart](../../lib/ide/lsp/lsp_manager.dart) · [lsp_workspace_resolver.dart](../../lib/ide/lsp/lsp_workspace_resolver.dart) · [lsp_lifecycle_optimization_test.dart](../../test/ide/lsp/core/lsp_lifecycle_optimization_test.dart) · [remote_lsp_registry.dart](../../packages/bao_remote/lib/src/server/remote_lsp_registry.dart)


- [x] 【已完成】~~聊天图片与 MCP 图像结果~~ · T-49 · 来源 [C-206](https://github.com/baocode-dev/baocode/commit/5656abf5441093001a0effbfbddf250ad64077a0) · [C-291](https://github.com/baocode-dev/baocode/commit/897190271e207380152eba5b6ed98281f8cec3a4)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 3/4）：C-206 聊天图片渲染、保存 `imageFiles` 回退、折叠与工具行展示、图片步骤与浏览器步骤配套（`content_image.dart`、`markdown_view.dart`、`tool_call_row.dart`、`fold_line.dart`、`image_steps.dart`、`browser_steps.dart`）；C-291 图片步骤渠道/模型/脱敏订阅账号展示与账号解析（`image_picks.dart`、`image_tools.dart`、`model_provider.dart`、`image_generation_io.dart` 等）；`assets/kernel_host`、`kernels/plugins/antigravity` 与插件传输部分随 T-35 跳过。
  测试证据：`content_image_test.dart`、`image_tools_test.dart`、`image_api_test.dart`（与 T-50 的 `swarm_resume_test.dart` 合计 69 项通过）；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-49-01 · 本机夹具覆盖聊天图片渲染、保存的 imageFiles 回退、折叠与工具行展示、图片步骤渠道/模型/脱敏订阅账号输出（不输出完整账号）；真实 MCP 图像服务与 Antigravity 插件传输随 T-35/实机未验。证据：[content_image.dart](../../lib/chat/widgets/content_image.dart) · [image_steps.dart](../../lib/images/image_steps.dart) · [image_tools.dart](../../lib/images/image_tools.dart) · [content_image_test.dart](../../test/chat/content_image_test.dart) · [image_tools_test.dart](../../test/images/image_tools_test.dart) · [image_api_test.dart](../../test/models/image_api_test.dart)


- [x] 【已完成】~~Swarm 历史恢复与远端会话索引~~ · T-50 · 来源 [C-169](https://github.com/baocode-dev/baocode/commit/d1ee8c57cd1da096a53eb1822f2eff7952817e5a) · [C-172](https://github.com/baocode-dev/baocode/commit/5a479a83e0c5808cbe8ccd48113fa617686f598b)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 3/4）：C-169 首屏历史插件同步标记、Swarm 快照与子代理恢复、缺 uuid note 条目处理；C-172 远端会话索引分页/恢复、插件同步标记与旧版回退控制（`session_index.dart`、`claude_sessions.dart`、`claude_code_kernel.dart`、`claude_code_translator.dart`）；插件恢复测试中依赖不存在插件传输的片段随 T-35 适配跳过。
  测试证据：`swarm_resume_test.dart` 2 项通过（含于上述 69 项）；`session_index_test.dart` 12 项通过（含插件同步标记首屏/清理与恢复分页）；`flutter analyze --no-pub --fatal-infos` 无问题。
  2026-12-26 基线测试适配：C-172 首屏加入 `syncMarkerEntries()` 后，无 uuid 的 plugin 同步 marker 行进入首屏属于预期；`test/remote/remote_agy_transport_test.dart`「first RPC history page restores the host Swarm from an off-branch marker」已改为断言首行 marker（`antigravity-session`/`agySessionId`）并按非空 uuid 断言 `['u2']`，同时保留 `earlier == 'u2'`、Swarm 恢复与 conventional/earlier 断言；产品逻辑未回退。适配后该文件 37 项通过。
  【部分验证】V-50-01 · 本机夹具覆盖恢复会话、带插件同步标记的首屏历史、Swarm 快照与子代理记录恢复、缺 uuid note 条目与旧版回退控制，本地及索引分页逻辑通过；真实 SSH 远端恢复与插件传输（T-35）未验。证据：[claude_code_kernel.dart](../../lib/kernel/claude_code/claude_code_kernel.dart) · [claude_sessions.dart](../../packages/bao_remote/lib/src/claude/claude_sessions.dart) · [session_index.dart](../../packages/bao_remote/lib/src/claude/session_index.dart) · [swarm_resume_test.dart](../../test/swarm/swarm_resume_test.dart) · [session_index_test.dart](../../test/remote/session_index_test.dart)


- [x] 【已完成】~~Windows 子进程与界面卡顿修复~~ · T-51 · 来源 [C-202](https://github.com/baocode-dev/baocode/commit/08b46651fdeefc1294d982bc345aa73d1becd7df) · [C-228](https://github.com/baocode-dev/baocode/commit/c6301fc9f0e7a25222fac0c82650e4b1ab27c61b) · [C-229](https://github.com/baocode-dev/baocode/commit/92e48071dd8e30c14e7881041aa26e4b65867301)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 3/4）：C-202 StashForge 与后台子进程调用、`process_isolate`/`process_tree`、LSP/SSH 启动回收与超时（`forge_io.dart`、`stash_forge.dart`、`child_process_registry.dart`、`process_tree.dart`、`process_isolate.dart`、`ssh_launcher.dart` 等，`plugin_process_io` 随 T-35 跳过）；C-228 `frame_watch`/`hang_watch`、QuietView 门控、HeaderMenuBar 弹出释放与 Windows runner `hang_watchdog`/`log_folder`/`view_window`/`win32_window`；C-229 显示电源唤醒、ResyncContent 代际切换及配套；`CMakeLists` 的 `wtsapi32` 链接 Nexus 已具备无需改动。Windows runner C++ 改动仅源码级移植，未在本机编译运行 Release/实机。
  测试证据：`forge_io_test.dart`、`stash_forge_test.dart`、`process_isolate_test.dart`、`frame_watch_test.dart`、`hang_watch_test.dart`、`window_header_test.dart` 合计 69 项通过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-51-01 · 本机 Dart/夹具测试覆盖 StashForge 与后台子进程、process isolate/进程树、帧与卡顿监测、HeaderMenuBar 弹出释放、QuietView 门控及显示电源/ResyncContent 逻辑；Windows 原生 runner 改动未编译，Windows 候选包实机、窗口切后台/恢复、隐藏焦点、真实 UI 卡顿与电源唤醒未验。证据：[forge_io.dart](../../lib/forge/forge_io.dart) · [frame_watch.dart](../../lib/diagnostics/frame_watch.dart) · [quiet_view.dart](../../lib/base/quiet_view.dart) · [win32_window.cpp](../../windows/runner/win32_window.cpp) · [forge_io_test.dart](../../test/forge/forge_io_test.dart) · [process_isolate_test.dart](../../test/remote/process_isolate_test.dart) · [frame_watch_test.dart](../../test/diagnostics/frame_watch_test.dart)


- [x] 【已完成】~~启动图标与聊天会话生命周期修复~~ · T-52 · 来源 [C-274](https://github.com/baocode-dev/baocode/commit/21dcdd84571e790c50fc8d0a436da6322880c283)\
  2026-12-26 Windows 本机实现与定向测试（分片 3/4）：C-274 畸形/HTML SVG 与损坏图标缓存自愈（`icon_library.dart`、`site_icon_io.dart`）、IDE 与主窗口 ChatScreen 键隔离及历史加载浮层可靠卸载（`workbench.dart`、`chat_screen.dart`、`chat_session.dart`、`chat_history_view.dart`）、ChatHistoryView 监听器释放保护；`noQuestions`/`disallowedTools` 随启动参数生效（`agent_kernel.dart`、`claude_code_kernel.dart`、`claude_code_transport.dart`、`dart_core_transport_io.dart`）；orchestrator、`plugin_account_picker`、`kernel_host`、remote 插件启动与设计工作室部分按架构不存在/T-35/T-60 跳过。
  测试证据：`chat_screen_regression_test.dart` 2 项 + `project_icon_test.dart` 20 项 = 22 项通过；`kernel_test.dart --plain-name noQuestions` 1 项通过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-52-01 · 本机测试覆盖畸形/HTML SVG 与损坏图标缓存自愈、ChatScreen 会话切换与已释放 ChatSession 监听保护、历史加载浮层卸载及 `noQuestions` 启动约束；真实 Windows 启动/图标 GUI 与实机、插件账户刷新/内核隐藏控制台（T-35）与设计工作室（T-60）未验。证据：[icon_library.dart](../../lib/icons/icon_library.dart) · [chat_screen.dart](../../lib/chat/chat_screen.dart) · [chat_history_view.dart](../../lib/chat/chat_history_view.dart) · [chat_screen_regression_test.dart](../../test/chat/chat_screen_regression_test.dart) · [project_icon_test.dart](../../test/icons/project_icon_test.dart)


- [x] 【已完成】~~工作区面板与标签拖拽~~ · T-53 · 来源 [C-302](https://github.com/baocode-dev/baocode/commit/9a3702a6a40801a4bf23cd9e0320db678c998a0a) · [C-315](https://github.com/baocode-dev/baocode/commit/b3abc3c52c32963aa37fe01ce305c6b556a8e405)\
  2026-12-26 Windows 本机实现与定向测试（分片 3/4）：C-302 分栏面板标签计数含当前会话、切换后活动标签滚动可见、点击未聚焦面板活动标签取得焦点（`workbench.dart`、`pane_tabs.dart`、l10n；vi 跳过）；C-315 标签标题带内横向拖动及拖出边缘拆分、窄窗与多栏适配（`chat_drag.dart`、`chat_grid.dart`、`chat_grid_view.dart`、`workspace.dart`、`pane_tabs.dart`、`workbench.dart`）。
  测试证据：`chat_grid_test.dart` + `chat_split_test.dart` 合计 61 项通过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-53-01 · 本机 widget 测试覆盖分栏标签计数、活动标签滚动可见与焦点获取、标题带内横向拖动及拖出拆分（含窄窗与多栏）；真实 Windows GUI 拖拽交互与视觉未验。证据：[workbench.dart](../../lib/workbench.dart) · [pane_tabs.dart](../../lib/workspace/pane_tabs.dart) · [chat_grid.dart](../../lib/workspace/chat_grid.dart) · [chat_split_test.dart](../../test/chat_split_test.dart) · [chat_grid_test.dart](../../test/chat_grid_test.dart)


- [x] 【已完成】~~用量面板与界面反馈修复~~ · T-54 · 来源 [C-245](https://github.com/baocode-dev/baocode/commit/148335c296cb6494310a59191e7c0508dc1a33f0) · [C-263](https://github.com/baocode-dev/baocode/commit/9d83dd45ecb1b674e8e9c51718b4be978efd2ad7) · [C-264](https://github.com/baocode-dev/baocode/commit/c567137852bf4fa6fa52bb5263d3a3382d1f5669) · [C-268](https://github.com/baocode-dev/baocode/commit/d4525ed245217fac99a45cf7cca4caef54abb398) · [C-298](https://github.com/baocode-dev/baocode/commit/3fcfa762cebd5be099a2c7c9b6c3138c61849732) · [C-319](https://github.com/baocode-dev/baocode/commit/f3f0b8c3b8af90186cba2bec200d69a38dcc7f45)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 3/4）：C-245 上下文增长卡溢出子代理标签折叠（`usage_context.dart`、`usage_filters.dart`）；C-263 刷新按钮旋转反馈覆盖各面板与 `chat_quota_bar`/mcp/updates/git/search/extensions 等（`ide_spinning.dart`、`ide_hover.dart`、`ide_panes.dart` 等）；C-264 后台任务终端预览强制重绘与刷新按钮常显（`terminal_preview.dart`、`terminal_view.dart`、`bao_xterm`）；C-268 安装/卸载/检查更新旋转状态与 general_page 安装动作（`general_page.dart`、`data_dir_service.dart`、`app_settings.dart` 等）；C-298 用量调用列表输出与耗时列间距（`usage_calls.dart`）；C-319 运行耗时统一格式与 Linux UI 字体内核接口（`activity_strip.dart`、`linux_code_fonts.dart`、l10n；Linux CJK 字体回退按任务书不移植）。跳过：C-263 的 `context_usage_panel.dart` `_PlanUsage` 刷新按钮 spinning hunk 与 `mobile_page.dart` `screenHost` 虚拟显示/权限刷新 hunk，因 Nexus 无对应结构，属正当跳过；插件专属页面随 T-35，`linux/runner/my_application.cc` 与 vi 跳过。
  测试证据：`side_panel_test.dart`、`terminal_view_test.dart`、`bao_xterm` 终端测试合计 118 项通过；`elapsed_duration_format_test.dart` + `linux_ui_fallbacks_test.dart` 3 项通过；`chat_quota_bar_test.dart` + `ide_hover_test.dart` 22 项通过；`models_page_test.dart` 67 项通过；`general_install_actions_test.dart`、`bao_bash_test.dart`、`extensions_view_test.dart`、`data_dir_page_test.dart`、`updates_page_test.dart` 合计 51 项通过（`updates_page_test.dart` 单跑 9 项）；`usage_context_tabs_test.dart`、`usage_calls_list_test.dart` 随对应测试通过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-54-01 · 本机测试覆盖上下文增长卡子代理标签折叠、用量列表列间距、运行耗时格式、刷新按钮旋转反馈、后台终端预览刷新及安装/更新状态保持；插件专属页面随 T-35、Linux CJK 字体回退按任务书不移植；明暗主题真实 GUI 截图未验，待实机/人工视觉验收。证据：[usage_filters.dart](../../lib/usage/ui/usage_filters.dart) · [terminal_preview.dart](../../lib/chat/side_panel/terminal_preview.dart) · [ide_hover.dart](../../lib/ide/ide_hover.dart) · [general_page.dart](../../lib/settings/pages/general_page.dart) · [usage_context_tabs_test.dart](../../test/usage/usage_context_tabs_test.dart) · [general_install_actions_test.dart](../../test/settings/general_install_actions_test.dart) · [side_panel_test.dart](../../test/chat/side_panel/side_panel_test.dart)


- [x] 【已完成】~~手机远控连接保活~~ · T-55 · 来源 [C-322](https://github.com/baocode-dev/baocode/commit/f126feb0db2b5d16776906bc453e2aef89bcd362)\
  2026-12-26 Windows 本机实现与定向验证（分片 3/4）：C-322 15 秒保活包与累计十分钟上限、手机后台冻结恢复、直连/中继切换与代际隔离、桌面可达地址告知、多手机/端点关闭隔离（`packages/bao_iroh/rust/src/lib.rs`、`iroh_test.dart`、`bao_link` 的 `connection.dart`/`iroh_link.dart`、`pairing_test.dart`）。2026-12-26 按用户授权直接删除陈旧的本机预置 `packages/bao_iroh/build/prebuilt/x86_64-pc-windows-msvc/bao_iroh.dll`（11-27 旧产物，9,796,096 bytes，SHA-256 `4a854eac656a4e77b417227c664648cb9ef684337352c7177c753bf5fc259b42`），让构建钩子从当前 Rust 源码重新构建并采用新产物 `.dart_tool/hooks_runner/shared/bao_iroh/build/196c15e30a/target/x86_64-pc-windows-msvc/release/bao_iroh.dll`（2026-12-26 重建，9,823,232 bytes，SHA-256 `daab502f04df2060cd2df24873093e711a3c8500d7dc80ac653121f191de91e4`，与旧产物时间、哈希均不同；根测试资产 `build/native_assets/windows/bao_iroh.dll` 为同哈希副本）；该预置目录被 `.gitignore` 忽略，保持删除后状态，不入库。`packages/bao_iroh/hook/build.dart` 注释已按 Nexus 实际情况修正（不再引用不存在的 `bao_iroh.yml`/`mobile.yml`）。未验：真实 Android 真机、手机后台冻结、NAT 30–45 秒无流量与直连/中继切换实网场景。
  测试证据：`cargo test --lib`（packages/bao_iroh/rust）6 项通过（含 `peers_generation_stops_stale_hold_open`）；`packages/bao_link/test/pairing_test.dart` 10 项通过；旧 prebuilt DLL 已按用户授权删除并重建后，在重建 DLL 存在的情况下直接运行 `flutter test --no-pub packages/bao_iroh/test/iroh_test.dart`：16 项通过、2 项跳过（`BAO_IROH_RELAY` 未设置），其中 C-322 keepalive 用例 `one gone silent has the way to it kept open` 通过（未再临时移开 DLL）；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-55-01 · 本机 Rust/Dart 逻辑与夹具覆盖 15 秒保活、累计上限、冻结恢复、直连/中继切换、代际隔离与桌面可达地址；真实 Android 真机冻结、NAT 30–45 秒无流量与实网切换未验，需按真机清单补测并记录网络环境。证据：[lib.rs](../../packages/bao_iroh/rust/src/lib.rs) · [iroh_link.dart](../../packages/bao_link/lib/src/iroh_link.dart) · [iroh_test.dart](../../packages/bao_iroh/test/iroh_test.dart) · [pairing_test.dart](../../packages/bao_link/test/pairing_test.dart)


- [x] 【已完成】~~SSH 主机 Claude Code CLI 更新渠道~~ · T-56 · 来源 [C-286](https://github.com/baocode-dev/baocode/commit/25b73ab83318deb2355733007e5ab51981b03c32)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 3/4 审核修正后）：C-286 服务端按 `.channel`（`stable`/`latest`，默认 Stable）检查更新、只升级不降级、原子写入 `.channel`（临时文件改名，仅明确选择渠道且检查/安装成功后）、用户自装 CLI 保护与软链保留、打开终端不触发更新（`commandDirectory` `checkUpdates: false`）及 `claude/update` RPC（`claude_runtime.dart`、`server_claude.dart`、`remote_client.dart`、`protocol.dart`）；SSH 设置页已连接 CLI 主机行的更新状态/检查/渠道菜单，旧服务端缺少 `claude/update` 时隐藏入口，保留 Nexus 协议版本 13（`ssh_page.dart`、`settings_dropdown.dart`、`ide_menu.dart`、l10n；vi 跳过）。文档 `docs/ssh-remote.md` 已同步渠道功能、无 `claude/update` 旧服务端降级与协议版本 13，并修正终端 PATH 说明（托管版 `bin` 目录置于 PATH 开头，与 `server_pty.dart` 一致）。未验：真实隔离 SSH 主机上的渠道切换、旧服务端兼容、用户自装 CLI/软链保护与终端 CLI 选择一致性；`remote_claude_install_test.dart` 平台门控 mac/linux 本机未运行。
  测试证据：`test/claude_runtime_test.dart` + `test/settings/ssh_page_test.dart` 合计 17 项通过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-56-01 · 本机夹具覆盖 Stable/Always Latest 渠道切换、手动检查更新、只升级不降级、仅成功后原子写入 `.channel`、旧服务端隐藏入口、打开终端不触发更新及 SSH 设置页元数据；真实隔离 SSH 主机（协议 13 下缺少 `claude/update` 的旧服务端与新版服务端）、用户自装 CLI 不被覆盖及软链保留、终端 CLI 选择一致性未验。证据：[claude_runtime.dart](../../packages/bao_remote/lib/src/claude/claude_runtime.dart) · [server_claude.dart](../../packages/bao_remote/lib/src/server/server_claude.dart) · [ssh_page.dart](../../lib/settings/pages/ssh_page.dart) · [ssh-remote.md](../../docs/ssh-remote.md) · [claude_runtime_test.dart](../../test/claude_runtime_test.dart) · [ssh_page_test.dart](../../test/settings/ssh_page_test.dart)


- [x] 【已完成】~~Codex 推理模式与额度兼容~~ · T-57 · 来源 [C-124](https://github.com/baocode-dev/baocode/commit/e5a17e7d6356053152d61d917220ea0b64de7dca) · [C-131](https://github.com/baocode-dev/baocode/commit/1f9d943a11464d213c6e89df2708fe4d4eb189c1) · [C-318](https://github.com/baocode-dev/baocode/commit/c0ecf8c7369b0049dd75e0d9dc2849b93883aec7)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 3/4）：C-124/C-131 Codex 推理 effort（Persistent、Ultra 等）映射与模型目录支持、不发送自定义持久指令（`codex_api.dart`、`model_proxy.dart`）；C-318 五小时额度用尽后额外点数开关、本地选号、服务端拒绝与 429 冷却（`codex_accounts_io.dart`、`codex_usage.dart`、`model_provider.dart`、`models_page.dart`、l10n）、单步工作折叠（`step_folds.dart`）。
  测试证据：`test/chat/step_folds_test.dart` + `test/models/codex_test.dart` 合计 107 项通过（`models_page_test.dart` 67 项通过）；`flutter analyze --no-pub --fatal-infos` 无问题。
  2026-12-26 基线测试适配：C-318 单步 thinking-only 折叠进 work fold 后，`test/composer_test.dart`「stopping mid-thought settles it」按预期行为改为验证停止后出现 `WorkFoldLine`（`stopped: true`），展开后 `ThinkingSection.seconds` 已定且无 `ShimmerText`；依据上游 `step_folds_test` 的 `[_prompt(), _thought, _answer] → 'work 1-2'` 预期，不修改产品逻辑。适配后 `composer_test.dart` 全量 59 项通过。
  【部分验证】V-57-01 · 本地 Codex 与 ChatGPT 协议夹具覆盖 Persistent/Ultra effort 请求映射且不发送自定义持久指令、五小时额度用尽后的额外点数开关本地选号/服务端拒绝/429 冷却、单步工作折叠与模型设置页；未接真实 Codex 上游/真实订阅账号验证。证据：[codex_api.dart](../../lib/models/codex/codex_api.dart) · [codex_accounts_io.dart](../../lib/models/codex/codex_accounts_io.dart) · [step_folds.dart](../../lib/chat/step_folds.dart) · [codex_test.dart](../../test/models/codex_test.dart) · [step_folds_test.dart](../../test/chat/step_folds_test.dart)


- [x] 【已完成】~~SSH 密码处理与远端终端链接~~ · T-58 · 来源 [C-309](https://github.com/baocode-dev/baocode/commit/700d0e87d580843ae074d1789bf90135a283131f) · [C-294](https://github.com/baocode-dev/baocode/commit/0bf67515f98c55bb617eeef4da1deabd329c64ab)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 3/4）：C-309 多窗口关闭与 SSH 认证过程中密码处理器保持可用（`ssh_passwords.dart`、`workbench.dart`）；C-294 终端文件链接按目标主机规则解析（WSL/POSIX 远端与本机 Windows 路径、相对路径与打开失败提示，`terminal_link_resolver.dart`、`terminal_links.dart`、`links.dart`、`terminal_instance.dart`、`terminal_panel.dart`、`terminal_preview.dart`、`remote_services.dart`、`terminal_deck.dart`）。未验：真实 WSL/POSIX 远程主机实机打开终端链接与多窗口关闭场景的实机交互。
  测试证据：`ssh_passwords_test.dart`、`browser_steps_test.dart`（与 T-47 批次合计 131 项通过）；`terminal_instance_test.dart`、`terminal_view_test.dart`、`remote_project_test.dart` 随对应定向批次通过；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-58-01 · 本机夹具覆盖多窗口关闭与 SSH 认证过程中密码处理器可用、终端文件链接按目标主机规则解析、相对路径与打开失败提示；真实 WSL/POSIX 远端主机与真实 Windows 路径交互未验。证据：[ssh_passwords.dart](../../lib/remote/ssh_passwords.dart) · [terminal_link_resolver.dart](../../lib/ide/terminal/links/terminal_link_resolver.dart) · [ssh_passwords_test.dart](../../test/remote/ssh_passwords_test.dart) · [browser_steps_test.dart](../../test/browser/browser_steps_test.dart) · [terminal_instance_test.dart](../../test/ide/terminal/terminal_instance_test.dart)

### 第 5 批 · 产品体验适配

- [x] 【已完成】~~下载页标题锚点~~ · T-22 · 来源 [C-011](https://github.com/baocode-dev/baocode/commit/f942b18deb26f4fde2c76bdfa04ea06e92e8332e)\
  2026-12-26 Windows 本机实现与站点构建验证（分片 4/4 审核修正后）：C-011 为双语下载页标题加锚点链接与深链导航（`site/style.css`、`site/download.html`、`site/zh/download.html`），保留 Nexus 官网既有文案与样式。
  测试证据：`node site/_source/build.mjs` 与 `node site/_source/build.mjs --base-path=/Nexus` 均构建通过；`check_t22.mjs` 对 `site` 输出 OK 2 pages（4 个 h2 锚点 id/href 匹配、双语 lang nav 与 base 前缀人工复核；base 模式脚本断言写死无前缀 href 故报 FAIL 2，实际产物链接为 `/Nexus/download/` 与 `/Nexus/zh/download/`）。
  【已验证】V-22-01 · 双语下载页标题锚点、深链和下载页导航已在默认 base 与 `/Nexus` base 两种本地构建产物核对；未做真实浏览器视觉验收。证据：[style.css](../../site/style.css) · [download.html](../../site/download.html) · [zh/download.html](../../site/zh/download.html)

- [x] 【已完成】~~Plan 进度条与会话折叠~~ · T-23 · 来源 [C-018](https://github.com/baocode-dev/baocode/commit/01e914dd8831245e46d9faabc561fbf6ac01b882) · [C-019](https://github.com/baocode-dev/baocode/commit/f8bd18001bec23bb73a05a232b0f472fa0e9fff0) · [C-022](https://github.com/baocode-dev/baocode/commit/9629bdfbd39ae14db461b9b808e5d110babdef37)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 4/4 审核修正后）：C-018/C-019/C-022 与 C-020 视觉部分落地：TodoDock/TodoPanel、状态图标、工具行、会话折叠、编码往返与 l10n，以及面板几何统一（`todo_board.dart`、`todo_panel.dart`、`todo_step_icons.dart`、`tool_call_row.dart`、`chat_item_view.dart`、`step_folds.dart`、`chat_history_view.dart`、`chat_screen.dart`、`link/chat_codec.dart`、`panels/panel_card.dart`、`activity_strip.dart`、`goal_panel.dart`、`health_banner.dart`、`interaction_panel.dart`、`limit_reset_panel.dart`、`queue_panel.dart`、`reset_credits_hint.dart`、`bao_bash_view.dart`、`remote_status.dart`、l10n）；C-022 `remote_agy_card.dart` 因 Nexus 无此文件跳过；删除 `test/chat/todo_step_shot_test.dart`（TodoStepCard 已不存在，由 `todo_step_icons_test.dart` 与 `steps_test` 等价覆盖承接）。
  测试证据：`todo_board_test.dart`、`todo_panel_test.dart`、`todo_step_icons_test.dart` 等 T-23 定向批通过（含于本轮非 Stash 定向批 181 项，复审记录 98 项）；`SHOTS=... flutter test --no-pub test/chat/dock_panels_shot_test.dart` 6 项通过（画布高 1020→1080 消除右列底部 10px RenderFlex 溢出，重出 `dock-panels-dark.png` 与 `dock-panels-more-dark.png`，目检无黄黑溢出条）；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-23-01 · 本地 widget 测试与 offscreen showcase 覆盖进行中/失败/跳过和会话折叠样式、窄窗、切换会话与键盘可达性（Enter/Space）；真实 Windows GUI 交互与视觉未验。证据：[todo_board.dart](../../lib/chat/todo_board.dart) · [todo_panel.dart](../../lib/chat/panels/todo_panel.dart) · [todo_step_icons_test.dart](../../test/chat/todo_step_icons_test.dart) · [dock_panels_shot_test.dart](../../test/chat/dock_panels_shot_test.dart)

- [x] 【已完成】~~自动主题及独立工作台外观~~ · T-24 · 来源 [C-032](https://github.com/baocode-dev/baocode/commit/5685fa1a431c7d5eac0a454fdc3fe8ff6ec178d3) · [C-068](https://github.com/baocode-dev/baocode/commit/90b657cf6fae4d629cc22e6b724394879f502161) · [C-121](https://github.com/baocode-dev/baocode/commit/156e4baf9fd6ab48119b5c4c27a543d2d46e0d34)（内容宽度部分）\
  2026-12-26 Windows 本机实现与定向验证（分片 4/4 审核修正后）：C-032/C-068 落地自动主题与独立工作台外观（`main.dart`、`user_settings.dart`、`workbench_theme.dart`、`appearance_page.dart`、`workspace.dart`、`ide_modal.dart`、`thickness_border.dart`、`workspace_page_header.dart` 及工作台/对话框/标题栏/终端/SSH 表单等适配；C-068 的 optical 依赖替换为 Nexus 纯 Material/Container 样式）；C-121 内容宽度部分落地，保留 `ChatWidth` 统一内容宽度与 Nexus 品牌。审核修复：恢复 `AgentSidePanelArea.defaultRailTop` 的平台补偿（`lib/chat/side_panel/side_panel_view.dart`），解决 macOS 变体 30px rail 回归。
  测试证据：`side_panel_test.dart` 全量 80 项通过（含 macOS/Windows 两变体）；T-24 定向批（`appearance_auto_theme_test.dart`、`auto_color_theme_test.dart`、`color_theme_picker_test.dart`、`ide_modal_test.dart` 等含于非 Stash 定向批 181 项）通过；V-24/V-26 截图矩阵由 `.tmp/executor-7-batches-5/harness/run_visual_matrix.sh` 生成（V-24 4 张，含明暗主题、窄窗 520、宽窗 1400 的限制宽度与全宽聊天）；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-24-01 · 保留 `ChatWidth` 限制宽度与全宽模式，自动明暗切换由 `auto_color_theme_test.dart`/`appearance_auto_theme_test.dart` 覆盖；offscreen 矩阵覆盖明暗、窄窗、限制/全宽聊天（`.tmp/executor-7-batches-5/shots/v24-chat-*.png`）；插件模块缺席场景按 Nexus 现状未引入插件系统且未做插件加载实机验收，真实 Windows GUI 自动切换与视觉待实机复核。证据：[main.dart](../../lib/main.dart) · [workbench_theme.dart](../../lib/theme/workbench_theme.dart) · [side_panel_view.dart](../../lib/chat/side_panel/side_panel_view.dart) · [auto_color_theme_test.dart](../../test/theme/auto_color_theme_test.dart)

- [x] 【已完成】~~编辑器菜单、消息折行与图片复制~~ · T-25 · 来源 [C-054](https://github.com/baocode-dev/baocode/commit/022aa088bf940832278613b6274bface42e76f02) · [C-076](https://github.com/baocode-dev/baocode/commit/002843b16cec2530cbc02d14bb4bab4ba4ce57bb) · [C-086](https://github.com/baocode-dev/baocode/commit/e6420f8e02690f0f1eea06d2bde321b88a9fda76) · [C-125](https://github.com/baocode-dev/baocode/commit/7c7e5cbf5060f2084da4101663fd04e5860286bc) · [C-203](https://github.com/baocode-dev/baocode/commit/88465e5d914093a179cf6ab3302c52dc71f13b91)\
  2026-12-26 Windows 本机实现与定向验证（分片 4/4）：C-054/C-076/C-086/C-125/C-203 落地：编码菜单移入右键并保持可达、折行全局设置持久化与滚动锚点、长回复复制为图片清晰度/预算、独立 TurnFooter 按钮与成功失败提示（`file_preview.dart`、`widgets/reply_image.dart`、`copy_button.dart`、`turn_footer.dart`、`chat_word_wrap.dart`、`chat_history_view.dart`、`chat_column.dart`、`markdown_view.dart`、`code_citation.dart`、`mermaid_code_block.dart`、`ide_hover.dart`、`appearance_page.dart`、l10n、`assets/icons/lucide-image.svg`）。
  测试证据：T-25 定向批 `reply_image_test.dart`、`chat_word_wrap_test.dart`、`editor_word_wrap_test.dart` 及历史/折叠/搜索相关文件通过（含于非 Stash 定向批 181 项，复审记录 74 项）；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-25-01 · 本机测试覆盖编码菜单可达、折行全局持久化与滚动锚点、长回复复制为图片清晰度/预算及 TurnFooter 成功失败提示；真实 Windows 剪贴板与长回复图片质量/GUI 视觉未验。证据：[file_preview.dart](../../lib/chat/side_panel/file_preview.dart) · [reply_image.dart](../../lib/chat/widgets/reply_image.dart) · [chat_word_wrap.dart](../../lib/chat/chat_word_wrap.dart) · [reply_image_test.dart](../../test/chat/reply_image_test.dart)

- [x] 【已完成】~~Stash 与 Customize／Skills 布局~~ · T-26 · 来源 [C-071](https://github.com/baocode-dev/baocode/commit/286752c599e86ba9fa28040fc48e6d3fb34cfdc1) · [C-084](https://github.com/baocode-dev/baocode/commit/8784ed654c97cc747cf82faa7c52162b200437c2) · [C-089](https://github.com/baocode-dev/baocode/commit/3dc1f9733dec0f789370ff98f3dbc3bc742637de) · [C-093](https://github.com/baocode-dev/baocode/commit/02894d8217bfbb548de1ace2f07828da5698e9cf) · [C-109](https://github.com/baocode-dev/baocode/commit/f6aee2478bddbb3b820a47a8bc4d801d6a0263a5) · [C-118](https://github.com/baocode-dev/baocode/commit/fc936dc0b50c1d92636c5f0d41a1c8b18f525a21) · [C-119](https://github.com/baocode-dev/baocode/commit/45ff0117f82a717da6565851e9688d1321737ecd) · [C-121](https://github.com/baocode-dev/baocode/commit/156e4baf9fd6ab48119b5c4c27a543d2d46e0d34)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 4/4 审核修正后）：C-071/C-089/C-093/C-109/C-118/C-119/C-121 按 C-118 及后续修复最终形态落地独立于插件的 Stash 与 Skills：Stash 居中分组列表、Skills 卡片网格与独立详情页/返回导航、统一内容宽度、搜索框聚焦/输入/清空尺寸稳定、筛选/批量选择/IME 防抖，保留浮动 Stash 快速打开/快捷键/附件/搜索与 Nexus 远端缓存（`customize_view.dart`、`browse_widgets.dart`、`settings_widgets.dart`、`stash/*`、`pane_widths.dart`、`workspace_page_header.dart`、相关图标）；C-084 的 `SearchQueryDebouncer` 搜索防抖落地，本轮补移植其 `scrollSection` 侧栏项目分区限高内滚与 `SmoothScrollController` 滚轮链到 `lib/sidebar/sidebar.dart`（`_maxProjectSectionHeight`/`_buildScrollSection`/`_sectionScrolls`），并在 `test/sidebar_test.dart` 补 3 个用例（分区限高滚动、单项目不限高、分区内选择重排）；审核补回 `lib/stash/stash_view.dart` `_BatchAction` 的 `Semantics(button:true,label)`；插件专属页面随 T-35。
  测试证据：`customize_view_test.dart`、`stash_view_test.dart`、`stash_flow_test.dart`、`stash_forge_test.dart`、`stash_editor_test.dart`、`stash_forge_view_test.dart` 合计 99 项通过；`sidebar_test.dart` 全量 82 项通过（含新增 3 项）；V-26 截图矩阵 9 张（Stash 明暗/窄窗/全宽 4 张 + Skills 网格/详情 5 张）由 `.tmp/executor-7-batches-5/harness/run_visual_matrix.sh` 生成并经目检；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-26-01 · 本机测试与截图矩阵覆盖 Stash 居中分组列表、Skills 卡片网格与独立详情/返回、搜索框尺寸稳定、筛选/批量/键盘/窄窗/全宽/明暗主题（`.tmp/executor-7-batches-5/shots/v26-*.png`）；插件专属页面依赖 T-35 暂缓，真实 Windows GUI/IME 交互待实机复核。证据：[customize_view.dart](../../lib/customize/customize_view.dart) · [browse_widgets.dart](../../lib/customize/browse_widgets.dart) · [stash_view.dart](../../lib/stash/stash_view.dart) · [sidebar.dart](../../lib/sidebar/sidebar.dart) · [customize_view_test.dart](../../test/customize/customize_view_test.dart) · [stash_view_test.dart](../../test/stash/stash_view_test.dart)

- [x] 【已完成】~~手机润色和 ACP 配额~~ · T-27 · 来源 [C-074](https://github.com/baocode-dev/baocode/commit/81a874a0e39f6c828e104b56044d1e30e0f77c0c) · [C-078](https://github.com/baocode-dev/baocode/commit/0dddf5770788f970d6298cccc5cc4fb358dec08f)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 4/4）：C-074/C-078 落地手机润色与 ACP 配额显示：`packages/bao_link/lib/protocol.dart` 的 `polishPrompt`/`cancelPolishPrompt`、`lib/link/workspace_bridge.dart` 处理器与取消清理、`lib/link/link_quota.dart` ACP 分支、`packages/bao_remote/acp/agy_quota.dart`、`lib/kernel/antigravity/agy_runtime*.dart`、`lib/models/antigravity/agy_quota_windows.dart`、`lib/workspace/chat_quota_bar.dart`（保留 Nexus 刷新扩展）；`maskEmail` 脱敏与旧客户端 `unknown` 降级路径保留。
  测试证据：T-27 定向批 `link_quota_test.dart`、`chat_quota_bar_test.dart`（含于非 Stash 定向批 181 项）及 `workspace_bridge_test.dart`、`packages/bao_link/test/link_test.dart`、`agy_mapping_test.dart` 合计 75 项通过（另分片 4/4 原定向记录 109 项通过/1 项跳过）；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-27-01 · 本机夹具覆盖手机润色请求/取消、旧客户端降级、桌面与手机 ACP 配额显示及 `maskEmail` 脱敏；真实兼容手机配对与 T-14 C-107 静默轮询联验未验（无设备）。证据：[protocol.dart](../../packages/bao_link/lib/protocol.dart) · [workspace_bridge.dart](../../lib/link/workspace_bridge.dart) · [link_quota.dart](../../lib/link/link_quota.dart) · [chat_quota_bar.dart](../../lib/workspace/chat_quota_bar.dart) · [link_quota_test.dart](../../test/link/link_quota_test.dart)

- [x] 【已完成】~~模型选择器交互改版~~ · T-40 · 来源 [C-108](https://github.com/baocode-dev/baocode/commit/985e2c52e2d7043d2fd8e294513408777d879942) · [C-114](https://github.com/baocode-dev/baocode/commit/cf86d9017bfe737b883248f1b6d73e539bb2a59d) · [C-116](https://github.com/baocode-dev/baocode/commit/2b08ea565f40580cc182d60dc98c8bf696487e0d) · [C-121](https://github.com/baocode-dev/baocode/commit/156e4baf9fd6ab48119b5c4c27a543d2d46e0d34)（选择器样式部分） · [C-127](https://github.com/baocode-dev/baocode/commit/98176c4b6838c267089b15269e654a07d075d881) · [C-212](https://github.com/baocode-dev/baocode/commit/735c44307144c9a44ee65866bbc43bbd53c334e0) · [C-311](https://github.com/baocode-dev/baocode/commit/b380c3b09ed0390f02627251c57663771e43f0a9)\
  2026-12-26 Windows 本机实现与定向验证（分片 4/4）：C-108/C-114/C-116/C-121 选择器样式/C-127/C-212/C-311 落地：固定高度、分类点击切换不切换当前模型、顶部搜索、模型图标与标签样式、同名供应商辨识、Nexus 内核切换与设置入口、轨道拖拽排序持久化、切换对话关闭浮层（`composer_picker.dart`、`session_model_picker.dart`、`composer.dart`、`floating_layer.dart`、`main.dart`、`model_brand.dart`、`model_icons.dart`、`brand_logos.dart`、`assets/provider_logos/claude.svg`）；仅跳过 C-108 的插件 `_pluginModelIcon`、C-114 插件名前缀、C-311 `plugin_account_picker` 与插件专属用例（Nexus 无通用插件管理器）。
  测试证据：`model_picker_test.dart`、`session_model_picker_test.dart`、`model_brand_test.dart`、`floating_test.dart`、`remote_model_selection_test.dart` 等 T-40 定向批通过（含于非 Stash 定向批 181 项；复审记录 67+10 项在列）；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-40-01 · 本机测试覆盖单/多分类、空目录、异步加载、搜索、同名模型供应商辨识、键盘与 SSH 选模、拖拽排序持久化、Antigravity 账户图标与切换对话关闭浮层；插件专属选择器随 T-35 跳过，真实 SSH 选模、真实 Windows GUI 与模型选择器截图未逐项产出/未验。证据：[composer_picker.dart](../../lib/chat/composer/composer_picker.dart) · [session_model_picker.dart](../../lib/chat/composer/session_model_picker.dart) · [model_picker_test.dart](../../test/chat/model_picker_test.dart) · [session_model_picker_test.dart](../../test/chat/session_model_picker_test.dart)

- [x] 【已完成】~~侧栏树形导航与优先弹层~~ · T-59 · 来源 [C-250](https://github.com/baocode-dev/baocode/commit/4c8ed3d8ce2556a456e21a0677883e8ea3cc04ce) · [C-252](https://github.com/baocode-dev/baocode/commit/392a8b9958d9198d6d51732cfaf57c2179600412) · [C-258](https://github.com/baocode-dev/baocode/commit/d391d2c1466744c36b15cb6dc46cd9fafe7c8634) · [C-261](https://github.com/baocode-dev/baocode/commit/3f7c33581112f97f06d531400b5d9672179f71c3) · [C-266](https://github.com/baocode-dev/baocode/commit/99e8914622394be2d1c834faad517d38fdec4c53) · [C-267](https://github.com/baocode-dev/baocode/commit/8bb46f01a87a10bbe1954baa9db69d3807d395ab) · [C-271](https://github.com/baocode-dev/baocode/commit/7ce25caae09d1ddff289d04151494b062d847df1) · [C-303](https://github.com/baocode-dev/baocode/commit/ee98fce87e9bb31ff0bfd5c386cad577d76ddd8e) · [C-305](https://github.com/baocode-dev/baocode/commit/16266c52696a925c2823f9ffc412946529f37c1a)\
  2026-12-26 Windows 本机实现与定向/夹具验证（分片 4/4 审核修正后）：C-250/C-252/C-258/C-261/C-266/C-267/C-271/C-303/C-305 落地：优先弹层搜索自动聚焦、排他项目筛选、悬停滚动最近用户消息摘要、线程树连接线、本地文件夹树/未分组与单文件夹归类/状态聚合、底部设置与更新按钮布局圆角、上下文菜单打开时保持选中（`hover_scroll_text.dart`、`undo_toast.dart`、`sidebar.dart`、`sidebar_attention.dart`、`sidebar_menu.dart`、`ide_list.dart`、`feature_tips_view.dart`、`workspace.dart`、`agent_kernel.dart`、`claude_storage_io.dart`、`packages/bao_remote/lib/src/claude/claude_sessions.dart`、l10n）；C-303 的 4 个滑动选中层用例不移植：Nexus 基线无 `paintSelection`/`SlidingSelection` 设施，相关 hunks 与测试跳过（其余文件夹树/折叠/聚合已实现）；侧栏项目分区限高内滚（C-084）见 T-26 记录；审核修正删除 `lib/workbench.dart` 重复注释。
  测试证据：T-59 定向批 `hover_scroll_text_test.dart`、`sidebar_attention_test.dart`、`sidebar_update_button_test.dart`、`claude_sessions_test.dart`、`settings_entry_test.dart`、`workspace_test.dart`、`project_workspace_test.dart` 合计 94 项通过、1 项跳过（POSIX 权限用例），加 `sidebar_test.dart` 82 项通过，共 176 项通过、1 项跳过；截图 harness 留存 `.tmp/executor-7-batches-5/harness/run_t59_shots.sh`（测试源 `t59_shots_test.dart`，经临时 test 副本运行以加载 mock 内核并自动清理），生成并目检 `t59-sidebar-folder-light/dark.png`、`t59-priority-light/dark.png`、`t59-narrow-drawer-light/dark.png` 共 6 张（载入 SimHei 后中文可读，窄窗 700 抽屉已补图）；`flutter analyze --no-pub --fatal-infos` 无问题。
  【部分验证】V-59-01 · 本机测试与 6 张截图覆盖优先弹层搜索自动聚焦、排他项目筛选、摘要悬停滚动、线程树连接线、文件夹树/归类/状态聚合、底部布局与圆角、上下文菜单保持选中及窄窗抽屉/长标题/明暗主题；4 个滑动选中层用例因基线无 `paintSelection`/`SlidingSelection` 设施未移植，真实 Windows GUI 交互与真实玻璃效果（Nexus 无 optical）未验。证据：[sidebar.dart](../../lib/sidebar/sidebar.dart) · [sidebar_attention.dart](../../lib/sidebar/sidebar_attention.dart) · [sidebar_test.dart](../../test/sidebar_test.dart) · [sidebar_attention_test.dart](../../test/sidebar_attention_test.dart)

### 第 6 批 · 暂缓与独立试点

- [ ] 【暂缓】临时目录 Markdown 图片方案 · T-28 · 来源 [C-012](https://github.com/baocode-dev/baocode/commit/844f47cc86dc64a80bce014da089adad1e2fa960)\
  【待验证】V-28-01 · 明确授权目录、消息归属、生命周期和文件访问边界后恢复，验证失效引用、会话隔离与路径拒绝。

- [ ] 【暂缓】主题扩展和 Obsidian Indigo 方案 · T-29 · 来源 [C-033](https://github.com/baocode-dev/baocode/commit/db96c886c8b3aa85673faa2c05170d0ba00a891d) · [C-034](https://github.com/baocode-dev/baocode/commit/e91246da9f3cacb5f1cf136ea440c7b7edffacc6) · [C-035](https://github.com/baocode-dev/baocode/commit/3de41595985d2d044ee2a5b638b5aa0666f6a78f) · [C-088](https://github.com/baocode-dev/baocode/commit/a224c749ece2e443559dc9583c8fa8587088bf73)；本次新增 [C-185](https://github.com/baocode-dev/baocode/commit/31ad3e0663b2893e02e3ad3370db457211532ced) 至 [C-190](https://github.com/baocode-dev/baocode/commit/8022ff553194fc0b42683d310fe82ec6e91a982f)、[C-192](https://github.com/baocode-dev/baocode/commit/ff8d3a7eea0497f0a42b0668450a9d6f566243ed) 至 [C-197](https://github.com/baocode-dev/baocode/commit/d9075e9d0063af1e569d1b686a91e4d48a8d2d43)、[C-205](https://github.com/baocode-dev/baocode/commit/d9ed5cbf76d50af48b94e2050b99a682481ae731) 共 13 条 Obsidian Indigo Beta 与光学性能提交，逐条见[逐提交台账](#逐提交台账)\
  【待验证】V-29-01 · 等待主题范围确认，评估主题扩展和三个表面效果的维护成本，再用实际截图与空闲性能数据决定。C-185 至 C-190、C-192 至 C-197、C-205 为 Obsidian Indigo Beta 打磨、着色器缓存与 GPU 回收改动，均在 C-209 合并，恢复条件不变。

- [ ] 【暂缓】虚拟屏禁用持久化 · T-30 · 来源 [C-060](https://github.com/baocode-dev/baocode/commit/3fe7d8c7c49a71b114526edb36547992c07cc5a6)\
  【待验证】V-30-01 · 等具备隔离 Windows 实机、获准驱动和重启验收条件后恢复，验证重启前后设备状态。

- [ ] 【暂缓】Codex 离线兜底版本 · T-31 · 来源 [C-064](https://github.com/baocode-dev/baocode/commit/83f2bbd9f848a9938561ba053e5183583e57451d)\
  【待验证】V-31-01 · 按实际离线需求复核版本回退，分别验证在线推荐源及离线兜底。

- [ ] 【暂缓】Windows CI 下载 Flutter 方式 · T-32 · 来源 [C-070](https://github.com/baocode-dev/baocode/commit/b605da367d6afb6da071bfd2333988e9f0535af5)\
  【待验证】V-32-01 · 在现有 CI 有稳定复现或明确维护需求时恢复，按项目 CI 授权单独评估。

- [ ] 【暂缓】越南语客户端 · T-33 · 来源 [C-082](https://github.com/baocode-dev/baocode/commit/b8b3316fb2f90802d8e0789bb4a42eb0d4a9bc50)\
  【待验证】V-33-01 · 在产品确认支持语言以及具备文案和界面验收资源后恢复。

- [ ] 【暂缓】内置代理最大输出调整 · T-34 · 来源 [C-085](https://github.com/baocode-dev/baocode/commit/308369d8863219b5e6cb4f857cf7916844138a7b) · [C-282](https://github.com/baocode-dev/baocode/commit/c2faeea71e1759504515306096680a3666a63253)\
  【待验证】V-34-01 · 掌握供应商限制、截断行为、用量与成本影响后恢复，按模型覆盖成功和异常分支。C-282 为自定义推理模型辅助 quickQuery 的最低 max_tokens 上调，纳入同一输出参数评估。

- [ ] 【暂缓】多内核插件试点 · T-35 · 来源 [C-104](https://github.com/baocode-dev/baocode/commit/01ede636d8de49405725a36ff6f7caf2ca2ba445) · [C-110](https://github.com/baocode-dev/baocode/commit/6fa873b67bcc2ad9c13fa1c618ca0917041fa6a6) · [C-111](https://github.com/baocode-dev/baocode/commit/5def965b94f80783daaf66947abf0a57e74e5f3d)（SSH 插件架构部分） · [C-117](https://github.com/baocode-dev/baocode/commit/c4dfb79a08362e91ed629e669d09c00a27f5d295) · [C-120](https://github.com/baocode-dev/baocode/commit/44f1c83ff3e8888ce1c7ec0e7247cb0df3aac83d)；本次新增 39 条插件宿主与官方插件改动，均以暂缓为主要处置，逐条链接见[逐提交台账](#逐提交台账)\
  【待验证】V-35-01 · 先明确 Windows 分发、依赖来源、插件权限、独立配置和旧会话迁移，限定 Codex 与 Antigravity ACP 两条试点。随经确认的试点范围适配 C-108、C-109、C-114 至 C-116、C-118、C-119、C-121 中的插件专属 UI 与缓存，验收安装、升级、回退、恢复及现有内核兼容。2026-12-25 增量新增 C-126 至 C-321 间登记的 39 条插件提交，按最终插件形态核对；自动轮次看门狗相关改动已由 C-277 撤回。\
  【待验证】V-35-02 · 核对插件 MCP、Skills、Rules 和用量的统一桥接，验证工具禁用、权限拒绝、配置归属、脱敏、动态更新及缓存／推理 Token 和取消状态。与 T-14 核对现有 ACP 事件契约可独立支持的统计行为，不为此提前引入通用插件架构。\
  【待验证】V-35-03 · C-111 将 SSH 项目的非 Claude Code 插件移至客户端本机，通过内部 Remote MCP 访问远端。当前保持 Nexus SSH 内核、凭据、配置和操作归属在目标主机；恢复前须单独确认架构方向，再核对远端文件、命令、权限审批、取消、断线、路径和会话隔离。Windows 路径权限修复独立由 T-36 施工。\
  【待验证】V-35-04 · 签名仓库须先确认 Nexus 自有可信分发源、信任根与更新策略，禁止直接接入 BaoCode 的下载源、发布公钥和 CI。试点优先固定版本包，自动热更新继续暂缓；恢复时验收 Ed25519 签名、SHA-256、包大小、版本兼容、索引防降级、安装前握手及活动会话保护，覆盖损坏／不可信包拒绝和已知可用版本的受控恢复。签名通过后仍需独立验收插件运行权限。\
  【待验证】V-35-05 · 核对禁用、卸载、升级、重载时的活动会话停止通知、进行中请求的失败反馈、远端工具取消及会话恢复，避免永久等待或重复执行。

- [ ] 【暂缓】跨 Agent 编排模式与 Swarm 协作 · T-60 · 来源 [C-219](https://github.com/baocode-dev/baocode/commit/404b85bbcf3b3c2dcbcf5095c655d02b0e41f345) · [C-230](https://github.com/baocode-dev/baocode/commit/7d9eae3c6f3c303c1ddf9eaec910f5a300509f10) · [C-234](https://github.com/baocode-dev/baocode/commit/4cc19ebfab869ec51fedaa4a52473aa0e149bc4c) · [C-236](https://github.com/baocode-dev/baocode/commit/593673e469b7c71da42da841ff1bd91acd7fadcd) · [C-237](https://github.com/baocode-dev/baocode/commit/69830c0daa9da1c248d43ddc379da46439f8dd99) · [C-238](https://github.com/baocode-dev/baocode/commit/2a066af34a89f1303fa22d849694f4eabb8239e8) · [C-239](https://github.com/baocode-dev/baocode/commit/0f5de20ce8bd9b7b763796804dcc1c75b28884de) · [C-242](https://github.com/baocode-dev/baocode/commit/75338fc22698649b46a86de1fa98114890133994) · [C-244](https://github.com/baocode-dev/baocode/commit/25f86c980ca5b5dc61c5cf6c950e994767b3f83f) · [C-247](https://github.com/baocode-dev/baocode/commit/157708a06f594d295a651a628903eb73aee13ead) · [C-249](https://github.com/baocode-dev/baocode/commit/868b6c6f05fdbdc43fe9bb11f196278d81b1deeb) · [C-251](https://github.com/baocode-dev/baocode/commit/4ca93d1b7d0daa3b3dbb636d87fdb99d95a405b3) · [C-253](https://github.com/baocode-dev/baocode/commit/46e0f8aec92ec62ba2ffb6257d0b53afcfee69a3) · [C-254](https://github.com/baocode-dev/baocode/commit/b13415e81dd026fc31ce5998f31a2b6ed81b25fa) · [C-255](https://github.com/baocode-dev/baocode/commit/eed07434d8c8e1bad7e87a8e73c871bbaa41ada4) · [C-256](https://github.com/baocode-dev/baocode/commit/9a6486ce2244a2c59453a62a0ed31d5d71bde95d) · [C-257](https://github.com/baocode-dev/baocode/commit/013840c8107ecd4120999ffabe27f50ee3b995b3) · [C-262](https://github.com/baocode-dev/baocode/commit/7727936b5c3c9761c4710cb78222d82e6b1b7d1e) · [C-265](https://github.com/baocode-dev/baocode/commit/f6c3c64a3396cb225befbd54eb6f0d389dbf1244) · [C-279](https://github.com/baocode-dev/baocode/commit/6c2d75b41aa78b5963dadb9e5223ce933f23619e) · [C-281](https://github.com/baocode-dev/baocode/commit/ce750c3f3394da36940db37c7a90cb5ba2a46c19) · [C-283](https://github.com/baocode-dev/baocode/commit/52e900322140598be7c33227ad565cf4c987b604)\
  【待验证】V-60-01 · 恢复前须先确认产品是否需要跨 Agent 协作与对话内 Swarm 模式、协调者与成员权限边界以及是否采用上游 v3 事件溯源板（待确认）。恢复后仅按 v3 最终形态核对会话工具、内核隔离、模式编辑与画布、分派与停止、消息折叠和归档回放；上游 v1 于 2026-12-24 引入，v2 与 v3 于 2026-12-25 先后重建，v2 已被 v3 取代，不逐版移植。插件沙箱与内核相关部分随 T-35 评估。

## 逐提交台账

按 Compare 顺序逐条记录原始提交标题、处置理由和任务去向。

### 001–023 · 至 BaoCode v2.0.13

- [ ] 【不移植】[C-001](https://github.com/baocode-dev/baocode/commit/971dfa2cc9511ac5fa8321e1531727737564a5c0) · fix(antigravity): sync user ~/.gemini OAuth file token for SSH sessions\
  SSH ACP 沿用服务端隔离状态和显式授权。排除宿主 OAuth 凭据复制。

- [ ] 【待开始】[C-002](https://github.com/baocode-dev/baocode/commit/fadf769a85001694e7881cd286687afe76dac55b) · feat(antigravity): show masked account-switch divider with logo on SSH switch\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-14](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-003](https://github.com/baocode-dev/baocode/commit/e9d5e4bd06604d5a47bb7222f88c3fafc71fb95c) · fix(antigravity): tighten SSH token sync lifecycle and format PR #1489\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-14](#第-4-批--后续功能与可靠性)

- [ ] 【归并】[C-004](https://github.com/baocode-dev/baocode/commit/33e8e7f3273a0b429af157f46def2fdc2f74c6be) · Merge pull request #1489 from bestK/fix/remote-agy-ssh-token-sync\
  合并条目，授权复制范围随 C-001 的处置，生命周期可用部分见 C-003。 对照 [C-001](https://github.com/baocode-dev/baocode/commit/971dfa2cc9511ac5fa8321e1531727737564a5c0) · [C-003](https://github.com/baocode-dev/baocode/commit/e9d5e4bd06604d5a47bb7222f88c3fafc71fb95c)

- [ ] 【待开始】[C-005](https://github.com/baocode-dev/baocode/commit/31c4f7c4b5b201e0720c23c0f3a803200160c505) · fix(claude_code): preserve [1m] model launch, context, and catalog (#1487)\
  涉及模型、授权或远端协议兼容，按对应环境分别核验。 [T-10](#第-3-批--模型与远端兼容)

- [ ] 【待开始】[C-006](https://github.com/baocode-dev/baocode/commit/628cc03f2b3c6c9ad57ec54f96023605526ba537) · fix(chat): fold task_notification continuation turns into single reply (#1497)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-15](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-007](https://github.com/baocode-dev/baocode/commit/21c7b9c9b4380ea5b3a06252495395b455003239) · fix(chat): tighten task_notification continuation lifecycle for PR #1498\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-15](#第-4-批--后续功能与可靠性)

- [ ] 【归并】[C-008](https://github.com/baocode-dev/baocode/commit/65d1bb148ca7f55e1a5b41d260f8153b2b99812f) · Merge pull request #1498 from zhanpoint/fix/fold-intermediate-replies\
  延续回复的实际改动归入 C-006 和 C-007。 对照 [C-006](https://github.com/baocode-dev/baocode/commit/628cc03f2b3c6c9ad57ec54f96023605526ba537) · [C-007](https://github.com/baocode-dev/baocode/commit/21c7b9c9b4380ea5b3a06252495395b455003239)

- [ ] 【不移植】[C-009](https://github.com/baocode-dev/baocode/commit/64988d24e4d25dda6fb7ed9b7bf59547e3922363) · List SubAPIs among the featured upstreams (#1501)\
  推荐供应商由现有在线源提供，保留在线更新链路。

- [ ] 【不移植】[C-010](https://github.com/baocode-dev/baocode/commit/7bc13ad5ab1330f8201338def941ad66732dd19f) · docs(readme): update Windows installer size to 26 MB and remove WeChat QR from English README\
  安装包大小跟随 Nexus 自有交付产物，README 维护独立文案。

- [ ] 【待开始】[C-011](https://github.com/baocode-dev/baocode/commit/f942b18deb26f4fde2c76bdfa04ea06e92e8332e) · feat(site): add heading anchor links to download pages\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-22](#第-5-批--产品体验适配)

- [ ] 【暂缓】[C-012](https://github.com/baocode-dev/baocode/commit/844f47cc86dc64a80bce014da089adad1e2fa960) · fix(chat): allow inline markdown images from OS temp directories\
  恢复条件和验收范围见关联任务。 [T-28](#第-6-批--暂缓与独立试点)

- [ ] 【不移植】[C-013](https://github.com/baocode-dev/baocode/commit/471b7de517ccb4db5583cf8c7182b2ac72933896) · fix(link): clear _preparing before completing to prevent earlier() spin loop\
  属于既有移动同步链路的等效处理，保留 Nexus 当前实现。

- [ ] 【不移植】[C-014](https://github.com/baocode-dev/baocode/commit/5a0b10bff74b8ebe031b47cdc4f985d9c322e6fe) · Update SubAPIs featured description (#1502)\
  SubAPIs 推荐描述随在线源更新。

- [ ] 【不移植】[C-015](https://github.com/baocode-dev/baocode/commit/f545813dc9fa9258cb233a590ae8bd17ea209c43) · fix(chat): size TodoStepCard to content up to 560px\
  任务卡外观已进入后续 TodoDock 设计，使用 C-020 的最终状态需求。

- [ ] 【待开始】[C-016](https://github.com/baocode-dev/baocode/commit/2b0806ab7885f0c5c29f970510a7693fd2a5d471) · fix(scm): skip non-repository workspace folders when picking Git repository\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-17](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-017](https://github.com/baocode-dev/baocode/commit/287982040b3d2f2363ca7eddf3fd50c47d262560) · fix(windows): snap editor/chat line heights and scroll offsets to device pixels\
  涉及 Windows 原生或安装行为，随同一候选包联验。 [T-06](#第-2-批--windows-候选兼容)

- [ ] 【待开始】[C-018](https://github.com/baocode-dev/baocode/commit/01e914dd8831245e46d9faabc561fbf6ac01b882) · feat(chat): dock the agent's plan over the composer as a progress bar\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-23](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-019](https://github.com/baocode-dev/baocode/commit/f8bd18001bec23bb73a05a232b0f472fa0e9fff0) · feat(chat): the plan's ring turns while the agent works\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-23](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-020](https://github.com/baocode-dev/baocode/commit/7df65fc9305a0162def5af2da2c862ecadd75038) · feat(chat): polish TodoDock capsule layout, step animations, and skipped/failed states\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-15](#第-4-批--后续功能与可靠性)

- [ ] 【不移植】[C-021](https://github.com/baocode-dev/baocode/commit/3102722426767cee1690683745d8b85afcb19877) · feat(chat): restyle kernel switch notice as monochrome inline pill\
  内核切换提示保留 Nexus 样式，后续由工作台外观任务统一复核。

- [ ] 【待开始】[C-022](https://github.com/baocode-dev/baocode/commit/9629bdfbd39ae14db461b9b808e5d110babdef37) · feat(chat): unify composer dock radii, bar heights, and session fold memory\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-23](#第-5-批--产品体验适配)

- [ ] 【不移植】[C-023](https://github.com/baocode-dev/baocode/commit/0e094a3005ea2cf2ef46e6b07d1d30c9fddaaf27) · chore: release 2.0.13\
  Nexus 版本独立定版，现有版本一致性问题单独跟踪。

### 024–097 · 至 BaoCode v2.0.14

- [ ] 【待开始】[C-024](https://github.com/baocode-dev/baocode/commit/01ed213de48b5b09f3234ae1ef0e04017bd524a9) · fix(ssh): do not misclassify 403 org-disabled Claude subscription as not logged in (#1491)\
  局部行为可分别复现与回归，纳入首轮。 [T-01](#第-1-批--首轮局部修复)

- [ ] 【待开始】[C-025](https://github.com/baocode-dev/baocode/commit/02ea1f6a9d0bf07e0ccf653ef64d833bca61affe) · feat(antigravity): detect local account switches, parse JWT id_token email, and sync settings cache (#1519)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-14](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-026](https://github.com/baocode-dev/baocode/commit/e485c9d11ef9443945e0249fd4945a8e0ded6eb4) · feat(usage): show masked Antigravity account beside Plan usage header (#1520)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-14](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-027](https://github.com/baocode-dev/baocode/commit/a543c47a4049e218ffb6d25e6661d320677f2f13) · feat(editor): support live tail (tail -f) for read-only log tabs (#1490)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-18](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-028](https://github.com/baocode-dev/baocode/commit/eb86bcab1bbb975fa519e1c59f21e47b940514a4) · fix(lsp): open Java library definitions as read-only source (#1144)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-18](#第-4-批--后续功能与可靠性)

- [ ] 【不移植】[C-029](https://github.com/baocode-dev/baocode/commit/eea0d749a02801d504084215153c7eb068ee4384) · feat(macos): group agent notifications in Notification Center (#1511)\
  通知中心分组仅涉及 macOS 桌面端。

- [ ] 【待开始】[C-030](https://github.com/baocode-dev/baocode/commit/0b0bf77193f491b815a7897579285c0c756a47dd) · feat(browser): save screenshots to disk and return file metadata (#1522)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-19](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-031](https://github.com/baocode-dev/baocode/commit/b4b6fd6894b5eab522694b058c730960441726bf) · fix(remote): leave Magpie bridge sessions out of the Claude session list (#1469)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-19](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-032](https://github.com/baocode-dev/baocode/commit/5685fa1a431c7d5eac0a454fdc3fe8ff6ec178d3) · feat(theme): support custom preferred light and dark themes in Auto mode (#1508)\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-24](#第-5-批--产品体验适配)

- [ ] 【暂缓】[C-033](https://github.com/baocode-dev/baocode/commit/db96c886c8b3aa85673faa2c05170d0ba00a891d) · feat(theme): add Obsidian Indigo (Alpha) dark color theme (#1509)\
  恢复条件和验收范围见关联任务。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-034](https://github.com/baocode-dev/baocode/commit/e91246da9f3cacb5f1cf136ea440c7b7edffacc6) · feat(theme): add theme customization overlays and ThemeExtensionAdapter registry (#1495)\
  恢复条件和验收范围见关联任务。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-035](https://github.com/baocode-dev/baocode/commit/3de41595985d2d044ee2a5b638b5aa0666f6a78f) · feat(theme): add refactored zero-idle Obsidian Indigo optical surface layer\
  恢复条件和验收范围见关联任务。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-036](https://github.com/baocode-dev/baocode/commit/aa438c358a62254fb975fb69d0440beaa7b43e4c) · fix(remote): prevent SSH session deletion from silently failing\
  涉及模型、授权或远端协议兼容，按对应环境分别核验。 [T-11](#第-3-批--模型与远端兼容)

- [ ] 【待开始】[C-037](https://github.com/baocode-dev/baocode/commit/7f2566fd888a5bd162377f8474a9e7a725bd836b) · fix(usage): record Antigravity swarm and subagent token usage\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-14](#第-4-批--后续功能与可靠性)

- [ ] 【不移植】[C-038](https://github.com/baocode-dev/baocode/commit/a8103cadec70f62320032586b8408949658230a8) · List Bbchat api among the featured upstreams (#1532)\
  Bbchat 推荐项由在线源提供。

- [ ] 【不移植】[C-039](https://github.com/baocode-dev/baocode/commit/10ce518a9bae0b70ecca7d4aa4fa8e34931b6a27) · docs(readme): state that public PRs are closed\
  公开贡献政策由 Nexus 自己维护。

- [ ] 【不移植】[C-040](https://github.com/baocode-dev/baocode/commit/d673625221f7cce4bcfb0cb74ddcad0380700cf0) · chore(ci): remove PR gate workflow and PR template\
  PR 检查和模板遵循 Nexus 自有工作流。

- [ ] 【待开始】[C-041](https://github.com/baocode-dev/baocode/commit/9292a7025eb285725379114ffdb7f8b39fdfe226) · fix(agy): account for background subagents, commands, and swarm workers in stall watchdog\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-14](#第-4-批--后续功能与可靠性)

- [ ] 【归并】[C-042](https://github.com/baocode-dev/baocode/commit/f0a0f980f8057494d8c785ba35cb259bb5fba848) · Merge pull request #1554 from baocode-dev/fix/agy-watchdog-background-tasks\
  仅归并 C-041 的 watchdog 处理。 对照 [C-041](https://github.com/baocode-dev/baocode/commit/9292a7025eb285725379114ffdb7f8b39fdfe226)

- [ ] 【待开始】[C-043](https://github.com/baocode-dev/baocode/commit/2dba83303fd4206cb1b0327d0f536c5d7dcbc421) · fix(bao_agent): surface refusal and context window exceeded stop reasons\
  局部行为可分别复现与回归，纳入首轮。 [T-02](#第-1-批--首轮局部修复)

- [ ] 【归并】[C-044](https://github.com/baocode-dev/baocode/commit/f8fc74ab9223087a7846cd837f42a7261658414e) · Merge pull request #1555 from baocode-dev/fix/bao-agent-refusal-error\
  仅归并 C-043 的停止原因修复。 对照 [C-043](https://github.com/baocode-dev/baocode/commit/2dba83303fd4206cb1b0327d0f536c5d7dcbc421)

- [ ] 【待开始】[C-045](https://github.com/baocode-dev/baocode/commit/6fb7ae2ee5a0ae8dffd7623908fa857fc96d3bfb) · fix(windows): preserve desktop shortcut across updates\
  涉及 Windows 原生或安装行为，随同一候选包联验。 [T-07](#第-2-批--windows-候选兼容)

- [ ] 【归并】[C-046](https://github.com/baocode-dev/baocode/commit/f95f6f71bd0e3f26e582b0cbc9a8f12f1509f065) · Merge pull request #1556 from bestK/fix/windows-update-desktop-shortcut\
  仅归并 C-045 的快捷方式修复。 对照 [C-045](https://github.com/baocode-dev/baocode/commit/6fb7ae2ee5a0ae8dffd7623908fa857fc96d3bfb)

- [ ] 【待开始】[C-047](https://github.com/baocode-dev/baocode/commit/a5b831bd8cecaa6daef4e6102498c21a1750cd94) · feat(editor): support toml language\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-18](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-048](https://github.com/baocode-dev/baocode/commit/8ba4fc48d7b766c93445d3f74bb4729bae3a5abf) · refactor(editor): bundle TOML grammar via installedExtensions (Even Better TOML)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-18](#第-4-批--后续功能与可靠性)

- [ ] 【归并】[C-049](https://github.com/baocode-dev/baocode/commit/ed4dd0b6bd133b00eaf931b773877e03801d5f1e) · Merge pull request #1533 from yexua/feat/toml\
  TOML 的最终随包语法由 C-047 和 C-048 跟踪。 对照 [C-047](https://github.com/baocode-dev/baocode/commit/a5b831bd8cecaa6daef4e6102498c21a1750cd94) · [C-048](https://github.com/baocode-dev/baocode/commit/8ba4fc48d7b766c93445d3f74bb4729bae3a5abf)

- [ ] 【待开始】[C-050](https://github.com/baocode-dev/baocode/commit/d320b04cbf064a8fcfbf08f3eabc9fe2bc67ca50) · fix(chat): refresh stale image caches and keep copied images in sync\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-15](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-051](https://github.com/baocode-dev/baocode/commit/832805167ad80e29a490b1d3b4915367037818a9) · fix(terminal): respect task.stoppable and show hover tooltip for non-stoppable tasks\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-15](#第-4-批--后续功能与可靠性)

- [ ] 【归并】[C-052](https://github.com/baocode-dev/baocode/commit/bf1b0ded9bf3cb35deef4b272ab750f3d95f2bfb) · style: format changed dart files\
  格式整理无独立行为，跟随 C-051。 对照 [C-051](https://github.com/baocode-dev/baocode/commit/832805167ad80e29a490b1d3b4915367037818a9)

- [ ] 【归并】[C-053](https://github.com/baocode-dev/baocode/commit/f9826c97d955cab6e1819df7627eee296ae09d55) · Merge pull request #1560 from bestK/fix/terminal-non-stoppable-task\
  不可停止任务的行为归入 C-051。 对照 [C-051](https://github.com/baocode-dev/baocode/commit/832805167ad80e29a490b1d3b4915367037818a9)

- [ ] 【待开始】[C-054](https://github.com/baocode-dev/baocode/commit/022aa088bf940832278613b6274bface42e76f02) · fix(side-panel): move encoding and language mode actions to right-click menu\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-25](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-055](https://github.com/baocode-dev/baocode/commit/3dcc46bea75c9c1a1d26c523fbec21fe8ff8710c) · fix(chat): parse nested square brackets in [next-button:...] tokens\
  局部行为可分别复现与回归，纳入首轮。 [T-03](#第-1-批--首轮局部修复)

- [ ] 【归并】[C-056](https://github.com/baocode-dev/baocode/commit/4669319fb93ce0bb335e61316cd0358138066df5) · Merge pull request #1561 from baocode-dev/fix/reply-suggestions-nested-brackets\
  嵌套方括号解析归入 C-055。 对照 [C-055](https://github.com/baocode-dev/baocode/commit/3dcc46bea75c9c1a1d26c523fbec21fe8ff8710c)

- [ ] 【待开始】[C-057](https://github.com/baocode-dev/baocode/commit/8259512ac4afec4e6d0b15d5d1ff8165ea4953cb) · fix(antigravity,chat): forward Plan-mode workspace edits to permission checks and show failed/denied edit states\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-16](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-058](https://github.com/baocode-dev/baocode/commit/f83cd28e355ee1525f0332444a4834acde11b87b) · fix(plan,swarm): keep Plan mode per-session and exit Plan automatically on /swarm\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-16](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-059](https://github.com/baocode-dev/baocode/commit/3be52900fecdf528b3363c6ee6bd78ff7b2d2750) · fix(windows): prevent rawKeyData startup race, normalize Win scancodes, and filter synthesized Meta downs (#1577)\
  涉及 Windows 原生或安装行为，随同一候选包联验。 [T-08](#第-2-批--windows-候选兼容)

- [ ] 【暂缓】[C-060](https://github.com/baocode-dev/baocode/commit/3fe7d8c7c49a71b114526edb36547992c07cc5a6) · fix(windows): persist virtual display disable across reboots\
  恢复条件和验收范围见关联任务。 [T-30](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-061](https://github.com/baocode-dev/baocode/commit/c539f0b72840c4df5fb7ee6b83fde2e8398e0625) · Merge pull request #1582 from baocode-dev/fix/vdd-persist-disable\
  虚拟屏的实现范围和重启验收归入 C-060。 对照 [C-060](https://github.com/baocode-dev/baocode/commit/3fe7d8c7c49a71b114526edb36547992c07cc5a6)

- [ ] 【待开始】[C-062](https://github.com/baocode-dev/baocode/commit/913f4665112be700300b27086bf9d46e98ad8fa0) · fix(ide): center in-page search matches vertically when navigating\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-18](#第-4-批--后续功能与可靠性)

- [ ] 【归并】[C-063](https://github.com/baocode-dev/baocode/commit/02ea3bc289d8295b35224c2c72bf3cde4df72aba) · Merge pull request #1583 from baocode-dev/fix/ide-find-center\
  页内搜索定位归入 C-062。 对照 [C-062](https://github.com/baocode-dev/baocode/commit/913f4665112be700300b27086bf9d46e98ad8fa0)

- [ ] 【暂缓】[C-064](https://github.com/baocode-dev/baocode/commit/83f2bbd9f848a9938561ba053e5183583e57451d) · chore(codex): bump Codex CLI version to 0.177.3\
  恢复条件和验收范围见关联任务。 [T-31](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-065](https://github.com/baocode-dev/baocode/commit/725b1d68d29c02c63a6eadd23484cce031d74ebd) · Merge pull request #1601 from baocode-dev/chore/codex-version-0.177.3\
  离线版本兜底归入 C-064。此提交曾用于手机远控专项对照，适用范围见路线图。 对照 [C-064](https://github.com/baocode-dev/baocode/commit/83f2bbd9f848a9938561ba053e5183583e57451d)

- [ ] 【待开始】[C-066](https://github.com/baocode-dev/baocode/commit/b5edcd8a0cffcf3c1a050897c76b9acb7ab1cf25) · fix(windows): prevent re-entrant main window restore and resync miss on SwapChain resize\
  涉及 Windows 原生或安装行为，随同一候选包联验。 [T-09](#第-2-批--windows-候选兼容)

- [ ] 【待开始】[C-067](https://github.com/baocode-dev/baocode/commit/c4ca55c3b90dc8e25015d4977f87633f1547e2f8) · fix(claude): guard ~/.claude/settings.json overrides and enforce chosen context window\
  涉及模型、授权或远端协议兼容，按对应环境分别核验。 [T-10](#第-3-批--模型与远端兼容)

- [ ] 【待开始】[C-068](https://github.com/baocode-dev/baocode/commit/90b657cf6fae4d629cc22e6b724394879f502161) · feat(ui): cherry-pick workspace UI polish without plugin system\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-24](#第-5-批--产品体验适配)

- [ ] 【归并】[C-069](https://github.com/baocode-dev/baocode/commit/fd8f88593596766ba1ac24eab435ca0324e797cc) · Merge pull request #1607 from baocode-dev/feat/ui-polish\
  工作台视觉变化归入 C-068。 对照 [C-068](https://github.com/baocode-dev/baocode/commit/90b657cf6fae4d629cc22e6b724394879f502161)

- [ ] 【暂缓】[C-070](https://github.com/baocode-dev/baocode/commit/b605da367d6afb6da071bfd2333988e9f0535af5) · ci(windows): clone Flutter on x64 instead of flutter-action\
  恢复条件和验收范围见关联任务。 [T-32](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-071](https://github.com/baocode-dev/baocode/commit/286752c599e86ba9fa28040fc48e6d3fb34cfdc1) · feat(ui): switch Stash and Customize to persistent split view and fix remote modal header alignment\
  分栏为演进版本，按 C-118、C-121 的最终布局提取仍有效的交互及适用的远端弹窗对齐修复。 [T-26](#第-5-批--产品体验适配)

- [ ] 【归并】[C-072](https://github.com/baocode-dev/baocode/commit/d3a29ab5f9aeb485bcb245fd1a7fa5a580dddd8e) · Merge pull request #1613 from baocode-dev/feat/split-stash-customize-ui\
  分栏的实现及后续修整由 C-071 和 C-084 跟踪，最终布局见 C-118。 对照 [C-071](https://github.com/baocode-dev/baocode/commit/286752c599e86ba9fa28040fc48e6d3fb34cfdc1) · [C-084](https://github.com/baocode-dev/baocode/commit/8784ed654c97cc747cf82faa7c52162b200437c2) · [C-118](https://github.com/baocode-dev/baocode/commit/fc936dc0b50c1d92636c5f0d41a1c8b18f525a21)

- [ ] 【待开始】[C-073](https://github.com/baocode-dev/baocode/commit/b5ba5df2821f05c7807f874e737cbfc8f5f5eb1c) · fix(mcp): restore tool discovery behind Streamable HTTP gateways (#1615)\
  涉及模型、授权或远端协议兼容，按对应环境分别核验。 [T-12](#第-3-批--模型与远端兼容)

- [ ] 【待开始】[C-074](https://github.com/baocode-dev/baocode/commit/81a874a0e39f6c828e104b56044d1e30e0f77c0c) · feat(link): expose desktop prompt polishing to mobile (#1570)\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-27](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-075](https://github.com/baocode-dev/baocode/commit/2ea6e061a4c3ba41350be9a0b0a1ef90f3ef8613) · feat(editor): smoothly scroll and pulse-highlight revealed file link lines (#1595)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-18](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-076](https://github.com/baocode-dev/baocode/commit/002843b16cec2530cbc02d14bb4bab4ba4ce57bb) · feat(chat): copy reply as rendered Markdown image via copy button context menu (#1585)\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-25](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-077](https://github.com/baocode-dev/baocode/commit/53e28774cb5d84fd6044eab524e43a8494df972e) · feat(claude code): 在用量页显示 Claude Plan 的下次重置时间 (#1569)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-20](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-078](https://github.com/baocode-dev/baocode/commit/0dddf5770788f970d6298cccc5cc4fb358dec08f) · feat(antigravity): show ACP quota in phone model picker and desktop composer bar (#1567)\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-27](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-079](https://github.com/baocode-dev/baocode/commit/a9b7fe8f3eb290a8745b8b1afb3ea4f43a98b36f) · feat(聊天): 上下文面板增加「压缩上下文」按钮 (#1545)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-15](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-080](https://github.com/baocode-dev/baocode/commit/15902061567e3f2891008f504711350cb2583a97) · fix(scm): Git 拒绝读取的仓库显示原因，并可就地标记为安全 (#1581)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-17](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-081](https://github.com/baocode-dev/baocode/commit/68ae9704f849eeab213cd7b07909a997e861f96e) · fix(chat): open the MCP servers panel with /mcp (#995)\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-20](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-082](https://github.com/baocode-dev/baocode/commit/b8b3316fb2f90802d8e0789bb4a42eb0d4a9bc50) · feat(l10n): add complete Vietnamese localization (#1239)\
  恢复条件和验收范围见关联任务。 [T-33](#第-6-批--暂缓与独立试点)

- [ ] 【不移植】[C-083](https://github.com/baocode-dev/baocode/commit/58c7e13b12c206e6198e086737aeade23185a519) · fix(antigravity): fall back to jetski-standalone-oauth-token in SSH file token sync (#1616)\
  属于宿主授权凭据复制的补充路径，沿用 C-001 的处置。

- [ ] 【待开始】[C-084](https://github.com/baocode-dev/baocode/commit/8784ed654c97cc747cf82faa7c52162b200437c2) · feat(ui): polish Stash/Customize split layout, search debounce, and sidebar scrolling (#1626)\
  保留最终形态仍适用的搜索防抖及滚动行为，分栏变化随 C-118、C-121 统一核对。 [T-26](#第-5-批--产品体验适配)

- [ ] 【暂缓】[C-085](https://github.com/baocode-dev/baocode/commit/308369d8863219b5e6cb4f857cf7916844138a7b) · feat(bao_agent): raise default max output tokens to 64k\
  恢复条件和验收范围见关联任务。 [T-34](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-086](https://github.com/baocode-dev/baocode/commit/e6420f8e02690f0f1eea06d2bde321b88a9fda76) · feat(chat): make message word wrap global and persistent with scroll anchoring\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-25](#第-5-批--产品体验适配)

- [ ] 【归并】[C-087](https://github.com/baocode-dev/baocode/commit/89a47a26f02ed61e1cb5cc1ba2374133f1b16169) · Merge main into the Obsidian Indigo optical layer and fix regressions\
  与 C-088 核对的文件树一致，最终形态由 C-088 跟踪。 对照 [C-088](https://github.com/baocode-dev/baocode/commit/a224c749ece2e443559dc9583c8fa8587088bf73)

- [ ] 【暂缓】[C-088](https://github.com/baocode-dev/baocode/commit/a224c749ece2e443559dc9583c8fa8587088bf73) · feat(theme): add Obsidian Indigo optical surfaces (#1524)\
  恢复条件和验收范围见关联任务。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-089](https://github.com/baocode-dev/baocode/commit/3dc1f9733dec0f789370ff98f3dbc3bc742637de) · feat(stash): improve the floating panel and add Quick Open\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-26](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-090](https://github.com/baocode-dev/baocode/commit/c9bcbef46ff76497f8628cf37481575db6ad6363) · feat(explorer): add Add to Chat action to explorer context menu\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-18](#第-4-批--后续功能与可靠性)

- [ ] 【跳过】[C-091](https://github.com/baocode-dev/baocode/commit/0c5385958d225256b04e85baa63df3d8e09b5c4f) · revert: remove Stash panel redesign and optical surfaces\
  C-092 恢复了回退前的文件树，成对记录，Stash 最终范围见 C-089 和 C-093。 对照 [C-092](https://github.com/baocode-dev/baocode/commit/77d78e972bd46bab25e6a44c5dd541d8500f2bc0) · [C-089](https://github.com/baocode-dev/baocode/commit/3dc1f9733dec0f789370ff98f3dbc3bc742637de) · [C-093](https://github.com/baocode-dev/baocode/commit/02894d8217bfbb548de1ace2f07828da5698e9cf)

- [ ] 【跳过】[C-092](https://github.com/baocode-dev/baocode/commit/77d78e972bd46bab25e6a44c5dd541d8500f2bc0) · restore: bring back Stash panel redesign and optical surfaces\
  与 C-091 合看无净变化，保留最终功能条目。 对照 [C-091](https://github.com/baocode-dev/baocode/commit/0c5385958d225256b04e85baa63df3d8e09b5c4f) · [C-089](https://github.com/baocode-dev/baocode/commit/3dc1f9733dec0f789370ff98f3dbc3bc742637de) · [C-093](https://github.com/baocode-dev/baocode/commit/02894d8217bfbb548de1ace2f07828da5698e9cf)

- [ ] 【待开始】[C-093](https://github.com/baocode-dev/baocode/commit/02894d8217bfbb548de1ace2f07828da5698e9cf) · feat(stash): polish floating panel layout, animations, and attachments strip\
  需适配 Nexus 的产品与交互边界，按对应功能验收。 [T-26](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-094](https://github.com/baocode-dev/baocode/commit/58afe6f34ab289cf2766069c456ab010be783669) · fix(ui): polish full-bleed optical backdrop, seamless island tabs, and minimap flicker\
  按对应任务提取有效行为，在首轮稳定后推进。 [T-21](#第-4-批--后续功能与可靠性)

- [ ] 【跳过】[C-095](https://github.com/baocode-dev/baocode/commit/d6b9d20e7108a479bb89781033d4e135baf8a87e) · fix(settings): remove optical hover highlight on SettingsRow\
  依赖独立光学主题系列，待 C-088 方案确认时一并对照。

- [ ] 【待开始】[C-096](https://github.com/baocode-dev/baocode/commit/6e5c4d286916397d77fe5adfc859fdfa8938f0ea) · fix(antigravity): append useWebSocket=false to ACP onboarding URL\
  涉及模型、授权或远端协议兼容，按对应环境分别核验。 [T-13](#第-3-批--模型与远端兼容)

- [ ] 【不移植】[C-097](https://github.com/baocode-dev/baocode/commit/2eddef5ea9fcab9dd95c466fe0dd112f29f46955) · chore: release 2.0.14\
  Nexus 按自有候选和安装包独立定版。

### 098–105 · v2.0.14 后续

- [ ] 【待开始】[C-098](https://github.com/baocode-dev/baocode/commit/8fbc7f50577bc4b74a66c91ed95dab783ae4d707) · fix(chat): save only active composer images\
  局部行为可分别复现与回归，纳入首轮。 [T-04](#第-1-批--首轮局部修复)

- [ ] 【不移植】[C-099](https://github.com/baocode-dev/baocode/commit/a4742381b164b1a0f14f981a154b352da3f56840) · Remove CCMax Cloud from featured upstreams\
  推荐源当前已不列 CCMax Cloud，继续由在线源维护。

- [ ] 【归并】[C-100](https://github.com/baocode-dev/baocode/commit/0fe04bdf274824b3c107d5b208bc7b27e442125a) · Merge pull request #1650 from baocode-dev/remove-ccmax-featured\
  推荐项变更随 C-099 的处置。 对照 [C-099](https://github.com/baocode-dev/baocode/commit/a4742381b164b1a0f14f981a154b352da3f56840)

- [ ] 【待开始】[C-101](https://github.com/baocode-dev/baocode/commit/90bdeba4bf01bf6ead819caaa74c90abdb4df658) · fix(claude): sync model cache with settings.json and detect OS env overrides\
  涉及模型、授权或远端协议兼容，按对应环境分别核验。 [T-10](#第-3-批--模型与远端兼容)

- [ ] 【归并】[C-102](https://github.com/baocode-dev/baocode/commit/e04a2d635b3a9a03d16d937e6b10f80f0d163cf6) · Merge pull request #1653 from baocode-dev/fix/claude-settings-guard-cache\
  缓存及环境覆盖诊断归入 C-101，与 C-005、C-067 联验。 对照 [C-101](https://github.com/baocode-dev/baocode/commit/90bdeba4bf01bf6ead819caaa74c90abdb4df658)

- [ ] 【不移植】[C-103](https://github.com/baocode-dev/baocode/commit/9ed6df5d831d9a79c72a882b99e876711204ac89) · feat(site): add 16 recent user reviews to home page (#1654)\
  用户评论是上游官网专属内容，Nexus 官网维护自身来源与文案。

- [ ] 【暂缓】[C-104](https://github.com/baocode-dev/baocode/commit/01ede636d8de49405725a36ff6f7caf2ca2ba445) · feat: add multi-kernel agent plugins\
  恢复条件和验收范围见关联任务。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-105](https://github.com/baocode-dev/baocode/commit/6bcca7c233f4af9979b87860dc8233137b988107) · Merge remote-tracking branch 'origin/main'\
  原评估合并截点用于核对当时的最终文件树，插件集成由 C-104 及后续 T-35 跟踪。 对照 [C-104](https://github.com/baocode-dev/baocode/commit/01ede636d8de49405725a36ff6f7caf2ca2ba445)

### 106–123 · 2026-12-19 增量评估

- [ ] 【待开始】[C-106](https://github.com/baocode-dev/baocode/commit/d4d579c2386e0e25150d3911605f4cfb9ce678eb) · feat(browser): identify profiles with zero permissions and route multi-browser tabs in parallel\
  新增 Profile 识别、默认配置选择及跨连接路由，按 Nexus 共享边界适配。不传出浏览器账号邮箱，不直接复用上游按组名整理标签的实现。与 C-113 一并验收。 [T-38](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-107](https://github.com/baocode-dev/baocode/commit/0e9552430299dd1d305830a087baa1e4e700f870) · fix(antigravity): stop redirecting HOME on macOS and avoid browser popups when polling quota\
  提取静默配额命令、旧 CLI 兼容及网络错误分类，本机和 SSH 均需验证；macOS 客户端 HOME 与 Keychain 修复不移植。 [T-14](#第-4-批--后续功能与可靠性) · [T-27](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-108](https://github.com/baocode-dev/baocode/commit/985e2c52e2d7043d2fd8e294513408777d879942) · feat(chat): rework dual-pane model picker (fixed height, click rails, top search, Claude Code icon)\
  固定高度、分类点击和顶部搜索按现有内核能力适配；插件专属能力留待 T-35。 [T-40](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-109](https://github.com/baocode-dev/baocode/commit/f6aee2478bddbb3b820a47a8bc4d801d6a0263a5) · feat(workspace): search header over both panes in Customize, Stash and Plugins; keep list widths\
  跨栏搜索头为演进版本，提取 C-118、C-121 最终布局仍需的搜索和宽度行为，插件页面暂缓。 [T-26](#第-5-批--产品体验适配)

- [ ] 【暂缓】[C-110](https://github.com/baocode-dev/baocode/commit/6fa873b67bcc2ad9c13fa1c618ca0917041fa6a6) · feat(plugins): bridge MCP, skills, rules, and usage across all plugins\
  MCP、Skills、Rules、权限及用量桥接依赖通用插件架构。试点恢复条件与现有 ACP 统计评估见关联任务。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-111](https://github.com/baocode-dev/baocode/commit/5def965b94f80783daaf66947abf0a57e74e5f3d) · feat(remote): run non-CC plugins locally over internal remote MCP\
  部分移植。首轮独立提取 Windows 路径与 Shell 权限加固；非 Claude Code 插件进程移至桌面本机、内部 Remote MCP 及远端会话存储架构继续暂缓，保留目标主机执行与授权边界。 [T-36](#第-1-批--首轮局部修复) · [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-112](https://github.com/baocode-dev/baocode/commit/9e323a60ba9e1e54f4684a4e60a7886e5e342e8d) · Merge pull request #1656 from bestK/feat/browser-multi-profile-routing\
  与 C-106 的 16 个改动文件逐一核对，补丁及结果 blob SHA 一致，无独立合并变更。 对照 [C-106](https://github.com/baocode-dev/baocode/commit/d4d579c2386e0e25150d3911605f4cfb9ce678eb)

- [ ] 【待开始】[C-113](https://github.com/baocode-dev/baocode/commit/5761979b65ae1b161f52fb5afe654a98b8beef17) · fix(browser): harden multi-profile probe, dedup, and fallback switching\
  补充连接探针、Profile 克隆识别、去重与默认配置降级；与 C-106 一并适配。标签归属不明或冲突时拒绝路由，扩展版本按 Nexus 自有交付确定。 [T-38](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-114](https://github.com/baocode-dev/baocode/commit/cf86d9017bfe737b883248f1b6d73e539bb2a59d) · fix(chat): omit plugin name prefix in model picker pill\
  提取模型标签的简化行为，保留必要的同名模型供应商辨识，插件专属部分暂缓。 [T-40](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-115](https://github.com/baocode-dev/baocode/commit/ae54b38ad566358847d8e49301ce282d3aeae1ba) · perf(chat): cache model options, plugin icons, brand lookup, and throttle idle StepClock\
  提取现有内核的选项和品牌缓存及后台动画节流，核对缓存失效与前后台恢复；插件专属缓存随 T-35 评估。实际性能收益待同场景测量。 [T-39](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-116](https://github.com/baocode-dev/baocode/commit/2b08ea565f40580cc182d60dc98c8bf696487e0d) · fix(chat): remove active dot from model picker rail\
  按现有分类选择器的最终样式适配，确保选中状态仍可识别。 [T-40](#第-5-批--产品体验适配)

- [ ] 【暂缓】[C-117](https://github.com/baocode-dev/baocode/commit/c4dfb79a08362e91ed629e669d09c00a27f5d295) · feat(plugins): add signed plugin registry hot updates and refresh plugins UI\
  签名校验、版本兼容和防降级是试点恢复条件；Nexus 需独立确定信任根及分发源，自动热更新暂缓。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-118](https://github.com/baocode-dev/baocode/commit/fc936dc0b50c1d92636c5f0d41a1c8b18f525a21) · feat(ui): redesign skills and stash views\
  Stash 与 Skills 改为居中列表或卡片网格、独立详情页，替代原持久分栏验收目标；与 C-119、C-121 按最终形态适配，插件专属 UI 暂缓。 [T-26](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-119](https://github.com/baocode-dev/baocode/commit/45ff0117f82a717da6565851e9688d1321737ecd) · fix(ui): keep CompactSearchField size fixed on focus and input\
  按 C-121 的最终搜索框实现核对聚焦与输入时尺寸稳定，避免重复施工。 [T-26](#第-5-批--产品体验适配)

- [ ] 【暂缓】[C-120](https://github.com/baocode-dev/baocode/commit/44f1c83ff3e8888ce1c7ec0e7247cb0df3aac83d) · fix(plugins): notify active sessions on intentional plugin stop\
  禁用、升级、卸载和重载时的停止通知、在途请求失败反馈及取消处理随插件试点联验。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-121](https://github.com/baocode-dev/baocode/commit/156e4baf9fd6ab48119b5c4c27a543d2d46e0d34) · fix(ui): stabilize search field, restore ChatWidth, and fix picker/stash styles\
  主要归入 Stash 与 Skills 最终布局及搜索框验收；统一内容宽度和选模样式分别关联工作台及模型选择器，插件专属部分暂缓。 [T-26](#第-5-批--产品体验适配) · [T-24](#第-5-批--产品体验适配) · [T-40](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-122](https://github.com/baocode-dev/baocode/commit/782ee12ca51f71bb6230f484d3c864453966c05d) · fix(ui): preserve existing alpha on translucent color tokens\
  提取现有样式适用的透明度修复，避免覆盖基色透明度。 [T-21](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-123](https://github.com/baocode-dev/baocode/commit/1be35ce1ecf48ba534255c69ca4199bb5d698bdb) · fix(bots): offer user MCP tools in built-in core when enabled\
  内置 Bot 启用用户服务器时纳入运行时发现的 MCP 工具，保持拒绝规则和未启用用户服务器的限制。独立纳入首轮。 [T-37](#第-1-批--首轮局部修复)

### 124–133 · 至 BaoCode v2.0.15

- [ ] 【待开始】[C-124](https://github.com/baocode-dev/baocode/commit/e5a17e7d6356053152d61d917220ea0b64de7dca) · fix(codex): translate Persistent mode for ChatGPT requests\
  内置 Codex 将 Persistent 模式按 Codex CLI 映射为 ChatGPT 请求参数并单独传递模式指令。 [T-57](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-125](https://github.com/baocode-dev/baocode/commit/7c7e5cbf5060f2084da4101663fd04e5860286bc) · fix(chat): keep long replies sharp when copied as images\
  长回复复制为图片时按条带采集并受剪贴板预算限制，补充 C-076 图片复制验收。 [T-25](#第-5-批--产品体验适配)

- [ ] 【暂缓】[C-126](https://github.com/baocode-dev/baocode/commit/ef65b14718f4cc6b58186a63fb9ee04a0a703e8a) · fix(cursor): pass --trust when opening ACP sessions\
  ACP 插件通道信任参数，依赖插件宿主；Cursor 插件随后由 C-128 移除，随试点恢复条件评估。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-127](https://github.com/baocode-dev/baocode/commit/98176c4b6838c267089b15269e654a07d075d881) · feat(chat): allow dragging model picker rail sources into a custom order\
  模型选择器轨道支持拖拽排序并持久化，与 C-108、C-114、C-116、C-121 一并适配。 [T-40](#第-5-批--产品体验适配)

- [ ] 【不移植】[C-128](https://github.com/baocode-dev/baocode/commit/9bdd1e068d05ee8be902eb45400685634a297e41) · chore(plugins): keep only antigravity and codex as official plugins\
  上游将官方插件收敛为 Antigravity 与 Codex 并移除其余插件目录；Nexus 不引入插件市场，试点范围见 T-35。

- [ ] 【跳过】[C-129](https://github.com/baocode-dev/baocode/commit/14d37e53b243e2cbbcf96efe2ddc8b8bf2affa3a) · chore(bao_agent): remove unnecessary file_state import in edges_test\
  仅移除内置核心测试中未使用的导入，无行为变化。

- [ ] 【归并】[C-130](https://github.com/baocode-dev/baocode/commit/0f944d74c2591699352199ae6211df3681c6970a) · Merge pull request #1660 from bestK/fix/sharp-long-reply-images\
  合并条目，长回复复制清晰度改动归入 C-125。 对照 [C-125](https://github.com/baocode-dev/baocode/commit/7c7e5cbf5060f2084da4101663fd04e5860286bc)

- [ ] 【待开始】[C-131](https://github.com/baocode-dev/baocode/commit/1f9d943a11464d213c6e89df2708fe4d4eb189c1) · fix(codex): drop custom persistent instructions and handle ultra effort\
  移除自定义 Persistent 指令并按 Codex CLI 映射 Ultra effort，与 C-124 联验。 [T-57](#第-4-批--后续功能与可靠性)

- [ ] 【归并】[C-132](https://github.com/baocode-dev/baocode/commit/bebe3b5c11a2a7f5e1510a20d0076492fa1204a8) · Merge pull request #1645 from baocode-dev/fix/codex-persistent\
  合并条目，Codex Persistent 模式改动归入 C-124 与 C-131。 对照 [C-124](https://github.com/baocode-dev/baocode/commit/e5a17e7d6356053152d61d917220ea0b64de7dca) · [C-131](https://github.com/baocode-dev/baocode/commit/1f9d943a11464d213c6e89df2708fe4d4eb189c1)

- [ ] 【不移植】[C-133](https://github.com/baocode-dev/baocode/commit/845971ee9907828fa8374c07f519bd4ff8481be8) · chore: release 2.0.15\
  Nexus 版本独立定版，v2.0.15 发布提交不移植。

### 134–161 · 至 BaoCode v2.0.16

- [ ] 【不移植】[C-134](https://github.com/baocode-dev/baocode/commit/a035b1bd87e614f79eb60326057b6255d8844455) · docs(contributing): reopen public pull requests and restore PR gate\
  公开贡献政策与 PR 门禁由 Nexus 自己维护，沿用 C-039、C-040 的处置。

- [ ] 【暂缓】[C-135](https://github.com/baocode-dev/baocode/commit/df2e7b942f6c3e1081e320654df0c1680d21e0a9) · fix(plugins): await bundled plugin sync before spawning plugin processes\
  插件进程启动前等待随包插件同步，属于插件宿主启动顺序。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-136](https://github.com/baocode-dev/baocode/commit/a9103938ca3076837c26a1a63e74fd9726c30cf2) · fix(antigravity): support disable-model-invocation skills and slash commands\
  Antigravity 插件支持 disable-model-invocation 技能与斜杠命令，属于插件宿主与协议扩展。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【不移植】[C-137](https://github.com/baocode-dev/baocode/commit/089e9fb3b66ae0eba932868175ffbc9a3cbe5713) · fix(screen): wake sleeping macOS displays before ScreenCaptureKit capture\
  macOS 显示器休眠唤醒与 ScreenCaptureKit 采集路径，Nexus Windows 客户端不涉及。

- [ ] 【暂缓】[C-138](https://github.com/baocode-dev/baocode/commit/e262ddd99021ca8b3f04b5edbe0638d613cd8c59) · fix(antigravity): fold xhigh thinking-level variants into their models\
  Antigravity 插件折叠 xhigh 思考档位变体，属于官方插件模型列表。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-139](https://github.com/baocode-dev/baocode/commit/9ada84320d512ca13efb6ec7cc127fa0f734aecb) · Merge pull request #1673 from miyling/fix/plugin-startup-sync-race\
  合并条目，插件启动同步顺序修复归入 C-135。 对照 [C-135](https://github.com/baocode-dev/baocode/commit/df2e7b942f6c3e1081e320654df0c1680d21e0a9)

- [ ] 【不移植】[C-140](https://github.com/baocode-dev/baocode/commit/03584205797b799b3f87b85df2e3c18483eea2bc) · fix(screen): harden macOS capture lifecycle, recovery, and wake throttling\
  macOS 屏幕采集生命周期、恢复与唤醒节流加固，仅涉及 macOS。

- [ ] 【归并】[C-141](https://github.com/baocode-dev/baocode/commit/958c2af696d44312f857cb34e6b401f0932be0e1) · Merge pull request #1674 from bestK/fix/macos-asleep-display-capture\
  合并条目，macOS 显示唤醒与采集生命周期修复归入 C-137 与 C-140。 对照 [C-137](https://github.com/baocode-dev/baocode/commit/089e9fb3b66ae0eba932868175ffbc9a3cbe5713) · [C-140](https://github.com/baocode-dev/baocode/commit/03584205797b799b3f87b85df2e3c18483eea2bc)

- [ ] 【待开始】[C-142](https://github.com/baocode-dev/baocode/commit/c4d224d38cdf7e5dc497f1ce65e71f49ce00bea3) · feat(scm): rescan repositories from IDE Source Control\
  IDE 源代码管理支持重新扫描仓库并保留可用选择，纳入新增 SCM 任务。 [T-41](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-143](https://github.com/baocode-dev/baocode/commit/e2742fa47560728b80bf0b52143d643744475a5e) · fix(kernels): rebuild kernel_host with pinned Bun 1.4.2 and guard version drift\
  插件内核宿主按 Bun 1.4.2 重打包并加入版本漂移校验，依赖 kernels 与 bundle 工具。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-144](https://github.com/baocode-dev/baocode/commit/f7967b677b1c294c02e084b84b00f3a864484893) · Merge pull request #1675 from baocode-dev/fix/kernel-host-bun-version\
  合并条目，内核宿主 Bun 版本校验归入 C-143。 对照 [C-143](https://github.com/baocode-dev/baocode/commit/e2742fa47560728b80bf0b52143d643744475a5e)

- [ ] 【待开始】[C-145](https://github.com/baocode-dev/baocode/commit/734d89446f62aff180167224e126bedefdd48de2) · fix(agent): discover skills when a plugin path points directly to SKILL.md\
  插件路径直接指向 SKILL.md 时仍发现技能，随内置核心配置修复核对。 [T-47](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-146](https://github.com/baocode-dev/baocode/commit/77abee52c9c63d322f4c253714dfce98b37baa92) · fix(antigravity): fix slash command expansion, naming, and legacy remote fallback\
  Antigravity 插件斜杠命令展开、命名与旧远端回退修复，依赖插件宿主与远端插件桥。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-147](https://github.com/baocode-dev/baocode/commit/fa57323aaca7acbb31b01bf97a7ab38b67832a85) · fix(scm): avoid flashing empty-state rescan button before initial load\
  加载中隐藏空态重扫按钮，补充 C-142 的入口显隐验收。 [T-41](#第-4-批--后续功能与可靠性)

- [ ] 【归并】[C-148](https://github.com/baocode-dev/baocode/commit/294da8910c87457713939bf4961fbe6376eedda3) · Merge pull request #1516 from ShutUpAI/feat/scm-rescan-project-repositories\
  合并条目，SCM 仓库重扫与入口显隐修复归入 C-142 与 C-147。 对照 [C-142](https://github.com/baocode-dev/baocode/commit/c4d224d38cdf7e5dc497f1ce65e71f49ce00bea3) · [C-147](https://github.com/baocode-dev/baocode/commit/fa57323aaca7acbb31b01bf97a7ab38b67832a85)

- [ ] 【归并】[C-149](https://github.com/baocode-dev/baocode/commit/cb2725059fefd108c10bb0453b527950f02650e0) · Merge pull request #1676 from miyling/fix/direct-plugin-skill-dir\
  合并条目，插件路径技能发现修复归入 C-145。 对照 [C-145](https://github.com/baocode-dev/baocode/commit/734d89446f62aff180167224e126bedefdd48de2)

- [ ] 【归并】[C-150](https://github.com/baocode-dev/baocode/commit/c37840574db1a35658cee22aea4639da3544c938) · Merge pull request #1677 from miyling/fix/antigravity-slash-edge-cases\
  合并条目，Antigravity 斜杠命令修复归入 C-146。 对照 [C-146](https://github.com/baocode-dev/baocode/commit/77abee52c9c63d322f4c253714dfce98b37baa92)

- [ ] 【跳过】[C-151](https://github.com/baocode-dev/baocode/commit/fa7982c15c3f43e1a59d1c72cf8cb6c6c348563b) · test(kernels): eliminate unhandled rejection race in parallel $/cancel test\
  仅修正上游内核宿主并行取消测试竞态，Nexus 未包含 kernels 测试。

- [ ] 【归并】[C-152](https://github.com/baocode-dev/baocode/commit/2befaecd3024606c8788fb93c8c5d427d4f572a2) · Merge pull request #1678 from baocode-dev/fix/runner-test-cancel-race\
  合并条目，内核宿主测试竞态修正归入 C-151。 对照 [C-151](https://github.com/baocode-dev/baocode/commit/fa7982c15c3f43e1a59d1c72cf8cb6c6c348563b)

- [ ] 【暂缓】[C-153](https://github.com/baocode-dev/baocode/commit/4dcbf9dfde30d0edf18dad860a5894304ffcdb6d) · feat(codex): upgrade official Codex plugin to v0.2.0 (API v2)\
  Codex 官方插件升级至 v0.2.0（Wire Protocol v2），属于插件试点范围。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-154](https://github.com/baocode-dev/baocode/commit/eaf498657a591f9fd927a45ebf55f5602607b1f3) · feat(plugins,codex): support context window selection across host and Codex 0.2.1\
  插件宿主与 Codex 0.2.1 的上下文窗口选择，依赖插件宿主。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-155](https://github.com/baocode-dev/baocode/commit/7aa04080eef396df5165a437dff92666b4a9d104) · feat(plugins,ui): add multi-account protocol for Antigravity and Codex\
  Antigravity 与 Codex 多账户协议及插件详情、输入框账户界面，依赖插件宿主。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-156](https://github.com/baocode-dev/baocode/commit/71f551b124e47bd6c5d2b149cf36140e85e39807) · feat(plugins,codex): support per-model fast toggle across host and Codex 0.2.2\
  插件宿主与 Codex 0.2.2 按模型 fast 开关，依赖插件宿主。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-157](https://github.com/baocode-dev/baocode/commit/21cab0fe7b084041dbfa33d3dad46d2f26fb75e2) · fix(plugins,codex): unwrap Windows .cmd shims and preserve concurrent stream blocks\
  插件宿主与 Codex 的 Windows .cmd shim 解包与并发流块保留。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-158](https://github.com/baocode-dev/baocode/commit/661d8b3d5c61c4d8cd7b45662eedf08ff9c406c6) · fix(ui): keep unfocused StepClock at 30 Hz and streamed chat at 66 ms\
  失焦 StepClock 保持 30 Hz、流式对话约 66 ms，调整 C-115 的后台动画节流验收口径。 [T-39](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-159](https://github.com/baocode-dev/baocode/commit/60d6f4150d07f58dc62e2bcf7576490e5a662913) · fix(sdk,codex): resolve Windows executables via PATHEXT before unwrapping shims\
  SDK 与 Codex 通过 PATHEXT 解析 Windows 可执行文件，属于插件 SDK。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-160](https://github.com/baocode-dev/baocode/commit/971ef89a9e72e0147f490d55c3d73d7f2a12ead1) · feat(plugins,antigravity): support Gemini API Key and custom gateway auth\
  Antigravity 插件支持 Gemini API Key 与自定义网关认证（0.1.1）。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【不移植】[C-161](https://github.com/baocode-dev/baocode/commit/52e189750f92e9db5377a81851cc86b50282a4f2) · chore: release 2.0.16\
  Nexus 版本独立定版，v2.0.16 发布提交不移植。

### 162–211 · 至 BaoCode v2.0.17

- [ ] 【待开始】[C-162](https://github.com/baocode-dev/baocode/commit/b5b291667cce7ff75696578eccd5ca093ef22804) · fix(ui): widen quota popover and add label-bar spacing\
  Claude Plan 额度弹层宽度与标签栏间距，随用量与命令入口任务统一验收。 [T-20](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-163](https://github.com/baocode-dev/baocode/commit/0466543dded23755f42465536e6f56edf68522a6) · fix(editor): load TextMate language configs and support embedded comments for Vue SFCs\
  加载 TextMate 语言配置并支持 Vue SFC 嵌入注释，随编辑器兼容任务核对。 [T-42](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-164](https://github.com/baocode-dev/baocode/commit/44f85451c2aa1f33a6a69f886617442337e3a527) · fix(plugins,antigravity): isolate credentials on demand and sync local CLI auth\
  Antigravity 插件按需隔离凭据并同步本地 CLI 认证，涉及插件凭据库。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-165](https://github.com/baocode-dev/baocode/commit/76e0073a2b358e145d30f5bc8bf9ec5683865cd8) · fix(plugins,codex): avoid account/read timeout blocking quota refresh and fix refreshQuota error reporting (0.2.5)\
  Codex 插件 0.2.5 配额刷新与 account/read 超时修复。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-166](https://github.com/baocode-dev/baocode/commit/e68a7dcc0e954dcc843c6f20121e2e38cbca70ab) · feat(plugins/codex): support /skill discovery/invocation and /goal autonomous mode (0.2.6)\
  Codex 插件 0.2.6 支持 /skill 与 /goal 自治模式。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-167](https://github.com/baocode-dev/baocode/commit/0319a33aa5f392e66fc109988ff3de85bcba3a42) · fix(plugins/codex): allow remote and bypass MCP approvals on Codex 0.179+ (0.2.7)\
  Codex 插件 0.2.7 在 Codex 0.179+ 允许远端与绕行 MCP 审批。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-168](https://github.com/baocode-dev/baocode/commit/cb98f350b5d483dc5a545bede0627b1d2bfeced4) · feat(plugins,antigravity): auto-failover accounts on quota/auth errors without interrupting session (0.1.3)\
  Antigravity 插件 0.1.3 配额或认证失败时自动切换账户且不中断会话。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-169](https://github.com/baocode-dev/baocode/commit/d1ee8c57cd1da096a53eb1822f2eff7952817e5a) · fix(claude): guard swarm history restore on resumed sessions\
  恢复会话时保护 Swarm 历史还原，纳入 Swarm 会话恢复任务。 [T-50](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-170](https://github.com/baocode-dev/baocode/commit/ec0fcf7072117f10ddf716447227b3d091467806) · fix(plugins,antigravity): resumable downloads, scoped CLI errors, and system CLI reuse (0.1.4)\
  Antigravity 插件 0.1.4 断点下载、CLI 错误范围与系统 CLI 复用。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-171](https://github.com/baocode-dev/baocode/commit/b899e880e097927bdfbd471f4b872fb8fa85f351) · fix(plugins,codex): retry failed model list and persist scoped catalog snapshot (0.2.8)\
  Codex 插件 0.2.8 模型列表重试与按账户持久化目录快照。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-172](https://github.com/baocode-dev/baocode/commit/5a479a83e0c5808cbe8ccd48113fa617686f598b) · fix(claude,remote): index plugin sync markers on first page and harden resumed swarm fallback\
  会话索引首页纳入插件同步标记并加固恢复首包的 Swarm 回退，覆盖本地与远程历史分页。 [T-50](#第-4-批--后续功能与可靠性)

- [ ] 【归并】[C-173](https://github.com/baocode-dev/baocode/commit/ec05e53434b5b70d1cdc8e25e418315a937936e2) · Merge pull request #1696 from zkldwxz/fix/swarm-replay-on-resume\
  合并条目，Swarm 恢复历史保护归入 C-169，与 C-172 联验。 对照 [C-169](https://github.com/baocode-dev/baocode/commit/d1ee8c57cd1da096a53eb1822f2eff7952817e5a) · [C-172](https://github.com/baocode-dev/baocode/commit/5a479a83e0c5808cbe8ccd48113fa617686f598b)

- [ ] 【暂缓】[C-174](https://github.com/baocode-dev/baocode/commit/ac57c1bf659d11ce7dc5b436b13be62f81b8fd32) · fix(kernels): avoid quadratic stdin line scanning in host runner\
  内核宿主 stdin 行扫描由二次改为线性，属于 kernels 宿主性能修复。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-175](https://github.com/baocode-dev/baocode/commit/7a0b99c96c78ef7741505ea35986e1fc9d8b178e) · fix(antigravity): fix hydrateStore failure latching and rewind/cancel race\
  Antigravity 插件 hydrateStore 失败锁存与 rewind/cancel 竞态修复。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-176](https://github.com/baocode-dev/baocode/commit/9f0c17a0ec52530726e80b0288de5db6850ffac3) · fix(markdown): paint multi-line block chrome in sliver to eliminate sub-pixel seams\
  多行块级外框改用 sliver 绘制消除亚像素接缝，明暗主题截图核对。 [T-43](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-177](https://github.com/baocode-dev/baocode/commit/f0815c4ec61e36e402ffa0d7aeb49bade6713e5d) · fix(kernels): apply linear stream line scanning to ACP client and antigravity transports\
  ACP 与 Antigravity 插件传输的线性流扫描，依赖 kernels 与插件传输。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-178](https://github.com/baocode-dev/baocode/commit/eefcdf7aff758d8a56d62ab35e89aa483b76a127) · Merge pull request #1699 from miyling/fix/runner-linear-stdin-scan\
  合并条目，内核宿主线性行扫描归入 C-174。 对照 [C-174](https://github.com/baocode-dev/baocode/commit/ac57c1bf659d11ce7dc5b436b13be62f81b8fd32)

- [ ] 【归并】[C-179](https://github.com/baocode-dev/baocode/commit/c63b8af75f9309ed28a8c6fb9526d27d99d77b36) · Merge remote-tracking branch 'origin/main' into fix/antigravity-hydrate-rewind-race\
  合并条目，仅含 origin/main 合入与 VERSION、bundled 资源冲突处理，归入 C-175 与 C-180。 对照 [C-175](https://github.com/baocode-dev/baocode/commit/7a0b99c96c78ef7741505ea35986e1fc9d8b178e) · [C-180](https://github.com/baocode-dev/baocode/commit/9dda1e8a7c45b4c05b25b37ee68b5ac1ca005d16)

- [ ] 【暂缓】[C-180](https://github.com/baocode-dev/baocode/commit/9dda1e8a7c45b4c05b25b37ee68b5ac1ca005d16) · fix(antigravity,kernel): harden rewind queue lifecycle, cancel/startSession races, and conditional readStoreChain\
  Antigravity 插件 rewind 队列生命周期、取消与启动竞态及条件 readStoreChain 加固。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-181](https://github.com/baocode-dev/baocode/commit/8ef9485d6d735d7396663e89f7bb0127a1cb7ea0) · Merge pull request #1700 from miyling/fix/antigravity-hydrate-rewind-race\
  合并条目，Antigravity hydrateStore 与 rewind 修复归入 C-175 与 C-180。 对照 [C-175](https://github.com/baocode-dev/baocode/commit/7a0b99c96c78ef7741505ea35986e1fc9d8b178e) · [C-180](https://github.com/baocode-dev/baocode/commit/9dda1e8a7c45b4c05b25b37ee68b5ac1ca005d16)

- [ ] 【暂缓】[C-182](https://github.com/baocode-dev/baocode/commit/93e50b8217d309214d0470cea446ef6406d106e3) · fix(plugins,antigravity): project readStoreChain snapshots, passthrough filtered extras, bound in-memory chain, and align context usage\
  Antigravity 插件 readStoreChain 快照投影、过滤附加字段与内存上限。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-183](https://github.com/baocode-dev/baocode/commit/fee91cc3fbe35571f7d41a362917eb076d89d682) · Merge pull request #1707 from baocode-dev/fix/store-chain-projection-and-memory\
  合并条目，readStoreChain 投影与内存限制归入 C-182。 对照 [C-182](https://github.com/baocode-dev/baocode/commit/93e50b8217d309214d0470cea446ef6406d106e3)

- [ ] 【待开始】[C-184](https://github.com/baocode-dev/baocode/commit/7a53c11a9e8986c7ad378e7ee19652c4c107b1e4) · fix(theme): harmonize list selection fills, focus fallbacks, and menu hover\
  通用列表选中填充、焦点回退与菜单悬停色统一，与 C-094、C-122 一并截图核对。 [T-21](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-185](https://github.com/baocode-dev/baocode/commit/31ad3e0663b2893e02e3ad3370db457211532ced) · feat(theme): polish Obsidian Indigo dark palette, shadows, and optical rendering\
  Obsidian Indigo 深色调、阴影与光学渲染打磨，等待主题范围确认。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-186](https://github.com/baocode-dev/baocode/commit/c6a2f4403e7ef692c2648456fafbd2e65824d803) · perf(theme): optimize optical rendering, shader lifecycle, and animation repaints\
  Obsidian Indigo 光学渲染、着色器生命周期与动画重绘优化。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-187](https://github.com/baocode-dev/baocode/commit/ec2fb32892db00378c042fe1c6ccae60fb9a9f24) · feat(theme): cover customize name input and stash floating surfaces\
  Obsidian Indigo 覆盖自定义名称输入与 Stash 浮动表面。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-188](https://github.com/baocode-dev/baocode/commit/7ae189835a745f5b945a24e96b8d42b6d3a55013) · feat(theme): polish Obsidian Indigo hairline rims, popovers, tabs, and foregrounds\
  Obsidian Indigo 细边、弹层、标签与前景色打磨。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-189](https://github.com/baocode-dev/baocode/commit/cbce8957d6ee95df4321346ff272b447efe4a06b) · refactor(theme): remove unused rowHoverRim and fallbackColor plumbing and align tab pills\
  移除未用光学管线并对齐标签胶囊，属于 Obsidian Indigo 分支。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-190](https://github.com/baocode-dev/baocode/commit/8022ff553194fc0b42683d310fe82ec6e91a982f) · feat(theme): polish Obsidian Indigo selection, cards, tabs, backdrop, and composer\
  Obsidian Indigo 选中、卡片、标签、背景与输入框打磨。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-191](https://github.com/baocode-dev/baocode/commit/150d40941a28ad9e7a3fc57e017632013bf6e9d0) · chore(theme): align step_clock_test with upstream 30Hz inactive behavior\
  将 StepClock 测试断言对齐上游 30 Hz 行为，跟随 C-158。 对照 [C-158](https://github.com/baocode-dev/baocode/commit/661d8b3d5c61c4d8cd7b45662eedf08ff9c406c6)

- [ ] 【暂缓】[C-192](https://github.com/baocode-dev/baocode/commit/ff8d3a7eea0497f0a42b0668450a9d6f566243ed) · fix(theme): harden optical lifecycle, cache static tab/selection shaders, and unify UI controls\
  Obsidian Indigo 光学生命周期加固、静态标签与选中着色器缓存及控件统一。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-193](https://github.com/baocode-dev/baocode/commit/aeedeb4208e037e6855cc91617959547477b7fa1) · perf(theme): unify deferred GPU retirement queue, cache tab gradients, and guard rest rim shader\
  Obsidian Indigo 统一延迟 GPU 回收队列、缓存标签渐变与静止边框着色器保护。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-194](https://github.com/baocode-dev/baocode/commit/dbadae4554d5db4c0a2caf841dd062fdade90a7a) · fix(theme): align account rows, harden optical theme-off and cache lifecycles\
  Obsidian Indigo 账户行对齐与 theme-off、缓存生命周期加固。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-195](https://github.com/baocode-dev/baocode/commit/90f3965a4ce9311bc22d439e79c395ee9c4d78ac) · feat(theme): unify Obsidian Indigo hover/selection, expand optical rims, and stabilize theme switches\
  Obsidian Indigo 悬停与选中统一、光学边框扩展与主题切换稳定。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-196](https://github.com/baocode-dev/baocode/commit/2471fa729c9a8dd30ea0fb04ce17db91ecbaa348) · fix(theme): unify frosted card gradient across heights and avoid card offscreen boundaries\
  Obsidian Indigo 磨砂卡片渐变跨高度统一并避免离屏边界。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-197](https://github.com/baocode-dev/baocode/commit/d9075e9d0063af1e569d1b686a91e4d48a8d2d43) · feat(theme): promote Obsidian Indigo label to Beta and document maintenance invariants\
  Obsidian Indigo 标记为 Beta 并补充维护约束。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【不移植】[C-198](https://github.com/baocode-dev/baocode/commit/e44fb320e8a04ced7f811d3b6f23e8e41d69aa6f) · fix(link): look names up through the system on Android\
  Android 端 iroh 系统 DNS 解析，带 target_os=android 条件编译，Windows 客户端不涉及。

- [ ] 【暂缓】[C-199](https://github.com/baocode-dev/baocode/commit/076906174c06cab4c096b611e1687ec714d656da) · fix(plugins): preserve inline diffs for plugin file edits\
  插件文件编辑的内联 diff 保留，依赖插件宿主传输。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-200](https://github.com/baocode-dev/baocode/commit/730bb7b336990cc4614fdb0557eb4f6f69875f00) · fix(plugins,antigravity): restore isolated Google credentials (0.1.5)\
  Antigravity 插件 0.1.5 恢复隔离 Google 凭据并刷新随包资源。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-201](https://github.com/baocode-dev/baocode/commit/1cdce7d8c3088a1c138af3cd36dfd98427e1c88c) · style(markdown): render inline code borderless with adaptive warm sand tint\
  文件引用标签与行内代码统一样式，按最终形态与 C-232 一并核对。 [T-43](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-202](https://github.com/baocode-dev/baocode/commit/08b46651fdeefc1294d982bc345aa73d1becd7df) · fix(windows,forge): avoid UI-thread CreateProcessW hangs in StashForge and background subprocesses\
  StashForge 与后台子进程避免在 UI 线程执行 CreateProcessW 卡死，随 Windows 稳定性任务验证。 [T-51](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-203](https://github.com/baocode-dev/baocode/commit/88465e5d914093a179cf6ab3302c52dc71f13b91) · feat(chat): split copy-as-image into standalone TurnFooter button\
  复制图片按钮改为 TurnFooter 独立按钮并保留并发与复制反馈，按最终形态并入本任务。 [T-25](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-204](https://github.com/baocode-dev/baocode/commit/d52bf25e8091e9d7fdebe56a755bc47f9718caf1) · style(theme,markdown): clean light list selection highlights and restore subtle inline code chips\
  浅色主题列表选中高亮与行内代码底纹保留，结合 C-201、C-231、C-232 按最终样式验收。 [T-43](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-205](https://github.com/baocode-dev/baocode/commit/d9ed5cbf76d50af48b94e2050b99a682481ae731) · fix(theme): stabilize optical subtrees and cut Metal VRAM and hover GPU overhead\
  Obsidian Indigo 光学子树稳定、Metal VRAM 与悬停 GPU 开销降低。 [T-29](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-206](https://github.com/baocode-dev/baocode/commit/5656abf5441093001a0effbfbddf250ad64077a0) · fix(antigravity,chat): capture MCP image results and fall back to saved imageFiles\
  MCP 图片结果采集与保存的 imageFiles 回退，补充聊天图片、折叠与工具行展示；Antigravity 插件传输部分随 T-35。 [T-49](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-207](https://github.com/baocode-dev/baocode/commit/7acb49fad883f69bd6a60481a77c31be82760d3f) · fix(bao_agent,chat): spare background tasks and skip stop confirmation on built-in core\
  内置核心停止时保留后台任务并跳过无意义确认，核对 Claude Code 内核与内置核心分支。 [T-47](#第-4-批--后续功能与可靠性)

- [ ] 【归并】[C-208](https://github.com/baocode-dev/baocode/commit/8d91893a47b2ede2975bdabc9b1d7b08cdbf2eda) · Merge remote-tracking branch 'origin/main' into pr1709-obsidian-indigo\
  合并条目，origin/main 合入 Obsidian Indigo 分支并处理 inline_code 与 sidebar 冲突，归入主题批次 C-185 至 C-197、C-205。 对照 [C-185](https://github.com/baocode-dev/baocode/commit/31ad3e0663b2893e02e3ad3370db457211532ced) · [C-205](https://github.com/baocode-dev/baocode/commit/d9ed5cbf76d50af48b94e2050b99a682481ae731) · [C-209](https://github.com/baocode-dev/baocode/commit/4042a2ec8579c3fb33f80303192e8cba5ccf1537)

- [ ] 【归并】[C-209](https://github.com/baocode-dev/baocode/commit/4042a2ec8579c3fb33f80303192e8cba5ccf1537) · Merge pull request #1709 from calonye/feat/obsidian-indigo\
  合并条目，Obsidian Indigo Beta 主题与光学性能改动归入 C-185 至 C-197、C-205，由 T-29 跟踪。 对照 [C-185](https://github.com/baocode-dev/baocode/commit/31ad3e0663b2893e02e3ad3370db457211532ced) · [C-197](https://github.com/baocode-dev/baocode/commit/d9075e9d0063af1e569d1b686a91e4d48a8d2d43) · [C-205](https://github.com/baocode-dev/baocode/commit/d9ed5cbf76d50af48b94e2050b99a682481ae731)

- [ ] 【暂缓】[C-210](https://github.com/baocode-dev/baocode/commit/826e0f94d0ed995089edf951d64c31da625d032a) · chore(plugins,antigravity): bump version to 0.1.6 and refresh bundled assets\
  Antigravity 插件 0.1.6 版本与随包资源更新。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【不移植】[C-211](https://github.com/baocode-dev/baocode/commit/117507ae7895a41910b0257eaf5667104ec569c5) · chore: release 2.0.17\
  Nexus 版本独立定版，v2.0.17 发布提交不移植。

### 212–284 · 至 BaoCode v2.0.18

- [ ] 【待开始】[C-212](https://github.com/baocode-dev/baocode/commit/735c44307144c9a44ee65866bbc43bbd53c334e0) · fix(models): use bundled Antigravity logo for Antigravity account providers\
  Antigravity 账户提供方使用随包图标，随模型选择器图标与标签样式核对。 [T-40](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-213](https://github.com/baocode-dev/baocode/commit/b24a685996aece5c6035516454d792106e422033) · fix(lsp): skip uninstalled rustup proxy shims on PATH\
  跳过 PATH 中未安装组件的 rustup 代理，纳入 LSP 启动修复。 [T-42](#第-4-批--后续功能与可靠性)

- [ ] 【归并】[C-214](https://github.com/baocode-dev/baocode/commit/17ebf9a101c8809947e7c44ef7db1fa1a39e56e9) · Merge pull request #1720 from bestK/fix/antigravity-provider-icon\
  合并条目，Antigravity 账户图标改动归入 C-212。 对照 [C-212](https://github.com/baocode-dev/baocode/commit/735c44307144c9a44ee65866bbc43bbd53c334e0)

- [ ] 【归并】[C-215](https://github.com/baocode-dev/baocode/commit/bf99754324e5a9c4e0bdeabb4cb061b083e31e4a) · Merge pull request #1716 from clddup/fix/plugin-edit-diffs\
  合并条目，插件编辑内联 diff 归入 C-199。 对照 [C-199](https://github.com/baocode-dev/baocode/commit/076906174c06cab4c096b611e1687ec714d656da)

- [ ] 【归并】[C-216](https://github.com/baocode-dev/baocode/commit/7a7ecd1fd4d5b4b3ec2bb21d2fb182a367a24cd0) · Merge pull request #1713 from XUN1973/fix/link-android-system-dns\
  合并条目，Android 系统 DNS 修复归入 C-198。 对照 [C-198](https://github.com/baocode-dev/baocode/commit/e44fb320e8a04ced7f811d3b6f23e8e41d69aa6f)

- [ ] 【待开始】[C-217](https://github.com/baocode-dev/baocode/commit/237c9db20316b7839341fb7e840f3d27bd7e8142) · perf(storage,usage,chat): split binary session index, shard usage costs, and batch cold-start replay\
  拆分二进制会话索引、分片用量成本并批量回放冷启动，测量前后加载耗时；插件传输部分随 T-35。 [T-48](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-218](https://github.com/baocode-dev/baocode/commit/1ab31768a6f951ee6a319416e138c86f98394387) · perf(lsp,remote): optimize LSP lifecycle, workspace consolidation, and reconnect reaping\
  优化 LSP 生命周期、工作区根合并与断线重连回收，覆盖本机与 SSH 远程项目。 [T-48](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-219](https://github.com/baocode-dev/baocode/commit/404b85bbcf3b3c2dcbcf5095c655d02b0e41f345) · feat(orchestrator): add reusable cross-agent orchestrator modes and in-chat swarm collaboration\
  新增跨 Agent 编排模式与对话内 Swarm 协作子系统；上游随后重构为 v2、v3，只评估最终形态。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-220](https://github.com/baocode-dev/baocode/commit/d042dcf2fdc5c49bb41941b0b16afcf1b7c6af7f) · fix(antigravity): steer later-queued prompts once reply finishes behind background tasks\
  Antigravity 插件后台任务期间对后续排队提示的纠偏。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-221](https://github.com/baocode-dev/baocode/commit/1c97de4ef76b96fe64270f4a4a0f894e8f05a19f) · Merge pull request #1723 from bestK/fix/antigravity-later-queue-bg-stall\
  合并条目，Antigravity 排队提示修复归入 C-220。 对照 [C-220](https://github.com/baocode-dev/baocode/commit/d042dcf2fdc5c49bb41941b0b16afcf1b7c6af7f)

- [ ] 【暂缓】[C-222](https://github.com/baocode-dev/baocode/commit/4208e067dfb813b10d291779ff03f926b9fa68eb) · fix(antigravity): reset planner flush watermark on session switch and guard multi-bg wakeups\
  Antigravity 插件会话切换复位 planner 水位与多后台唤醒保护。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-223](https://github.com/baocode-dev/baocode/commit/9a6a96f6d02d9f382689fd7476900119dca89735) · fix(network,kernel): prevent infinite HTTP stalls across model proxy, built-in core, and Claude Code kernel\
  模型代理、内置核心与 Claude Code 内核的 HTTP 请求挂起防护与中断恢复，纳入网络可靠性任务。 [T-46](#第-4-批--后续功能与可靠性)

- [ ] 【跳过】[C-224](https://github.com/baocode-dev/baocode/commit/d7e227986ab8fe8f04f9a724167c0393e059a114) · test: update Antigravity Claude web search test for local fallback\
  仅更新上游 Antigravity 搜索本地回退测试断言，无独立产品行为。

- [ ] 【暂缓】[C-225](https://github.com/baocode-dev/baocode/commit/6c82391e5765befe90e19f2769fe0511e4b96585) · fix(plugins,acp,host): add stall watchdogs, cancel grace teardown, and bounded MCP timeouts\
  插件、ACP 与宿主卡死看门狗、取消宽限与 MCP 超时；看门狗部分随后由 C-277 移除，其余随 T-35 暂缓。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-226](https://github.com/baocode-dev/baocode/commit/711cb051cbb6ca867ca3fae20b840e772ae619aa) · fix(codex): clear finished serverTurnId on sub-turn completion and skip main interrupt during goal check\
  Codex 插件子轮次完成时清除 serverTurnId 并在 goal 检查时跳过主中断。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-227](https://github.com/baocode-dev/baocode/commit/55d75a3cd6efa9be69dbc544722f7c3f06d1680a) · fix(proxy,agent,kernel): detect truncated streams, harden keep-alive timeouts, and add ClaudeCodeKernel turn stall watchdog\
  截断流识别与 keep-alive 超时加固；ClaudeCodeKernel 自动轮次看门狗随后由 C-277 移除，不纳入移植。 [T-46](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-228](https://github.com/baocode-dev/baocode/commit/c6301fc9f0e7a25222fac0c82650e4b1ab27c61b) · fix(windows,diagnostics,ui): recover Windows presentation stalls, guard hidden focus, and dispose HeaderMenuBar popover (T7782BM9)\
  恢复 Windows 展示卡顿、隐藏焦点与 HeaderMenuBar 弹出释放，纳入 Windows 窗口稳定性回归。 [T-51](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-229](https://github.com/baocode-dev/baocode/commit/92e48071dd8e30c14e7881041aa26e4b65867301) · fix(windows,diagnostics): harden QuietView stall gating, Display Power wake, and ResyncContent generation\
  QuietView 卡顿门控、显示电源唤醒与 ResyncContent 代际加固，随 Windows 稳定性一并验证。 [T-51](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-230](https://github.com/baocode-dev/baocode/commit/7d9eae3c6f3c303c1ddf9eaec910f5a300509f10) · feat(orchestrator): collapsible top topology dock, isolated design studio, and archived run replay\
  编排顶部拓扑停靠栏、隔离设计工作室与归档运行回放。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-231](https://github.com/baocode-dev/baocode/commit/51662c658d512ac11dc07dd63d609999a376f7a6) · style(markdown,theme): unify file reference tags with inline code chips\
  文件引用标签与行内代码统一样式，按最终形态与 C-232 一并核对。 [T-43](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-232](https://github.com/baocode-dev/baocode/commit/4b110968b8fb82875e2d9c92700ee5a74a7684e7) · style(markdown): tighten inline-code chip radius and padding\
  收敛行内代码胶囊圆角与内边距，随 C-231 最终样式验收。 [T-43](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-233](https://github.com/baocode-dev/baocode/commit/fb50223e706544b00fb5e9c7fec3c60230a0f36e) · fix(editor): wrap long files without shaping every line\
  长文件折行不再逐行整形，修复超过 5000 行折行失效，按性能与行为回归。 [T-42](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-234](https://github.com/baocode-dev/baocode/commit/4cc19ebfab869ec51fedaa4a52473aa0e149bc4c) · refactor(orchestrator): single-row editable header with text actions and full-bleed dot-grid\
  编排单行可编辑标题、文本动作与全幅点阵背景。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-235](https://github.com/baocode-dev/baocode/commit/8f71298641bc2be2178a02b55a94a427d90698ff) · fix(markdown): upgrade markdown to 7.4.0 and eliminate quadratic link/regex stalls\
  markdown 升级至 7.4.0 消除链接与正则二次复杂度卡顿，测量长文渲染耗时。 [T-43](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-236](https://github.com/baocode-dev/baocode/commit/593673e469b7c71da42da841ff1bd91acd7fadcd) · fix(orchestrator): restore raised ThicknessBorderDecoration glass-pill texture on design-mode nodes\
  设计模式节点玻璃胶囊边框纹理。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-237](https://github.com/baocode-dev/baocode/commit/69830c0daa9da1c248d43ddc379da46439f8dd99) · feat(orchestrator): stacked agent-icon capsule pill before conversation title in header\
  标题前堆叠 Agent 图标胶囊。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-238](https://github.com/baocode-dev/baocode/commit/2a066af34a89f1303fa22d849694f4eabb8239e8) · fix(orchestrator): sub-pixel measured port alignment and smart 4-side edge routing\
  画布端口亚像素测量对齐与四边智能路由。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-239](https://github.com/baocode-dev/baocode/commit/0f5de20ce8bd9b7b763796804dcc1c75b28884de) · polish(orchestrator): flat restrained header capsule with equal concentric outer spacing\
  标题胶囊扁平化与同心外间距。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-240](https://github.com/baocode-dev/baocode/commit/dc808ff95913405450aa76c737e51e0489e46dee) · polish(chat): shorten user bubble collapse fade mask and remove bottom chevron\
  用户消息气泡折叠淡出遮罩缩短并移除底部箭头，纳入聊天样式回归。 [T-44](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-241](https://github.com/baocode-dev/baocode/commit/c98d734031b24f8b8a4a694ae2c54665c7456a5b) · feat(chat): collapse thinking sections by default while streaming\
  流式期间默认折叠思考区段，验证展开状态与滚动保持。 [T-44](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-242](https://github.com/baocode-dev/baocode/commit/75338fc22698649b46a86de1fa98114890133994) · fix(orchestrator): cascade stop, immediate dispatch, sidebar isolation, worker resume & compact message blocks\
  级联停止、即时分派、侧栏隔离、工作者恢复与紧凑消息块。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-243](https://github.com/baocode-dev/baocode/commit/b67e8d5a94f367b2e4a90465d21352d5cd187e00) · fix(plugins/codex): pass real bypassPermissions to local plugins and remove redundant sandbox/approval settings (0.2.9)\
  Codex 插件 0.2.9 传递真实 bypassPermissions 并移除冗余沙箱与审批设置。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-244](https://github.com/baocode-dev/baocode/commit/25f86c980ca5b5dc61c5cf6c950e994767b3f83f) · fix(orchestrator): enforce mandatory team delegation in coordinator prompt and reset idle turn\
  强制团队分派协调者提示与空闲轮次复位。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-245](https://github.com/baocode-dev/baocode/commit/148335c296cb6494310a59191e7c0508dc1a33f0) · feat(usage): fold overflowing subagent tabs in context growth card\
  上下文增长卡折叠溢出子代理标签，随用量面板优化验证。 [T-54](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-246](https://github.com/baocode-dev/baocode/commit/5e0778835754f489ee94a8686d699b00c312b87b) · fix(markdown): work around flutter_math_fork \operatorname before \left\
  规避 flutter_math_fork operatorname 与 left 组合解析问题，纳入公式回归。 [T-43](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-247](https://github.com/baocode-dev/baocode/commit/157708a06f594d295a651a628903eb73aee13ead) · feat(chat,orchestrator): plain-text step rows, grouped peer messages, hover edit & unified fold styling\
  纯文本步骤行、分组同伴消息、悬停编辑与统一折叠样式；与编排强耦合，只按最终形态评估。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-248](https://github.com/baocode-dev/baocode/commit/c554299449ba27b52ff44160aea33168f80dfc64) · fix(plugins): align account quota grid full-width and compact two-column layout\
  插件账户额度网格铺满宽度与紧凑双列布局，属于插件账户 UI。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-249](https://github.com/baocode-dev/baocode/commit/868b6c6f05fdbdc43fe9bb11f196278d81b1deeb) · fix(orchestrator): allow deleting modes, tone down create action, and stop running swarm when coordinator is idle\
  支持删除模式、弱化新建动作并在协调者空闲时停止 Swarm。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-250](https://github.com/baocode-dev/baocode/commit/4c8ed3d8ce2556a456e21a0677883e8ea3cc04ce) · feat(sidebar): show hover-scrolling plain-text last user message in priority popover\
  侧栏优先弹层显示可悬停滚动的最近用户消息纯文本摘要，纳入侧栏导航任务。 [T-59](#第-5-批--产品体验适配)

- [ ] 【暂缓】[C-251](https://github.com/baocode-dev/baocode/commit/4ca93d1b7d0daa3b3dbb636d87fdb99d95a405b3) · fix(orchestrator): suppress turn summary footers and work folds in member chats while active\
  成员对话活动期间隐藏轮次总结与工作折叠。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-252](https://github.com/baocode-dev/baocode/commit/392a8b9958d9198d6d51732cfaf57c2179600412) · feat(sidebar): wrap neutral project chips, scope to capped list, and autofocus priority search\
  中性项目筛选标签折行、限定在截断列表内并自动聚焦优先搜索。 [T-59](#第-5-批--产品体验适配)

- [ ] 【暂缓】[C-253](https://github.com/baocode-dev/baocode/commit/46e0f8aec92ec62ba2ffb6257d0b53afcfee69a3) · fix(orchestrator): auto-save draft when switching mode in design studio and add minimal canvas zoom slider\
  设计工作室切换模式自动保存草稿并增加画布缩放滑杆。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-254](https://github.com/baocode-dev/baocode/commit/b13415e81dd026fc31ce5998f31a2b6ed81b25fa) · fix(orchestrator): simplify canvas zoom controls to percentage and icon+label reset button\
  画布缩放控件简化为百分比与图标重置按钮。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-255](https://github.com/baocode-dev/baocode/commit/eed07434d8c8e1bad7e87a8e73c871bbaa41ada4) · fix(orchestrator): remove border and background from canvas zoom percentage and reset control\
  移除缩放百分比与重置控件的边框和背景。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-256](https://github.com/baocode-dev/baocode/commit/9a6486ce2244a2c59453a62a0ed31d5d71bde95d) · fix(orchestrator): harden prompts and tool guards against fabricated interventions and premature completion\
  加固提示与工具守卫，防止伪造干预和提前完成。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-257](https://github.com/baocode-dev/baocode/commit/013840c8107ecd4120999ffabe27f50ee3b995b3) · fix(orchestrator): keep canvas node drag 1:1 across zoom scales and sweep running borders\
  画布节点跨缩放比例 1:1 拖动与运行边框扫掠。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-258](https://github.com/baocode-dev/baocode/commit/d391d2c1466744c36b15cb6dc46cd9fafe7c8634) · feat(sidebar): polish priority popover with glass pills, exclusive project filter, and instant hover scroll\
  优先弹层玻璃胶囊样式、排他项目筛选与即时悬停滚动，随本任务截图验收。 [T-59](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-259](https://github.com/baocode-dev/baocode/commit/3e143be446f76ffb27ce8ba3dbd92b158fcbd1c8) · fix(markdown): sync IME transform on layer composition when editor moves\
  编辑器移动时同步 IME 组合层变换，验证中文输入法候选定位。 [T-43](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-260](https://github.com/baocode-dev/baocode/commit/74e0e22a1e5f02efef34972e1c047f00b03d6feb) · feat(scm): add inline discard action on commit panel rows\
  提交面板行内放弃操作，与仓库重扫一并验收确认提示与失败反馈。 [T-41](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-261](https://github.com/baocode-dev/baocode/commit/3f7c33581112f97f06d531400b5d9672179f71c3) · fix(sidebar): left-align footer settings gear when alone\
  底部设置齿轮单独出现时左对齐，纳入侧栏底部布局核对。 [T-59](#第-5-批--产品体验适配)

- [ ] 【暂缓】[C-262](https://github.com/baocode-dev/baocode/commit/7727936b5c3c9761c4710cb78222d82e6b1b7d1e) · feat(orchestrator): reuse composer model & effort cascading picker in canvas node editors\
  画布节点编辑器复用输入框模型与思考档位级联选择器。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-263](https://github.com/baocode-dev/baocode/commit/9d83dd45ecb1b674e8e9c51718b4be978efd2ad7) · feat(ui): add smooth spin feedback to refresh action buttons\
  刷新动作按钮增加平滑旋转反馈，覆盖各面板与插件页面（插件专属部分随 T-35）。 [T-54](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-264](https://github.com/baocode-dev/baocode/commit/c567137852bf4fa6fa52bb5263d3a3382d1f5669) · fix(terminal): add refresh action to background task terminal preview\
  后台任务终端预览增加刷新动作，随刷新反馈一并验收。 [T-54](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-265](https://github.com/baocode-dev/baocode/commit/f6c3c64a3396cb225befbd54eb6f0d389dbf1244) · feat(orchestrator): add smooth light enter/exit transition animations\
  编排进入与退出轻量过渡动画。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-266](https://github.com/baocode-dev/baocode/commit/99e8914622394be2d1c834faad517d38fdec4c53) · feat(sidebar): expand solo footer settings button and equalize footer padding\
  单独底部设置按钮展开并统一底部内边距，随本任务布局验收。 [T-59](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-267](https://github.com/baocode-dev/baocode/commit/8bb46f01a87a10bbe1954baa9db69d3807d395ab) · feat(sidebar): add instant hover scroll for thread titles and tree connector lines for child threads\
  线程标题即时悬停滚动与子线程树连接线，纳入侧栏树形导航验收。 [T-59](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-268](https://github.com/baocode-dev/baocode/commit/d4525ed245217fac99a45cf7cca4caef54abb398) · fix(ui): preserve in-flight update and install states across view navigation\
  页面切换时保留进行中的更新与安装状态，验证返回后不丢进度。 [T-54](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-269](https://github.com/baocode-dev/baocode/commit/2254923fd95abf6422c2d299c95bd2be1e93b925) · fix(plugins): propagate proxy settings across runtime, installer, remote MCP, and gallery\
  插件代理设置传播到运行时、安装器、远端 MCP 与插件市场，依赖插件宿主。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-270](https://github.com/baocode-dev/baocode/commit/e61cabe92ff26885229f8e67c8bc33f0fb41b238) · test: fix stale quota timestamp and context menu scrolling assertions\
  仅同步配额时间戳与上下文菜单滚动测试断言，无独立产品行为，随插件账户与设置界面测试维护。 对照 [C-155](https://github.com/baocode-dev/baocode/commit/7aa04080eef396df5165a437dff92666b4a9d104) · [C-278](https://github.com/baocode-dev/baocode/commit/3150d198ef4bfa7865496d38f1bb3501b79d82d8)

- [ ] 【待开始】[C-271](https://github.com/baocode-dev/baocode/commit/7ce25caae09d1ddff289d04151494b062d847df1) · fix(sidebar): align footer row corner radius with list rows\
  底部行圆角与列表行对齐，纳入侧栏样式截图。 [T-59](#第-5-批--产品体验适配)

- [ ] 【跳过】[C-272](https://github.com/baocode-dev/baocode/commit/775046fccfc462422d123ba015105b2b112781d1) · chore: release 2.0.18\
  发布 2.0.18 后立即由 C-273 撤回，成对记录无净变化。 对照 [C-273](https://github.com/baocode-dev/baocode/commit/30850cb1fa139a220a70037d3e9b4d407c682ea1)

- [ ] 【跳过】[C-273](https://github.com/baocode-dev/baocode/commit/30850cb1fa139a220a70037d3e9b4d407c682ea1) · Revert "chore: release 2.0.18"\
  撤回 C-272 的 2.0.18 发布提交，最终发布见 C-284。 对照 [C-272](https://github.com/baocode-dev/baocode/commit/775046fccfc462422d123ba015105b2b112781d1) · [C-284](https://github.com/baocode-dev/baocode/commit/bee85b3c2c06617d7336094860cca5098c1b1cac)

- [ ] 【待开始】[C-274](https://github.com/baocode-dev/baocode/commit/21dcdd84571e790c50fc8d0a436da6322880c283) · fix: resolve startup SVG crash, chat session/layout regressions, Windows console popups, and Design Studio question stalls\
  启动 SVG 校验与损坏缓存自愈、聊天会话与 IDE 布局生命周期修复（含 ChatHistoryView 对已释放会话的监听器保护与主窗口历史加载浮层卸载）；插件账户刷新、内核隐藏控制台与设计工作室部分分别随 T-35、T-60。 [T-52](#第-4-批--后续功能与可靠性)

- [ ] 【跳过】[C-275](https://github.com/baocode-dev/baocode/commit/a87734a3884e463d0b2428b7859d2f30dffc5fdc) · fix(kernel,antigravity): pause stall watchdogs while background tasks are running\
  后台任务期间暂停轮次看门狗的改动随后由 C-277 整体移除，无最终净变化。 对照 [C-277](https://github.com/baocode-dev/baocode/commit/0a723f61aa88227f4a77b84c8ead63d370eb2ad5)

- [ ] 【跳过】[C-276](https://github.com/baocode-dev/baocode/commit/ad3097e72fc9b8b9611f6c0f6cde1bc1705c8727) · fix(chat,kernel): simplify slow-response indicator and localize timeout notices\
  慢响应提示与超时提示本地化被 C-277 撤销，无最终净变化。 对照 [C-277](https://github.com/baocode-dev/baocode/commit/0a723f61aa88227f4a77b84c8ead63d370eb2ad5)

- [ ] 【跳过】[C-277](https://github.com/baocode-dev/baocode/commit/0a723f61aa88227f4a77b84c8ead63d370eb2ad5) · fix(kernel): remove automatic turn stall watchdogs across kernels\
  移除 C-225、C-227、C-275、C-276 引入的自动轮次看门狗与提示；Nexus 不移植该方案，保留 C-223、C-227 的 HTTP 卡死、流截断与保活超时修复。 对照 [C-225](https://github.com/baocode-dev/baocode/commit/6c82391e5765befe90e19f2769fe0511e4b96585) · [C-227](https://github.com/baocode-dev/baocode/commit/55d75a3cd6efa9be69dbc544722f7c3f06d1680a)

- [ ] 【暂缓】[C-278](https://github.com/baocode-dev/baocode/commit/3150d198ef4bfa7865496d38f1bb3501b79d82d8) · feat(usage): refine plugin accounts quota display and enable raw content by default\
  用量页插件账户额度展示优化与原始内容默认显示，依赖插件账户数据。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-279](https://github.com/baocode-dev/baocode/commit/6c2d75b41aa78b5963dadb9e5223ce933f23619e) · feat(orchestrator): rebuild orchestrator v2 on SessionTools with .scheduler canvas and runtime dock\
  编排 v2 基于 SessionTools 与 .scheduler 画布和运行时停靠栏重建，已被 v3 取代，仅按最终形态评估。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-280](https://github.com/baocode-dev/baocode/commit/75a717e3c813e6661f90f381fc427f012a39aae7) · fix(chat,markdown): prevent UI hangs on huge pastes and auto-heal oversized drafts\
  超大粘贴与历史草稿立即转入 PasteStore 并在启动时自动瘦身，验证输入不卡顿与草稿恢复。 [T-45](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-281](https://github.com/baocode-dev/baocode/commit/ce750c3f3394da36940db37c7a90cb5ba2a46c19) · feat(orchestrator): rebuild orchestrator on event-sourced board with compact swarm dock\
  编排改为事件溯源 board.jsonl 与紧凑 Swarm 停靠栏，并移除 v1、v2 旧概念，按最终形态评估。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-282](https://github.com/baocode-dev/baocode/commit/c2faeea71e1759504515306096680a3666a63253) · fix(bao_agent): raise auxiliary quickQuery max_tokens floor for custom reasoning models\
  内置核心辅助 quickQuery 对自定义推理模型上调 max_tokens 下限，与 C-085 同属输出上限调整。 [T-34](#第-6-批--暂缓与独立试点)

- [ ] 【暂缓】[C-283](https://github.com/baocode-dev/baocode/commit/52e900322140598be7c33227ad565cf4c987b604) · fix(orchestrator,chat): harden v3 engine, align dock and peer message UI, and fold swarm/orchestrator steps\
  编排 v3 引擎加固、停靠栏与同伴消息 UI 对齐、Swarm 与编排步骤折叠。 [T-60](#第-6-批--暂缓与独立试点)

- [ ] 【不移植】[C-284](https://github.com/baocode-dev/baocode/commit/bee85b3c2c06617d7336094860cca5098c1b1cac) · chore: release 2.0.18\
  Nexus 按自有候选和安装包独立定版，v2.0.18 发布提交不移植。

### 285–322 · v2.0.18 后续

- [ ] 【跳过】[C-285](https://github.com/baocode-dev/baocode/commit/a95ec7a7cc1f5c7b01ce99c5c7b7aebc86084c27) · fix(markdown): brace the long-press focus check (#1739)\
  仅补花括号的静态检查修复，无行为变化，沿用 C-129、C-151 口径；Nexus 对应判断已为单行写法，不触发该规则。

- [ ] 【待开始】[C-286](https://github.com/baocode-dev/baocode/commit/25b73ab83318deb2355733007e5ab51981b03c32) · feat(claude-code): 支持按 SSH 服务器切换 Claude Code CLI 自动更新渠道及手动检查更新 (#1692)\
  按 SSH 主机切换 Claude Code CLI 更新渠道并支持手动检查更新，含协议 v15 旧服务端降级与渠道原子持久化，纳入 SSH 主机 CLI 更新任务。 [T-56](#第-4-批--后续功能与可靠性)

- [ ] 【不移植】[C-287](https://github.com/baocode-dev/baocode/commit/3fecfcab7a77875f9e55ee38181ef6f0cd9ec1d3) · ci: open and close an issue when nightly checks fail (#1736)\
  夜间检查失败自动开关 issue 属于上游 CI 流程，Nexus 维护自有工作流。

- [ ] 【不移植】[C-288](https://github.com/baocode-dev/baocode/commit/bc570417e5bfab6789c74b8f4ef23e59283fdf23) · fix(screen): auto-reset stale macOS Accessibility TCC entries and sync permission grants live (#1729)\
  macOS 辅助功能 TCC 权限自动重置与实时同步，仅涉及 macOS。

- [ ] 【不移植】[C-289](https://github.com/baocode-dev/baocode/commit/1e90165c9e5bb8a69262aaae4fb933c22f093268) · fix(screen): fallback to software H264 decoder when hardware start fails (#1737)\
  Android 端 H264 解码器硬件启动失败回退，属于手机采集端，Nexus 未包含 bao_screen。

- [ ] 【归并】[C-290](https://github.com/baocode-dev/baocode/commit/f3cb3ee84af00f4203c171fa56a7b22bc0a695a3) · chore: format chat_history_view.dart and remote_services.dart on main (#1740)\
  格式整理，无独立行为；涉及文件分别由 C-217、C-218 修改。 对照 [C-217](https://github.com/baocode-dev/baocode/commit/237c9db20316b7839341fb7e840f3d27bd7e8142) · [C-218](https://github.com/baocode-dev/baocode/commit/1ab31768a6f951ee6a319416e138c86f98394387)

- [ ] 【待开始】[C-291](https://github.com/baocode-dev/baocode/commit/897190271e207380152eba5b6ed98281f8cec3a4) · feat(images): show channel, model, and masked subscription account on image steps (#1730)\
  图片步骤显示渠道、模型与脱敏订阅账号，避免泄露完整账号信息。 [T-49](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-292](https://github.com/baocode-dev/baocode/commit/6aefc6c4e628a5e496fae42efff1bc5be0279de6) · fix(editor): focus the editor on tab click so Ctrl+/ comments (#1726)\
  点击编辑器标签后恢复焦点以响应 Ctrl+/ 等快捷键，纳入编辑器交互回归。 [T-42](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-293](https://github.com/baocode-dev/baocode/commit/a309ad1c350d77c013f77c3a42e63218c5eaa133) · feat(chat): add Open action to selection menu when selected text is a link (#1724)\
  选中链接时在文本选择菜单提供打开动作，核对链接解析与性能。 [T-44](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-294](https://github.com/baocode-dev/baocode/commit/0bf67515f98c55bb617eeef4da1deabd329c64ab) · fix(terminal,remote): resolve remote terminal file links on the host's OS (#1725)\
  远端终端文件链接按目标主机操作系统解析，修复 WSL 与 POSIX 路径和 Windows 规则混用，纳入 SSH 与远端终端任务。 [T-58](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-295](https://github.com/baocode-dev/baocode/commit/5c041bd319898d89f29427339d7cbeb2f86f8522) · fix(kernels): fix Antigravity account sync/cleanup and Codex MCP collision (#1738)\
  Antigravity 插件账户同步与清理、Codex MCP 冲突修复。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【归并】[C-296](https://github.com/baocode-dev/baocode/commit/b715eedc915339324d78317e67badc00f6aa07b9) · chore: format workspace.dart on main (#1749)\
  格式整理，无独立行为；workspace.dart 由 C-280 修改。 对照 [C-280](https://github.com/baocode-dev/baocode/commit/75a717e3c813e6661f90f381fc427f012a39aae7)

- [ ] 【待开始】[C-297](https://github.com/baocode-dev/baocode/commit/c590a8d2a309bb596dd09416a722debd90216120) · fix(chat): hide plain code block copy button background until hovered (#1744)\
  纯文本代码块复制按钮背景悬停或复制后显示，纳入消息渲染细节回归。 [T-44](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-298](https://github.com/baocode-dev/baocode/commit/3fcfa762cebd5be099a2c7c9b6c3138c61849732) · fix(usage): add spacing between output and duration columns (#1745)\
  用量列表输出与耗时列增加间距，纳入用量面板截图核对。 [T-54](#第-4-批--后续功能与可靠性)

- [ ] 【不移植】[C-299](https://github.com/baocode-dev/baocode/commit/36c89fb8b557a9c8fc8a095abe6cbbf3ea3b1f9b) · fix(browser): detect Helium browser native messaging host on Linux (#1747)\
  Linux Helium 浏览器原生消息宿主检测，Windows 交付不涉及。

- [ ] 【待开始】[C-300](https://github.com/baocode-dev/baocode/commit/b6aefd224d73b79a4249a283df1f57ddf847732b) · feat(chat): support double-Esc to stop a running turn (#1748)\
  双击 Esc 停止运行中的轮次，验证按键时序边界与已有单次取消行为。 [T-44](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-301](https://github.com/baocode-dev/baocode/commit/dc4e97d3dc52fe762b8e623bb339dfb596468a97) · fix(chat): ignore bare empty [next-button] tokens on suggestion lines (#1750)\
  补充空 next-button 标记的忽略边界，与 C-055 一同在回复建议解析中回归。 [T-03](#第-1-批--首轮局部修复)

- [ ] 【待开始】[C-302](https://github.com/baocode-dev/baocode/commit/9a3702a6a40801a4bf23cd9e0320db678c998a0a) · fix(grid): align pane tab count and reveal active tab (#1731)\
  分栏面板标签计数纳入当前会话并滚动揭示活动标签、点击未聚焦面板聚焦，纳入工作区面板任务。 [T-53](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-303](https://github.com/baocode-dev/baocode/commit/ee98fce87e9bb31ff0bfd5c386cad577d76ddd8e) · feat(sidebar): add an optional folder tree for local projects (#1703)\
  本地项目可选文件夹树视图，覆盖未分组、单文件夹归类与状态聚合。 [T-59](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-304](https://github.com/baocode-dev/baocode/commit/c5410e7b5acdb0c1c65269691945bddbbfd99625) · fix(ide): expose editorHasDocumentFormattingProvider keybinding context (#1751)\
  暴露格式化上下文键，覆盖有与无格式化器的编辑器语言。 [T-42](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-305](https://github.com/baocode-dev/baocode/commit/16266c52696a925c2823f9ffc412946529f37c1a) · fix(sidebar): keep active selection when opening and closing context menu (#1752)\
  打开和关闭上下文菜单时保持当前选中，纳入侧栏交互回归。 [T-59](#第-5-批--产品体验适配)

- [ ] 【暂缓】[C-306](https://github.com/baocode-dev/baocode/commit/93611ff2c887f981a3db357b1c2f15407dd8765c) · fix(plugins): prevent ENOENT saving Antigravity and Codex accounts on Windows (#1727)\
  插件账户在 Windows 保存 ENOENT 修复，依赖插件账户文件。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【不移植】[C-307](https://github.com/baocode-dev/baocode/commit/58e3a12acfd7fb829e43530fb8eb51e7cbaa11f1) · fix(models): prevent Linux fallback secret store from wiping keys (#1742)\
  Linux 凭据回退存储修复，Windows 客户端使用 DPAPI 路径。

- [ ] 【待开始】[C-308](https://github.com/baocode-dev/baocode/commit/ceb53d47f34077a1e12b798fef55bbd9b2702ed1) · fix(bots): preserve queued group wakeup and writesFirst on reload (#1741)\
  Bot 群 reload 后保留排队唤醒、writesFirst、chatOnly 与 proactive，纳入 Bot 回归。 [T-47](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-309](https://github.com/baocode-dev/baocode/commit/700d0e87d580843ae074d1789bf90135a283131f) · fix(remote): keep SSH password handler active across multi-window closes (#1754)\
  多窗口关闭期间保持 SSH 密码处理器存活，与远端终端链接修复一并验收。 [T-58](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-310](https://github.com/baocode-dev/baocode/commit/698927b226c842215f5d13b0d0b667c1df757222) · fix(chat): handle Windows backslash dirs and unindexed folders in @ mentions (#1755)\
  修复 Windows 反斜杠目录与未索引文件夹的 @ 提及，覆盖本地与远程项目。 [T-45](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-311](https://github.com/baocode-dev/baocode/commit/b380c3b09ed0390f02627251c57663771e43f0a9) · fix(chat): dismiss model picker overlay when switching conversations (#1743)\
  切换对话时关闭模型选择器浮层，纳入模型选择器交互回归；插件账户选择器部分随 T-35。 [T-40](#第-5-批--产品体验适配)

- [ ] 【待开始】[C-312](https://github.com/baocode-dev/baocode/commit/4a7b9c4c1c54b35a1d3acb97373f5edd016e3860) · fix(models): map Fable tier to ANTHROPIC_DEFAULT_FABLE_MODEL (#1753)\
  Fable 档位环境变量映射与设置守护属于模型环境兼容，与 C-005、C-067、C-101 一并核对。 [T-10](#第-3-批--模型与远端兼容)

- [ ] 【不移植】[C-313](https://github.com/baocode-dev/baocode/commit/c8fcc8990e239751ba61da2b774bd5d3d51ffeb7) · fix(linux): keep custom titlebar draggable behind quick pick and dialogs (#1756)\
  Linux 自绘标题栏在快速输入与弹窗后的拖动修复；Windows 标题栏由系统命中测试负责拖动且当前无对应 `IdeModal` 实现，不移植。

- [ ] 【待开始】[C-314](https://github.com/baocode-dev/baocode/commit/6d4614959714e6a04e062df26695441f1178436d) · fix(chat): prevent inline math clipping inside markdown table cells (#1757)\
  修复表格单元格内行内公式被裁剪，覆盖表格与公式组合。 [T-43](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-315](https://github.com/baocode-dev/baocode/commit/b3abc3c52c32963aa37fe01ce305c6b556a8e405) · feat(workspace): support dragging pane tabs out to split (#1683)\
  支持将面板标签拖出拆分，覆盖水平拖拽与标题带边界。 [T-53](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-316](https://github.com/baocode-dev/baocode/commit/85daa2c208bd4b143b03b9e2c1eda994ec43fd80) · fix(chat): focus side-panel code editor on first click (#1761)\
  侧栏代码编辑器首次点击聚焦，与编辑器焦点链一并验证。 [T-42](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-317](https://github.com/baocode-dev/baocode/commit/c8e765f6b1098f8a9e3de03a34a494e006bc927d) · fix(kernel,sessions): enable todo tools env and add effort/goal support to session tools (#1759)\
  会话工具加入 todo 工具环境变量与 effort、goal 参数支持，覆盖内置核心与 Claude Code 传输。 [T-47](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-318](https://github.com/baocode-dev/baocode/commit/c0ecf8c7369b0049dd75e0d9dc2849b93883aec7) · fix(codex,chat): opt in to extra credits after 5h limit and fold single-step work (#1766)\
  五小时额度用尽后可选使用额外点数并折叠单步工作，验证本地选号与服务端拒绝、429 冷却；单步折叠随聊天任务复核。 [T-57](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-319](https://github.com/baocode-dev/baocode/commit/f3f0b8c3b8af90186cba2bec200d69a38dcc7f45) · fix(ui): add Linux CJK font fallback and format elapsed durations (#1764)\
  运行耗时统一格式并带负值防护；Linux CJK 字体回退部分不移植。 [T-54](#第-4-批--后续功能与可靠性)

- [ ] 【待开始】[C-320](https://github.com/baocode-dev/baocode/commit/2280b14d3c1f6a11d89f4ef5f23f63424dbc9bd0) · fix(chat): highlight PHP code blocks without <?php prefix (#1762)\
  无 PHP 开标签前缀的代码块高亮，排除 XML 字面量误判，随语法高亮任务核对。 [T-43](#第-4-批--后续功能与可靠性)

- [ ] 【暂缓】[C-321](https://github.com/baocode-dev/baocode/commit/2165ef11e84b89612edc0b8cf115eec5263395b0) · fix(plugins): enable Bun --smol and cap plugin host memory growth (#1765)\
  插件宿主启用 Bun --smol 并限制内存增长，依赖插件进程管理。 [T-35](#第-6-批--暂缓与独立试点)

- [ ] 【待开始】[C-322](https://github.com/baocode-dev/baocode/commit/f126feb0db2b5d16776906bc453e2aef89bcd362) · fix(link): keep the way open to a phone gone quiet (#1712)\
  手机后台冻结时保持连接：每 15 秒发送保活包（最多十分钟）并告知桌面可达地址，纳入手机远控链路任务。 [T-55](#第-4-批--后续功能与可靠性)
