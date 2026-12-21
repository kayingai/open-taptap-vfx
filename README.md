# open-taptap-vfx

**SuperVfxSDK 0.2.0** 是面向 TapTap Maker / UrhoX 的明文 Flipbook 特效 SDK，包含 Lua 运行时、运行时着色器、starter 示例、接入文档与示例代码。

> 0.2.0 改用明文图集 + manifest 分发，不再包含 `.vfxp` 加密包、`masterKey`、`keyProvider` 与 `license.json`。完整特效库由 kaying-asset-server 提供；旧版加密示例保留在 `v1.x` 分支。

## 包含内容

- **SDK**：`scripts/vfx_sdk/`（版本 `0.2.0`，入口 `require "scripts.vfx_sdk.init"`，明文 `catalog` 模式）
- **运行时着色器**：`assets/shaders/blgl/`（`vfx_flipbook.shader`、`vfx_flipbook_add.shader`、`vfx_backdrop.shader`）
- **Starter 示例**：`samples/`（含 `vfx_catalog.lua`、`manifest.json`、5 个示例特效的 `textures/vfx/*.png|xml` 与缩略图）
- **文档**：`AGENTS.md`、`docs/AGENT_INSTALL_GUIDE.md`、`docs/API_REFERENCE.md`
- **示例代码**：`examples/basic_usage.lua`、`multi_instance.lua`、`modify_by_id.lua`
- **预览图**：`docs/previews/preview_<id>.png`

## 快速开始

将以下文件拷贝到 TapTap Maker / UrhoX 工程：

| 本仓库 | 目标工程 |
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

## 接入 Asset Server

完整特效库由 **kaying-asset-server** 提供，按单个特效打包为 zip，内含 `manifest.json`、`textures/vfx/atlas_<id>.png/.xml` 与 `textures/vfx/thumbs/thumb_<id>.png`。

1. 向 Asset Server 管理员申请 Bearer Token。
2. 配置 MCP 或直接调用 REST：
   - **HTTP MCP**：`<ASSET_SERVER_URL>/mcp`，请求头 `Authorization: Bearer <token>`；可使用 `search_assets`、`get_asset`、`get_quota`、`list_providers`。下载通过 REST `GET /v1/assets/kayingvfx%3A<id>/download`（带同一 Authorization）。
   - **stdio MCP**：`node dist/cli.js mcp`，需与 Asset Server 的数据库和 VFX 目录同机可访问；环境变量 `ASSET_TOKEN`、`ASSET_SERVER_DB_PATH`、`ASSET_SERVER_VFX_DIR`（可选 `ASSET_DOWNLOAD_DIR`），支持 `download_asset` 下载并解压。
3. 常用调用示例：
   - `search_assets(query="圣盾弹射", types=["vfx"])` → 命中 `kayingvfx:741`
   - `get_asset(id="kayingvfx:741")` → 查看元数据、预览地址与 `entitlement`
   - `download_asset(id="kayingvfx:741", dest_dir="…")`（stdio）或 REST 下载 → 解压到工程 `assets/`
4. 将下载得到的特效条目合并生成 `scripts/data/vfx_catalog.lua`；也可以在运行时用 `VfxSDK.CatalogLoader.fromJson(manifestJson)` 解析 `manifest.json` 生成 catalog。

预览图地址 `/vfx/previews/thumb_<id>.png` 无需 Token。同一 Token 对同一特效在 24 小时内重复下载只计一次额度。鉴权或额度错误返回 `401` / `403` / `410`，具体错误码见安装指南。

## Starter 示例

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
  AGENTS.md                      # Agent 协作说明
  README.md
  scripts/vfx_sdk/               # SuperVfxSDK 0.2.0（明文 catalog）
    init.lua                     # 公共入口
    catalog_loader.lua           # manifest JSON/table -> catalog
    registry.lua / params.lua / cache.lua / instance.lua / stage.lua / shader_provider.lua / errors.lua / version.lua
  assets/shaders/blgl/           # 运行时着色器
  samples/
    manifest.json                # vfx-manifest/v1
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

- 版本 `0.2.0`，资源清单协议 `vfx-manifest/v1`；`1.x`（加密 `.vfxp`）分支已冻结。
- 更多特效、商业授权与 Token 签发请联系发行方或 Asset Server 管理员。
- 完整的安装、初始化与参数调整步骤见 [`docs/AGENT_INSTALL_GUIDE.md`](docs/AGENT_INSTALL_GUIDE.md)，API 签名与白名单见 [`docs/API_REFERENCE.md`](docs/API_REFERENCE.md)。
