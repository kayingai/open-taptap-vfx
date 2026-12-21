# 安装与接入指南（SuperVfxSDK 0.2.0 / 明文 catalog）

本指南介绍在 UrhoX Lua / TapTap Maker 工程中安装 SuperVfxSDK 0.2.0，并通过 Asset Server 的 Token 获取明文特效、完成初始化与验收。

---

## Step 1：拷贝运行时文件到目标工程

假设目标工程根目录为 `<TARGET>`：

| 源路径（本仓库 / 下载物） | 目标路径 | 说明 |
| --- | --- | --- |
| `scripts/vfx_sdk/` | `<TARGET>/scripts/vfx_sdk/` | SDK 0.2.0 运行时（明文模式，唯一公共入口 `scripts.vfx_sdk.init`） |
| `assets/shaders/blgl/*.shader` | `<TARGET>/assets/shaders/blgl/` | Flipbook / 背景着色器（必须） |
| `samples/textures/vfx/`（starter）或下载的 zip 解压结果 | `<TARGET>/assets/textures/vfx/` | 图集 `atlas_<id>.png/.xml` 与缩略图 `thumbs/thumb_<id>.png` |
| `samples/vfx_catalog.lua`（starter）或合并后的 catalog | `<TARGET>/scripts/data/vfx_catalog.lua` | 供 `require "scripts.data.vfx_catalog"` 使用 |

不要拷贝：`docs/`、`examples/`、`samples/manifest.json` 到游戏运行目录（`samples/textures/vfx` 与 `vfx_catalog.lua` 除外）。不要修改 TapTap Maker 的 `build.asset_dirs`（保持 `["../assets","../scripts"]`）。

---

## Step 2：获取特效资源（Asset Server MCP + Token）

完整特效库由 **kaying-asset-server** 提供（目录与预览图可直接浏览），zip 下载需 Bearer Token。

- 配置 MCP：
  - **HTTP（推荐，远程 Agent）**：`<ASSET_SERVER_URL>/mcp`；支持 `search_assets` / `get_asset` / `get_quota` / `list_providers` / `get_vfx_token`，下载用 token 调 REST `/v1/assets/kayingvfx%3A<id>/download`
  - **stdio（与 Asset Server 同机或可访问其 DB/存储目录）**：`node /path/to/kaying-asset-server/dist/cli.js mcp`，环境变量 `ASSET_TOKEN=<token>`、`ASSET_SERVER_DB_PATH=<sqlite>`、`ASSET_SERVER_VFX_DIR=<vfx-dist>`（可选 `ASSET_DOWNLOAD_DIR=<TARGET>/assets`）；提供 `download_asset`
- Token 获取与本地保存：
  - 先读取本地保存的 Token（例如 `~/.kaying-vfx/token.json`，包含 `token` 与 `expiresAt`），有效时直接使用 `Authorization: Bearer <token>`。
  - 无 Token 或 Token 过期/失效时：调用 `get_vfx_token`（或 REST `POST <ASSET_SERVER_URL>/v1/vfx/token/auto`），服务端按客户端 IP 自动分配有限额度与有效期的 Token，返回 `token`、`tokenId`、`expiresAt`、`quotaTotal/quotaUsed/remaining`、`tokenPageUrl`、`hint`。
  - 收到后立即用系统浏览器打开 `tokenPageUrl`（素材库页面 · Token 管理），页面展示 Token 与「复制 Token」按钮；点击复制并按提示妥善保存；将 token 与 expiresAt 保存到本地文件，后续自动复用；过期/失效时重新执行本步骤并覆盖保存。
  - HTTP 下载若使用缺失/过期的 Token，返回的 401/410 JSON 也会附带新的 `token`、`tokenPageUrl`、`hint`，可据此完成同样的浏览器保存流程。
