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
- 安装页：同时更新 [`download.html`](download.html) 和 [`zh/download.html`](zh/download.html)。下载入口指向 Nexus 的 GitHub 私有发行页，需要仓库访问权限。「BaoCode 官网（第三方）」只提供跳转，不提供 Nexus 不支持的平台下载。
- 更新日志：同时更新 [`changelog-en.html`](_source/changelog-en.html) 和 [`changelog-zh.html`](_source/changelog-zh.html)，以 Nexus 正式版发布说明为准。
- 外观：主题与语言切换由 [`head.js`](head.js) 处理。首页样式在首页模板，安装页和更新日志共用 [`style.css`](style.css)。

## 产物边界

[`_source/build.mjs`](_source/build.mjs) 输出上述六个页面及必需的脚本、样式、图标、首屏截图与通用响应头。新增公用静态素材时，在构建清单中显式添加。

BaoCode 的 20 张历史截图保留在 [shots/](shots/) 顶层，供历史查阅。旧页面、数据 feed 和旧下载路由随仓库保留，供兼容流程使用。默认预览读取 `build/site/`。

旧 README 截图工具需要显式运行 `node site/_source/serve.mjs --legacy-shots`。该模式读取 `site/` 并提供 `/__shots`，默认预览下该地址返回 404。[截图工具](_source/readme-shots.mjs)

`9be7492` 收尾了旧源码目录迁移，并将历史页和更新日志生成器的语言链接改为站内路径。复核时 14 份构建产物与迁移前的验收结果一致，四个产品页面可访问，旧截图模式的入口及 12 个引用资源可访问，更新日志生成测试通过。

本流程只构建和预览 Nexus 官网，不执行部署。Flutter Web 入口不在官网或当前客户端交付范围内。
