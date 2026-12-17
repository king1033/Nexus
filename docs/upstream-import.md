# 上游一键导入与推荐上游

Nexus 的 Windows 安装包注册 `nexus://` 协议，可接收模型供应商配置导入请求。站点要唤起 Nexus，请生成 `nexus://provider/import` 链接。BaoCode 的 `baocode.dev/import` 网页生成的是 `baocode://provider/import`，由 BaoCode 的协议处理程序接收。

```
nexus://provider/import?v=1&name=…&protocol=…&url=…&key=…
  → Windows：tool/baocode.iss 注册，--nexus-link → open_requests.cpp
  → Flutter：code_args.dart 的 importRequestMarker → workbench._importUpstream
      → upstream_import_dialog.dart 确认（可改名）→ ModelProviders 写入 + 钥匙串
      → 打开 设置 → 模型 中这个上游的页面
```

## Nexus 链接参数

示例链接为 `nexus://provider/import?v=1&name=Example&protocol=anthropic&url=https%3A%2F%2Fapi.example.com`。导入需要在 Nexus 的确认框中确认，密钥可在导入后通过「设置 → 模型」补填。

| 参数 | 必填 | 说明 |
| --- | --- | --- |
| `v` | 否 | 版本，目前只有 `1`；其他值拒绝 |
| `url` | 是 | Base URL，http 或 https。Anthropic 协议由 Claude Code 添加 `/v1`，OpenAI 协议缺少版本时由 Nexus 添加 `/v1`，Gemini 协议的裸域名由 Nexus 添加 `/v1beta` |
| `protocol` | 否 | `anthropic`（默认）、`openai-chat`、`openai-responses`、`gemini`。不接受 `codex`（使用账号登录） |
| `name` | 否 | 显示名，最长 64；缺省用 host |
| `key` | 否 | API key，最长 512；缺省时导入后再填 |

只接受这几个字段，这是安全边界：上游的 `env`（会成为 Claude Code 的环境变量，
能用来执行代码）、认证方式、模型列表等都不能经链接写入。未知参数忽略。

同一协议、同一 Base URL 的上游已存在时，确认框给「更新它的密钥」和「另存为新上游」。

## BaoCode 上游的推荐列表与网页

Nexus 的模型设置读取 BaoCode 的推荐列表。以下记录列表来源和 BaoCode 的收录入口。

Nexus 从 [BaoCode 推荐列表](https://baocode.dev/featured/upstreams.json) 获取数据。应用打开模型设置时拉取
（`lib/models/featured_upstreams_io.dart`，走应用代理，一小时内不重复拉），连同 Logo 存在
数据目录的 `cache/featured/`；拉不到时用上次存下的，第一次就拉不到则不显示卡片。

```json
{
  "version": 1,
  "upstreams": [
    {
      "id": "example",
      "name": "Example",
      "url": "https://example.com/register?aff=xxxx",
      "logo": "example.svg",
      "description": { "en": "Claude and GPT at cost price", "zh": "Claude、GPT 成本价直供" },
      "hosts": ["api.example.com", "example.com"]
    }
  ]
}
```

- `url`：点卡片打开的地址，允许带推广参数。
- `logo`：SVG 或 PNG（建议 64×64 以上、正方形、自带底色，深浅主题都能看清）；
  缺省显示名称首字母。
- `hosts`：从这些域名导入时，确认框写「已收录在 BaoCode：名称」。只是提示，
  未收录的站点导入不受任何限制。
- 卡片顺序每次打开页面随机；最后一张固定为「展示你的站点」，指向 BaoCode 的供应商接入页。
- 用户已有某个收录站点的上游（上游的域名在该站点的 `hosts` 里，比如从它的令牌页导入过），
  这些站点始终排在最前，其他站点照常随机排在后面，「展示你的站点」也照常在最后；「为什么我
  看到这个？」换成说明这一点的版本。这是给站长的承诺：从您站点来的用户，您始终在首位。

## BaoCode 收录入口

站长可参考 [BaoCode 供应商接入说明](https://baocode.dev/upstreams)，并通过 [BaoCode 上游收录表单](https://github.com/baocode-dev/baocode/issues/new?template=upstream-listing.yml) 提交申请。收录列表及配套素材由 BaoCode 维护。Nexus 的一键导入接入方式见本文的「Nexus 链接参数」。
