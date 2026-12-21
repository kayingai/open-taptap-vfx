# open-taptap-vfx

**SuperVfxSDK 0.2.0** 对外分发包：面向 **TapTap Maker / UrhoX** 的明文 Flipbook 特效 SDK、运行时着色器、starter 示例与 **AI Agent 接入指南**。

> **0.2.0 变更**：移除 `.vfxp` 加密包、`masterKey`、`license.json` 与 HMAC 校验；特效以明文图集 + manifest 分发，下载授权统一由 Asset Server 的 Bearer Token 完成。旧版加密示例见 `v1.x` 标签/分支。

## 包含内容

- **SDK**：`scripts/vfx_sdk/`（版本 `0.2.0`，公共入口 `require "scripts.vfx_sdk.init"`，纯明文 `catalog` 模式）
- **运行时着色器**：`assets/shaders/blgl/`（`vfx_flipbook.shader`、`vfx_flipbook_add.shader`、`vfx_backdrop.shader`）
- **明文 Starter**：`samples/`（5 个示例特效：`741` 圣盾弹射、`341` 雪雾爆裂、`4613` 裂空双陨、`4786` 垂直雷柱、`141` 炼金毒雾；含 `manifest.json`、`vfx_catalog.lua`、`textures/vfx/*.png|xml`、`thumbs/`）
- **文档**：`AGENTS.md`（AI Agent 入口）、`docs/AGENT_INSTALL_GUIDE.md`、`docs/API_REFERENCE.md`
- **示例代码**：`examples/basic_usage.lua`、`multi_instance.lua`、`modify_by_id.lua`
- **预览图**：`docs/previews/preview_<id>.png`

## 快速接入（明文 starter 自测）

把以下文件拷进 TapTap Maker / UrhoX 工程：

| 源（本仓库） | 目标（工程） |
| --- | --- |
| `scripts/vfx_sdk/` | `scripts/vfx_sdk/` |
| `assets/shaders/blgl/*.shader` | `assets/shaders/blgl/` |
| `samples/textures/vfx/` | `assets/textures/vfx/` |
| `samples/vfx_catalog.lua` | `scripts/data/vfx_catalog.lua` |

```lua
local VfxSDK = require "scripts.vfx_sdk.init"
local Catalog = require "scripts.data.vfx_catalog"

function Start()
    local ok, err = VfxSDK.init({ catalog = Catalog, maxCachedTextures = 4 })
    if not ok then print("[vfx] init failed:", err and err.code) return end
    VfxSDK.preload({ 4786 })

    local fx = VfxSDK.spawn(4786, {
        parent = someNode,
        position = Vector3(0, 1.2, 0),
        baseSize = 2.5,
        loop = true,
    })
end

function HandleUpdate(eventType, eventData)
    VfxSDK.update(eventData["TimeStep"]:GetFloat())
end

function Stop()
    VfxSDK.shutdown()
end
```

## 从 Asset Server 获取完整特效库（Token + MCP）

完整特效库不在本仓库内，由 **kaying-asset-server** 提供（目录与预览公开，不对外展示特效总数）。每个特效解压到工程 `assets/` 后得到 `textures/vfx/atlas_<id>.png/.xml`、`textures/vfx/thumbs/thumb_<id>.png` 与 `manifest.json`。

1. 向 Asset Server 管理员申请一个 Bearer Token（管理页 `/admin` 或 CLI `keys create`），配置到 MCP 客户端：
   - **HTTP MCP（推荐，远程 Agent）**：`<ASSET_SERVER_URL>/mcp`，请求头 `Authorization: Bearer <token>`；可调用 `search_assets`/`get_asset`/`get_quota`，下载用同一 token 走 REST `GET /v1/assets/kayingvfx:<id>/download`
   - **stdio MCP（与 Asset Server 同机或可访问其 SQLite/存储目录）**：`node dist/cli.js mcp`，环境变量 `ASSET_TOKEN=<token>`、`ASSET_SERVER_DB_PATH=<sqlite>`、`ASSET_SERVER_VFX_DIR=<vfx-dist>`（可选 `ASSET_DOWNLOAD_DIR=<目标目录>`）；提供本地解压的 `download_asset`
2. 让 AI Agent 按 [`AGENTS.md`](./AGENTS.md) 与 [`docs/AGENT_INSTALL_GUIDE.md`](./docs/AGENT_INSTALL_GUIDE.md) 执行，典型调用：
   - `search_assets(query="…", types=["vfx"])` → 查特效（`kayingvfx:<id>`）
   - `get_asset(id="kayingvfx:741")` → 查看元数据、预览与 `entitlement`
   - stdio MCP：`download_asset(id="kayingvfx:741", dest_dir="…")` → 下载 zip 并解压；HTTP/REST：`curl -H "Authorization: Bearer $TOKEN" -o vfx_741.zip <BASE>/v1/assets/kayingvfx%3A741/download` 后解压
