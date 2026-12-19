# AI Agent 安装与接入指南（SuperVfxSDK）

本指南设计为**可被 AI Agent 严格按步骤执行**的确定性接入流程。目标：在任意 UrhoX Lua 工程中，以零侵入方式安装 `SuperVfxSDK` 并播起示例特效。

---

## Step 1：拷贝必需文件到目标 UrhoX 工程

假设目标工程根目录为 `<TARGET>`：

| 源路径（本仓库） | 目标路径 | 说明 |
| --- | --- | --- |
| `scripts/vfx_sdk/*.lua` | `<TARGET>/scripts/vfx_sdk/` | SDK 核心运行时（请使用本仓库最新版本，已含 UrhoX 兼容修复） |
| `packs/sample_5.vfxp` | `<TARGET>/packs/sample_5.vfxp` | 加密示例特效包 |
| `packs/sample_5.vfxp` | `<TARGET>/assets/packs/sample_5.vfxp` | **TapTap Maker 必加**：Maker 只打包 `assets/` 与 `scripts/`，需镜像一份到 `assets/packs/`；构建后资源路径仍为 `packs/sample_5.vfxp` |
| `assets/shaders/blgl/*.shader` | `<TARGET>/assets/shaders/blgl/` | Flipbook 与背景着色器 |
| `license.json`（可选） | `<TARGET>/assets/license.json` | 启用严格授权校验时使用；随包资源需通过 `cache:GetFile("license.json")` 读取（`File()` 仅解析存档目录） |

> **TapTap Maker 构建注意**：`.project/settings.json` 的 `build.asset_dirs` 只允许 `["../assets","../scripts"]`，不要为了放 `packs/` 去改它；把 `sample_5.vfxp` 镜像到 `assets/packs/sample_5.vfxp` 即可随包发布（或按工程现有资源目录规则放到等价位置）。另外 `.vfxp` 是自定义数据文件，引擎不会自动加载，必须先 `cache:DownloadResource("packs/sample_5.vfxp", cb)` 成功后再 `VfxSDK.init()`（见 Step 3）。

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

## Step 3：初始化 SDK（UrhoX 须先下载 `.vfxp`）

`.vfxp` 属于自定义数据文件，UrhoX **不会**自动加载，也不会进入 DWP 预加载；在目标工程启动逻辑（如 `Start()` 或 `bootstrap.lua`）中必须先通过 `cache:DownloadResource("packs/sample_5.vfxp", cb)` 下载/就绪，成功后再调用一次 `VfxSDK.init()`。`init` 完成之前不要调用 `VfxSDK.spawn`（可用 `VfxSDK.isInitialized()` 或自己的 ready 标记兜底）：

```lua
local VfxSDK = require "scripts.vfx_sdk.init"

-- 仅限本示例包 sample_5.vfxp 的公开评估密钥（正式商业包请改为 keyProvider 在线获取）
local SAMPLE_MASTER_KEY  = "53616d706c654f6e6c795666785061636b4b65793230323644656d6f30303031"
local SAMPLE_SIGNING_KEY = "53616d706c654f6e6c794c69635369676e4b65793230323644656d6f30303032"
local PACK_PATH = "packs/sample_5.vfxp"

local vfxReady = false

local function loadJsonFile(path)
    -- 随包资源用 cache:GetFile 读取；File(path, FILE_READ) 只解析存档目录
    local f = cache:GetFile(path)
    if not f or not f:IsOpen() then return nil end
    local text = f:ReadString()
    f:Close()
    return cjson.decode(text)
end

local function initSdk()
    local ok, err = VfxSDK.init({
        packs = { PACK_PATH },
        masterKey = SAMPLE_MASTER_KEY,
        license = loadJsonFile("license.json"),   -- 可选：严格商业校验时传入（随包时放 assets/license.json）
        signingKey = SAMPLE_SIGNING_KEY,          -- 可选：校验 license HMAC-SHA256
        appId = "com.example.urhox-game",         -- 须与 license.json 内 appId 一致
        strict = false,                           -- 商业上线建议设为 true
        strictVerify = true,                      -- 解密后校验每个资源块 SHA-256
        maxCachedTextures = 8,                    -- LRU 纹理缓存上限
    })
    if not ok then
        print("[vfx_sdk] init failed:", err and err.code, err and err.message)
        return false
    end
    -- 推荐：启动时预热要用的图集（如 #4786 为 2560×2560 PNG），避免首次 spawn 同步解密/解码造成卡顿
    VfxSDK.preload({ 4786 })
    vfxReady = true
    return true
end

local function startSdk()
    if cache and cache.DownloadResource then
        local called = pcall(cache.DownloadResource, cache, PACK_PATH, function(success, errMsg)
            if not success then
                print("[vfx_sdk] pack download failed:", errMsg, "(trying direct init)")
            end
            initSdk()
        end)
        if not called then initSdk() end
    else
        initSdk()
    end
end

startSdk()
-- 之后在业务触发处：if vfxReady and VfxSDK.isInitialized() then VfxSDK.spawn(...) end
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

> **摆位提示**：`baseSize` 对应的 Flipbook 平面居中于 `position`。挂到角色节点做受击特效时（如 #4786 垂直雷柱 `position = Vector3(0, 1.2, 0)`），如果直接放在角色身体中心，细长的雷柱会被角色模型遮挡；给目标单独建一个稳定挂点并略向镜头方向偏移（例如 z − 0.55），或调整 `position` 偏移即可完整看到光束。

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

## 表现参数与可见性建议（重要）

SDK 通用默认参数是中性基线：`additive = false`（alpha 混合）、`gain = 1`、`scale = 1`。对于细长或透明度高的特效——尤其是 **#4786 垂直雷柱**（2560×2560 图集每格 320px，闪电本体只占中央约 2% 宽度）——在 `baseSize = 2.5` 时若不提亮放大，屏幕上可能只剩 2–3px 细线。

> **已固化默认值**：`packs/sample_5.vfxp` 已为 `#4786` 固化 `bakedParams = { additive = true, gain = 3.2, saturation = 1.2 }`，直接 `spawn(4786)` 即可获得高可见度；嵌入 3D 场景时建议再配合 `scale = 2.0`（独立全屏 `Stage` 保持 `scale = 1.0` 即可）。

