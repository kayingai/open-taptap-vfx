# SuperVfxSDK API 参考（v0.2.0）

公共入口：`local VfxSDK = require "scripts.vfx_sdk.init"`

> **0.2.0 说明**：仅支持明文 `catalog` 模式；无加密包、无授权签名校验、无 `masterKey`/`keyProvider`。下载授权由 Asset Server 的 Bearer Token 在下载时完成。

## 一、初始化与生命周期

| 方法 | 说明 | 返回值 |
| --- | --- | --- |
| `VfxSDK.init(opts)` | 初始化 SDK 并注册 catalog。`opts`: `{ catalog = table, maxCachedTextures = number?, shaders = table?, textureLoader = function? }`；传入 `packs`/`masterKey`/`license`/`keyProvider` 会返回 `INVALID_ARG` | `ok: boolean, err?: ErrorObj` |
| `VfxSDK.isInitialized()` | 是否已初始化 | `boolean` |
| `VfxSDK.registerCatalog(catalog)` | 追加注册 catalog 条目 | `ok, err` |
| `VfxSDK.count()` | 已加载特效总数 | `number` |
| `VfxSDK.list(filter?)` | 列出 ID；`filter = { cat?, element? }` | `number[]` |
| `VfxSDK.getMeta(id)` | 查询元数据（不解码大图集） | `meta?, err?` |
| `VfxSDK.getIdByIndex(index)` / `VfxSDK.getIndexById(id)` | 顺序/反查 | `number?` |
| `VfxSDK.getCacheStats()` | 纹理缓存统计 `{ total, pinned, max }` | `table` |
| `VfxSDK.update(dt)` | 驱动所有活跃实例（每帧调用） | `nil` |
| `VfxSDK.destroyAll()` | 销毁全部实例 | `nil` |
| `VfxSDK.shutdown()` | 销毁实例、清空缓存与注册表并重置状态 | `nil` |
| `VfxSDK.createStage(opts)` | 创建独立 3D 预览舞台 `{ stageTop?, stageBottom?, backdrop?, attachViewport? }` | `stage` |

## 二、播放与实例控制

| 方法 | 说明 |
| --- | --- |
| `VfxSDK.spawn(id, opts)` | 生成实例，返回 `inst, err`。`opts`: `scene` 或 `parent`、`position`、`baseSize`、`loop`、`autoDestroy`、`onComplete`、`params`（预览参数） |
| `VfxSDK.preload(ids)` | 预热指定编号纹理（建议 init 后调用） | 
| `VfxSDK.unload(id)` | 卸载引用计数为 0 的纹理 |

`inst` 实例方法：`inst:setParam(key, value)`、`inst:resetInstanceParams()`、`inst:play()` / `pause()` / `togglePlay()` / `replay()`、`inst:seek(seconds)` / `seekFraction(fraction)`、`inst:setBaseTransform(baseSize, position, rotation)`、`inst:destroy()`；字段 `inst.params`、`inst.time`、`inst.playing`、`inst.ended`、`inst.destroyed`、`inst.id`。

## 三、按编号修改参数（三层合并）

合并顺序（低 → 高）：`DEFAULTS` ← catalog 条目 `bakedParams` ← `VfxSDK.modify(id, patch)` ← 实例覆写 `spawn.params` / `inst:setParam`。

| 方法 | 说明 |
| --- | --- |
| `VfxSDK.modify(id, patch, opts?)` | 修改编号默认表现参数；`opts.applyToActive = true` 立即同步存活实例 |
| `VfxSDK.reset(id?, opts?)` | 重置指定编号（或全部）覆写；`opts.applyToActive` 同上 |
| `VfxSDK.exportOverrides()` | 导出全部编号覆写表（`tostring(id) -> patch`） |
| `VfxSDK.importOverrides(map)` | 导入白名单覆写表 |

### 允许修改的表现参数白名单

| 参数 | 类型 | 默认 | 范围 / 说明 |
| --- | --- | --- | --- |
| `speed` | number | `1.0` | `0.0` ~ `8.0` |
| `scale` | number | `1.0` | `0.05` ~ `10.0` |
| `gain` | number | `1.0` | `0.0` ~ `6.0` |
| `saturation` | number | `1.0` | `0.0` ~ `3.0` |
| `hue` | number | `0.0` | `-360.0` ~ `360.0`（度） |
| `tint` | number / string | `1` | 预设索引 `1..6` 或 `#RRGGBB` |
| `additive` | boolean | `false` | 叠加发光混合 |
| `loop` | boolean | `true` | 是否循环播放 |
| `blendFrames` | boolean | `true` | 帧间平滑插值 |
| `mirror` | boolean | `false` | 水平镜像 |
| `sway` | boolean | `true` | 轻微 3D 摆动 |

禁止修改的结构字段：`id`、`atlas`、`thumb`、`columns`、`rows`、`frames`、`duration`（返回 `PARAM_FORBIDDEN`）。

## 四、Catalog 与 Manifest

catalog 为数组，每条字段：

`id`(number)、`cat`、`title`、`short`、`element`、`kind`、`desc`、`duration`、`columns`、`rows`、`frames`、`loop`、`accent`、`colors`、`atlas`、`thumb`、`bakedParams?`。

- `atlas` / `thumb` 从资源根写起（如 `textures/vfx/atlas_741.png`、`textures/vfx/thumbs/thumb_741.png`）。
- `manifest.json` 使用 `vfx-manifest/v1`：`{ schema, packageVersion, generatedAt, effects: [上述字段 + xml, atlasSha256, sizeBytes] }`。

### `VfxSDK.CatalogLoader`

| 方法 | 说明 |
| --- | --- |
| `VfxSDK.CatalogLoader.fromManifest(manifestTable)` | manifest 表 → catalog 表，返回 `catalog, err` |
| `VfxSDK.CatalogLoader.fromJson(jsonText, jsonDecode?)` | JSON 文本 → catalog 表（默认用 `cjson.decode` / `json.decode`，可传入自定义解码函数） |

## 五、错误码（`VfxSDK.Errors`）

`OK`、`NOT_INITIALIZED`、`INVALID_ARG`、`INVALID_ID`、`PARAM_FORBIDDEN`、`PARAM_INVALID`、`ASSET_NOT_FOUND`、`SHADER_INIT_FAILED`。
