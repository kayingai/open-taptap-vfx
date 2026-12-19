# SuperVfxSDK API 参考（v1.0.0）

公共入口：`local VfxSDK = require "scripts.vfx_sdk.init"`

> **UrhoX / TapTap Maker 接入前置**：`.vfxp` 是自定义数据文件，引擎不会自动加载；调用 `VfxSDK.init()` 前必须先让 `cache:DownloadResource("packs/sample_5.vfxp", cb)` 成功（Maker 工程还需把包镜像到 `assets/packs/sample_5.vfxp` 以参与打包），`init` 成功后再 `VfxSDK.spawn`。推荐 init 后立即 `VfxSDK.preload({ id })` 预热图集，避免首次播放同步解密/解码造成卡顿。

## 一、生命周期与查询

| 方法 | 说明 | 返回值 |
| --- | --- | --- |
| `VfxSDK.init(opts)` | 初始化 SDK、校验授权并挂载 `.vfxp` 包 | `ok: boolean, err?: ErrorObj` |
| `VfxSDK.isInitialized()` | 是否已初始化 | `boolean` |
| `VfxSDK.count()` | 已加载特效总数 | `number` |
| `VfxSDK.list(filter?)` | 按条件筛选可用 ID（`{ cat?, element?, licensedOnly? }`） | `number[]` |
| `VfxSDK.getMeta(id)` | 查询指定编号元数据（不解码大图集） | `meta?: table, err?: ErrorObj` |
| `VfxSDK.getLicenseInfo()` | 获取当前授权摘要 | `table|nil` |
| `VfxSDK.getVaultInfo()` | 获取已挂载 `.vfxp` 包摘要 | `table[]` |
| `VfxSDK.getCacheStats()` | 获取纹理缓存统计 `{ total, pinned, max }` | `table` |
| `VfxSDK.update(dt)` | 驱动所有活跃特效实例 | `nil` |
| `VfxSDK.destroyAll()` | 销毁所有活跃实例 | `nil` |
| `VfxSDK.shutdown()` | 销毁实例、清空缓存、关闭 `.vfxp` 并重置状态 | `nil` |

## 二、播放与实例控制

| 方法 | 说明 |
| --- | --- |
| `VfxSDK.spawn(id, opts)` | 在指定 `scene` 或 `parent` 节点生成特效实例，返回 `inst, err` |
| `VfxSDK.createStage(opts)` | 创建可选独立 3D 预览舞台（`stageTop`, `stageBottom`, `backdrop`, `attachViewport`） |
| `VfxSDK.preload(ids)` | 预加载指定编号纹理至 LRU 缓存（推荐 `init` 成功后调用） |
| `VfxSDK.unload(id)` | 卸载引用计数为 0 的指定纹理 |

`inst` 实例方法：
- `inst:setParam(key, value)` — 仅修改当前实例参数
- `inst:resetInstanceParams()` — 清空当前实例覆写
- `inst:play()` / `inst:pause()` / `inst:togglePlay()` / `inst:replay()`
- `inst:seek(seconds)` / `inst:seekFraction(fraction)`
- `inst:setBaseTransform(baseSize, position, rotation)`
- `inst:destroy()`

## 三、按编号修改参数（三层合并）

合并顺序（低 → 高）：`DEFAULTS` ← 包内固化层 `bakedParams` ← `VfxSDK.modify(id, patch)` ← 实例覆写 `spawn.params` / `inst:setParam`。

| 方法 | 说明 |
| --- | --- |
| `VfxSDK.modify(id, patch, opts?)` | 修改编号默认表现参数（`opts.applyToActive = true` 时立即同步所有存活实例） |
| `VfxSDK.reset(id?, opts?)` | 重置指定编号（或全部）到包内固化默认值 |
| `VfxSDK.exportOverrides()` | 导出当前全部编号覆写表 |
| `VfxSDK.importOverrides(map)` | 导入白名单覆写表 |

### 允许修改的表现参数白名单

| 参数名 | 类型 | 默认值 | 范围 / 说明 |
| --- | --- | --- | --- |
| `speed` | number | `1.0` | `0.0` ~ `8.0` |
| `scale` | number | `1.0` | `0.05` ~ `10.0` |
| `gain` | number | `1.0` | `0.0` ~ `6.0` |
| `saturation` | number | `1.0` | `0.0` ~ `3.0` |
| `hue` | number | `0.0` | `-360.0` ~ `360.0`（度） |
| `tint` | number / string | `1` | 预设索引 `1..6` 或 `#RRGGBB` 十六进制 |
| `additive` | boolean | `false` | `true` 为发光叠加混合 |
| `loop` | boolean | `true` | 是否循环播放 |
| `blendFrames` | boolean | `true` | 是否开启帧间平滑插值 |
| `mirror` | boolean | `false` | 是否水平镜像 |
| `sway` | boolean | `true` | 是否启用轻微 3D 摆动 |

> **禁止修改的结构字段**：`id`、`atlas`、`thumb`、`columns`、`rows`、`frames`、`duration`（调用会返回 `PARAM_FORBIDDEN`）。

> **可见性建议**：默认 `additive = false`、`gain = 1`、`scale = 1` 是中性基线（`packs/sample_5.vfxp` 已为 `#4786` 固化 `additive = true, gain = 3.2, saturation = 1.2`）；细长特效在 3D 场景中可配合 `scale = 2.0` 放大（全屏 `Stage` 保持 `scale = 1.0`），不要叠加过亮的手绘光柱盖住序列帧主体。

## 四、错误码（`VfxSDK.Errors`）

`NOT_INITIALIZED`、`INVALID_ARG`、`INVALID_ID`、`PARAM_FORBIDDEN`、`PARAM_INVALID`、`AUTH_REQUIRED`、`AUTH_EXPIRED`、`AUTH_APP_MISMATCH`、`AUTH_ID_DENIED`、`AUTH_SIGNATURE_INVALID`、`ASSET_NOT_FOUND`、`SHADER_INIT_FAILED`、`PACK_UNSUPPORTED`、`CORRUPT_PACK`
