# BaoCode v2.0.12 全量移植施工台账

## 上游来源

**001–188（188 条）**覆盖 Nexus 初次引入的 BaoCode 基线 `e71fe9fce1` 至 `v2.0.12` 正式标签 `365b31c86b`。[查看上游比较](https://github.com/baocode-dev/baocode/compare/e71fe9fce1f5ba0734212461e0f0edcdaff6007f...v2.0.12) · [提交 001–088](#001088--原始基线--v2010) · [089–144](#089144--v2010--v2011) · [145–188](#145188--v2011--v2012)

**189–208（20 条）**覆盖 `v2.0.12` 发布后至本轮固定截点 `70af725c73`。[查看上游比较](https://github.com/baocode-dev/baocode/compare/v2.0.12...70af725c73980ed3be46ca9c5ab6dd76142fbe3c) · [回查提交 189–208](#189208--v2012--固定的上游-main-截点)

## 范围与状态

共核对 208 条提交，含 139 条普通提交和 69 条合并提交。编号沿用 Compare 顺序。本地预验提交为 `2914598`，正式包构建提交为 `db45904`。Windows Sandbox 验收使用固定 CI 安装包，正式版回下载与验收件一致。[预验产物](../archive/2026-12-02-baocode-full-port-evidence.md#7c--本地候选提交与产物) · [正式包验收](../../ROADMAP.md#最近验证)

[状态规则](#状态规则) · [待跟踪验证](#待跟踪验证) · [批次任务](#按批次查看任务) · [提交任务](#逐提交台账) · [原始证据](../archive/2026-12-02-baocode-full-port-evidence.md)

## 状态规则

| 维度 | 取值与含义 |
|---|---|
| 进度 | **待开始**表示已列入范围。**进行中**表示已开始且可继续。**阻塞**表示有具体前置条件。**暂缓**表示主动推迟。**已完成**表示本任务的工作范围已完成。**跳过**表示该步骤按决定未执行。**已关闭**表示已作结项决定，可带未验证项。 |
| 处置 | **直接移植**保留上游行为。**已适配**按 Nexus 范围实现。**等效保留**复用 Nexus 已有实现。**复用或纳入**沿用历史记录，是否逐补丁移植以原结论为准。**不移植**写明排除范围。**归并**指向一个或多个主提交。**版本登记**用于上游版本边界。 |
| 验收 | **待验证**等待执行。**已验证**限该证据所述环境与行为。**部分验证**保留已测和缺口。**验证失败**保留失败结果。**未验证**表示结项或跳过时没有实测结果。**不适用**用于仅记录的事项。**随主任务**或**证据随施工任务**表示由链接所指任务提供验收证据。 |

`C` 表示逐提交任务，编号沿用上游 Compare。`T` 表示施工或独立跟踪任务，按原批次组织。`V` 表示验证任务，编号沿用父任务编号并追加顺序号。提交和施工可以多对多关联。施工任务下的验证任务记录日期、环境、结果和原证据，同一范围复验时保留前次结果。状态变化时更新原任务并追加记录。施工标题的提交链接直达对应上游提交。归并、施工与验证的编号链接跳到所在区间或批次，可用编号定位具体条目。

“已完成”按当前任务的范围认定。离线夹具、环回和实机分别按各自证据计入。正式包验收以实际构建提交和安装包哈希为准。保留历史记录的时间精度和原提交结论。

## 待跟踪验证

- 等待独立联网主机和授权账号，复验真实 ACP 登录和凭据归属。[V-24-03](#第-4-批-会话索引性能与工作台)
- 等待真实跳板与 Windows Arm64 环境，复验单次 OTP。[V-06-03](#第-1-批-windows-与-ssh-可靠性)
- 准备可观测映射与回收的路由器，验证自动端口映射。[V-31-02](#第-6-批-手机屏幕与虚拟显示)

## 按批次查看任务

[0 固定集成基线](#第-0-批-固定集成基线) · [1 Windows 与 SSH 可靠性](#第-1-批-windows-与-ssh-可靠性) · [2 对话正确性与模型协议](#第-2-批-对话正确性与模型协议) · [3 文件、IDE 与终端](#第-3-批-文件ide-与终端)

[4 会话索引、性能与工作台](#第-4-批-会话索引性能与工作台) · [5 远端内核、Antigravity ACP 与 Swarm](#第-5-批-远端内核antigravity-acp-与-swarm) · [6 手机、屏幕与虚拟显示](#第-6-批-手机屏幕与虚拟显示) · [7 Nexus 适配与候选交付](#第-7-批-nexus-适配与候选交付)

### 第 0 批 固定集成基线

- [x] 【已完成】~~固定集成基线并核对提交~~ · T-01 · [集成基线来源](../archive/2026-12-02-baocode-full-port-evidence.md#第-0-批--固定集成基线)\
  2026-12-02 固定集成基线，核对 208 条上游提交，并在独立集成工作树通过 147 项定向测试。[第 0 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-0-批--固定集成基线) · V-01-01【已验证】

### 第 1 批 Windows 与 SSH 可靠性

- [x] 【已完成】~~文件、协议与命令定位~~ · T-02 · 来源 [C-113](https://github.com/baocode-dev/baocode/commit/c8542caeb3) · [C-125](https://github.com/baocode-dev/baocode/commit/b254dc28d0) · [C-142](https://github.com/baocode-dev/baocode/commit/1f315431f9)\
  2026-12-03 10:00 Windows x64 沙盒实测 CLI 转发和系统协议定位，覆盖带空格和井号的路径。[沙盒验收原记录](../archive/2026-12-02-baocode-full-port-evidence.md#4e--windows-本地验收与远端暂缓) · V-02-01【已验证】\
  2026-12-11 08:55 固定正式包复验双协议行列定位。第 1 批还实测了安装到用户 PATH 的启动命令。[路线图验收原记录](../../ROADMAP.md#最近验证) · V-02-02【已验证】

- [x] 【已完成】~~修饰键与中文输入~~ · T-03 · 来源 [C-196](https://github.com/baocode-dev/baocode/commit/72bb6e9d86) · [C-200](https://github.com/baocode-dev/baocode/commit/fe8eed910b)\
  第 1 批离线 Windows 沙盒实测切窗后输入、退格和保存。中文输入法候选提交后也能退格保存。[第 1 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-1-批--windows-与-ssh-可靠性) · V-03-01【已验证】

- [x] 【已完成】~~退出与诊断日志~~ · T-04 · 来源 [C-024](https://github.com/baocode-dev/baocode/commit/7937e91010)\
  2026-12-02 原生日志探针的 500 条并发记录均完整。同批沙盒实测正常退出与 Windows Restart Manager 请求。[第 1 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-1-批--windows-与-ssh-可靠性) · V-04-01【已验证】

- [x] 【已完成】~~首次部署、断线重拨与旧构建清理~~ · T-05 · 来源 [C-001](https://github.com/baocode-dev/baocode/commit/805274efd4) · [C-042](https://github.com/baocode-dev/baocode/commit/ee67aeb879) · [C-045](https://github.com/baocode-dev/baocode/commit/c935544b5b) · [C-053](https://github.com/baocode-dev/baocode/commit/e26038a55a) · [C-054](https://github.com/baocode-dev/baocode/commit/d25742c923) · [C-055](https://github.com/baocode-dev/baocode/commit/cc67d2e778) · [C-123](https://github.com/baocode-dev/baocode/commit/9fb5f47930) · [C-145](https://github.com/baocode-dev/baocode/commit/e498df40df) · [C-163](https://github.com/baocode-dev/baocode/commit/5eadb7f323) · [C-176](https://github.com/baocode-dev/baocode/commit/02a5bde078)\
  2026-12-02 Windows 与 WSL 隔离验证构建清理，共享目录和仍在运行的构建受到保护。[第 1 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-1-批--windows-与-ssh-可靠性) · V-05-01【已验证】\
  2026-12-09 21:30 `5e4d92f` 安装版通过 Windows OpenSSH 环回首次部署、读文件和续接同一服务端进程。[路线图验收原记录](../../ROADMAP.md#最近验证) · V-05-02【已验证】

- [x] 【已完成】~~Windows 单级跳板单次 OTP~~ · T-06 · 来源 [C-004](https://github.com/baocode-dev/baocode/commit/f2aeb75df0) · [C-066](https://github.com/baocode-dev/baocode/commit/685fdb7711) · [C-176](https://github.com/baocode-dev/baocode/commit/02a5bde078)\
  第 1 批 Windows x64 沙盒安装版实测首次部署与手动重连各用 1 次 OTP，并复验取消、错误指纹、错误验证码和进程清理。[单次 OTP 验收原记录](../archive/2026-12-02-baocode-full-port-evidence.md#windows-单次-otp-产品接入) · V-06-01【已验证】\
  2026-12-02 19:49 真实跳板和 Windows Arm64 单次 OTP 因环境限制未验。[单次 OTP 验收原记录](../archive/2026-12-02-baocode-full-port-evidence.md#windows-单次-otp-产品接入) · V-06-02【跳过，未验证】\
  真实跳板与 Windows Arm64 单次 OTP · 恢复条件为具备真实测试跳板和可运行候选的 Windows Arm64 环境。[历史未验范围](../archive/2026-12-02-baocode-full-port-evidence.md#windows-单次-otp-产品接入) · V-06-03【阻塞，待验证】

- [x] 【已完成】~~Git 后台认证与提交规则~~ · T-07 · 来源 [C-050](https://github.com/baocode-dev/baocode/commit/119c131755) · [C-208](https://github.com/baocode-dev/baocode/commit/70af725c73)\
  第 1 批 Git for Windows 的 9 项环回用例覆盖后台不弹认证、手动操作保留认证。原生凭据管理器弹窗未验。[第 1 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-1-批--windows-与-ssh-可靠性) · V-07-01【已验证】\
  2026-12-03 08:59 第 4 批定向复验提交规则即时生效与重置，核对组件画面。[第 4 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-4-批--会话索引性能与工作台) · V-07-02【已验证】

- [x] 【已完成】~~浏览器握手、共享隔离与撤销~~ · T-08 · 来源 [C-153](https://github.com/baocode-dev/baocode/commit/0e8fb5a3eb)\
  第 1 批离线 Windows 沙盒实测两个浏览器在不同 `TEMP` 下握手，组外标签无法读取。[第 1 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-1-批--windows-与-ssh-可靠性) · V-08-01【已验证】\
  2026-12-11 08:55 `db45904` 固定包在实机对话读到共享页。移出 Nexus 标签组后，按原 ID 读取被拒。[路线图验收原记录](../../ROADMAP.md#最近验证) · V-08-02【已验证】

### 第 2 批 对话正确性与模型协议

- [x] 【已完成】~~消息 ID 与旧会话回放~~ · T-09 · 来源 [C-156](https://github.com/baocode-dev/baocode/commit/ea16e4b396) · [C-157](https://github.com/baocode-dev/baocode/commit/50f3700182)\
  第 2 批修复前复现 7 项失败，修复后内核、两种协议转换与本地代理共 383 项通过、8 项跳过。[第 2 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-2-批--对话正确性与模型协议) · V-09-01【已验证】

- [x] 【已完成】~~追加回复与建议解析~~ · T-10 · 来源 [C-035](https://github.com/baocode-dev/baocode/commit/aa845253a6) · [C-121](https://github.com/baocode-dev/baocode/commit/d3b1ed54c9) · [C-149](https://github.com/baocode-dev/baocode/commit/3fd2a9f50b)\
  2026-12-02 21:07 通过 268 项定向测试、8 项跳过。验证追加统计、旧会话回放、手机编码和精确分叉，旧记录沿用原截点。[第 2 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-2-批--对话正确性与模型协议) · V-10-01【已验证】

- [x] 【已完成】~~上下文、压缩展示与用量~~ · T-11 · 来源 [C-026](https://github.com/baocode-dev/baocode/commit/8dfb7b216a) · [C-052](https://github.com/baocode-dev/baocode/commit/2c58f52a36) · [C-082](https://github.com/baocode-dev/baocode/commit/941394729b) · [C-130](https://github.com/baocode-dev/baocode/commit/c5c8b3471c)\
  2026-12-02 21:32 通过 292 项定向测试、8 项跳过。覆盖冷开、切模型、窗口切换及零缓存，Antigravity 冷启另见 ACP 验收。[第 2 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-2-批--对话正确性与模型协议) · V-11-01【已验证】

- [x] 【已完成】~~Gemini 协议与代理路由~~ · T-12 · 来源 [C-011](https://github.com/baocode-dev/baocode/commit/5d5c530655)\
  2026-12-02 21:50 通过 287 项定向测试，回环覆盖流式、非流式、工具、模型列表和图片。真实供应商未调用。[第 2 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-2-批--对话正确性与模型协议) · V-12-01【已验证】

- [x] 【已完成】~~模型目录与推荐源~~ · T-13 · 来源 [C-083](https://github.com/baocode-dev/baocode/commit/5808d69c3c) · [C-084](https://github.com/baocode-dev/baocode/commit/2fd6ebe3f2) · [C-146](https://github.com/baocode-dev/baocode/commit/c24d44b8e8)\
  2026-12-02 21:59 通过 226 项定向测试、8 项跳过，验证目录、计价及旧模型兼容。NovAPI 沿用既有在线源。[第 2 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-2-批--对话正确性与模型协议) · V-13-01【已验证】

### 第 3 批 文件、IDE 与终端

- [x] 【已完成】~~文件编码、换行与无损保存~~ · T-14 · 来源 [C-180](https://github.com/baocode-dev/baocode/commit/0bd2680ee3) · [C-193](https://github.com/baocode-dev/baocode/commit/86b9cc56db) · [C-194](https://github.com/baocode-dev/baocode/commit/1334d8982a)\
  2026-12-02 22:33 Windows 通过 61 项定向测试，复验 GBK、BOM、LF／CRLF、LSP 换行、有损写入拒绝和外部冲突保护。[第 3 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-3-批--文件ide-与终端) · V-14-01【已验证】\
  2026-12-02 23:17 编码收尾通过 75 项定向测试和 4 项 Agent 文件工具回归。此前扩展回归的 4 项失败及归因限制见原记录。[第 3 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-3-批--文件ide-与终端) · V-14-02【已验证】

- [x] 【已完成】~~本机与 SSH 文件归属~~ · T-15 · 来源 [C-182](https://github.com/baocode-dev/baocode/commit/94e024cb02) · [C-183](https://github.com/baocode-dev/baocode/commit/e76b113a8b) · [C-201](https://github.com/baocode-dev/baocode/commit/b6de67eb22)\
  2026-12-02 23:45 通过 168 项定向测试，覆盖窗口路由、同路径两端隔离、保存和回环编码 RPC。[第 3 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-3-批--文件ide-与终端) · V-15-01【已验证】

- [x] 【已完成】~~文件树、主机选择与 Git 导航~~ · T-16 · 来源 [C-063](https://github.com/baocode-dev/baocode/commit/67cc3e0dd6) · [C-107](https://github.com/baocode-dev/baocode/commit/6984eacd05) · [C-115](https://github.com/baocode-dev/baocode/commit/fcc9623606) · [C-132](https://github.com/baocode-dev/baocode/commit/cc0616f81d)\
  2026-12-03 00:18 通过 139 项定向测试，并目检主机筛选、文件树和 Git 多分支筛选等 5 个画面。[第 3 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-3-批--文件ide-与终端) · V-16-01【已验证】

- [x] 【已完成】~~Windows 终端字宽与剪贴板~~ · T-17 · 来源 [C-002](https://github.com/baocode-dev/baocode/commit/89c70c77f6) · [C-085](https://github.com/baocode-dev/baocode/commit/bb5083cf06)\
  2026-12-03 01:42 通过 196 项定向测试，Windows ConPTY 实测字宽与回显，键位和剪贴板由夹具验证。[第 3 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-3-批--文件ide-与终端) · V-17-01【已验证】

### 第 4 批 会话索引、性能与工作台

- [x] 【已完成】~~会话历史索引与跨页查找~~ · T-18 · 来源 [C-025](https://github.com/baocode-dev/baocode/commit/66ae1ebaff) · [C-128](https://github.com/baocode-dev/baocode/commit/baaad630d4)\
  2026-12-03 03:23 收尾通过 44 项定向测试，覆盖回环 RPC、旧端降级、源文件移动或删除和跨页定位。独立远端联验仍暂缓。[第 4 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-4-批--会话索引性能与工作台) · V-18-01【已验证】

- [x] 【已完成】~~长会话布局、行内编辑与性能对照~~ · T-19 · 来源 [C-003](https://github.com/baocode-dev/baocode/commit/4243c1fb78) · [C-046](https://github.com/baocode-dev/baocode/commit/4c3eb4250a) · [C-047](https://github.com/baocode-dev/baocode/commit/52b267aedb) · [C-048](https://github.com/baocode-dev/baocode/commit/cb6fa9e384)\
  2026-12-03 03:36 修复折叠后的滚动范围偏差，折叠、分页及查找的 26 项测试通过。同批行内编辑等 92 项最终回归通过。[第 4 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-4-批--会话索引性能与工作台) · V-19-01【已验证】\
  2026-12-03 07:45 Windows Profile 同机对照未测得提速，结论限原场景。[第 4 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-4-批--会话索引性能与工作台) · V-19-02【已验证】

- [x] 【已完成】~~最近关注、发送键与回复展示~~ · T-20 · 来源 [C-014](https://github.com/baocode-dev/baocode/commit/400ed2fc3a) · [C-021](https://github.com/baocode-dev/baocode/commit/54f714d7ec) · [C-087](https://github.com/baocode-dev/baocode/commit/fb4269f9b2) · [C-138](https://github.com/baocode-dev/baocode/commit/92aa468675) · [C-144](https://github.com/baocode-dev/baocode/commit/8dbe1e69f1) · [C-159](https://github.com/baocode-dev/baocode/commit/982f5e97b7) · [C-161](https://github.com/baocode-dev/baocode/commit/b98a515187) · [C-167](https://github.com/baocode-dev/baocode/commit/a29fc5d352) · [C-189](https://github.com/baocode-dev/baocode/commit/043ff5bbfe)\
  2026-12-03 08:28 定向回归 424 项通过、1 项截图用例跳过。跨主机排序、任务卡、时间和发送键有组件证据。[第 4 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-4-批--会话索引性能与工作台) · V-20-01【已验证】

- [x] 【已完成】~~富内容复制与可取消润色~~ · T-21 · 来源 [C-007](https://github.com/baocode-dev/baocode/commit/7822ae520c) · [C-009](https://github.com/baocode-dev/baocode/commit/a1f2b5b569) · [C-010](https://github.com/baocode-dev/baocode/commit/83a646856c) · [C-012](https://github.com/baocode-dev/baocode/commit/b1bdd8d525) · [C-020](https://github.com/baocode-dev/baocode/commit/90ac612ccc) · [C-061](https://github.com/baocode-dev/baocode/commit/b492f9bb15) · [C-076](https://github.com/baocode-dev/baocode/commit/2969896303) · [C-169](https://github.com/baocode-dev/baocode/commit/4b580f4903) · [C-171](https://github.com/baocode-dev/baocode/commit/68ea06f412) · [C-204](https://github.com/baocode-dev/baocode/commit/4a2bf486a2)\
  2026-12-03 08:28 组件和受控请求覆盖折行、原文复制及润色取消。[第 4 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-4-批--会话索引性能与工作台) · V-21-01【已验证】\
  2026-12-03 10:00 Windows 安装版跨进程实测原生文件引用剪贴板，原生图片剪贴板未覆盖。[沙盒验收原记录](../archive/2026-12-02-baocode-full-port-evidence.md#4e--windows-本地验收与远端暂缓) · V-21-02【已验证】

- [x] 【已完成】~~输入框显示只读插件标签~~ · T-22 · 来源 [C-037 新增插件标签](https://github.com/baocode-dev/baocode/commit/febd063f6e) · [C-060 按会话主机和项目加载](https://github.com/baocode-dev/baocode/commit/46902a9bec)\
  2026-12-03 09:30 Windows 集成工作树通过 99 项定向测试，其中插件标签覆盖断线隐藏、恢复后重载。[定向测试原记录](../archive/2026-12-02-baocode-full-port-evidence.md#4e--插槽定向回归) · V-22-01【已验证】\
  2026-12-03 10:00 Windows x64 沙盒干净安装通过，确认已安装应用能显示只读插件标签。[沙盒验收原记录](../archive/2026-12-02-baocode-full-port-evidence.md#4e--windows-本地验收与远端暂缓) · V-22-02【已验证】

- [x] 【已完成】~~复验远端文件引用与候选菜单~~ · T-23 · 来源 [C-005](https://github.com/baocode-dev/baocode/commit/a13fba9cac) · [C-058](https://github.com/baocode-dev/baocode/commit/fb69d2f06e) · [C-133](https://github.com/baocode-dev/baocode/commit/92f13e235b)\
  2026-12-03 09:30 4E 的 99 项定向测试包含远端 `@~/`、路径规范化、Tab 下钻和窄窗口长路径菜单。含空格目录可整体引用，连续下钻仍有限制。[定向测试原记录](../archive/2026-12-02-baocode-full-port-evidence.md#4e--插槽定向回归) · V-23-01【已验证】

- [ ] 【暂缓】独立远端 SSH 与真实 ACP 授权联验 · T-24 · 来源 [C-016](https://github.com/baocode-dev/baocode/commit/5605792b34) · [C-198](https://github.com/baocode-dev/baocode/commit/4ff92952ad) · [SSH 登录与授权待验项](../archive/2026-12-02-baocode-full-port-evidence.md#5b--ssh-登录入口与真实授权验收范围)\
  2026-12-03 10:00 本地候选验收通过，独立远端 SSH 联验按当时决定暂缓。取得获准的独立联网环境后，再验证真实 Google 授权和系统凭据存储。[沙盒验收原记录](../archive/2026-12-02-baocode-full-port-evidence.md#4e--windows-本地验收与远端暂缓) · V-24-01【已关闭，部分验证】\
  2026-12-09 23:13 `5e4d92f` 补验桌面登录取消与模拟授权成功，范围为 Windows 环回 SSH 和离线 ACP 夹具。[路线图验收原记录](../../ROADMAP.md#最近验证) · V-24-02【已验证】\
  独立远端 SSH 与真实 ACP 授权 · 取得获准的独立联网主机与测试账号后，实测受支持 CLI 的授权回调、系统凭据归属和远端用量。现有环回及离线夹具结果见前两条验证任务。[恢复依据](../archive/2026-12-02-baocode-full-port-evidence.md#5b--ssh-登录入口与真实授权验收范围) · V-24-03【暂缓，待验证】

- [x] 【已完成｜处置：等效保留】~~IDE 和聊天侧栏的手动及提交前审查~~ · T-25 · 来源 [C-206](https://github.com/baocode-dev/baocode/commit/6c90b6f661)\
  4D 保留 Nexus 现有入口，手动和提交前审查回归通过。[第 4 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-4-批--会话索引性能与工作台) · V-25-01【已验证】

- [x] 【已完成】~~工作台恢复、设置与文件变更入口~~ · T-26 · 来源 [C-071](https://github.com/baocode-dev/baocode/commit/a24b2c7e1d) · [C-136](https://github.com/baocode-dev/baocode/commit/8559134ebc) · [C-190](https://github.com/baocode-dev/baocode/commit/b328c5ff5f) · [C-191](https://github.com/baocode-dev/baocode/commit/30b8ed3dff) · [C-195](https://github.com/baocode-dev/baocode/commit/15b3e8b400) · [C-202](https://github.com/baocode-dev/baocode/commit/fe9e4be04a)\
  2026-12-03 08:59 通过 185 项工作台定向测试，覆盖空项目恢复、用量行区分、供应商入口和文件变更菜单。[第 4 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-4-批--会话索引性能与工作台) · V-26-01【已验证】

### 第 5 批 远端内核、Antigravity ACP 与 Swarm

- [x] 【已完成】~~ACP 主机配置、生命周期、命令与用量~~ · T-27 · 来源 [C-013](https://github.com/baocode-dev/baocode/commit/82b7d1779e) · [C-015](https://github.com/baocode-dev/baocode/commit/037150f431) · [C-016](https://github.com/baocode-dev/baocode/commit/5605792b34) · [C-018](https://github.com/baocode-dev/baocode/commit/341d6820a7) · [C-022](https://github.com/baocode-dev/baocode/commit/df4fcca6e6) · [C-023](https://github.com/baocode-dev/baocode/commit/1362ca130f) · [C-025](https://github.com/baocode-dev/baocode/commit/66ae1ebaff) · [C-026](https://github.com/baocode-dev/baocode/commit/8dfb7b216a) · [C-028](https://github.com/baocode-dev/baocode/commit/f2341e43d1) · [C-031](https://github.com/baocode-dev/baocode/commit/551d1c373a) · [C-038](https://github.com/baocode-dev/baocode/commit/2405db5e11) · [C-040](https://github.com/baocode-dev/baocode/commit/048a09ace6) · [C-067](https://github.com/baocode-dev/baocode/commit/38db079829) · [C-076](https://github.com/baocode-dev/baocode/commit/2969896303) · [C-086](https://github.com/baocode-dev/baocode/commit/c9901fc4a3) · [C-126](https://github.com/baocode-dev/baocode/commit/31267082f5) · [C-139](https://github.com/baocode-dev/baocode/commit/caf66c4939) · [C-148](https://github.com/baocode-dev/baocode/commit/3fd03bdf3c) · [C-151](https://github.com/baocode-dev/baocode/commit/cfadfe6080) · [C-154](https://github.com/baocode-dev/baocode/commit/f24de8e3e4) · [C-165](https://github.com/baocode-dev/baocode/commit/b39c6d6466) · [C-173](https://github.com/baocode-dev/baocode/commit/61020f8d2d) · [C-174](https://github.com/baocode-dev/baocode/commit/b83b44b986) · [C-178](https://github.com/baocode-dev/baocode/commit/c78e3cb82a) · [C-185](https://github.com/baocode-dev/baocode/commit/67ffb9a5c4) · [C-198](https://github.com/baocode-dev/baocode/commit/4ff92952ad)\
  2026-12-03 10:34 Windows 主机与模型隔离通过 125 项不同用例。[第 5 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-5-批--远端内核antigravity-acp-与-swarm) · V-27-01【已验证】\
  2026-12-03 11:07 56 项定向测试及真实服务端标准输入输出验证通过，覆盖同项目续接、错误路径和子进程回收。[第 5 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-5-批--远端内核antigravity-acp-与-swarm) · V-27-02【已验证】\
  命令、Plan 与用量保留本批 5D、5E 的分项验收，真实授权仍待独立远端联验。[5D 施工与验收原记录](../archive/2026-12-02-baocode-full-port-evidence.md#5d--施工顺序与验收) · V-27-03【部分验证】

- [x] 【已完成】~~ACP 子会话、Swarm 与空闲回收~~ · T-28 · 来源 [C-017](https://github.com/baocode-dev/baocode/commit/eadd6bace1) · [C-019](https://github.com/baocode-dev/baocode/commit/b3baeb33fe) · [C-027](https://github.com/baocode-dev/baocode/commit/06554c75df) · [C-029](https://github.com/baocode-dev/baocode/commit/d2d95b5e8c) · [C-033](https://github.com/baocode-dev/baocode/commit/956ee601eb) · [C-035](https://github.com/baocode-dev/baocode/commit/aa845253a6) · [C-043](https://github.com/baocode-dev/baocode/commit/9c52007392) · [C-073](https://github.com/baocode-dev/baocode/commit/bc5844c7fc) · [C-140](https://github.com/baocode-dev/baocode/commit/081bdd62f1)\
  2026-12-03 16:58 5C 合并回归 347 项通过、8 项跳过，覆盖交错回放、冷开分页、续流及后台任务。[第 5 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-5-批--远端内核antigravity-acp-与-swarm) · V-28-01【已验证】\
  2026-12-04 03:27 定向回归 129 项通过、1 项跳过，覆盖空闲回收、旧会话续接和增量更新。Bot 沿用既有工具权限范围。[5G 回收原记录](../archive/2026-12-02-baocode-full-port-evidence.md#5g--acp-空闲回收与-bot-边界) · V-28-02【已验证】

- [x] 【已完成】~~Antigravity 安装、取消与复用~~ · T-29 · 来源 [C-016](https://github.com/baocode-dev/baocode/commit/5605792b34)\
  2026-12-10 09:25 联网 Windows 沙盒经 OpenSSH 环回复验取消、首次安装和复用。Linux x64 有 WSL 原生验证，macOS 限归档校验与解包。[第 5 批原记录](../archive/2026-12-02-baocode-full-port-evidence.md#第-5-批--远端内核antigravity-acp-与-swarm) · V-29-01【已验证】\
  2026-12-11 07:55 `db45904` 固定正式包通过部署、安装及复用，CLI 实测版本为 1.5.28。[路线图验收原记录](../../ROADMAP.md#最近验证) · V-29-02【已验证】

### 第 6 批 手机、屏幕与虚拟显示

- [x] 【已完成】~~手机队列、任务状态与增量同步~~ · T-30 · 来源 [C-006](https://github.com/baocode-dev/baocode/commit/99d62f318b) · [C-008](https://github.com/baocode-dev/baocode/commit/fd4da35ee8) · [C-034](https://github.com/baocode-dev/baocode/commit/75b594efdd) · [C-047](https://github.com/baocode-dev/baocode/commit/52b267aedb)\
  6A 离线定向回环通过 74 项，覆盖 ACK 协商、背压、迟到确认、队列同步和旧客户端兼容。[手机同步原记录](../archive/2026-12-02-baocode-full-port-evidence.md#6a--手机会话同步与中继恢复) · V-30-01【已验证】\
  2026-12-04 08:28 通过 121 项定向测试，覆盖重开、分页、淘汰及期间新增消息。手机性能对照未验。[大文件与中继原记录](../archive/2026-12-02-baocode-full-port-evidence.md#6b--手机大文件与中继选项) · V-30-02【已验证】

- [x] 【已完成】~~中继恢复与自动端口映射~~ · T-31 · 来源 [C-077](https://github.com/baocode-dev/baocode/commit/d102c2f2b4) · [C-079](https://github.com/baocode-dev/baocode/commit/e39bbd9201) · [C-081](https://github.com/baocode-dev/baocode/commit/d4d3171c57) · [C-105](https://github.com/baocode-dev/baocode/commit/2e09aa5665)\
  2026-12-06 20:29 固定中继 fork 的 Windows x64 构建及 66 项定向测试通过，覆盖关闭自动映射后回环直连与中继重连。真实路由器映射和释放未验。[大文件与中继原记录](../archive/2026-12-02-baocode-full-port-evidence.md#6b--手机大文件与中继选项) · V-31-01【已验证】\
  真实路由器自动映射与释放 · 准备可观察端口映射和回收的路由器，验证开启、关闭和释放。已有结果覆盖应用回环。[验收范围](../archive/2026-12-02-baocode-full-port-evidence.md#6b--手机大文件与中继选项) · V-31-02【待开始，待验证】

- [x] 【已完成】~~Windows 屏幕观看、键鼠及分辨率~~ · T-32 · 来源 [C-049](https://github.com/baocode-dev/baocode/commit/9fa189912f) · [C-069](https://github.com/baocode-dev/baocode/commit/4b9fe7fddf) · [C-074](https://github.com/baocode-dev/baocode/commit/7b1b974f01) · [C-097](https://github.com/baocode-dev/baocode/commit/99cad8a2bf) · [C-099](https://github.com/baocode-dev/baocode/commit/8d47ad00cf) · [C-109](https://github.com/baocode-dev/baocode/commit/231f94c8cc) · [C-111](https://github.com/baocode-dev/baocode/commit/a43dfd240a) · [C-117](https://github.com/baocode-dev/baocode/commit/0b1eae053a) · [C-119](https://github.com/baocode-dev/baocode/commit/57f9bef1a2)\
  2026-12-06 07:43 通过 34 项定向测试及原生会话验证，覆盖 RDP 断线撤权。采集、键鼠和分辨率的定向验收见同节。[屏幕与输入原记录](../archive/2026-12-02-baocode-full-port-evidence.md#6c--屏幕输入与虚拟显示的验收门槛) · V-32-01【已验证】\
  2026-12-12 19:25 Android 实测活动 RDP 键鼠与电脑优先权。[路线图结项原记录](../../ROADMAP.md#最近完成) · V-32-02【已验证】\
  2026-12-13 12:09 Android 实测活动本机控制台分辨率切换、恢复及剪贴板双向读写。[路线图结项原记录](../../ROADMAP.md#最近完成) · V-32-03【已验证】

- [ ] 【已关闭】验证 RDP 断线后接回本机控制台 · T-33 · 来源 [C-103](https://github.com/baocode-dev/baocode/commit/a45a91e268)\
  2026-12-13 14:28 按当时决定结项。Windows 来宾实测断线后原会话保留，控制台未满足探针要求的持续无人占用条件。接回 API 未调用，原会话接回与出画未验。[结项原记录](../archive/2026-12-02-baocode-full-port-evidence.md#6c--rdp-接回与自动虚拟屏验收结项) · V-33-01【已关闭，部分验证】

- [ ] 【跳过｜已关闭｜不移植】实现 Nexus 的 RDP 自动接回 · T-34 · 来源 [C-103 RDP 会话恢复](https://github.com/baocode-dev/baocode/commit/a45a91e268)\
  2026-12-06 19:01 确定采用 Windows 手动恢复与重连后重新授权，上游常驻恢复服务移出本轮。[屏幕与输入原记录](../archive/2026-12-02-baocode-full-port-evidence.md#6c--屏幕输入与虚拟显示的验收门槛) · V-34-01【取舍记录】\
  2026-12-13 14:28 按当时决定结项。自动接回未实现，当前由 Windows 手动恢复会话后从手机重新开流。接回解锁后的手机出画与键鼠恢复未联验。[结项原记录](../archive/2026-12-02-baocode-full-port-evidence.md#6c--rdp-接回与自动虚拟屏验收结项) · V-34-02【已关闭，未验证】

- [ ] 【已关闭】落实正式虚拟显示驱动 · T-35 · 来源 [C-101](https://github.com/baocode-dev/baocode/commit/ab58c7b669) · [C-103](https://github.com/baocode-dev/baocode/commit/a45a91e268)\
  2026-12-13 14:28 按当时决定结项。Titan 已完成隔离环境选屏、采集、释放和卸载评估。权限收窄的正式签名包及适用的分发许可尚未落实。[结项原记录](../archive/2026-12-02-baocode-full-port-evidence.md#6c--rdp-接回与自动虚拟屏验收结项) · V-35-01【已关闭，部分验证】

- [ ] 【已关闭】完成自动虚拟屏的正式接入 · T-36 · 来源 [C-101](https://github.com/baocode-dev/baocode/commit/ab58c7b669) · [C-103](https://github.com/baocode-dev/baocode/commit/a45a91e268)\
  2026-12-12 12:53 通过 56 项 Flutter 定向测试、7 项原生测试及 x64 Release 构建。同日 19:33，核心租约通过模拟设备验证回收和恢复。[结项原记录](../archive/2026-12-02-baocode-full-port-evidence.md#6c--rdp-接回与自动虚拟屏验收结项) · V-36-01【已验证】\
  2026-12-13 14:28 按当时决定结项。正式服务、驱动和设置入口尚未接入，实机一直保留 VGA，真正无屏时的自动开流与回收未联验。[结项原记录](../archive/2026-12-02-baocode-full-port-evidence.md#6c--rdp-接回与自动虚拟屏验收结项) · V-36-02【已关闭，部分验证】

### 第 7 批 Nexus 适配与候选交付

- [x] 【已完成】~~安装、升级与卸载保护~~ · T-37 · 来源 [Windows 候选包验收要求](../../workflows/development-workflow.md#windows-候选包验收)\
  2026-12-10 23:46 `aeab366` 实测从 v2.0.9 覆盖升级保留数据，运行中拦截卸载，退出后卸载通过。[路线图验收原记录](../../ROADMAP.md#最近验证) · V-37-01【已验证】\
  2026-12-11 08:55 `db45904` 正式包复验干净安装后卸载。[路线图验收原记录](../../ROADMAP.md#最近验证) · V-37-02【已验证】

- [x] 【已完成】~~双语网站与下载说明~~ · T-38 · 来源 [C-056](https://github.com/baocode-dev/baocode/commit/5605dbf483) · [C-089](https://github.com/baocode-dev/baocode/commit/5a443ae741) · [C-091](https://github.com/baocode-dev/baocode/commit/3da18e80d5) · [C-093](https://github.com/baocode-dev/baocode/commit/335074f453) · [C-095](https://github.com/baocode-dev/baocode/commit/d2fad8c069)\
  2026-12-11 双语下载页和安装说明通过隔离构建、Edge 导航及桌面和手机宽度目检。[官网预验原记录](../archive/2026-12-02-baocode-full-port-evidence.md#7a--官网说明与来源版本) · V-38-01【已验证】\
  2026-12-11 22:38 GitHub Pages 上线，当日 23:19 复核中英文页面和下载入口。[路线图验收原记录](../../ROADMAP.md#最近验证) · V-38-02【已验证】

- [x] 【已完成】~~手动升级与产品标识~~ · T-39 · 来源 [C-162](https://github.com/baocode-dev/baocode/commit/8dce21a356)\
  7B Windows 更新组件、版本及身份的 14 项测试通过，验证手动升级设置、Nexus 标识和独立发布入口。发布页使用测试替身。[更新入口原记录](../archive/2026-12-02-baocode-full-port-evidence.md#7b--私有更新入口与候选验证) · V-39-01【已验证】

- [x] 【已完成】~~固定 v2.0.12 安装包、七平台服务端与发布~~ · T-40 · 来源 [C-088](https://github.com/baocode-dev/baocode/commit/c314312ffe) · [C-143](https://github.com/baocode-dev/baocode/commit/219500ff6a) · [C-188](https://github.com/baocode-dev/baocode/commit/365b31c86b)\
  2026-12-06 21:18 固定本地预验提交 `2914598`。当时的本地安装包随附四平台服务端。[候选交付原记录](../archive/2026-12-02-baocode-full-port-evidence.md#7c--本地候选提交与产物) · V-40-01【已验证】\
  2026-12-11 08:55 `db45904` 固定包完成 Windows x64 实机复验，七平台服务端核对同源与哈希。[路线图验收原记录](../../ROADMAP.md#最近验证) · V-40-02【已验证】\
  2026-12-11 14:05 确认 v2.0.12 保留为 Latest，正式版回下载与固定验收包一致。[路线图结项原记录](../../ROADMAP.md#最近完成) · V-40-03【已验证】

## 逐提交台账

[001–088](#001088--原始基线--v2010) · [089–144](#089144--v2010--v2011) · [145–188](#145188--v2011--v2012) · [189–208](#189208--v2012--固定的上游-main-截点)

### 001–088 · 原始基线 → v2.0.10

- [x] 【已完成｜已适配｜证据随施工任务】C-001 · `1 · 已／适配` · 关联任务 [T-05](#第-1-批-windows-与-ssh-可靠性) · [上游 `805274efd4`](https://github.com/baocode-dev/baocode/commit/805274efd4)\\
  独立构建目录只预览；显式清理保留当前和两个回退构建，保护共享目录

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-002 · `3 · 已` · 关联任务 [T-17](#第-3-批-文件ide-与终端) · [上游 `89c70c77f6`](https://github.com/baocode-dev/baocode/commit/89c70c77f6)\\
  IDE 与聊天终端启用 Unicode 15，组合字符独立绘制；真实 Windows ConPTY 字宽与输入通过

- [x] 【已完成｜复用或纳入｜已验证】C-003 · `4 · 已验` · 关联任务 [T-19](#第-4-批-会话索引性能与工作台) · [上游 `4243c1fb78`](https://github.com/baocode-dev/baocode/commit/4243c1fb78)\\
  行内编辑按可用空间展开并锚定边缘；快速重开、关闭回调与历史分页兼容

- [x] 【已完成｜已适配｜证据随施工任务】C-004 · `1 · 已／适配` · 关联任务 [T-06](#第-1-批-windows-与-ssh-可靠性) · [上游 `f2aeb75df0`](https://github.com/baocode-dev/baocode/commit/f2aeb75df0)\\
  SSH 跳板复用、OTP 重连保护和诊断。Windows x64 安装包通过单级跳板夹具验收，真实跳板因环境无法提供已跳过

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-005 · `4 · 已` · 关联任务 [T-23](#第-4-批-会话索引性能与工作台) · [上游 `a13fba9cac`](https://github.com/baocode-dev/baocode/commit/a13fba9cac)\\
  远端 `@~/` 和目录下钻，含空格目录连续下钻仍受分词限制

- [x] 【已完成｜已适配｜已验证】C-006 · `6 · 适配／离线已验` · 关联任务 [T-30](#第-6-批-手机屏幕与虚拟显示) · [上游 `99d62f318b`](https://github.com/baocode-dev/baocode/commit/99d62f318b)\\
  按协商启用 ACK 与增量背压，隔离迟到确认和不同会话，保留旧客户端兼容路径

- [x] 【已完成｜复用或纳入｜已验证】C-007 · `4 · 已验` · 关联任务 [T-21](#第-4-批-会话索引性能与工作台) · [上游 `7822ae520c`](https://github.com/baocode-dev/baocode/commit/7822ae520c)\\
  代码块与表格支持折行，入口见 #061

- [x] 【已完成｜已适配｜已验证】C-008 · `6 · 适配／离线已验` · 关联任务 [T-30](#第-6-批-手机屏幕与虚拟显示) · [上游 `fd4da35ee8`](https://github.com/baocode-dev/baocode/commit/fd4da35ee8)\\
  桌面与兼容手机同步待发消息和队列操作

- [x] 【已完成｜复用或纳入｜已验证】C-009 · `4 · 已验` · 关联任务 [T-21](#第-4-批-会话索引性能与工作台) · [上游 `a1f2b5b569`](https://github.com/baocode-dev/baocode/commit/a1f2b5b569)\\
  引用段落保留查找、复制和选区

- [x] 【已完成｜复用或纳入｜已验证】C-010 · `4 · 已验` · 关联任务 [T-21](#第-4-批-会话索引性能与工作台) · [上游 `83a646856c`](https://github.com/baocode-dev/baocode/commit/83a646856c)\\
  输入框、Markdown 和 Stash 的润色操作支持取消，迟到结果不覆盖文字

- [x] 【已完成｜复用或纳入｜已验证】C-011 · `2 · 已验` · 关联任务 [T-12](#第-2-批-对话正确性与模型协议) · [上游 `5d5c530655`](https://github.com/baocode-dev/baocode/commit/5d5c530655)\\
  Gemini 协议与 `/v1beta` 接口；本机回环端点及设置组件验收通过

- [x] 【已完成｜已适配｜已验证】C-012 · `4 · 已验／适配` · 关联任务 [T-21](#第-4-批-会话索引性能与工作台) · [上游 `b1bdd8d525`](https://github.com/baocode-dev/baocode/commit/b1bdd8d525)\\
  输入框和历史可复制图片及富引用，本机跨项目引用重基，图片不可用时回退纯文本；原生 Windows 剪贴板留 4E

- [x] 【已完成｜已适配｜部分验证】C-013 · `5 · 适配／离线已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `82b7d1779e`](https://github.com/baocode-dev/baocode/commit/82b7d1779e)\\
  本机与 SSH 回环已验回合内实时用量和同一 ACP 会话重启用量恢复；窗口只随同一模型恢复，续接失败后新会话不沿用旧值。真实 CLI 与 SSH 待验

- [x] 【已完成｜已适配｜已验证】C-014 · `4 · 已验／5 · 适配` · 关联任务 [T-20](#第-4-批-会话索引性能与工作台) · [上游 `400ed2fc3a`](https://github.com/baocode-dev/baocode/commit/400ed2fc3a)\\
  委派会话仍归属父会话；ACP 子工具和 Swarm 工作者归属现有子视图，不新增独立侧栏会话

- [x] 【已完成｜已适配｜已验证】C-015 · `5 · 适配／离线已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `037150f431`](https://github.com/baocode-dev/baocode/commit/037150f431)\\
  ACP 新会话加载项目所属主机的记忆索引，沿用现有工具权限。见 [5E ACP 自动记忆](../archive/2026-12-02-baocode-full-port-evidence.md#5e--acp-自动记忆)

- [x] 【已完成｜已适配｜部分验证】C-016 · `5 · 适配／离线已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [T-29](#第-5-批-远端内核antigravity-acp-与-swarm) · [T-24](#第-4-批-会话索引性能与工作台) · [上游 `5605792b34`](https://github.com/baocode-dev/baocode/commit/5605792b34)\\
  SSH ACP 使用预装 CLI，接入执行、模型选择、检查、登录、配额和 Swarm 工作者视图。总览放在主对话内。自动下载安装移至后续迭代，真实环境待验\
  后续记录 后续已补安装、取消和复用。独立远端真实授权仍暂缓。

- [x] 【已完成｜已适配｜证据随施工任务】C-017 · `5 · 适配` · 关联任务 [T-28](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `eadd6bace1`](https://github.com/baocode-dev/baocode/commit/eadd6bace1)\\
  后台命令和子 Agent 接入活动条；主会话日志补判、所属主机的独立输出预览和复制已离线验证

- [x] 【已完成｜复用或纳入｜已验证】C-018 · `5 · 已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `341d6820a7`](https://github.com/baocode-dev/baocode/commit/341d6820a7)\\
  ACP 初始化提供当前项目技能，按原连接和绑定会话接收早到及实时目录，离线回归通过

- [x] 【已完成｜复用或纳入｜已验证】C-019 · `5 · 已验` · 关联任务 [T-28](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `b3baeb33fe`](https://github.com/baocode-dev/baocode/commit/b3baeb33fe)\\
  `next` 等全部前台工具结束或后台化，按队首交接；取消的消息不发送

- [x] 【已完成｜复用或纳入｜已验证】C-020 · `4 · 已验` · 关联任务 [T-21](#第-4-批-会话索引性能与工作台) · [上游 `90ac612ccc`](https://github.com/baocode-dev/baocode/commit/90ac612ccc)\\
  合并行内代码背景，渲染白名单行内 HTML

- [x] 【已完成｜复用或纳入｜已验证】C-021 · `4 · 已验` · 关联任务 [T-20](#第-4-批-会话索引性能与工作台) · [上游 `54f714d7ec`](https://github.com/baocode-dev/baocode/commit/54f714d7ec)\\
  任务快照、折叠字标和里程碑与 #189 合测

- [x] 【已完成｜已适配｜部分验证】C-022 · `5 · 适配／离线已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `df4fcca6e6`](https://github.com/baocode-dev/baocode/commit/df4fcca6e6)\\
  斜杠命令置首并保留参数与附件。手动 `/compact` 独占回合；自动压缩从成功的普通回合识别。两者都须核验所属会话新完成的摘要，再配对写入分隔线与隐藏摘要；不凭用量下降推断压缩。冷启动用量见 #026，真实 CLI 与 SSH 待验

- [x] 【已完成｜已适配｜部分验证】C-023 · `5 · 适配／离线已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `1362ca130f`](https://github.com/baocode-dev/baocode/commit/1362ca130f)\\
  Antigravity ACP 接手只移交未同步历史；预览保留最新结论，详细快照留在所属主机，原记录不改写，失败可重试。真实 CLI、SSH 和候选包待验。见 [5E 跨内核移交](../archive/2026-12-02-baocode-full-port-evidence.md#5e--跨内核移交)

- [x] 【已完成｜已适配｜证据随施工任务】C-024 · `1 · 已／适配` · 关联任务 [T-04](#第-1-批-windows-与-ssh-可靠性) · [上游 `7937e91010`](https://github.com/baocode-dev/baocode/commit/7937e91010)\\
  补 Shell 完成回调、Forge 链接校验、剪贴板容错和 EventLog 轮转及追加；正常和 Restart Manager 退出记录实测通过

- [x] 【已完成｜已适配｜已验证】C-025 · `4 · 已验／5 · 适配` · 关联任务 [T-18](#第-4-批-会话索引性能与工作台) · [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `66ae1ebaff`](https://github.com/baocode-dev/baocode/commit/66ae1ebaff)\\
  4A 已验分页索引和本机／SSH 跨页查找。5E 通过内核切换、跨页折叠和图片刷新定向验收。扩展回归发现的窄侧栏溢出已修复，通过最小宽度组件测试和截图目检。见 [5E 内核切换与查看器](../archive/2026-12-02-baocode-full-port-evidence.md#5e--内核切换与查看器)

- [x] 【已完成｜复用或纳入｜已验证】C-026 · `2 · 已／4 · 复验／5 · 离线已验` · 关联任务 [T-11](#第-2-批-对话正确性与模型协议) · [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `8dfb7b216a`](https://github.com/baocode-dev/baocode/commit/8dfb7b216a)\\
  复用已有压缩分隔线和页脚规则；Antigravity 冷启动手动 `/compact` 恢复原会话用量，不把摘要请求当作保留上下文；压缩后可计算的估值随分隔线落盘，重开历史可还原，没有可靠旧值的历史不补猜

- [x] 【已完成｜复用或纳入｜已验证】C-027 · `5 · 已验` · 关联任务 [T-28](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `06554c75df`](https://github.com/baocode-dev/baocode/commit/06554c75df)\\
  并发子工具不切断主回复、不混入主消息流或持久化链

- [x] 【已完成｜复用或纳入｜已验证】C-028 · `5 · 已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `f2341e43d1`](https://github.com/baocode-dev/baocode/commit/f2341e43d1)\\
  本地与 SSH 的原生 ACP 模型隐藏自定义窗口，采用 CLI 对所选模型上报的窗口。未上报、切换或目录过期时保持未知。保留普通 API 模型的窗口设置及 Sonnet 200K 回归

- [x] 【已完成｜复用或纳入｜已验证】C-029 · `5 · 已验` · 关联任务 [T-28](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `d2d95b5e8c`](https://github.com/baocode-dev/baocode/commit/d2d95b5e8c)\\
  Swarm 工作者子视图按 `@名称` 寻址，发送后回主对话

- [x] 【已关闭｜归并｜随主任务】C-030 · 归并至 [C-029](#001088--原始基线--v2010) · [上游 `3bb063be4e`](https://github.com/baocode-dev/baocode/commit/3bb063be4e)\

- [x] 【已完成｜已适配｜部分验证】C-031 · `5 · 适配／离线已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `551d1c373a`](https://github.com/baocode-dev/baocode/commit/551d1c373a)\\
  模式选择器与 `/plan` 均进入原生 ACP Plan。单独输入只确认模式，不发模型请求；附任务或附件时先确认再发送。拒绝或取消不回退到 Agent，未发送的命令不进入模型移交。计划卡支持退回与明确开始；真实 CLI 待验

- [x] 【已关闭｜归并｜随主任务】C-032 · 归并至 [C-031](#001088--原始基线--v2010) · [上游 `9e86da3c1e`](https://github.com/baocode-dev/baocode/commit/9e86da3c1e)\

- [x] 【已完成｜已适配｜待验证】C-033 · `5 · 适配` · 关联任务 [T-28](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `956ee601eb`](https://github.com/baocode-dev/baocode/commit/956ee601eb)\\
  子调用不登记成主后台任务或抢占主 MCP 结果；已知子会话在空闲时仍走审批，实际 CLI 交互待验

- [x] 【已完成｜已适配｜已验证】C-034 · `6 · 适配／离线已验` · 关联任务 [T-30](#第-6-批-手机屏幕与虚拟显示) · [上游 `75b594efdd`](https://github.com/baocode-dev/baocode/commit/75b594efdd)\\
  同步任务可停止状态，RPC 也校验任务状态与内核能力

- [x] 【已完成｜复用或纳入｜已验证】C-035 · `2 · 已／5 · 已验` · 关联任务 [T-10](#第-2-批-对话正确性与模型协议) · [T-28](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `aa845253a6`](https://github.com/baocode-dev/baocode/commit/aa845253a6)\\
  复用回复建议缓存；Swarm 增量读取、截断恢复及冷加载 isolate 已接入

- [x] 【已关闭｜归并｜随主任务】C-036 · 归并至 [C-035](#001088--原始基线--v2010) · [上游 `eda3893750`](https://github.com/baocode-dev/baocode/commit/eda3893750)\

- [x] 【已完成｜已适配｜已验证】C-037 · `4 · 已验／适配` · 关联任务 [T-22](#第-4-批-会话索引性能与工作台) · [上游 `febd063f6e`](https://github.com/baocode-dev/baocode/commit/febd063f6e)\\
  Claude Code 输入框上方显示启用插件的静态纯文本标签，不接按钮和开关动作

- [x] 【已完成｜复用或纳入｜部分验证】C-038 · `5 · 已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `2405db5e11`](https://github.com/baocode-dev/baocode/commit/2405db5e11)\\
  按有效协议分流；本地与 SSH 共用 ACP 流式探测，先设定所选模型，再发送测试提示。SSH 从同连接的「检查 ACP」目录选模；拒选、旧端、取消、断线和回收通过离线回归。真实供应商及 SSH 待验

- [x] 【已关闭｜归并｜随主任务】C-039 · 归并至 [C-038](#001088--原始基线--v2010) · [上游 `f276dda53e`](https://github.com/baocode-dev/baocode/commit/f276dda53e)\

- [x] 【已完成｜复用或纳入｜部分验证】C-040 · `5 · 已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `048a09ace6`](https://github.com/baocode-dev/baocode/commit/048a09ace6)\\
  SSH 回环 RPC 验证桌面模式选择器与 `/plan` 均由项目主机先切换 ACP 模式，再发送计划任务。真实 SSH 待验

- [x] 【已关闭｜归并｜随主任务】C-041 · 归并至 [C-040](#001088--原始基线--v2010) · [上游 `64c6f06588`](https://github.com/baocode-dev/baocode/commit/64c6f06588)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-042 · `1 · 已` · 关联任务 [T-05](#第-1-批-windows-与-ssh-可靠性) · [上游 `ee67aeb879`](https://github.com/baocode-dev/baocode/commit/ee67aeb879)\\
  过期提示消退、远端会话就地重建和 Windows 跳板保活

- [x] 【已完成｜已适配｜已验证】C-043 · `5 · 部分／离线已验` · 关联任务 [T-28](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `9c52007392`](https://github.com/baocode-dev/baocode/commit/9c52007392)\\
  支持空闲 ACP 会话回收与原 ID 续接，Bot 维持现有工具白名单及内核范围

- [x] 【已关闭｜归并｜随主任务】C-044 · 归并至 [C-043](#001088--原始基线--v2010) · [上游 `1c746c1d4c`](https://github.com/baocode-dev/baocode/commit/1c746c1d4c)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-045 · `1 · 已` · 关联任务 [T-05](#第-1-批-windows-与-ssh-可靠性) · [上游 `c935544b5b`](https://github.com/baocode-dev/baocode/commit/c935544b5b)\\
  SSH 服务端异常防护和会话消失原因

- [x] 【已完成｜已适配｜已验证】C-046 · `4/5 · 适配／离线已验` · 关联任务 [T-19](#第-4-批-会话索引性能与工作台) · [上游 `4c3eb4250a`](https://github.com/baocode-dev/baocode/commit/4c3eb4250a)\\
  状态后台编码、SSH 首装 gzip 及 Swarm 大增量后台读取已验，保留现有缓存策略

- [x] 【已完成｜已适配｜部分验证】C-047 · `4/5/6 · 部分／离线已验` · 关联任务 [T-19](#第-4-批-会话索引性能与工作台) · [T-30](#第-6-批-手机屏幕与虚拟显示) · [上游 `52b267aedb`](https://github.com/baocode-dev/baocode/commit/52b267aedb)\\
  状态、ACP／Swarm 和大文件 Base64 已按各自路径后台处理。手机会话增量复用历史前缀，重开时后台计算大型历史摘要并缓存稳定条目。长历史分页、流式追加、摘要续接、缓存淘汰及 ACK 通过离线回归。真实手机耗时对照待验

- [x] 【已完成｜复用或纳入｜已验证】C-048 · `4 · 已验` · 关联任务 [T-19](#第-4-批-会话索引性能与工作台) · [上游 `cb6fa9e384`](https://github.com/baocode-dev/baocode/commit/cb6fa9e384)\\
  重置视口上方折叠后的布局偏移，消除尾部空白，保留历史分页定位

- [x] 【已完成｜已适配｜部分验证】C-049 · `6 · 产品只读回环已验` · 关联任务 [T-32](#第-6-批-手机屏幕与虚拟显示) · [上游 `9fa189912f`](https://github.com/baocode-dev/baocode/commit/9fa189912f)\\
  正式配对与逐次授权、合成 H.264 回环及 Windows x64 Release 已验；正式助手真实桌面取帧与手机真机待验，物理拔插和安装实机暂缓\
  后续记录 后续 Android 真机验收已有活动 RDP 和本机控制台结果。

- [x] 【已完成｜复用或纳入｜已验证】C-050 · `4 · 已验` · 关联任务 [T-07](#第-1-批-windows-与-ssh-可靠性) · [上游 `119c131755`](https://github.com/baocode-dev/baocode/commit/119c131755)\\
  常规设置支持 Git 提交信息生成规则，保存后即时生效，重置后恢复内置规则

- [x] 【已关闭｜归并｜随主任务】C-051 · 归并至 [C-049](#001088--原始基线--v2010) · [上游 `d3f1af1d3f`](https://github.com/baocode-dev/baocode/commit/d3f1af1d3f)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-052 · `2 · 已` · 关联任务 [T-11](#第-2-批-对话正确性与模型协议) · [上游 `2c58f52a36`](https://github.com/baocode-dev/baocode/commit/2c58f52a36)\\
  中文用量界面统一使用 token 术语

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-053 · `1 · 已` · 关联任务 [T-05](#第-1-批-windows-与-ssh-可靠性) · [上游 `e26038a55a`](https://github.com/baocode-dev/baocode/commit/e26038a55a)\\
  SSH 字节级 ACK、流合并与溢出诊断

- [x] 【已完成｜已适配｜已验证】C-054 · `1/5 · 适配／离线已验` · 关联任务 [T-05](#第-1-批-windows-与-ssh-可靠性) · [上游 `d25742c923`](https://github.com/baocode-dev/baocode/commit/d25742c923)\\
  第 1 批保留显式清理入口和守护进程异常捕获，不在启动时自动清理。5D 从 `package:bao_remote/server.dart` 公开构造签名所用的 `ServerAgyRuntime`，不公开内部 RPC 控制器，不新增 CLI 或 OAuth 兼容入口。ACP 模型探测与远端传输的 42 项离线定向测试通过

- [x] 【已完成｜已适配｜证据随施工任务】C-055 · `1 · 已／适配` · 关联任务 [T-05](#第-1-批-windows-与-ssh-可靠性) · [上游 `cc67d2e778`](https://github.com/baocode-dev/baocode/commit/cc67d2e778)\\
  异步检查构建归属和路径，清理与运行中服务端互斥，跳过未知文件

- [ ] 【已关闭｜不移植｜不适用】C-056 · `7 · 不采用` · 关联任务 [T-38](#第-7-批-nexus-适配与候选交付) · [上游 `5605dbf483`](https://github.com/baocode-dev/baocode/commit/5605dbf483)\\
  不搬入第三方中继赞助文案与曝光承诺

- [x] 【已关闭｜归并｜随主任务】C-057 · 归并至 [C-056](#001088--原始基线--v2010) · [上游 `0f7f3e3bb7`](https://github.com/baocode-dev/baocode/commit/0f7f3e3bb7)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-058 · `4 · 已` · 关联任务 [T-23](#第-4-批-会话索引性能与工作台) · [上游 `fb69d2f06e`](https://github.com/baocode-dev/baocode/commit/fb69d2f06e)\\
  `@` 路径规范化及 `Tab` 下钻

- [x] 【已关闭｜归并｜随主任务】C-059 · 归并至 [C-001](#001088--原始基线--v2010) · [C-055](#001088--原始基线--v2010) · [上游 `4c6e85b422`](https://github.com/baocode-dev/baocode/commit/4c6e85b422)\

- [x] 【已完成｜已适配｜已验证】C-060 · `4 · 已验／适配` · 关联任务 [T-22](#第-4-批-会话索引性能与工作台) · [上游 `46902a9bec`](https://github.com/baocode-dev/baocode/commit/46902a9bec)\\
  按会话主机和项目加载，恢复时刷新，窄布局可横向滚动；不接上游写文件、状态文件和 HTTP

- [x] 【已完成｜复用或纳入｜已验证】C-061 · `4 · 已验` · 关联任务 [T-21](#第-4-批-会话索引性能与工作台) · [上游 `b492f9bb15`](https://github.com/baocode-dev/baocode/commit/b492f9bb15)\\
  折行入口移入适用的右键菜单，与 #007 合测

- [x] 【已关闭｜归并｜随主任务】C-062 · 归并至 [C-058](#001088--原始基线--v2010) · [上游 `48fc670a32`](https://github.com/baocode-dev/baocode/commit/48fc670a32)\

- [x] 【已完成｜已适配｜证据随施工任务】C-063 · `3 · 已／适配` · 关联任务 [T-16](#第-3-批-文件ide-与终端) · [上游 `67cc3e0dd6`](https://github.com/baocode-dev/baocode/commit/67cc3e0dd6)\\
  远程主机对话框支持分组、键盘筛选、直接连接与连接状态。已有项目仍可直接浏览当前主机

- [x] 【已关闭｜归并｜随主任务】C-064 · 归并至 [C-037](#001088--原始基线--v2010) · [C-060](#001088--原始基线--v2010) · [上游 `d7154e772c`](https://github.com/baocode-dev/baocode/commit/d7154e772c)\

- [x] 【已关闭｜归并｜随主任务】C-065 · 归并至 [C-007](#001088--原始基线--v2010) · [C-061](#001088--原始基线--v2010) · [上游 `2b03510fe4`](https://github.com/baocode-dev/baocode/commit/2b03510fe4)\

- [x] 【已完成｜复用或纳入（部分不移植）｜证据随施工任务】C-066 · `1 · 已／6 · 不采用` · 关联任务 [T-06](#第-1-批-windows-与-ssh-可靠性) · [上游 `685fdb7711`](https://github.com/baocode-dev/baocode/commit/685fdb7711)\\
  保留 SSH 跳板凭据共享；Linux Wayland 屏幕修复不属于 Windows 桌面交付

- [x] 【已完成｜已适配（部分不移植）｜证据随施工任务】C-067 · `5 · 适配／6 · 不采用` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `38db079829`](https://github.com/baocode-dev/baocode/commit/38db079829)\\
  保留桌面与服务端各自的数据根；Linux 屏幕捕获不进入 SSH 服务端

- [x] 【已关闭｜归并｜随主任务】C-068 · 归并至 [C-067](#001088--原始基线--v2010) · [上游 `708fe49fcc`](https://github.com/baocode-dev/baocode/commit/708fe49fcc)\

- [ ] 【已关闭｜不移植｜不适用】C-069 · `6 · 不采用` · 关联任务 [T-32](#第-6-批-手机屏幕与虚拟显示) · [上游 `4b9fe7fddf`](https://github.com/baocode-dev/baocode/commit/4b9fe7fddf)\\
  Linux X11 屏幕光标不属于 Windows 客户端或 SSH 服务端

- [x] 【已关闭｜归并｜随主任务】C-070 · 归并至 [C-069](#001088--原始基线--v2010) · [上游 `bad4824827`](https://github.com/baocode-dev/baocode/commit/bad4824827)\

- [x] 【已完成｜复用或纳入｜已验证】C-071 · `4 · 已验` · 关联任务 [T-26](#第-4-批-会话索引性能与工作台) · [上游 `a24b2c7e1d`](https://github.com/baocode-dev/baocode/commit/a24b2c7e1d)\\
  模型引导先关闭再打开新增供应商的设置页

- [x] 【已关闭｜归并｜随主任务】C-072 · 归并至 [C-071](#001088--原始基线--v2010) · [上游 `766fbd2ac6`](https://github.com/baocode-dev/baocode/commit/766fbd2ac6)\

- [x] 【已完成｜已适配｜部分验证】C-073 · `5 · 适配／离线已验` · 关联任务 [T-28](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `bc5844c7fc`](https://github.com/baocode-dev/baocode/commit/bc5844c7fc)\\
  Swarm 冷开、分页与续流已接入。工具记录按名称和参数逐条合并，保留实时结果和未落盘工具；旧快照、重复刷新和同名工作者会话替换已通过定向测试。真实 CLI、跨时区和 SSH 待验

- [x] 【已完成｜已适配｜部分验证】C-074 · `6 · 适配／离线已验` · 关联任务 [T-32](#第-6-批-手机屏幕与虚拟显示) · [上游 `7b1b974f01`](https://github.com/baocode-dev/baocode/commit/7b1b974f01)\\
  键鼠、Unicode、语义快捷键及修饰位图沿用逐次远控授权。剪贴板读写需另行逐次批准，写入后可单独发送粘贴快捷键。手机互操作待验

- [x] 【已关闭｜归并｜随主任务】C-075 · 归并至 [C-074](#001088--原始基线--v2010) · [上游 `32a041c7a6`](https://github.com/baocode-dev/baocode/commit/32a041c7a6)\

- [x] 【已完成｜复用或纳入｜已验证】C-076 · `4 · 已验／5 · 已复验` · 关联任务 [T-21](#第-4-批-会话索引性能与工作台) · [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `2969896303`](https://github.com/baocode-dev/baocode/commit/2969896303)\\
  引用块去底色；本地和 SSH ACP 复用聊天排版提示，启动注入通过离线回归，用户指定交付格式优先

- [x] 【已完成｜已适配｜部分验证】C-077 · `6 · 适配／本地已验` · 关联任务 [T-31](#第-6-批-手机屏幕与虚拟显示) · [上游 `d102c2f2b4`](https://github.com/baocode-dev/baocode/commit/d102c2f2b4)\\
  自动模式仅保留 `hk1`；固定 URL 和日志策略不变，真实手机跨网待验

- [x] 【已关闭｜归并｜随主任务】C-078 · 归并至 [C-076](#001088--原始基线--v2010) · [C-077](#001088--原始基线--v2010) · [上游 `2831e4ea67`](https://github.com/baocode-dev/baocode/commit/2831e4ea67)\

- [x] 【已完成｜已适配｜部分验证】C-079 · `6 · 适配／离线已验` · 关联任务 [T-31](#第-6-批-手机屏幕与虚拟显示) · [上游 `e39bbd9201`](https://github.com/baocode-dev/baocode/commit/e39bbd9201)\\
  自愈探测确认可达才重绑，实网待验，原生逐行日志未引入

- [x] 【已关闭｜归并｜随主任务】C-080 · 归并至 [C-079](#001088--原始基线--v2010) · [上游 `e198d0ba3f`](https://github.com/baocode-dev/baocode/commit/e198d0ba3f)\

- [x] 【已完成｜复用或纳入｜部分验证】C-081 · `6 · 集成／定向已验` · 关联任务 [T-31](#第-6-批-手机屏幕与虚拟显示) · [上游 `d4d3171c57`](https://github.com/baocode-dev/baocode/commit/d4d3171c57)\\
  固定提交通过 Cargo 离线构建及 Flutter 定向回归。覆盖直连、本地中继重连及关闭自动端口映射。真实手机及路由器待验

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-082 · `2 · 已` · 关联任务 [T-11](#第-2-批-对话正确性与模型协议) · [上游 `941394729b`](https://github.com/baocode-dev/baocode/commit/941394729b)\\
  切换模型或上下文大小后同步窗口指示

- [x] 【已完成｜已适配｜证据随施工任务】C-083 · `2 · 已／适配` · 关联任务 [T-13](#第-2-批-对话正确性与模型协议) · [上游 `5808d69c3c`](https://github.com/baocode-dev/baocode/commit/5808d69c3c)\\
  核心提示词识别 Fable 5.2，按官方建议保留 Opus 5.5 为默认建议

- [x] 【已完成｜复用或纳入｜已验证】C-084 · `2 · 已验` · 关联任务 [T-13](#第-2-批-对话正确性与模型协议) · [上游 `2fd6ebe3f2`](https://github.com/baocode-dev/baocode/commit/2fd6ebe3f2)\\
  Fable 5.2 目录、计价、随包技能、演示与测试夹具已更新，保留旧模型和默认选项

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-085 · `3 · 已` · 关联任务 [T-17](#第-3-批-文件ide-与终端) · [上游 `bb5083cf06`](https://github.com/baocode-dev/baocode/commit/bb5083cf06)\\
  选中即复制默认关闭且设置即时生效；Windows `Shift+Insert` 粘贴剪贴板，保留 Linux 主选区和焦点优先级

- [x] 【已完成｜已适配｜已验证】C-086 · `5 · 适配／离线已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `c9901fc4a3`](https://github.com/baocode-dev/baocode/commit/c9901fc4a3)\\
  按当前回合日志补齐搜索来源，ACP 更新按原顺序处理

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-087 · `4 · 已` · 关联任务 [T-20](#第-4-批-会话索引性能与工作台) · [上游 `fb4269f9b2`](https://github.com/baocode-dev/baocode/commit/fb4269f9b2)\\
  跨主机最近关注，新排序见 #159

- [x] 【已完成｜版本登记｜不适用】C-088 · `7 · 已登记` · 关联任务 [T-40](#第-7-批-nexus-适配与候选交付) · [上游 `c314312ffe`](https://github.com/baocode-dev/baocode/commit/c314312ffe)\\
  上游 2.0.10+43，Nexus 独立定版

### 089–144 · v2.0.10 → v2.0.11

- [x] 【已完成｜已适配｜已验证】C-089 · `7 · 文案待候选` · 关联任务 [T-38](#第-7-批-nexus-适配与候选交付) · [上游 `5a443ae741`](https://github.com/baocode-dev/baocode/commit/5a443ae741)\\
  ACP 首页与截图只按候选实测范围更新，不承诺手机控制

- [x] 【已关闭｜归并｜随主任务】C-090 · 归并至 [C-089](#089144--v2010--v2011) · [上游 `5ae9f7e88f`](https://github.com/baocode-dev/baocode/commit/5ae9f7e88f)\

- [x] 【已完成｜已适配｜已验证】C-091 · `7 · 文案待候选` · 关联任务 [T-38](#第-7-批-nexus-适配与候选交付) · [上游 `3da18e80d5`](https://github.com/baocode-dev/baocode/commit/3da18e80d5)\\
  按实际内核与移交方向描述，不声称任意模型无损交接

- [x] 【已关闭｜归并｜随主任务】C-092 · 归并至 [C-091](#089144--v2010--v2011) · [上游 `00f3a0a3b7`](https://github.com/baocode-dev/baocode/commit/00f3a0a3b7)\

- [x] 【已完成｜已适配｜已验证】C-093 · `7 · 文案待候选` · 关联任务 [T-38](#第-7-批-nexus-适配与候选交付) · [上游 `335074f453`](https://github.com/baocode-dev/baocode/commit/335074f453)\\
  正式版中文项目说明和私有安装入口不提前发布候选功能

- [x] 【已关闭｜归并｜随主任务】C-094 · 归并至 [C-093](#089144--v2010--v2011) · [上游 `0aea29ece3`](https://github.com/baocode-dev/baocode/commit/0aea29ece3)\

- [ ] 【已关闭｜不移植｜不适用】C-095 · `7 · 不采用` · 关联任务 [T-38](#第-7-批-nexus-适配与候选交付) · [上游 `d2fad8c069`](https://github.com/baocode-dev/baocode/commit/d2fad8c069)\\
  不采用上游手机演示，保留 Nexus 的 Windows 实机介绍

- [x] 【已关闭｜归并｜随主任务】C-096 · 归并至 [C-095](#089144--v2010--v2011) · [上游 `02025be018`](https://github.com/baocode-dev/baocode/commit/02025be018)\

- [x] 【已完成｜已适配｜部分验证】C-097 · `6 · 适配／离线已验` · 关联任务 [T-32](#第-6-批-手机屏幕与虚拟显示) · [上游 `99cad8a2bf`](https://github.com/baocode-dev/baocode/commit/99cad8a2bf)\\
  Windows 忽略注入事件，过滤幽灵键并对鼠标位移设阈值；物理设备联验待做

- [x] 【已关闭｜归并｜随主任务】C-098 · 归并至 [C-097](#089144--v2010--v2011) · [上游 `92dd5455fc`](https://github.com/baocode-dev/baocode/commit/92dd5455fc)\

- [x] 【已完成｜已适配｜已验证】C-099 · `6 · 适配／离线已验` · 关联任务 [T-32](#第-6-批-手机屏幕与虚拟显示) · [上游 `8d47ad00cf`](https://github.com/baocode-dev/baocode/commit/8d47ad00cf)\\
  Windows 键鼠注入统一使用 Nexus 自有的 32 位标记，模拟 Win32 回归通过

- [x] 【已关闭｜归并｜随主任务】C-100 · 归并至 [C-099](#089144--v2010--v2011) · [上游 `5f45f11aa3`](https://github.com/baocode-dev/baocode/commit/5f45f11aa3)\

- [x] 【已完成｜已适配｜部分验证】C-101 · `6 · 无屏返回、输出发现和桌面请求已接线` · 关联任务 [T-35](#第-6-批-手机屏幕与虚拟显示) · [T-36](#第-6-批-手机屏幕与虚拟显示) · [上游 `ab58c7b669`](https://github.com/baocode-dev/baocode/commit/ab58c7b669)\\
  管理员可预备指定设备的限时租约，桌面请求触发单独的管理员确认。设备启停和跨权限联验待做\
  后续记录 正式虚拟显示驱动与自动接入按实际覆盖范围结项。

- [x] 【已关闭｜归并｜随主任务】C-102 · 归并至 [C-101](#089144--v2010--v2011) · [上游 `e5e17bbf54`](https://github.com/baocode-dev/baocode/commit/e5e17bbf54)\

- [x] 【已完成｜已适配｜部分验证】C-103 · `6/7 · 适配／离线已验` · 关联任务 [T-33](#第-6-批-手机屏幕与虚拟显示) · [T-34](#第-6-批-手机屏幕与虚拟显示) · [T-35](#第-6-批-手机屏幕与虚拟显示) · [T-36](#第-6-批-手机屏幕与虚拟显示) · [上游 `a45a91e268`](https://github.com/baocode-dev/baocode/commit/a45a91e268)\\
  活动 RDP 只读、断线撤权、重连重新授权及 x64 归档已验。会话由 Windows 恢复。真实 RDP、驱动安装及完整 Arm64 打包待做\
  后续记录 活动 RDP 已有 Android 实机验收。自动接回按保留手动恢复的决定结项。

- [x] 【已关闭｜归并｜随主任务】C-104 · 归并至 [C-103](#089144--v2010--v2011) · [上游 `17fd539093`](https://github.com/baocode-dev/baocode/commit/17fd539093)\

- [x] 【已完成｜已适配｜部分验证】C-105 · `6 · 部分移植` · 关联任务 [T-31](#第-6-批-手机屏幕与虚拟显示) · [上游 `2e09aa5665`](https://github.com/baocode-dev/baocode/commit/2e09aa5665)\\
  自动端口映射默认开，可关闭；Windows 本地已验，路由器待验；不接公网地址或 DDNS\
  后续记录 真实路由器映射和释放仍待验证。

- [x] 【已关闭｜归并｜随主任务】C-106 · 归并至 [C-105](#089144--v2010--v2011) · [上游 `0b141a98ab`](https://github.com/baocode-dev/baocode/commit/0b141a98ab)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-107 · `3 · 已` · 关联任务 [T-16](#第-3-批-文件ide-与终端) · [上游 `6984eacd05`](https://github.com/baocode-dev/baocode/commit/6984eacd05)\\
  IDE 和聊天侧栏支持搜索树／列表切换、展开折叠和模式持久化

- [x] 【已关闭｜归并｜随主任务】C-108 · 归并至 [C-107](#089144--v2010--v2011) · [上游 `9e5bbe15cf`](https://github.com/baocode-dev/baocode/commit/9e5bbe15cf)\

- [x] 【已完成｜已适配｜部分验证】C-109 · `6 · 适配／离线已验` · 关联任务 [T-32](#第-6-批-手机屏幕与虚拟显示) · [上游 `231f94c8cc`](https://github.com/baocode-dev/baocode/commit/231f94c8cc)\\
  已接入授权内模式切换、采集重启、切换后帧确认和条件恢复。33 项定向测试、原生模拟和 x64 Release 通过，实机切换待验\
  后续记录 后续已验证活动本机控制台的分辨率切换与恢复。

- [x] 【已关闭｜归并｜随主任务】C-110 · 归并至 [C-109](#089144--v2010--v2011) · [上游 `873e7b9287`](https://github.com/baocode-dev/baocode/commit/873e7b9287)\

- [x] 【已完成｜复用或纳入｜已验证】C-111 · `6 · 中文整包构建已验` · 关联任务 [T-32](#第-6-批-手机屏幕与虚拟显示) · [上游 `a43dfd240a`](https://github.com/baocode-dev/baocode/commit/a43dfd240a)\\
  独立预览助手显式启用 `/utf-8`，与 runner 一致。中文 Windows（`zh-CN`／ACP 936）在锁文件不变的情况下通过 x64 Release 与 Inno Setup 构建，确认收录屏幕助手和 SSH 转接程序

- [x] 【已关闭｜归并｜随主任务】C-112 · 归并至 [C-111](#089144--v2010--v2011) · [上游 `8659aa2177`](https://github.com/baocode-dev/baocode/commit/8659aa2177)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-113 · `1 · 已` · 关联任务 [T-02](#第-1-批-windows-与-ssh-可靠性) · [上游 `c8542caeb3`](https://github.com/baocode-dev/baocode/commit/c8542caeb3)\\
  Windows 托盘初始化、原生通道注册与多窗口关闭

- [x] 【已关闭｜归并｜随主任务】C-114 · 归并至 [C-113](#089144--v2010--v2011) · [上游 `d97e80e818`](https://github.com/baocode-dev/baocode/commit/d97e80e818)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-115 · `3 · 已` · 关联任务 [T-16](#第-3-批-文件ide-与终端) · [上游 `fcc9623606`](https://github.com/baocode-dev/baocode/commit/fcc9623606)\\
  Git 日志支持同时筛选本地分支、远程分支和标签，菜单与分支树均可切换选中状态

- [x] 【已关闭｜归并｜随主任务】C-116 · 归并至 [C-115](#089144--v2010--v2011) · [上游 `99f6b8028f`](https://github.com/baocode-dev/baocode/commit/99f6b8028f)\

- [x] 【已完成｜已适配｜部分验证】C-117 · `6 · 适配／本地已验` · 关联任务 [T-32](#第-6-批-手机屏幕与虚拟显示) · [上游 `0b1eae053a`](https://github.com/baocode-dev/baocode/commit/0b1eae053a)\\
  Windows 只读预览合成 DXGI 独立光标。原生像素回归及正式助手本机采集通过，实际硬件光标移动和手机串流待验

- [x] 【已关闭｜归并｜随主任务】C-118 · 归并至 [C-117](#089144--v2010--v2011) · [上游 `acd86a9d9c`](https://github.com/baocode-dev/baocode/commit/acd86a9d9c)\

- [x] 【已完成｜已适配｜部分验证】C-119 · `6 · Nexus 适配／定向已验` · 关联任务 [T-32](#第-6-批-手机屏幕与虚拟显示) · [上游 `57f9bef1a2`](https://github.com/baocode-dev/baocode/commit/57f9bef1a2)\\
  runner 在 Flutter 控制器销毁前释放通道；确认退出撤销共享并等待采集关闭，取消退出不改状态。安装包、手机及 Restart Manager 待联验

- [x] 【已关闭｜归并｜随主任务】C-120 · 归并至 [C-119](#089144--v2010--v2011) · [上游 `a67ae7aa7b`](https://github.com/baocode-dev/baocode/commit/a67ae7aa7b)\

- [x] 【已完成｜已适配｜已验证】C-121 · `2 · 已／适配` · 关联任务 [T-10](#第-2-批-对话正确性与模型协议) · [上游 `d3b1ed54c9`](https://github.com/baocode-dev/baocode/commit/d3b1ed54c9)\\
  正文建议标签清理已验，保留 Nexus 最后一段尾部提取规则

- [x] 【已关闭｜归并｜随主任务】C-122 · 归并至 [C-121](#089144--v2010--v2011) · [上游 `414d01dc35`](https://github.com/baocode-dev/baocode/commit/414d01dc35)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-123 · `1 · 已` · 关联任务 [T-05](#第-1-批-windows-与-ssh-可靠性) · [上游 `9fb5f47930`](https://github.com/baocode-dev/baocode/commit/9fb5f47930)\\
  SSH 空闲保活、后台静默 2FA 和 Windows 转发

- [x] 【已关闭｜归并｜随主任务】C-124 · 归并至 [C-123](#089144--v2010--v2011) · [上游 `7043f8783e`](https://github.com/baocode-dev/baocode/commit/7043f8783e)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-125 · `1 · 已` · 关联任务 [T-02](#第-1-批-windows-与-ssh-可靠性) · [上游 `b254dc28d0`](https://github.com/baocode-dev/baocode/commit/b254dc28d0)\\
  Windows 路径规范化、`#` 文件定位和资源管理器选中

- [x] 【已完成｜复用或纳入｜已验证】C-126 · `5 · 本地已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `31267082f5`](https://github.com/baocode-dev/baocode/commit/31267082f5)\\
  保留 Claude Code 同路径解析；ACP 同项目联接恢复及他项目拒绝通过 Windows 回环

- [x] 【已关闭｜归并｜随主任务】C-127 · 归并至 [C-126](#089144--v2010--v2011) · [上游 `16f0604da8`](https://github.com/baocode-dev/baocode/commit/16f0604da8)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-128 · `4 · 已` · 关联任务 [T-18](#第-4-批-会话索引性能与工作台) · [上游 `baaad630d4`](https://github.com/baocode-dev/baocode/commit/baaad630d4)\\
  远程长单轮分页上限与边界测试

- [x] 【已关闭｜归并｜随主任务】C-129 · 归并至 [C-128](#089144--v2010--v2011) · [上游 `ec8dc8f431`](https://github.com/baocode-dev/baocode/commit/ec8dc8f431)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-130 · `2 · 已` · 关联任务 [T-11](#第-2-批-对话正确性与模型协议) · [上游 `c5c8b3471c`](https://github.com/baocode-dev/baocode/commit/c5c8b3471c)\\
  缓存命中统计排除未报告的调用，显式零按未命中计，旧记录按上游和模型回退推断

- [x] 【已关闭｜归并｜随主任务】C-131 · 归并至 [C-130](#089144--v2010--v2011) · [上游 `c9142c7cf8`](https://github.com/baocode-dev/baocode/commit/c9142c7cf8)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-132 · `3 · 已` · 关联任务 [T-16](#第-3-批-文件ide-与终端) · [上游 `cc0616f81d`](https://github.com/baocode-dev/baocode/commit/cc0616f81d)\\
  资源管理器支持单子目录折叠，可按目录段选择和操作，设置切换即时生效

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-133 · `4 · 已` · 关联任务 [T-23](#第-4-批-会话索引性能与工作台) · [上游 `92f13e235b`](https://github.com/baocode-dev/baocode/commit/92f13e235b)\\
  文件候选菜单自适应宽度和长路径展示

- [x] 【已关闭｜归并｜随主任务】C-134 · 归并至 [C-133](#089144--v2010--v2011) · [上游 `1d95ed7c71`](https://github.com/baocode-dev/baocode/commit/1d95ed7c71)\

- [x] 【已关闭｜归并｜随主任务】C-135 · 归并至 [C-132](#089144--v2010--v2011) · [上游 `2aea63b0db`](https://github.com/baocode-dev/baocode/commit/2aea63b0db)\

- [x] 【已完成｜复用或纳入｜已验证】C-136 · `4 · 已验` · 关联任务 [T-26](#第-4-批-会话索引性能与工作台) · [上游 `8559134ebc`](https://github.com/baocode-dev/baocode/commit/8559134ebc)\\
  供应商复制与删除移到标题区，保留不同供应商的操作限制和删除确认

- [x] 【已关闭｜归并｜随主任务】C-137 · 归并至 [C-136](#089144--v2010--v2011) · [上游 `8d4d4e97b7`](https://github.com/baocode-dev/baocode/commit/8d4d4e97b7)\

- [x] 【已完成｜复用或纳入｜已验证】C-138 · `4 · 已验` · 关联任务 [T-20](#第-4-批-会话索引性能与工作台) · [上游 `92aa468675`](https://github.com/baocode-dev/baocode/commit/92aa468675)\\
  助手页脚与委派卡片支持时间，聊天显示跨日分隔，兼容旧历史

- [x] 【已完成｜已适配｜部分验证】C-139 · `5 · 适配／离线已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `caf66c4939`](https://github.com/baocode-dev/baocode/commit/caf66c4939)\\
  本机 ACP 设置显示 Google 账号，真实账号待验

- [x] 【已完成｜复用或纳入｜已验证】C-140 · `4/5 · 已验` · 关联任务 [T-28](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `081bdd62f1`](https://github.com/baocode-dev/baocode/commit/081bdd62f1)\\
  复用已完成的总结页脚和独立分叉；原生队友消息及内置引擎回放补齐，工作者发帖不抢占主回合页脚

- [x] 【已关闭｜归并｜随主任务】C-141 · 归并至 [C-140](#089144--v2010--v2011) · [上游 `88a319495f`](https://github.com/baocode-dev/baocode/commit/88a319495f)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-142 · `1 · 已` · 关联任务 [T-02](#第-1-批-windows-与-ssh-可靠性) · [上游 `1f315431f9`](https://github.com/baocode-dev/baocode/commit/1f315431f9)\\
  数据目录的资源管理器调用已等待异步结果

- [x] 【已完成｜版本登记｜不适用】C-143 · `7 · 已登记` · 关联任务 [T-40](#第-7-批-nexus-适配与候选交付) · [上游 `219500ff6a`](https://github.com/baocode-dev/baocode/commit/219500ff6a)\\
  上游 2.0.11+44，正式标签边界为 #144

- [x] 【已完成｜复用或纳入｜已验证】C-144 · `4 · 已验` · 关联任务 [T-20](#第-4-批-会话索引性能与工作台) · [上游 `8dbe1e69f1`](https://github.com/baocode-dev/baocode/commit/8dbe1e69f1)\\
  省略普通用户气泡上方时间标题，保留跨日分隔和助手页脚时间

### 145–188 · v2.0.11 → v2.0.12

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-145 · `1 · 已` · 关联任务 [T-05](#第-1-批-windows-与-ssh-可靠性) · [上游 `e498df40df`](https://github.com/baocode-dev/baocode/commit/e498df40df)\\
  Windows SSH PowerShell 探测，Nexus 首批提前纳入

- [ ] 【已关闭｜不移植｜不适用】C-146 · `2 · 不镜像` · 关联任务 [T-13](#第-2-批-对话正确性与模型协议) · [上游 `c24d44b8e8`](https://github.com/baocode-dev/baocode/commit/c24d44b8e8)\\
  NovAPI 已在 BaoCode 的在线推荐源，含推广链接；Nexus 不新增本地镜像、推广素材或预设配置

- [x] 【已关闭｜归并｜随主任务】C-147 · 归并至 [C-146](#145188--v2011--v2012) · [上游 `a08d65284b`](https://github.com/baocode-dev/baocode/commit/a08d65284b)\

- [x] 【已完成｜已适配｜已验证】C-148 · `5 · 适配／离线已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `3fd03bdf3c`](https://github.com/baocode-dev/baocode/commit/3fd03bdf3c)\\
  本机账号和模型随数据目录保存，设置支持手动刷新

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-149 · `2 · 已` · 关联任务 [T-10](#第-2-批-对话正确性与模型协议) · [上游 `3fd2a9f50b`](https://github.com/baocode-dev/baocode/commit/3fd2a9f50b)\\
  无新用户消息的追加回复支持复制、按回复分叉与独立统计

- [x] 【已关闭｜归并｜随主任务】C-150 · 归并至 [C-149](#145188--v2011--v2012) · [上游 `cb51f24f13`](https://github.com/baocode-dev/baocode/commit/cb51f24f13)\

- [x] 【已完成｜复用或纳入｜已验证】C-151 · `5 · 已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `cfadfe6080`](https://github.com/baocode-dev/baocode/commit/cfadfe6080)\\
  ACP 读写及搜索路径的 Windows 盘符通过映射测试。Plan 跟随和手动打开按目标主机处理盘符，Windows 与 POSIX 定向测试通过

- [x] 【已关闭｜归并｜随主任务】C-152 · 归并至 [C-151](#145188--v2011--v2012) · [上游 `f50a5c3169`](https://github.com/baocode-dev/baocode/commit/f50a5c3169)\

- [x] 【已完成｜已适配｜证据随施工任务】C-153 · `1 · 已／适配` · 关联任务 [T-08](#第-1-批-windows-与-ssh-可靠性) · [上游 `0e8fb5a3eb`](https://github.com/baocode-dev/baocode/commit/0e8fb5a3eb)\\
  浏览器桥迁入 Nexus 的 LocalAppData；旧版 TEMP 回退经夹具验证，Edge 与 Chrome for Testing 跨 TEMP 实测通过

- [x] 【已完成｜已适配｜已验证】C-154 · `5 · 适配／离线已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `f24de8e3e4`](https://github.com/baocode-dev/baocode/commit/f24de8e3e4)\\
  本机上下文面板和设置显示 `/usage` 配额，SSH 沿用主机入口

- [x] 【已关闭｜归并｜随主任务】C-155 · 归并至 [C-154](#145188--v2011--v2012) · [上游 `04ff56d5ea`](https://github.com/baocode-dev/baocode/commit/04ff56d5ea)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-156 · `2 · 已` · 关联任务 [T-09](#第-2-批-对话正确性与模型协议) · [上游 `ea16e4b396`](https://github.com/baocode-dev/baocode/commit/ea16e4b396)\\
  随 #157 一并移植。Responses 重复回复 ID 不再覆盖前一条回复

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-157 · `2 · 已` · 关联任务 [T-09](#第-2-批-对话正确性与模型协议) · [上游 `50f3700182`](https://github.com/baocode-dev/baocode/commit/50f3700182)\\
  流式块按消息隔离，Responses 与 OpenAI Chat 仅为空或缺失 ID 生成回退值。流式、非流式和旧会话回放用例通过

- [x] 【已关闭｜归并｜随主任务】C-158 · 归并至 [C-156](#145188--v2011--v2012) · [C-157](#145188--v2011--v2012) · [上游 `009414f88c`](https://github.com/baocode-dev/baocode/commit/009414f88c)\

- [x] 【已完成｜已适配｜已验证】C-159 · `4 · 已验／适配` · 关联任务 [T-20](#第-4-批-会话索引性能与工作台) · [上游 `982f5e97b7`](https://github.com/baocode-dev/baocode/commit/982f5e97b7)\\
  跨主机统一排名。待处理优先，空闲最多 8 项；角标提示待处理和未读

- [x] 【已关闭｜归并｜随主任务】C-160 · 归并至 [C-159](#145188--v2011--v2012) · [上游 `99b93bab08`](https://github.com/baocode-dev/baocode/commit/99b93bab08)\

- [x] 【已完成｜复用或纳入｜已验证】C-161 · `4 · 已验` · 关联任务 [T-20](#第-4-批-会话索引性能与工作台) · [上游 `b98a515187`](https://github.com/baocode-dev/baocode/commit/b98a515187)\\
  常规设置可切换发送键，已开输入框即时更新键位和提示，工具批准优先

- [x] 【已完成｜已适配｜已验证】C-162 · `7 · 复用／产物待验` · 关联任务 [T-39](#第-7-批-nexus-适配与候选交付) · [上游 `8dce21a356`](https://github.com/baocode-dev/baocode/commit/8dce21a356)\\
  保留 Nexus SHA-256 与 Authenticode 核验说明，不继承上游签名承诺\
  后续记录 正式包已核对 SHA-256、签名状态与回下载。

- [x] 【已完成｜已适配｜证据随施工任务】C-163 · `1 · 已／适配` · 关联任务 [T-05](#第-1-批-windows-与-ssh-可靠性) · [上游 `5eadb7f323`](https://github.com/baocode-dev/baocode/commit/5eadb7f323)\\
  修复 SSH 凭据缓存更新、静默交互状态、部署失败释放进程和 SOCKS5 异步错误

- [x] 【已关闭｜归并｜随主任务】C-164 · 归并至 [C-163](#145188--v2011--v2012) · [上游 `00cdeec783`](https://github.com/baocode-dev/baocode/commit/00cdeec783)\

- [x] 【已完成｜已适配｜已验证】C-165 · `5 · 适配／离线已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `b39c6d6466`](https://github.com/baocode-dev/baocode/commit/b39c6d6466)\\
  保留手改标题，辅助标题优先，ACP 标题用于回退

- [x] 【已关闭｜归并｜随主任务】C-166 · 归并至 [C-165](#145188--v2011--v2012) · [上游 `c9c426d93f`](https://github.com/baocode-dev/baocode/commit/c9c426d93f)\

- [x] 【已完成｜复用或纳入｜已验证】C-167 · `4/7 · 已验（Windows）` · 关联任务 [T-20](#第-4-批-会话索引性能与工作台) · [上游 `a29fc5d352`](https://github.com/baocode-dev/baocode/commit/a29fc5d352)\\
  Windows/Linux Ctrl+Enter，macOS Cmd+Enter；工具批准优先。macOS 仅 Flutter 平台变体，非交付门槛

- [x] 【已关闭｜归并｜随主任务】C-168 · 归并至 [C-161](#145188--v2011--v2012) · [C-167](#145188--v2011--v2012) · [上游 `483339b0f3`](https://github.com/baocode-dev/baocode/commit/483339b0f3)\

- [x] 【已完成｜复用或纳入｜已验证】C-169 · `4 · 已验` · 关联任务 [T-21](#第-4-批-会话索引性能与工作台) · [上游 `4b580f4903`](https://github.com/baocode-dev/baocode/commit/4b580f4903)\\
  去掉润色长度硬拒绝，沿用原输入语言并保留嵌入标记校验

- [x] 【已关闭｜归并｜随主任务】C-170 · 归并至 [C-169](#145188--v2011--v2012) · [上游 `cd5e4df381`](https://github.com/baocode-dev/baocode/commit/cd5e4df381)\

- [x] 【已完成｜复用或纳入｜已验证】C-171 · `4 · 已验` · 关联任务 [T-21](#第-4-批-会话索引性能与工作台) · [上游 `68ea06f412`](https://github.com/baocode-dev/baocode/commit/68ea06f412)\\
  润色保持简洁，上一条回复上下文最多 4,000 个 UTF-16 代码单元

- [x] 【已关闭｜归并｜随主任务】C-172 · 归并至 [C-171](#145188--v2011--v2012) · [上游 `0bb257deaf`](https://github.com/baocode-dev/baocode/commit/0bb257deaf)\

- [x] 【已完成｜已适配｜已验证】C-173 · `5 · 已验／适配` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `61020f8d2d`](https://github.com/baocode-dev/baocode/commit/61020f8d2d)\\
  应用内服务器编辑规则不变；SSH 配置别名可选内核并独立持久化，不写 OpenSSH 配置

- [x] 【已完成｜已适配｜部分验证】C-174 · `5 · 本地已验／适配` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `b83b44b986`](https://github.com/baocode-dev/baocode/commit/b83b44b986)\\
  按主机隔离模型选择与 CLI 目录；缺失重试、显式刷新和旧服务端提示通过 Windows／回环验收。保留 Nexus 启动失败处理；POSIX 原生 shell 与真实 SSH 未验

- [x] 【已关闭｜归并｜随主任务】C-175 · 归并至 [C-174](#145188--v2011--v2012) · [上游 `879a32a374`](https://github.com/baocode-dev/baocode/commit/879a32a374)\

- [x] 【已完成｜已适配｜证据随施工任务】C-176 · `1 · 已／适配` · 关联任务 [T-05](#第-1-批-windows-与-ssh-可靠性) · [T-06](#第-1-批-windows-与-ssh-可靠性) · [上游 `02a5bde078`](https://github.com/baocode-dev/baocode/commit/02a5bde078)\\
  延迟连接未选主机。Windows 回环重拨通过；新 x64 安装包手动重连用 1 次新 OTP 恢复原 RPC 会话并重读文件，正常退出清理通过

- [x] 【已关闭｜归并｜随主任务】C-177 · 归并至 [C-176](#145188--v2011--v2012) · [上游 `a072f47ca5`](https://github.com/baocode-dev/baocode/commit/a072f47ca5)\

- [x] 【已完成｜复用或纳入｜部分验证】C-178 · `5 · 本地已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `c78e3cb82a`](https://github.com/baocode-dev/baocode/commit/c78e3cb82a)\\
  桌面与 SSH 禁用 CLI 自动更新；Windows 离线子进程收到 `true`，真实 CLI 窗口未验

- [x] 【已关闭｜归并｜随主任务】C-179 · 归并至 [C-178](#145188--v2011--v2012) · [上游 `39504d0ab2`](https://github.com/baocode-dev/baocode/commit/39504d0ab2)\

- [x] 【已完成｜已适配｜证据随施工任务】C-180 · `3 · 已／适配` · 关联任务 [T-14](#第-3-批-文件ide-与终端) · [上游 `0bd2680ee3`](https://github.com/baocode-dev/baocode/commit/0bd2680ee3)\\
  编解码、本地／远端文件服务、编辑器、预览、Agent 文件工具、Git 输出和搜索替换均已接入；拒绝有损写入，保留原 NUL 记录解析

- [x] 【已关闭｜归并｜随主任务】C-181 · 归并至 [C-180](#145188--v2011--v2012) · [上游 `0460c1d0e0`](https://github.com/baocode-dev/baocode/commit/0460c1d0e0)\

- [x] 【已完成｜已适配｜证据随施工任务】C-182 · `3 · 已／适配` · 关联任务 [T-15](#第-3-批-文件ide-与终端) · [上游 `94e024cb02`](https://github.com/baocode-dev/baocode/commit/94e024cb02)\\
  SSH 窗口支持独立本机标签。两端同路径的导航、重读、编辑、保存和搜索替换通过定向验收

- [x] 【已关闭｜归并｜随主任务】C-183 · 归并至 [C-180](#145188--v2011--v2012) · [C-182](#145188--v2011--v2012) · 关联任务 [T-15](#第-3-批-文件ide-与终端) · [上游 `e76b113a8b`](https://github.com/baocode-dev/baocode/commit/e76b113a8b)\\
  已随 #180、#182 移植合并结果。编码重开、无损保存和另存按文件所属主机处理

- [x] 【已关闭｜归并｜随主任务】C-184 · 归并至 [C-182](#145188--v2011--v2012) · [C-183](#145188--v2011--v2012) · [上游 `88ad6fc192`](https://github.com/baocode-dev/baocode/commit/88ad6fc192)\

- [x] 【已完成｜已适配｜部分验证】C-185 · `5 · 部分` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [上游 `67ffb9a5c4`](https://github.com/baocode-dev/baocode/commit/67ffb9a5c4)\\
  无屏 Linux 模型与用量探测通过 WSL 内 Linux x64 产物及离线夹具验证，真实供应商 CLI 与账号待验

- [x] 【已关闭｜归并｜随主任务】C-186 · 归并至 [C-185](#145188--v2011--v2012) · [上游 `732f2b7f50`](https://github.com/baocode-dev/baocode/commit/732f2b7f50)\

- [x] 【已关闭｜归并｜随主任务】C-187 · 归并至 [C-173](#145188--v2011--v2012) · [上游 `b0f76ad85c`](https://github.com/baocode-dev/baocode/commit/b0f76ad85c)\

- [x] 【已完成｜版本登记｜不适用】C-188 · `7 · 已登记` · 关联任务 [T-40](#第-7-批-nexus-适配与候选交付) · [上游 `365b31c86b`](https://github.com/baocode-dev/baocode/commit/365b31c86b)\\
  上游 2.0.12+45 及版本边界；Nexus 独立定版

### 189–208 · v2.0.12 → 固定的上游 main 截点

- [x] 【已完成｜复用或纳入｜已验证】C-189 · `4 · 已验` · 关联任务 [T-20](#第-4-批-会话索引性能与工作台) · [上游 `043ff5bbfe`](https://github.com/baocode-dev/baocode/commit/043ff5bbfe)\\
  最新任务展开，早期任务可展开查看里程碑，与 #021 合测

- [x] 【已完成｜复用或纳入｜已验证】C-190 · `4 · 已验` · 关联任务 [T-26](#第-4-批-会话索引性能与工作台) · [上游 `b328c5ff5f`](https://github.com/baocode-dev/baocode/commit/b328c5ff5f)\\
  删掉最后一个会话后保留侧栏项目，重启可恢复

- [x] 【已完成｜已适配｜已验证】C-191 · `4 · 已验／适配` · 关联任务 [T-26](#第-4-批-会话索引性能与工作台) · [上游 `30b8ed3dff`](https://github.com/baocode-dev/baocode/commit/30b8ed3dff)\\
  聊天变更栏右键提供全部保留和撤销。自动保留仅从常规设置开启，默认关闭，保留逐轮回退

- [x] 【已关闭｜归并｜随主任务】C-192 · 归并至 [C-191](#189208--v2012--固定的上游-main-截点) · [上游 `9f362ba9d8`](https://github.com/baocode-dev/baocode/commit/9f362ba9d8)\

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-193 · `3 · 已` · 关联任务 [T-14](#第-3-批-文件ide-与终端) · [上游 `86b9cc56db`](https://github.com/baocode-dev/baocode/commit/86b9cc56db)\\
  编辑器状态栏切换换行后文档标为已修改；本地及回环读写验证 LF／CRLF 按原文落盘

- [x] 【已完成｜复用或纳入｜证据随施工任务】C-194 · `3 · 已` · 关联任务 [T-14](#第-3-批-文件ide-与终端) · [上游 `1334d8982a`](https://github.com/baocode-dev/baocode/commit/1334d8982a)\\
  LSP 新增文本采用目标文档的主导换行；格式化和能力声明回归通过

- [x] 【已完成｜复用或纳入｜已验证】C-195 · `4 · 已验` · 关联任务 [T-26](#第-4-批-会话索引性能与工作台) · [上游 `15b3e8b400`](https://github.com/baocode-dev/baocode/commit/15b3e8b400)\\
  区分同毫秒及进行中／已完成用量行，主题切换后保留展开项。修复 Markdown 重复属性行键及输入法回调的挂载检查

- [x] 【已完成｜已适配｜证据随施工任务】C-196 · `1 · 已／适配` · 关联任务 [T-03](#第-1-批-windows-与-ssh-可靠性) · [上游 `72bb6e9d86`](https://github.com/baocode-dev/baocode/commit/72bb6e9d86)\\
  补 Win32 修饰键同步和相同文本的 IME 提交处理；切窗后编辑保存、中文候选提交和 Backspace 实测通过

- [x] 【已关闭｜归并｜随主任务】C-197 · 归并至 [C-196](#189208--v2012--固定的上游-main-截点) · [上游 `73e76b7edd`](https://github.com/baocode-dev/baocode/commit/73e76b7edd)\

- [x] 【已完成｜已适配｜部分验证】C-198 · `5 · 适配／离线已验` · 关联任务 [T-27](#第-5-批-远端内核antigravity-acp-与-swarm) · [T-24](#第-4-批-会话索引性能与工作台) · [上游 `4ff92952ad`](https://github.com/baocode-dev/baocode/commit/4ff92952ad)\\
  ACP 鉴权失败保留原会话，提示按供应商和主机分流。SSH 显式重登、取消、断线与授权后刷新已通过离线验收；真实供应商 CLI 和账号待验

- [x] 【已关闭｜归并｜随主任务】C-199 · 归并至 [C-198](#189208--v2012--固定的上游-main-截点) · [上游 `f13e7136b4`](https://github.com/baocode-dev/baocode/commit/f13e7136b4)\

- [x] 【已完成｜已适配｜证据随施工任务】C-200 · `1 · 已／适配` · 关联任务 [T-03](#第-1-批-windows-与-ssh-可靠性) · [上游 `fe8eed910b`](https://github.com/baocode-dev/baocode/commit/fe8eed910b)\\
  KeyWatch 跳过只读和失去主焦点的 Markdown 编辑器

- [x] 【已完成｜已适配｜证据随施工任务】C-201 · `3 · 已／适配` · 关联任务 [T-15](#第-3-批-文件ide-与终端) · [上游 `b6de67eb22`](https://github.com/baocode-dev/baocode/commit/b6de67eb22)\\
  本机 CLI 重开已保存的可见 SSH 项目，最近文件转到原主机。已通过窗口与启动请求测试，已安装 `nexus.cmd` 待在候选包联验

- [x] 【已完成｜复用或纳入｜已验证】C-202 · `4 · 已验` · 关联任务 [T-26](#第-4-批-会话索引性能与工作台) · [上游 `fe9e4be04a`](https://github.com/baocode-dev/baocode/commit/fe9e4be04a)\\
  按持久化会话 ID 判定空项目，未落盘草稿不会妨碍恢复

- [x] 【已关闭｜归并｜随主任务】C-203 · 归并至 [C-195](#189208--v2012--固定的上游-main-截点) · [上游 `84c93bb89a`](https://github.com/baocode-dev/baocode/commit/84c93bb89a)\

- [x] 【已完成｜复用或纳入｜已验证】C-204 · `4 · 已验` · 关联任务 [T-21](#第-4-批-会话索引性能与工作台) · [上游 `4a2bf486a2`](https://github.com/baocode-dev/baocode/commit/4a2bf486a2)\\
  引用块复制内部原始 Markdown，保留嵌套引用和格式

- [x] 【已关闭｜归并｜随主任务】C-205 · 归并至 [C-190](#189208--v2012--固定的上游-main-截点) · [C-202](#189208--v2012--固定的上游-main-截点) · [上游 `0e2df4fec8`](https://github.com/baocode-dev/baocode/commit/0e2df4fec8)\

- [x] 【已完成｜等效保留｜已验证】C-206 · `4 · 保留 Nexus 实现` · 关联任务 [T-25](#第-4-批-会话索引性能与工作台) · [上游 `6c90b6f661`](https://github.com/baocode-dev/baocode/commit/6c90b6f661)\\
  IDE 与聊天侧栏仍有手动审查和提交前 AI 审查入口，实测现有审查回归通过

- [x] 【已关闭｜归并｜随主任务】C-207 · 归并至 [C-189](#189208--v2012--固定的上游-main-截点) · [上游 `61fcf77b59`](https://github.com/baocode-dev/baocode/commit/61fcf77b59)\

- [x] 【已完成｜已适配｜证据随施工任务】C-208 · `1 · 已／适配` · 关联任务 [T-07](#第-1-批-windows-与-ssh-可靠性) · [上游 `70af725c73`](https://github.com/baocode-dev/baocode/commit/70af725c73)\\
  默认关闭 Git 自动抓取，保留显式设置；9 个 Windows 真实 Git 回环用例验证后台无 askpass、手动保留认证与失败提示