3. 合并所需的 `effects` 生成 `scripts/data/vfx_catalog.lua`（或运行时用 `VfxSDK.CatalogLoader.fromJson(manifestJson)` 转成 catalog）。

> **计数说明**：同一 Token + 同一特效在 24 小时滚动窗口内只计一次额度；窗口内重复下载不扣额度。预览图 `/vfx/previews/thumb_<id>.png` 公开，无需 Token。Token 错误/额度耗尽分别返回 `401/403 QUOTA_EXCEEDED/410 TOKEN_EXPIRED|TOKEN_REVOKED`。

## 一键复制给 AI Agent（由 Agent 通过 Asset Server MCP 接入）

```text
请把 SuperVfxSDK 0.2.0 明文特效接入当前 TapTap Maker / UrhoX 项目：
1. 读取仓库 AGENTS.md 和 docs/AGENT_INSTALL_GUIDE.md，严格按步骤执行。
2. 通过已配置的 Asset Server MCP（token 已配置在 ASSET_TOKEN 或 MCP 请求头）：
   - search_assets(types=["vfx"], query="目标特效名") 找到 kayingvfx:<id>
   - get_asset(id) 确认元数据与 entitlement
   - download_asset(id, dest_dir="<项目根>") 下载并解压到 assets/
3. 仅拷贝运行时文件：scripts/vfx_sdk/ -> scripts/vfx_sdk/；assets/shaders/blgl/*.shader -> assets/shaders/blgl/；
   下载的特效资源解压到 assets/（保持 textures/vfx/ 目录结构）。
4. 生成/更新 scripts/data/vfx_catalog.lua（catalog 字段与 samples/vfx_catalog.lua 一致），不要把 docs/、examples/ 拷进游戏。
5. 在启动逻辑 VfxSDK.init({ catalog = Catalog }) 初始化（可选 preload），每帧 VfxSDK.update(dt)，退出 VfxSDK.shutdown()；
   触发处调用 VfxSDK.spawn(<id>, { parent = targetNode, position = Vector3(0,1,0), baseSize = 2.0 })。
6. 完成后列出修改文件、初始化与 spawn 位置，并说明 token 额度/错误处理（401/403/410）。
```

## Starter 5 个示例

| 预览 | 名称 | 编号 | 分类 | 元素 | 时长 | 默认循环 |
| --- | --- | ---: | --- | --- | ---: | :---: |
| <img src="docs/previews/preview_741.png" width="88" alt="圣盾弹射" /> | 圣盾弹射 | `741` | 天罚圣光 | 光 | 1.68s | 否 |
| <img src="docs/previews/preview_341.png" width="88" alt="雪雾爆裂" /> | 雪雾爆裂 | `341` | 潮汐水舞 | 冰 | 1.40s | 否 |
| <img src="docs/previews/preview_4613.png" width="88" alt="裂空双陨" /> | 裂空双陨 | `4613` | 烈焰陨星 | 火 | 9.75s | 否 |
| <img src="docs/previews/preview_4786.png" width="88" alt="垂直雷柱" /> | 垂直雷柱 | `4786` | 雷霆电光 | 雷 | 2.40s | 是 |
| <img src="docs/previews/preview_141.png" width="88" alt="炼金毒雾" /> | 炼金毒雾 | `141` | 秘术法阵 | 毒 | 5.10s | 是 |

## 目录结构

```text
open-taptap-vfx/
  AGENTS.md                      # AI Agent 使用指令（v2）
  README.md
  scripts/vfx_sdk/               # SuperVfxSDK 0.2.0（明文 catalog）
    init.lua                     # 唯一公共入口
    catalog_loader.lua           # manifest JSON/table -> catalog
    registry.lua / params.lua / cache.lua / instance.lua / stage.lua / shader_provider.lua / errors.lua / version.lua
  assets/shaders/blgl/           # 3 个运行时着色器
  samples/
    manifest.json                # vfx-manifest/v1（5 个 starter）
    vfx_catalog.lua              # 可直接 require 的 catalog 表
    textures/vfx/atlas_*.png|xml
    textures/vfx/thumbs/thumb_*.png
  docs/
    AGENT_INSTALL_GUIDE.md
    API_REFERENCE.md
    previews/
  examples/
    basic_usage.lua / multi_instance.lua / modify_by_id.lua
```

## 版本与支持

- 版本 `0.2.0`，目录协议 `vfx-manifest/v1`；`1.x`（加密 `.vfxp`）分支冻结，不再更新。
- 更多特效、商业授权与 Token 签发请联系发行方 / Asset Server 管理员。
