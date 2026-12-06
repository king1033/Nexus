# 参与 Nexus 开发

Nexus 是基于 BaoCode 的 Windows Agent 编程工作台。项目介绍和开发环境见 [README](README.md)，贡献范围与交付要求见 [项目约定](AGENTS.md)。

1. **说明问题。** 缺陷反馈应包含 Nexus 版本、Windows 版本、复现步骤、预期与实测结果。涉及新功能、界面行为、架构或新依赖时，先与维护者讨论范围和验收标准。明确的小修复和文档修订可直接提交供审阅。
2. **保持改动集中。** 每次处理一个目标，遵循相邻代码的风格，为行为变更补充相应测试。将上游问题与 Nexus 特有的安装、启动、数据和浏览器集成问题区分开来。
3. **在 Windows 上验证。** 从项目根目录运行 `flutter pub get`。对改动的 Dart 文件运行 `dart format`，再运行 `flutter analyze --no-pub --fatal-infos` 和相关测试，例如 `flutter test --no-pub test/platform/windows_product_identity_test.dart`。Windows CI 的定向用例见 [Windows checks](.github/workflows/checks.yml)。涉及安装器或系统集成时，按 [AI 开发工作流](workflows/development-workflow.md#windows-候选包验收) 验证相应入口。
4. **提交供审阅。** 使用项目的 PR 模板简述改动、原因和验证结果，关联已有 Issue，并说明未验证的范围。提交者应能解释改动及验证结果，包括 AI 辅助完成的部分。合入后默认保留分支；如需删除，按[分支合并与清理](workflows/development-workflow.md#分支合并与清理)取得明确的人工授权。

贡献沿用所改文件的许可证。应用采用 [GPL-3.0-only](LICENSE)，各组件的许可证见对应目录。
