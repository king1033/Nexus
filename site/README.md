# Nexus 官网维护

从仓库根目录运行：

```bash
node site/_source/build.mjs
node site/_source/serve.mjs
```

构建只使用本地素材，重新生成 `build/site/`。预览监听 `http://127.0.0.1:4322/`；可用环境变量 `PORT` 指定其他本机端口。改动页面、样式或资源后重新构建，再刷新浏览器。

| 页面 | 英文 | 简体中文 |
| --- | --- | --- |
| 产品首页 | `/` | `/zh/` |
| Windows x64 安装页 | `/download` | `/zh/download` |
| Nexus 更新日志 | `/changelog` | `/zh/changelog` |

## 双语编辑入口

- 首页的共用模板与中英文文案字典位于 [`_source/home.html`](_source/home.html)。首屏使用 Windows Sandbox 中 Nexus 内置演示会话的[实机截图](assets/nexus-windows-workbench.webp)，英文页图注标明截图为中文界面。
- 安装页：同时更新 [`download.html`](download.html) 和 [`zh/download.html`](zh/download.html)。下载入口指向 Nexus 的 GitHub 发布页。「BaoCode 官网（第三方）」只提供跳转，不提供 Nexus 不支持的平台下载。
- 更新日志：同时更新 [`changelog-en.html`](_source/changelog-en.html) 和 [`changelog-zh.html`](_source/changelog-zh.html)，以 Nexus 正式版发布说明为准。
- 外观：主题与语言切换由 [`head.js`](head.js) 处理。首页样式在首页模板，安装页和更新日志共用 [`style.css`](style.css)。

## 产物边界

[`_source/build.mjs`](_source/build.mjs) 输出上述六个页面及必需的脚本、样式、图标、首屏截图与通用响应头。新增公用静态素材时，在构建清单中显式添加。

BaoCode 的 20 张历史截图保留在 [shots/](shots/) 顶层，供历史查阅。旧页面、数据 feed 和旧下载路由随仓库保留，供兼容流程使用。默认预览读取 `build/site/`。

旧 README 截图工具需要显式运行 `node site/_source/serve.mjs --legacy-shots`。该模式读取 `site/` 并提供 `/__shots`，默认预览下该地址返回 404。[截图工具](_source/readme-shots.mjs)

## GitHub Pages 项目站点

[公开站点](https://king1033.github.io/Nexus/) 使用 GitHub Actions 作为 Pages 发布来源。官网的源码和产物范围见上文。

1. 同步双语下载页的版本号、正式版链接、安装包文件名和校验命令，并补齐对应的双语日志条目与版本锚点。根 [README](../README.md#构建与安装) 和 [安装指南](../docs/release.md#安装与升级) 使用相同版本。
2. 本地预览并目检变更页面，再运行 `node site/_source/build.mjs --base-path=/Nexus` 验证 Pages 产物，核对站内资源、双语导航和版本锚点。项目站点构建会为站内路径添加 `/Nexus` 前缀，将下载页和更新日志输出为目录首页。默认预览服务使用不带前缀的构建。
3. 确认远端 `main` 包含已验证的官网改动。获部署授权后，在 [Deploy Nexus website](../.github/workflows/pages.yml) 手动运行 `main`。核对本次运行的源码 SHA、构建和部署结果。
4. 从未登录的公开入口检查双语首页、下载页和更新日志。核对下载按钮指向目标正式版，更新链接可跳到对应版本，旧版日志锚点仍可访问。将部署提交、运行链接和线上核对结果记入 [路线图](../ROADMAP.md)。
