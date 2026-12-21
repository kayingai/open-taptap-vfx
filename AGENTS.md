# open-taptap-vfx — AI Agent 使用指令（SuperVfxSDK 0.2.0）

本仓库是 **SuperVfxSDK 0.2.0** 对外分发包：明文 Flipbook 特效 SDK、3 个运行时着色器、5 个 starter 明文特效、示例与接入文档。远端仓库：`https://github.com/kayingai/open-taptap-vfx`

## 核心规则（AI Agent 必读）

1. **只通过公共入口调用**：`local VfxSDK = require "scripts.vfx_sdk.init"`。禁止直接 require 内部模块（`registry.lua`、`cache.lua`、`instance.lua` 等）。
2. **0.2.0 不再有加密包**：不存在 `.vfxp`、`masterKey`、`licenses.json`、`keyProvider`、`strict`、`signingKey`。`VfxSDK.init` 只接受明文 `catalog`；传入 `packs` 等旧参数会返回 `INVALID_ARG`。禁止编造这些参数。
3. **完整安装清单**（拷到目标工程）：
   - `scripts/vfx_sdk/` → `<target>/scripts/vfx_sdk/`
   - `assets/shaders/blgl/*.shader` → `<target>/assets/shaders/blgl/`
   - 特效资源：starter 用 `samples/textures/vfx/` → `<target>/assets/textures/vfx/`；其余特效从 Asset Server 下载 zip 并解压到 `<target>/assets/`（保持 `textures/vfx/...` 结构）
   - 目录表：starter 用 `samples/vfx_catalog.lua` → `<target>/scripts/data/vfx_catalog.lua`；多个下载特效需合并其 `manifest.json#effects` 生成 catalog
   - **禁止拷贝** `docs/`、`examples/`、`samples/manifest.json` 到游戏运行目录（starter 资源与 catalog 除外）
4. **从 Asset Server 获取特效（Token + MCP）**：
   - Token 由用户/管理员提供，必须通过 `ASSET_TOKEN`（stdio MCP）或 `Authorization: Bearer <token>`（HTTP MCP/REST）传递；不要打印或写入文档。
   - **HTTP MCP**（`<server>/mcp` + Bearer）：可调用 `search_assets`/`get_asset`（含 `entitlement`）/`get_quota`/`list_providers`；下载走 REST `GET /v1/assets/kayingvfx:<id>/download` 并带同一 Bearer。
   - **stdio MCP**（`node dist/cli.js mcp`，需与数据库/存储同机）：除 `ASSET_TOKEN` 外还需 `ASSET_SERVER_DB_PATH`、`ASSET_SERVER_VFX_DIR`（可选 `ASSET_DOWNLOAD_DIR`）；提供 `download_asset`（本地复制/解压）。
   - MCP 工具：`search_assets(query, types=["vfx"])` → `get_asset(id="kayingvfx:<id>")` → `download_asset(id, dest_dir=…)`（stdio）或 REST 下载（HTTP）。
   - 预览图公开：`/vfx/previews/thumb_<id>.png`。
   - Asset Server 不对外展示特效总数：不要向接口索取、推算或在回复/文档中声明总数。
   - 24 小时计数：同一 token + 同一特效 24h 内只计一次额度，重复下载不扣额度；预览/目录不计费。
   - 错误：`401 UNAUTHORIZED`、`403 FORBIDDEN`（scope/allowlist）、`403 QUOTA_EXCEEDED`、`410 TOKEN_EXPIRED` / `TOKEN_REVOKED`。遇到错误告知用户，不要伪造 Token。
5. **catalog 格式**（与 `samples/vfx_catalog.lua` 一致）：
   `{ id, cat, title, short, element, kind, desc, duration, columns, rows, frames, loop, accent, colors, atlas, thumb }`；`atlas`/`thumb` 从资源根写起（如 `textures/vfx/atlas_741.png`）。也可用 `VfxSDK.CatalogLoader.fromJson(manifestJsonText)` 从下载 zip 的 `manifest.json` 生成 catalog。
6. **生命周期**：启动时 `local ok, err = VfxSDK.init({ catalog = Catalog, maxCachedTextures = 4 })`；建议 `VfxSDK.preload({ <id> })`；主循环每帧 `VfxSDK.update(dt)`；退出 `VfxSDK.shutdown()`。`VfxSDK.spawn(id, opts)` 只能在 init 成功后调用。
7. **参数修改走白名单**：只用 `VfxSDK.modify(id, patch, opts)` 或 `inst:setParam(key, value)`；允许 `speed/scale/gain/saturation/hue/tint/additive/loop/blendFrames/mirror/sway`；禁止改 `id/atlas/columns/rows/frames/duration`（返回 `PARAM_FORBIDDEN`）。
8. **可见性调参**：细长特效（如 `#4786` 垂直雷柱）在 3D 场景中可调大 `scale`（1.8–2.0）或 `gain`（3.2–3.6）/`additive=true`；不要叠加自绘高亮实心光柱覆盖序列帧主体。

## 推荐阅读顺序

1. [README.md](README.md)
2. [docs/AGENT_INSTALL_GUIDE.md](docs/AGENT_INSTALL_GUIDE.md)
3. [docs/API_REFERENCE.md](docs/API_REFERENCE.md)
4. [samples/vfx_catalog.lua](samples/vfx_catalog.lua)
5. [examples/basic_usage.lua](examples/basic_usage.lua)
