# open-taptap-vfx — Agent 协作说明（SuperVfxSDK 0.2.0）

本仓库是 **SuperVfxSDK 0.2.0** 的分发包：明文 Flipbook 特效 SDK、3 个运行时着色器、5 个 starter 明文特效、示例与接入文档。远端仓库：`https://github.com/kayingai/open-taptap-vfx`

## 接入约定

1. **公共入口**：使用 `local VfxSDK = require "scripts.vfx_sdk.init"`。不要直接 require 内部模块（`registry.lua`、`cache.lua`、`instance.lua` 等）。
2. **资源模式**：0.2.0 使用明文 `catalog`，不再包含 `.vfxp`、`masterKey`、`licenses.json`、`keyProvider`、`strict`、`signingKey`。`VfxSDK.init` 传入 `packs` 等旧参数会返回 `INVALID_ARG`。
3. **安装文件**（拷到目标工程）：
   - `scripts/vfx_sdk/` → `<target>/scripts/vfx_sdk/`
   - `assets/shaders/blgl/*.shader` → `<target>/assets/shaders/blgl/`
   - starter：`samples/textures/vfx/` → `<target>/assets/textures/vfx/`；其余特效从 Asset Server 下载 zip 并解压到 `<target>/assets/`（保持 `textures/vfx/...` 结构）
   - catalog：starter 用 `samples/vfx_catalog.lua` → `<target>/scripts/data/vfx_catalog.lua`；多个下载特效合并各 zip 内 `manifest.json` 的 `effects` 生成 catalog
   - `docs/`、`examples/`、`samples/manifest.json` 不需要拷到游戏运行目录
4. **从 Asset Server 获取特效（Token + MCP）**：
   - 优先读取本地保存的 Token（例如 `~/.kaying-vfx/token.json`，含 `token` 与 `expiresAt`）；有效时作为 `Authorization: Bearer <token>` 使用。
   - 无 Token 或 Token 过期/被吊销（401/410，或工具响应含 `tokenHint`）时：调用 HTTP MCP 工具 `get_vfx_token`（或 REST `POST /v1/vfx/token/auto`），服务端按客户端 IP 分配有限额度与有效期的 Token，返回 `token`、`expiresAt`、`tokenPageUrl`、`hint`；立即用系统浏览器打开 `tokenPageUrl`（素材库页面 · Token 管理），让用户点击复制并保存；把 token 与 expiresAt 保存到本地文件，下次自动复用，过期时按同样流程换发。
   - **HTTP MCP**（`<server>/mcp` + Bearer）：`search_assets` / `get_asset`（含 `entitlement`，无有效 Token 时含 `tokenHint`）/ `get_quota` / `list_providers` / `get_vfx_token`；下载走 REST `GET /v1/assets/kayingvfx:<id>/download`（带同一 Bearer）。
   - **stdio MCP**（`node dist/cli.js mcp`，需与数据库/存储同机）：除 `ASSET_TOKEN` 外还需 `ASSET_SERVER_DB_PATH`、`ASSET_SERVER_VFX_DIR`（可选 `ASSET_DOWNLOAD_DIR`）；提供 `download_asset`（本地复制/解压）。
   - 常用调用：`search_assets(query="…", types=["vfx"])` → `get_asset(id="kayingvfx:<id>")` → `download_asset(id, dest_dir=…)`（stdio）或 REST 下载（HTTP）。
   - 预览图：`/vfx/previews/thumb_<id>.png`。
   - 同一 Token 对同一特效 24 小时内重复下载只计一次额度；错误码：`401 UNAUTHORIZED`、`403 FORBIDDEN`、`403 QUOTA_EXCEEDED`、`410 TOKEN_EXPIRED` / `TOKEN_REVOKED`。
5. **catalog 格式**（与 `samples/vfx_catalog.lua` 一致）：
   `{ id, cat, title, short, element, kind, desc, duration, columns, rows, frames, loop, accent, colors, atlas, thumb }`；`atlas`/`thumb` 从资源根写起（如 `textures/vfx/atlas_741.png`）。也可用 `VfxSDK.CatalogLoader.fromJson(manifestJsonText)` 从下载 zip 的 `manifest.json` 生成 catalog。
6. **生命周期**：启动时 `local ok, err = VfxSDK.init({ catalog = Catalog, maxCachedTextures = 4 })`；建议 `VfxSDK.preload({ <id> })`；主循环每帧 `VfxSDK.update(dt)`；退出 `VfxSDK.shutdown()`。`VfxSDK.spawn(id, opts)` 在 init 成功后调用。
7. **参数修改**：使用 `VfxSDK.modify(id, patch, opts)` 或 `inst:setParam(key, value)`；白名单 `speed/scale/gain/saturation/hue/tint/additive/loop/blendFrames/mirror/sway`；结构字段 `id/atlas/columns/rows/frames/duration` 不可修改（返回 `PARAM_FORBIDDEN`）。
8. **可见性建议**：细长特效（如 `#4786` 垂直雷柱）在 3D 场景中可调大 `scale`（1.8–2.0）或 `gain`（3.2–3.6）/`additive=true`；避免叠加自绘高亮实心光柱覆盖序列帧主体。

## 参考文档

1. [README.md](README.md)
2. [docs/AGENT_INSTALL_GUIDE.md](docs/AGENT_INSTALL_GUIDE.md)
3. [docs/API_REFERENCE.md](docs/API_REFERENCE.md)
4. [samples/vfx_catalog.lua](samples/vfx_catalog.lua)
5. [examples/basic_usage.lua](examples/basic_usage.lua)
