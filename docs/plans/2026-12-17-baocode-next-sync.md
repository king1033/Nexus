# BaoCode 下一轮同步工作台账

**状态：已完成范围评估，施工待开始。** 2026-12-19 完成增量评估，保留原 6 批方案。首轮按第 1 至 3 批推进，第 4、5 批跟踪后续适配，第 6 批列出恢复条件。

## 上游来源

- 固定范围从 `70af725c73980ed3be46ca9c5ab6dd76142fbe3c` 到 `1be35ce1ecf48ba534255c69ca4199bb5d698bdb`，共 123 条提交，其中 19 条为合并提交。提交序号按 Compare 顺序。C-023 和 C-097 分别是上游 v2.0.13 与 v2.0.14，C-098 至 C-123 为后续提交。截至 2026-12-19，最新正式版仍为 v2.0.14。[上游比较](https://github.com/baocode-dev/baocode/compare/70af725c73980ed3be46ca9c5ab6dd76142fbe3c...1be35ce1ecf48ba534255c69ca4199bb5d698bdb) · [正式版](https://github.com/baocode-dev/baocode/releases/tag/v2.0.14)
- 原评估截点为 `6bcca7c233f4af9979b87860dc8233137b988107`，共 105 条提交。本次新增 C-106 至 C-123 共 18 条，其中 1 条合并提交；原编号不变。[原比较](https://github.com/baocode-dev/baocode/compare/70af725c73980ed3be46ca9c5ab6dd76142fbe3c...6bcca7c233f4af9979b87860dc8233137b988107) · [增量比较](https://github.com/baocode-dev/baocode/compare/6bcca7c233f4af9979b87860dc8233137b988107...1be35ce1ecf48ba534255c69ca4199bb5d698bdb)
- Nexus 当前核对基线为 `8a7930111ee68a814fa935b3f0413198f4106ea2`，原评估基线为 `45c170e961397e10ff57d466de9876ee3d7df9f4`。期间的文档和旧发布链路清理未完成本轮移植任务。上一轮整轮核对截点仍为 `70af725c`，`725b1d68` 仅作为手机远控专项对照。Nexus 与 BaoCode 各自定版。[上游基线](../../ROADMAP.md#上游基线) · [上一轮台账](2026-12-02-baocode-full-port.md#上游来源)

## 执行与验收

- 共 40 项施工任务，其中首轮（第 1 至 3 批）15 项，覆盖 16 条上游提交及 Nexus 版本一致性修复；第 4 批 10 项，跟踪 33 条功能或可靠性改动；第 5 批 7 项，跟踪 22 条产品适配；第 6 批 8 项，14 条提交以暂缓为主要处置；其余 38 条按不移植、归并或跳过处理。提交数量按主要处置去向统计，跨任务引用和部分暂缓范围不重复计数。
- `C` 指上游提交，`T` 指施工任务，`V` 指验收任务。提交条目反链至所属施工批次，可按编号定位。状态优先原位更新，带日期的进展与验收结果追加在原任务下，记录环境、对象、通过与未验范围、证据链接。复选框在任务完成时勾选，仅给完成标题加删除线。
- 首轮 Windows 候选核对安装 ID、`nexus://`、`nexus.cmd`、默认数据目录、扩展公钥与黄色「Nexus」标签组的共享和撤销。安装包验收绑定构建 SHA 与 EXE 哈希，SSH 和手机记录实际测试环境。[移植工作流](../../workflows/development-workflow.md#上游移植与台账) · [Windows 候选包验收](../../workflows/development-workflow.md#windows-候选包验收)
- 原评估时已复现版本一致性测试失败，manifest 为 `2.0.13+46`，运行时常量为 `2.0.12+45`。原回复建议和图片引用定向测试共 29 项通过。2026-12-19 增量评估核对了 GitHub 提交补丁及当前 Nexus 源码，版本不一致仍存在；本次未开展移植或复跑工程测试。施工后的验证结果随各任务回写。[版本测试](../../test/update/version_test.dart) · [回复建议测试](../../test/chat/reply_suggestions_test.dart) · [图片引用测试](../../test/chat/image_references_test.dart)

## 按批次查看任务

[1](#第-1-批--首轮局部修复) · [2](#第-2-批--windows-候选兼容) · [3](#第-3-批--模型与远端兼容) · [4](#第-4-批--后续功能与可靠性) · [5](#第-5-批--产品体验适配) · [6](#第-6-批--暂缓与独立试点) · [逐提交台账](#逐提交台账)

### 第 1 批 · 首轮局部修复

- [ ] 【待开始】SSH 订阅错误分类 · T-01 · 来源 [C-024](https://github.com/baocode-dev/baocode/commit/01ed213de48b5b09f3234ae1ef0e04017bd524a9)\
  【待验证】V-01-01 · 403 组织停用保留原错误，普通未登录仍提示登录，其他 403 不误判。使用隔离夹具核对三个分支。

- [ ] 【待开始】内置代理停止原因 · T-02 · 来源 [C-043](https://github.com/baocode-dev/baocode/commit/2dba83303fd4206cb1b0327d0f536c5d7dcbc421)\
  【待验证】V-02-01 · 拒绝和上下文超限能分别提示，正常完成和未知原因保持兼容。在本机流式与非流式夹具验证。

- [ ] 【待开始】回复建议嵌套方括号 · T-03 · 来源 [C-055](https://github.com/baocode-dev/baocode/commit/3dcc46bea75c9c1a1d26c523fbec21fe8ff8710c)\
  【待验证】V-03-01 · 嵌套方括号、未闭合流式输入、代码块和普通标签均有回归，保留 Nexus 的尾部识别行为。

- [ ] 【待开始】输入框草稿图片 · T-04 · 来源 [C-098](https://github.com/baocode-dev/baocode/commit/8fbc7f50577bc4b74a66c91ed95dab783ae4d707)\
  【待验证】V-04-01 · 粘贴、撤销、重做及关闭重开后，草稿只保存仍被引用的图片，撤销栈能够恢复图片。

- [ ] 【待开始】Nexus 版本显示一致性 · T-05 · 来源 [版本一致性测试](../../test/update/version_test.dart) · [版本声明](../../pubspec.yaml)\
  【待验证】V-05-01 · 按 manifest 修复关于页与运行时版本不一致。复跑版本测试并核对关于页。已复现预期 2.0.13+46、实际 2.0.12+45。

- [ ] 【待开始】Windows 文件与 Shell 权限边界加固 · T-36 · 来源 [C-111](https://github.com/baocode-dev/baocode/commit/5def965b94f80783daaf66947abf0a57e74e5f3d)（权限部分）\
  【待验证】V-36-01 · 先复现 Windows 盘符、反斜杠、盘符相对路径、`NUL`、工作目录及重定向的识别问题，覆盖正常项目路径、越界路径、拒绝与询问规则，保持现有权限规则优先级。只提取路径及命令权限检查的修复，无规则表的自动授权启发式不得替换完整权限引擎。SSH 插件架构部分留在 T-35。

- [ ] 【待开始】内置 Bot 用户 MCP 工具发现 · T-37 · 来源 [C-123](https://github.com/baocode-dev/baocode/commit/1be35ce1ecf48ba534255c69ca4199bb5d698bdb)\
  【待验证】V-37-01 · 使用本地 MCP 夹具核对受限工具列表且启用用户服务器时能够发现并调用获准工具；关闭用户服务器、聊天专用 Bot 和拒绝规则仍受限制，无工具列表限制的会话保持原行为。与 T-12 的网关工具发现分别验收。

### 第 2 批 · Windows 候选兼容

- [ ] 【待开始】编辑器和对话的像素对齐 · T-06 · 来源 [C-017](https://github.com/baocode-dev/baocode/commit/287982040b3d2f2363ca7eddf3fd50c47d262560)\
  【待验证】V-06-01 · Windows 在不同 DPI 以及跨屏切换时检查滚动、选区和文字对齐，覆盖分数缩放。

- [ ] 【待开始】手动覆盖升级的桌面快捷方式 · T-07 · 来源 [C-045](https://github.com/baocode-dev/baocode/commit/6fb7ae2ee5a0ae8dffd7623908fa857fc96d3bfb)\
  【待验证】V-07-01 · 用固定候选包测已有快捷方式的迁移、用户未创建快捷方式的升级和同名第三方快捷方式保留。

- [ ] 【待开始】Windows 键盘启动竞态 · T-08 · 来源 [C-059](https://github.com/baocode-dev/baocode/commit/3be52900fecdf528b3363c6ee6bd78ff7b2d2750)\
  【待验证】V-08-01 · 冷启动、窗口切换和原生键盘事件顺序正常，核对左右 Win 键及合成事件过滤。

- [ ] 【待开始】Windows 主窗口恢复与缩放 · T-09 · 来源 [C-066](https://github.com/baocode-dev/baocode/commit/b5edcd8a0cffcf3c1a050897c76b9acb7ab1cf25)\
  【待验证】V-09-01 · 覆盖托盘恢复、连续恢复请求以及缩放期间的画面更新。在固定候选包检查焦点和窗口状态。

### 第 3 批 · 模型与远端兼容

- [ ] 【待开始】Claude Code 模型、上下文与设置缓存 · T-10 · 来源 [C-005](https://github.com/baocode-dev/baocode/commit/31c4f7c4b5b201e0720c23c0f3a803200160c505) · [C-067](https://github.com/baocode-dev/baocode/commit/c4ca55c3b90dc8e25015d4977f87633f1547e2f8) · [C-101](https://github.com/baocode-dev/baocode/commit/90bdeba4bf01bf6ead819caaa74c90abdb4df658)\
  【待验证】V-10-01 · 覆盖 1M 模型启动、上下文选择、目录缓存刷新及配置或环境覆盖。用脱敏、本地只读诊断展示覆盖来源，使用夹具验证异常设置。

- [ ] 【待开始】SSH 会话删除的主机归属与失败反馈 · T-11 · 来源 [C-036](https://github.com/baocode-dev/baocode/commit/aa438c358a62254fb975fb69d0440beaa7b43e4c)\
  【待验证】V-11-01 · 用隔离 SSH、同名本地会话、缺少历史映射和断线失败场景验证路由、错误反馈及数据仍可恢复。测试仅使用专门创建的会话。

- [ ] 【待开始】MCP Streamable HTTP 工具发现 · T-12 · 来源 [C-073](https://github.com/baocode-dev/baocode/commit/b5ba5df2821f05c7807f874e737cbfc8f5f5eb1c)\
  【待验证】V-12-01 · 用本地网关夹具覆盖会话 ID、初始化后列出工具和失败提示，分别核对诊断探针与实际会话。

- [ ] 【待开始】本机 Antigravity ACP 登录兼容 · T-13 · 来源 [C-096](https://github.com/baocode-dev/baocode/commit/6e5c4d286916397d77fe5adfc859fdfa8938f0ea)\
  【待验证】V-13-01 · 先用受支持的真实 CLI 复现 Windows 登录，再检查回调和取消。独立 SSH 使用自身授权入口验证，按证据记录 Windows 与真实远端的覆盖范围。

### 第 4 批 · 后续功能与可靠性

- [ ] 【待开始】SSH 账户显示、用量与静默配额查询 · T-14 · 来源 [C-002](https://github.com/baocode-dev/baocode/commit/fadf769a85001694e7881cd286687afe76dac55b) · [C-003](https://github.com/baocode-dev/baocode/commit/e9d5e4bd06604d5a47bb7222f88c3fafc71fb95c) · [C-025](https://github.com/baocode-dev/baocode/commit/02ea1f6a9d0bf07e0ccf653ef64d833bca61affe) · [C-026](https://github.com/baocode-dev/baocode/commit/e485c9d11ef9443945e0249fd4945a8e0ded6eb4) · [C-037](https://github.com/baocode-dev/baocode/commit/7f2566fd888a5bd162377f8474a9e7a725bd836b) · [C-041](https://github.com/baocode-dev/baocode/commit/9292a7025eb285725379114ffdb7f8b39fdfe226) · [C-107](https://github.com/baocode-dev/baocode/commit/0e9552430299dd1d305830a087baa1e4e700f870)\
  【待验证】V-14-01 · 采用目标主机的脱敏身份，验证本机切换、登录撤销、按主机清缓存、子任务用量与前后台 watchdog 生命周期。复用显式授权流程。\
  【待验证】V-14-02 · 优先提取静默配额查询及登录错误分类，核对本机和 SSH CLI 使用 `usage --json` 及旧 CLI 参数兼容，验证网络故障不清除有效账号状态、后台轮询不弹出登录浏览器、真正需要登录时保留显式授权入口。用夹具及 Windows、实际 SSH 主机分别验证，配额展示与 T-27 联验。C-107 的 macOS 客户端 Keychain 与 HOME 重定向修复不移植。

- [ ] 【待开始】对话延续与任务展示 · T-15 · 来源 [C-006](https://github.com/baocode-dev/baocode/commit/628cc03f2b3c6c9ad57ec54f96023605526ba537) · [C-007](https://github.com/baocode-dev/baocode/commit/21c7b9c9b4380ea5b3a06252495395b455003239) · [C-020](https://github.com/baocode-dev/baocode/commit/7df65fc9305a0162def5af2da2c862ecadd75038) · [C-050](https://github.com/baocode-dev/baocode/commit/d320b04cbf064a8fcfbf08f3eabc9fe2bc67ca50) · [C-051](https://github.com/baocode-dev/baocode/commit/832805167ad80e29a490b1d3b4915367037818a9) · [C-079](https://github.com/baocode-dev/baocode/commit/a9b7fe8f3eb290a8745b8b1afb3ea4f43a98b36f)\
  【待验证】V-15-01 · 验证延续回复的合并边界、重新加载、图片刷新、任务能否停止和上下文压缩结果。TodoDock 外观并入下一批 Plan 进度条。

- [ ] 【待开始】Plan 审批与 Swarm 会话边界 · T-16 · 来源 [C-057](https://github.com/baocode-dev/baocode/commit/8259512ac4afec4e6d0b15d5d1ff8165ea4953cb) · [C-058](https://github.com/baocode-dev/baocode/commit/f83cd28e355ee1525f0332444a4834acde11b87b)\
  【待验证】V-16-01 · 按会话隔离 Plan 状态，显示编辑拒绝与失败，保留待审批及严格的写入检查。验证进入 Swarm 时权限仍符合显式授权。

- [ ] 【待开始】仓库发现与安全提示 · T-17 · 来源 [C-016](https://github.com/baocode-dev/baocode/commit/2b0806ab7885f0c5c29f970510a7693fd2a5d471) · [C-080](https://github.com/baocode-dev/baocode/commit/15902061567e3f2891008f504711350cb2583a97)\
  【待验证】V-17-01 · 核对多根项目、非仓库目录和 Git 拒绝访问的诊断，信任动作由用户确认精确目录，保留 Git 所有权检查。

- [ ] 【待开始】IDE、终端及文件导航 · T-18 · 来源 [C-027](https://github.com/baocode-dev/baocode/commit/a543c47a4049e218ffb6d25e6661d320677f2f13) · [C-028](https://github.com/baocode-dev/baocode/commit/eb86bcab1bbb975fa519e1c59f21e47b940514a4) · [C-047](https://github.com/baocode-dev/baocode/commit/a5b831bd8cecaa6daef4e6102498c21a1750cd94) · [C-048](https://github.com/baocode-dev/baocode/commit/8ba4fc48d7b766c93445d3f74bb4729bae3a5abf) · [C-062](https://github.com/baocode-dev/baocode/commit/913f4665112be700300b27086bf9d46e98ad8fa0) · [C-075](https://github.com/baocode-dev/baocode/commit/2ea6e061a4c3ba41350be9a0b0a1ef90f3ef8613) · [C-090](https://github.com/baocode-dev/baocode/commit/c9bcbef46ff76497f8628cf37481575db6ad6363)\
  【待验证】V-18-01 · 验证只读日志跟随、Java 库只读跳转、TOML 语法、页内搜索定位和文件行揭示。测试资源菜单只向当前对话添加所选文件。

- [ ] 【待开始】浏览器截图与会话过滤 · T-19 · 来源 [C-030](https://github.com/baocode-dev/baocode/commit/0b0bf77193f491b815a7897579285c0c756a47dd) · [C-031](https://github.com/baocode-dev/baocode/commit/b4b6fd6894b5eab522694b058c730960441726bf)\
  【待验证】V-19-01 · 用隔离页面核对截图产物与文件元数据，并用混合历史验证 Magpie 桥接会话过滤。复用现有标签组共享边界。

- [ ] 【待开始】浏览器多配置与并行工具路由 · T-38 · 来源 [C-106](https://github.com/baocode-dev/baocode/commit/d4d579c2386e0e25150d3911605f4cfb9ce678eb) · [C-113](https://github.com/baocode-dev/baocode/commit/5761979b65ae1b161f52fb5afe654a98b8beef17)\
  【待验证】V-38-01 · 在 T-19 后独立适配 Profile 识别、默认配置选择、跨连接标签列表、指定目标打开页面及按标签归属并行路由。保留 Nexus 扩展身份、精确命名且为黄色的「Nexus」标签组与撤销共享规则；使用不含账号邮箱的配置名称和连接标识，不向模型输出浏览器账号信息。身份不明确、标签 ID 冲突、连接失效时拒绝操作而不回退到默认连接。用隔离 Chrome、Edge 多 Profile 核对并发、克隆配置、重复标签组、断线重连、旧扩展降级、组改名改色及双扩展并存；扩展和宿主随固定候选包联验。

- [ ] 【待开始】Claude Plan 用量和 MCP 命令入口 · T-20 · 来源 [C-077](https://github.com/baocode-dev/baocode/commit/53e28774cb5d84fd6044eab524e43a8494df972e) · [C-081](https://github.com/baocode-dev/baocode/commit/68ae9704f849eeab213cd7b07909a997e861f96e)\
  【待验证】V-20-01 · 覆盖缺少重置时间、时区显示、空 MCP 配置及路由到服务器面板。

- [ ] 【待开始】通用视觉缺陷修复 · T-21 · 来源 [C-094](https://github.com/baocode-dev/baocode/commit/58afe6f34ab289cf2766069c456ab010be783669) · [C-122](https://github.com/baocode-dev/baocode/commit/782ee12ca51f71bb6230f484d3c864453966c05d)\
  【待验证】V-21-01 · 只提取可在现有样式复现的窗口背景、标签栏接缝和 minimap 闪烁修复；对照 SSH 状态点、Stash 悬停与用量筛选等半透明色值，保留基色原有透明度。以明暗主题截图核对变化，随 T-26 验收新版 Stash 的适用部分。

- [ ] 【待开始】模型缓存与后台动画性能 · T-39 · 来源 [C-115](https://github.com/baocode-dev/baocode/commit/ae54b38ad566358847d8e49301ce282d3aeae1ba)\
  【待验证】V-39-01 · 在 T-10 模型目录及设置修复后核对模型选项、品牌查找的缓存，覆盖配置刷新、切换模型或内核、SSH 主机切换及失效路径；插件图标等依赖插件架构的缓存留待 T-35。验证 `StepClock` 前台约 30 Hz、失焦约 5 Hz、隐藏暂停及恢复后的动画状态，覆盖减少动态效果设置。使用同一 Windows 场景和配置测量改动前后的模型选择器响应、空闲 CPU／帧活动，记录数据后判断收益。

### 第 5 批 · 产品体验适配

- [ ] 【待开始】下载页标题锚点 · T-22 · 来源 [C-011](https://github.com/baocode-dev/baocode/commit/f942b18deb26f4fde2c76bdfa04ea06e92e8332e)\
  【待验证】V-22-01 · 适配 Nexus 双语网站模板，本地检查深链和下载页导航。

- [ ] 【待开始】Plan 进度条与会话折叠 · T-23 · 来源 [C-018](https://github.com/baocode-dev/baocode/commit/01e914dd8831245e46d9faabc561fbf6ac01b882) · [C-019](https://github.com/baocode-dev/baocode/commit/f8bd18001bec23bb73a05a232b0f472fa0e9fff0) · [C-022](https://github.com/baocode-dev/baocode/commit/9629bdfbd39ae14db461b9b808e5d110babdef37)\
  【待验证】V-23-01 · 把进行中、失败、跳过和会话折叠纳入统一样式，覆盖 #020 的视觉部分。验证窄窗口、切换会话和键盘可达性。

- [ ] 【待开始】自动主题及独立工作台外观 · T-24 · 来源 [C-032](https://github.com/baocode-dev/baocode/commit/5685fa1a431c7d5eac0a454fdc3fe8ff6ec178d3) · [C-068](https://github.com/baocode-dev/baocode/commit/90b657cf6fae4d629cc22e6b724394879f502161) · [C-121](https://github.com/baocode-dev/baocode/commit/156e4baf9fd6ab48119b5c4c27a543d2d46e0d34)（内容宽度部分）\
  【待验证】V-24-01 · 提取与现有工作台兼容的主题切换与布局变化，保留 `ChatWidth` 统一内容宽度设置，核对限制宽度与全宽模式，覆盖自动明暗切换、宽窄窗口和插件模块缺席场景。与 T-26 联验实际截图。

- [ ] 【待开始】编辑器菜单、消息折行与图片复制 · T-25 · 来源 [C-054](https://github.com/baocode-dev/baocode/commit/022aa088bf940832278613b6274bface42e76f02) · [C-076](https://github.com/baocode-dev/baocode/commit/002843b16cec2530cbc02d14bb4bab4ba4ce57bb) · [C-086](https://github.com/baocode-dev/baocode/commit/e6420f8e02690f0f1eea06d2bde321b88a9fda76)\
  【待验证】V-25-01 · 验证编码菜单可达、折行全局设置持久化及滚动锚点、复制图片成功与失败提示。

- [ ] 【待开始】Stash 与 Customize／Skills 布局 · T-26 · 来源 [C-071](https://github.com/baocode-dev/baocode/commit/286752c599e86ba9fa28040fc48e6d3fb34cfdc1) · [C-084](https://github.com/baocode-dev/baocode/commit/8784ed654c97cc747cf82faa7c52162b200437c2) · [C-089](https://github.com/baocode-dev/baocode/commit/3dc1f9733dec0f789370ff98f3dbc3bc742637de) · [C-093](https://github.com/baocode-dev/baocode/commit/02894d8217bfbb548de1ace2f07828da5698e9cf) · [C-109](https://github.com/baocode-dev/baocode/commit/f6aee2478bddbb3b820a47a8bc4d801d6a0263a5) · [C-118](https://github.com/baocode-dev/baocode/commit/fc936dc0b50c1d92636c5f0d41a1c8b18f525a21) · [C-119](https://github.com/baocode-dev/baocode/commit/45ff0117f82a717da6565851e9688d1321737ecd) · [C-121](https://github.com/baocode-dev/baocode/commit/156e4baf9fd6ab48119b5c4c27a543d2d46e0d34)\
  【待验证】V-26-01 · 以 C-118 及后续修复的最终形态适配独立于插件的 Stash 和 Skills：Stash 居中分组列表、Skills 卡片网格及独立详情页、返回导航、统一内容宽度。原持久双栏及跨栏搜索头仅作为演进记录，按最终形态提取仍有效的交互，避免逐版重复实现；保留浮动 Stash 的快速打开、快捷键、附件及有效搜索能力。核对搜索框聚焦、输入与清空时尺寸稳定，筛选、批量选择、详情返回、窄窗、全宽、重开、键盘与明暗主题截图。插件专属页面依赖 T-35，不随本任务引入插件系统。

- [ ] 【待开始】手机润色和 ACP 配额 · T-27 · 来源 [C-074](https://github.com/baocode-dev/baocode/commit/81a874a0e39f6c828e104b56044d1e30e0f77c0c) · [C-078](https://github.com/baocode-dev/baocode/commit/0dddf5770788f970d6298cccc5cc4fb358dec08f)\
  【待验证】V-27-01 · 用兼容手机验证配对后的请求、取消、掉线与旧客户端降级，分别核对桌面和手机的配额显示。与 T-14 的 C-107 静默轮询联验，确认查询失败或网络断开后的状态和显示一致。

- [ ] 【待开始】模型选择器交互改版 · T-40 · 来源 [C-108](https://github.com/baocode-dev/baocode/commit/985e2c52e2d7043d2fd8e294513408777d879942) · [C-114](https://github.com/baocode-dev/baocode/commit/cf86d9017bfe737b883248f1b6d73e539bb2a59d) · [C-116](https://github.com/baocode-dev/baocode/commit/2b08ea565f40580cc182d60dc98c8bf696487e0d) · [C-121](https://github.com/baocode-dev/baocode/commit/156e4baf9fd6ab48119b5c4c27a543d2d46e0d34)（选择器样式部分）\
  【待验证】V-40-01 · 在 T-10、T-39 后适配固定高度、分类点击切换、顶部搜索、模型图标及标签样式，保留同名模型的供应商辨识、Nexus 内核切换、模型上下文和设置入口。仅提取现有内核可用的交互，不引入通用插件系统。覆盖单分类和多分类、空目录、异步加载、搜索、同名模型、键盘选模、SSH 选模、窄窗与截图，确认改变分类不会意外切换当前模型。

### 第 6 批 · 暂缓与独立试点

- [ ] 【暂缓】临时目录 Markdown 图片方案 · T-28 · 来源 [C-012](https://github.com/baocode-dev/baocode/commit/844f47cc86dc64a80bce014da089adad1e2fa960)\
  【待验证】V-28-01 · 明确授权目录、消息归属、生命周期和文件访问边界后恢复，验证失效引用、会话隔离与路径拒绝。

- [ ] 【暂缓】主题扩展和 Obsidian Indigo 方案 · T-29 · 来源 [C-033](https://github.com/baocode-dev/baocode/commit/db96c886c8b3aa85673faa2c05170d0ba00a891d) · [C-034](https://github.com/baocode-dev/baocode/commit/e91246da9f3cacb5f1cf136ea440c7b7edffacc6) · [C-035](https://github.com/baocode-dev/baocode/commit/3de41595985d2d044ee2a5b638b5aa0666f6a78f) · [C-088](https://github.com/baocode-dev/baocode/commit/a224c749ece2e443559dc9583c8fa8587088bf73)\
  【待验证】V-29-01 · 等待主题范围确认，评估主题扩展和三个表面效果的维护成本，再用实际截图与空闲性能数据决定。

- [ ] 【暂缓】虚拟屏禁用持久化 · T-30 · 来源 [C-060](https://github.com/baocode-dev/baocode/commit/3fe7d8c7c49a71b114526edb36547992c07cc5a6)\
  【待验证】V-30-01 · 等具备隔离 Windows 实机、获准驱动和重启验收条件后恢复，验证重启前后设备状态。

- [ ] 【暂缓】Codex 离线兜底版本 · T-31 · 来源 [C-064](https://github.com/baocode-dev/baocode/commit/83f2bbd9f848a9938561ba053e5183583e57451d)\
  【待验证】V-31-01 · 按实际离线需求复核版本回退，分别验证在线推荐源及离线兜底。

- [ ] 【暂缓】Windows CI 下载 Flutter 方式 · T-32 · 来源 [C-070](https://github.com/baocode-dev/baocode/commit/b605da367d6afb6da071bfd2333988e9f0535af5)\
  【待验证】V-32-01 · 在现有 CI 有稳定复现或明确维护需求时恢复，按项目 CI 授权单独评估。

- [ ] 【暂缓】越南语客户端 · T-33 · 来源 [C-082](https://github.com/baocode-dev/baocode/commit/b8b3316fb2f90802d8e0789bb4a42eb0d4a9bc50)\
  【待验证】V-33-01 · 在产品确认支持语言以及具备文案和界面验收资源后恢复。

- [ ] 【暂缓】内置代理最大输出调整 · T-34 · 来源 [C-085](https://github.com/baocode-dev/baocode/commit/308369d8863219b5e6cb4f857cf7916844138a7b)\
  【待验证】V-34-01 · 掌握供应商限制、截断行为、用量与成本影响后恢复，按模型覆盖成功和异常分支。

- [ ] 【暂缓】多内核插件试点 · T-35 · 来源 [C-104](https://github.com/baocode-dev/baocode/commit/01ede636d8de49405725a36ff6f7caf2ca2ba445) · [C-110](https://github.com/baocode-dev/baocode/commit/6fa873b67bcc2ad9c13fa1c618ca0917041fa6a6) · [C-111](https://github.com/baocode-dev/baocode/commit/5def965b94f80783daaf66947abf0a57e74e5f3d)（SSH 插件架构部分） · [C-117](https://github.com/baocode-dev/baocode/commit/c4dfb79a08362e91ed629e669d09c00a27f5d295) · [C-120](https://github.com/baocode-dev/baocode/commit/44f1c83ff3e8888ce1c7ec0e7247cb0df3aac83d)\
  【待验证】V-35-01 · 先明确 Windows 分发、依赖来源、插件权限、独立配置和旧会话迁移，限定 Codex 与 Antigravity ACP 两条试点。随经确认的试点范围适配 C-108、C-109、C-114 至 C-116、C-118、C-119、C-121 中的插件专属 UI 与缓存，验收安装、升级、回退、恢复及现有内核兼容。\
  【待验证】V-35-02 · 核对插件 MCP、Skills、Rules 和用量的统一桥接，验证工具禁用、权限拒绝、配置归属、脱敏、动态更新及缓存／推理 Token 和取消状态。与 T-14 核对现有 ACP 事件契约可独立支持的统计行为，不为此提前引入通用插件架构。\
  【待验证】V-35-03 · C-111 将 SSH 项目的非 Claude Code 插件移至客户端本机，通过内部 Remote MCP 访问远端。当前保持 Nexus SSH 内核、凭据、配置和操作归属在目标主机；恢复前须单独确认架构方向，再核对远端文件、命令、权限审批、取消、断线、路径和会话隔离。Windows 路径权限修复独立由 T-36 施工。\
  【待验证】V-35-04 · 签名仓库须先确认 Nexus 自有可信分发源、信任根与更新策略，禁止直接接入 BaoCode 的下载源、发布公钥和 CI。试点优先固定版本包，自动热更新继续暂缓；恢复时验收 Ed25519 签名、SHA-256、包大小、版本兼容、索引防降级、安装前握手及活动会话保护，覆盖损坏／不可信包拒绝和已知可用版本的受控恢复。签名通过后仍需独立验收插件运行权限。\
  【待验证】V-35-05 · 核对禁用、卸载、升级、重载时的活动会话停止通知、进行中请求的失败反馈、远端工具取消及会话恢复，避免永久等待或重复执行。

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
