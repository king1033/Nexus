# Nexus 品牌标识

Nexus 是 Windows 上的 Agent 编程工作台。它把 Agent 对话、编辑器、终端、Git 和浏览器工具放在同一个工作区，也能通过 SSH 打开远程项目。主要面向在 Windows 上用 Agent 写代码、检查改动和运行命令的开发者，以及从 Windows 操作远程项目的开发者。[产品定位与使用说明](../../README.md#nexus)

标记延续 Nexus 现有的 N 轮廓。两侧竖笔由一条斜线连接，呼应在同一个工作区操作不同工具和环境的产品价值。右上角的薄荷绿切面标出连接的一端。大块轮廓和高反差让图标缩小后仍能保留 N 的形状。字标的首字母沿用图标左下角的切角，把两者连成一组。

## 文件与用法

| 用途 | SVG | 透明 PNG |
| --- | --- | --- |
| 浅色背景上的完整 Logo | [SVG](nexus-logo-light.svg) | [1008 × 288](nexus-logo-light.png) |
| 深色背景上的完整 Logo | [SVG](nexus-logo-dark.svg) | [1008 × 288](nexus-logo-dark.png) |
| 浅色背景上的纯字标 | [SVG](nexus-wordmark-light.svg) | [680 × 212](nexus-wordmark-light.png) |
| 深色背景上的纯字标 | [SVG](nexus-wordmark-dark.svg) | [680 × 212](nexus-wordmark-dark.png) |
| 浅、深背景通用的独立图标 | [SVG](nexus-icon.svg) | [1024 × 1024](nexus-icon.png) · [32 × 32](nexus-icon-32.png) · [24 × 24](nexus-icon-24.png) · [16 × 16](nexus-icon-16.png) |

页面页首、关于页和品牌展示可使用完整 Logo，推荐显示高度至少为 32 px。工具栏、标签页或需要方形标记的位置可使用独立图标，推荐最小尺寸为 16 px。文件名中的 `light` 和 `dark` 指放置 Logo 的背景。图标的墨绿底板属于图形的一部分，底板之外为透明区域。SVG 字标由路径绘制，无需安装字体。

## 客户端与平台使用

`80aa705` 提交了品牌源文件、生成器，以及 Windows、Chromium 扩展、Flutter Web 和官网兼容图标。14 份生成产物逐字节复建一致，浅深背景目检和 5 项扩展共享测试通过。下述 Flutter 界面、托盘品牌和安装器改动已在此前的本地候选中验证，并纳入 `sync/baocode-2.0.12` 的本地候选提交 `2914598`。干净安装及覆盖升级后的品牌与系统入口仍待正式候选复验。[交付状态](../../ROADMAP.md#当前阶段)

Nexus 的「帮助 → 关于 Nexus」使用完整 Logo，「设置 → 关于」使用独立图标和纯字标。字标随界面主题切换，模型引导、频道连接和便签共用独立图标。

Windows 任务栏、系统托盘、系统通知和安装程序使用同一套独立图标。托盘图标在有未读会话时显示红点。Windows ICO 包含 16、24、32、48、64、128 和 256 px，调试版保留红色标记。Chromium 扩展也使用该图标，工具栏使用 16 和 32 px，扩展管理页另有 48 和 128 px 的资源。覆盖安装时，安装器清除旧版本遗留的两份 Flutter 品牌资源，并使用当前的扩展图标。

网站的 favicon、页眉和页脚使用 Nexus 图标。BaoCode 上游品牌素材和演示截图留供历史查阅。旧扩展商店参考素材已按官网分支核对归属，清理按路径单独确认。

更新素材后，使用已安装 Pillow 的 Python 运行 `python tool/make_nexus_icons.py`，生成 Windows、Chromium 扩展、Web 和网站图标。只更新一处时，可分别使用 `--windows-only`、`--extension-only` 或 `--web-only`。Web 和网站共用独立图标设计，Web 另提供适用于系统裁切的 PWA 图标。