- 调用流程（示例）：
  1. `search_assets(query="圣盾弹射", types=["vfx"])` → 找到 `kayingvfx:741`（预览图 URL 公开）
  2. `get_asset(id="kayingvfx:741")` → 确认元数据（duration/columns/rows/frames/loop）与 `entitlement`；无有效 Token 时响应含 `tokenHint`
  3. stdio：`download_asset(id="kayingvfx:741", dest_dir="<TARGET>/assets")`；HTTP：`curl -H "Authorization: Bearer <token>" ...` 下载并解压单特效 zip（含 `manifest.json` + `textures/vfx/atlas_741.png/.xml` + `thumbs/thumb_741.png`）
- HTTP 下载示例：
  ```bash
  curl -fL -H "Authorization: Bearer $TOKEN" \
    -o vfx_741.zip "<ASSET_SERVER_URL>/v1/assets/kayingvfx%3A741/download"
  unzip -o vfx_741.zip -d <TARGET>/assets
  ```
- 计数规则：同一 token + 同一特效 24 小时滚动窗口内只计一次额度；窗口内重复下载仍成功但不扣额度。错误码：`401 UNAUTHORIZED`、`403 FORBIDDEN`、`403 QUOTA_EXCEEDED`、`410 TOKEN_EXPIRED` / `TOKEN_REVOKED`。
- 若下载了多个特效，需要生成多特效 catalog：合并各 zip 内 `manifest.json` 的 `effects` 数组；或运行时用 `VfxSDK.CatalogLoader` 解析汇总后的 manifest。

---

## Step 3：初始化 SDK（明文 catalog）

```lua
local VfxSDK = require "scripts.vfx_sdk.init"
local Catalog = require "scripts.data.vfx_catalog"

local vfxReady = false

function Start()
    local ok, err = VfxSDK.init({
        catalog = Catalog,          -- 0.2.0 唯一资源入口；不能再传 packs/masterKey/license/keyProvider/strict
        maxCachedTextures = 4,      -- 可选，LRU 纹理缓存数量
    })
    if not ok then
        print("[vfx_sdk] init failed:", err and err.code, err and err.message)
        return
    end
    -- 推荐：预热要用的图集，避免首次 spawn 同步解码造成卡顿
    VfxSDK.preload({ 4786 })
    vfxReady = true
end
```

也可以用 manifest 动态生成 catalog（例如把下载 zip 里的 `manifest.json` 放到工程资源后）：

```lua
local VfxSDK = require "scripts.vfx_sdk.init"
local text = -- 读取 manifest.json 字符串（随包资源用 cache:GetFile；或直接拼成 Lua 表）
local catalog, err = VfxSDK.CatalogLoader.fromJson(text)
if not catalog then print("[vfx_sdk] catalog failed:", err and err.code, err and err.message) return end
VfxSDK.init({ catalog = catalog })
```

catalog 条目字段与 `samples/vfx_catalog.lua` 一致：`id, cat, title, short, element, kind, desc, duration, columns, rows, frames, loop, accent, colors, atlas, thumb`（`atlas`/`thumb` 相对资源根，如 `textures/vfx/atlas_741.png`）。

---

## Step 4：播放特效

### 方式 A：嵌入已有 3D 游戏场景（推荐）

```lua
local fx, err = VfxSDK.spawn(741, {
    parent = myHeroNode,                    -- 挂到任意 Node；或传 scene = myScene
    position = Vector3(0, 1.2, 0),
    baseSize = 2.0,
    loop = false,
    autoDestroy = true,                     -- 非循环播完自动销毁并归还引用计数
    onComplete = function(handle)
        print("effect finished:", handle.id)
    end,
    params = {
        speed = 1.2,
        gain = 1.3,
        tint = "#7cc8ff",
        additive = true,
    },
})
if not fx then print("[vfx] spawn failed:", err and err.code, err and err.message) end
```

### 方式 B：独立预览舞台（Demo / 选单 / 展示页）

```lua
local stage = VfxSDK.createStage({
    stageTop = 0.0,
    stageBottom = 1.0,
    backdrop = true,
    attachViewport = true,
})
local baseSize, basePos = stage:getPlacement()
local fx = VfxSDK.spawn(4786, {
    scene = stage.scene,
    baseSize = baseSize,
    position = basePos,
})
```