推荐把 SDK 特效本身作为最亮主体来提亮放大（全部是白名单参数）：

```lua
-- 方式 A：仅影响这一次实例（3D 场景示例）
local inst = VfxSDK.spawn(4786, {
    parent = targetNode,
    position = Vector3(0, 1.2, 0),
    baseSize = 2.5,
    loop = true,
    params = {
        additive = true,   -- 叠加发光，比默认 alpha 混合醒目得多（#4786 已固化）
        gain = 3.2,        -- 3.2–3.6 在暗场配合 bloom 较合适（上限 6，#4786 已固化）
        scale = 2.0,       -- 3D 场景放大序列帧平面（有效高度约 5m；全屏 Stage 保持 1.0）
        saturation = 1.2,
    },
})

-- 方式 B：运行中统一调整所有 #4786
VfxSDK.modify(4786, { additive = true, gain = 3.2, scale = 2.0, saturation = 1.2 }, { applyToActive = true })
```

- **不要用自绘的高亮实心光柱 / 大面积白闪去“加强”序列帧雷柱**：叠加后会过曝成一团白柱，反而把 SDK 闪电本体盖住（实测如此）。地面法阵、电环、电光、点闪光、震屏等辅助效果保持克制即可，最亮的元素应是 SDK 序列帧本体。
- 挂到角色身上时，挂点略向镜头方向前移（例如 z − 0.55），避免序列帧平面被角色身体遮挡（见 Step 4 摆位提示）。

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

- [ ] `scripts/vfx_sdk/`、`packs/sample_5.vfxp`、`assets/shaders/blgl/` 三处文件均已到位；TapTap Maker 工程已把包镜像到 `assets/packs/sample_5.vfxp`（`build.asset_dirs` 保持默认）。
- [ ] 启动时已先 `cache:DownloadResource("packs/sample_5.vfxp", cb)`，并在回调成功（或降级直连）后才调用 `VfxSDK.init()`；`VfxSDK.spawn` 仅在 init 成功后调用。
- [ ] （推荐）init 成功后已调用 `VfxSDK.preload({ <目标ID> })` 预热图集。
- [ ] `VfxSDK.init()` 返回 `true, nil`，`VfxSDK.count()` 等于 `5`。
- [ ] `VfxSDK.getMeta(4786)` 返回有效元数据；调用未包含的编号（如 `99999`）返回 `INVALID_ID`。
- [ ] 调用 `VfxSDK.modify(4786, { atlas = "bad.png" })` 被拒绝并返回 `PARAM_FORBIDDEN`。
- [ ] 宿主 `Update(dt)` 每帧调用 `VfxSDK.update(dt)`，退出调用 `VfxSDK.shutdown()`。
- [ ] 宿主代码中不存在对 `scripts/vfx_sdk/` 内部子模块（`vault`/`crypto`/`cache`）的直接 `require`。

## 常见问题

| 错误码 / 现象 | 含义 | 排查方向 |
| --- | --- | --- |
| `ASSET_NOT_FOUND` | 找不到 `.vfxp` 包 | ① Maker 工程需把包镜像到 `assets/packs/sample_5.vfxp` 参与打包；② `.vfxp` 属自定义数据文件，须先 `cache:DownloadResource("packs/sample_5.vfxp", cb)` 成功后再 `init`；③ 不要用 `File()` 读取随包资源（仅解析存档目录） |
| `CORRUPT_PACK` | 包签名/哈希失败或密钥错误 | 检查 `masterKey` 是否匹配，或文件是否损坏 |
| `AUTH_APP_MISMATCH` | `appId` 与授权文件不符 | 将 `init({ appId = ... })` 与 `license.json` 对齐 |
| `AUTH_ID_DENIED` | 请求的特效编号不在授权白名单 | 仅使用 `manifests/effects_sample_5.json` 中的 5 个 ID |
| `SHADER_INIT_FAILED` | 着色器加载失败 | 确认 `assets/shaders/blgl/*.shader` 已正确拷贝 |
| `argument #2 is 'VectorBuffer'; 'Deserializer' expected` / `SurfaceShader sampler 'atlas_tex' ... not marked sRGB` | 使用了旧版 `scripts/vfx_sdk/vault.lua` | 更新为仓库最新 `scripts/vfx_sdk/vault.lua`（已内置 UrhoX `_ENV` 全局代理读取、`tolua.cast(VectorBuffer, "Deserializer")` 桥接与 `Texture2D:SetSRGB(true)` 修复） |
| 首次 `spawn` 卡顿约数秒 | 2560×2560 图集首次在内存中解密/解码 | `init` 成功后调用 `VfxSDK.preload({ <目标ID> })` 在启动阶段预热 |
| 雷柱类特效太淡、几乎看不见 | 细长序列帧在 3D 场景中占比太小或被覆盖 | `#4786` 已固化 `additive=true / gain=3.2 / saturation=1.2`，3D 场景可再调大 `scale`（如 `1.8–2.0`）或 `gain`（`3.2–3.6`）；避免叠加自绘高亮实心光柱导致过曝盖住主体 |
