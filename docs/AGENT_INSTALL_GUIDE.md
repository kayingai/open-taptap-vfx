# AI Agent 安装与接入指南（SuperVfxSDK）

本指南设计为**可被 AI Agent 严格按步骤执行**的确定性接入流程。目标：在任意 UrhoX Lua 工程中，以零侵入方式安装 `SuperVfxSDK` 并播起示例特效。

---

## Step 1：拷贝必需文件到目标 UrhoX 工程

假设目标工程根目录为 `<TARGET>`：

| 源路径（本仓库） | 目标路径 | 说明 |
| --- | --- | --- |
| `scripts/vfx_sdk/*.lua` | `<TARGET>/scripts/vfx_sdk/` | SDK 核心运行时 |
| `packs/sample_5.vfxp` | `<TARGET>/packs/sample_5.vfxp` | 加密示例特效包 |
| `assets/shaders/blgl/*.shader` | `<TARGET>/assets/shaders/blgl/` | Flipbook 与背景着色器 |
| `license.json`（可选） | `<TARGET>/license.json` | 启用严格授权校验时使用 |

> **不要拷贝** `docs/`（含 `docs/previews/` 预览图）、`examples/`、`manifests/`、`README.md` 到 `<TARGET>` 的游戏运行目录中。

> **若用户只要求单独引入某个特效（如 `#741`）**：仍需完成 Step 1 的共享运行时拷贝（因为 5 个示例特效共用同一个 `packs/sample_5.vfxp`），随后在 Step 4 中仅调用目标编号的 `VfxSDK.spawn(<ID>, ...)` 即可。若目标工程已安装过 `SuperVfxSDK`，跳过 Step 1 直接进入 Step 4 接线。

---

## Step 2：读取示例特效清单

从 `manifests/effects_sample_5.json` 读取可用的 5 个特效编号：
- `741`（圣盾弹射 / 光 / 单次）
- `341`（雪雾爆裂 / 冰 / 单次）
- `4613`（裂空双陨 / 火 / 单次）
- `4786`（垂直雷柱 / 雷 / 循环）
- `141`（炼金毒雾 / 毒 / 循环）

---

## Step 3：初始化 SDK

在目标工程启动逻辑（如 `Start()` 或 `bootstrap.lua`）中调用一次 `VfxSDK.init()`：

```lua
local VfxSDK = require "scripts.vfx_sdk.init"

-- 仅限本示例包 sample_5.vfxp 的公开评估密钥（正式商业包请改为 keyProvider 在线获取）
local SAMPLE_MASTER_KEY  = "53616d706c654f6e6c795666785061636b4b65793230323644656d6f30303031"
local SAMPLE_SIGNING_KEY = "53616d706c654f6e6c794c69635369676e4b65793230323644656d6f30303032"

local function loadJsonFile(path)
    local f = File(path, FILE_READ)
    if not f or not f:IsOpen() then return nil end
    local text = f:ReadString()
    f:Close()
    return cjson.decode(text)
end

local ok, err = VfxSDK.init({
    packs = { "packs/sample_5.vfxp" },
    masterKey = SAMPLE_MASTER_KEY,
    license = loadJsonFile("license.json"),     -- 可选：严格商业校验时传入
    signingKey = SAMPLE_SIGNING_KEY,            -- 可选：校验 license HMAC-SHA256
    appId = "com.example.urhox-game",           -- 须与 license.json 内 appId 一致
    strict = false,                             -- 商业上线建议设为 true
    strictVerify = true,                        -- 解密后校验每个资源块 SHA-256
    maxCachedTextures = 8,                      -- LRU 纹理缓存上限
})
if not ok then
    print("[vfx_sdk] init failed:", err and err.code, err and err.message)
    return
end
```

---

## Step 4：播放特效（二选一）

### 方式 A：嵌入已有 3D 游戏场景（推荐）

```lua
local fx, err = VfxSDK.spawn(741, {
    parent = myHeroNode,                    -- 挂载到任意 Node；或传 scene = myScene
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

## Step 5：按编号修改效果

```lua
-- 修改 ID 4786 的全局默认表现参数，并同步到当前所有正在播放的 4786 实例
local ok, resOrErr = VfxSDK.modify(4786, {
    speed = 1.5,
    gain = 1.4,
    hue = 120,
    tint = "#80ffc2",
    additive = true,
}, { applyToActive = true })
```

---

## Step 6：接通主循环与退出清理

```lua
-- 每帧 Update 中调用
function Update(dt)
    VfxSDK.update(dt)
end

-- 退出 Stop 中调用
function Stop()
    VfxSDK.shutdown()
end
```

---

## Step 7：验收清单（Agent 完成接入后逐项自检）

- [ ] `scripts/vfx_sdk/`、`packs/sample_5.vfxp`、`assets/shaders/blgl/` 三处文件均已到位。
- [ ] `VfxSDK.init()` 返回 `true, nil`，`VfxSDK.count()` 等于 `5`。
- [ ] `VfxSDK.getMeta(4786)` 返回有效元数据；调用未包含的编号（如 `99999`）返回 `INVALID_ID`。
- [ ] 调用 `VfxSDK.modify(4786, { atlas = "bad.png" })` 被拒绝并返回 `PARAM_FORBIDDEN`。
- [ ] 宿主 `Update(dt)` 每帧调用 `VfxSDK.update(dt)`，退出调用 `VfxSDK.shutdown()`。
- [ ] 宿主代码中不存在对 `scripts/vfx_sdk/` 内部子模块（`vault`/`crypto`/`cache`）的直接 `require`。

## 常见问题

| 错误码 | 含义 | 排查方向 |
| --- | --- | --- |
| `ASSET_NOT_FOUND` | 找不到 `.vfxp` 包 | 检查 `packs/sample_5.vfxp` 路径是否在资源搜索目录内 |
| `CORRUPT_PACK` | 包签名/哈希失败或密钥错误 | 检查 `masterKey` 是否匹配，或文件是否损坏 |
| `AUTH_APP_MISMATCH` | `appId` 与授权文件不符 | 将 `init({ appId = ... })` 与 `license.json` 对齐 |
| `AUTH_ID_DENIED` | 请求的特效编号不在授权白名单 | 仅使用 `manifests/effects_sample_5.json` 中的 5 个 ID |
| `SHADER_INIT_FAILED` | 着色器加载失败 | 确认 `assets/shaders/blgl/*.shader` 已正确拷贝 |