---

## Step 5：按编号修改参数

```lua
local ok, resOrErr = VfxSDK.modify(4786, {
    speed = 1.5,
    gain = 3.4,
    tint = "#80ffc2",
    additive = true,
    scale = 2.0,
}, { applyToActive = true })
```

白名单参数：`speed` `scale` `gain` `saturation` `hue` `tint` `additive` `loop` `blendFrames` `mirror` `sway`；结构字段 `id/atlas/columns/rows/frames/duration` 修改会返回 `PARAM_FORBIDDEN`。
细长特效（如 `#4786` 垂直雷柱）在 3D 场景中建议放大/提亮（`scale ≈ 2.0`、`gain 3.2–3.6`、`additive = true`）；全屏独立 Stage 保持 `scale = 1.0`。不要叠加自绘高亮实心光柱，会过曝遮住序列帧主体。

---

## Step 6：主循环与退出清理

```lua
function HandleUpdate(eventType, eventData)
    local dt = eventData["TimeStep"]:GetFloat()
    VfxSDK.update(dt)
end

function Stop()
    VfxSDK.shutdown()
end
```

注意：同一事件全局只保留最后一次 `SubscribeToEvent("Update", ...)` 订阅，多个模块每帧更新时请在入口的单个 Update 处理函数里依次调用。

---

## Step 7：验收清单

- [ ] `scripts/vfx_sdk/`、`assets/shaders/blgl/*.shader`、`assets/textures/vfx/atlas_<id>.png/.xml` 已到位；`scripts/data/vfx_catalog.lua` 存在且条目 `atlas`/`thumb` 路径可达。
- [ ] 代码中没有直接 require 内部子模块（`registry`/`cache`/`instance`/`params` 等），只 require `scripts.vfx_sdk.init`。
- [ ] 代码中不包含 `packs`、`masterKey`、`license`、`keyProvider`、`signingKey`、`strict`、`.vfxp` 等 1.x 用法。
- [ ] 已用 Token 从 Asset Server 下载所需特效且未打印/写入 token 明文；遇到 401/403/410 已有提示逻辑。
- [ ] `VfxSDK.init({ catalog = Catalog })` 返回 `true, nil`；`VfxSDK.count()` 等于加载的特效数；`VfxSDK.getMeta(id)` 有值；未知 id 返回 `INVALID_ID`。
- [ ] `VfxSDK.modify(id, { atlas = "bad.png" })` 返回 `PARAM_FORBIDDEN`。
- [ ] 主循环每帧 `VfxSDK.update(dt)`，退出 `VfxSDK.shutdown()`。
- [ ] 触发处 `VfxSDK.spawn(id, …)` 可正常播放（循环特效按需 `inst:destroy()`）。

## 常见问题

| 现象 / 错误码 | 原因与排查 |
| --- | --- |
| `ASSET_NOT_FOUND`（spawn/纹理缺失） | 图集文件未放到 `assets/textures/vfx/`，或 catalog 的 `atlas` 路径不是从资源根写起 |
| `SHADER_INIT_FAILED` | 确认 `assets/shaders/blgl/*.shader` 已拷贝且未被重命名 |
| `INVALID_ARG`（init 返回） | 传了 1.x 旧参数（`packs`/`masterKey`/`license` 等），改为只传 `catalog` |
| `INVALID_ID` | 编号不在已加载 catalog 中；检查下载解压与 catalog 合并 |
| `PARAM_FORBIDDEN` | 修改了结构字段；只能改白名单表现参数 |
| 下载 401/403/410 | Token 缺失/错误、不在 allowlist、scope 不含 `asset:download`、过期或吊销；联系管理员在 `/admin` 或 `keys create` 处理 |
| 下载 403 `QUOTA_EXCEEDED` | 该 Token 额度用尽；同一特效 24h 内重复下载不扣额度，超出窗口会再次计数 |
| 首次 spawn 卡顿 | 启动时 `VfxSDK.preload({ 目标ID })` 预热图集 |
