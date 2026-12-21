# Changelog

## 0.2.0 — 明文 catalog + Token 分发

### Breaking changes

- 移除加密 `.vfxp` 资源包与相关 SDK：删除 `vault.lua`、`crypto.lua`、`license.lua`、`packs/sample_5.vfxp`、`license.json`、`manifests/effects_sample_5.json` 与示例密钥。
- `VfxSDK.init(opts)` 只接受明文 `catalog`（及可选 `maxCachedTextures` / `shaders` / `textureLoader`）；传入 `packs`、`masterKey`、`license`、`keyProvider`、`signingKey`、`strict`、`appId` 等 1.x 参数会返回 `INVALID_ARG`。
- 删除 `VfxSDK.getLicenseInfo()`、`VfxSDK.getVaultInfo()`、`VfxSDK.readAssetBytes()` 及授权/加密相关错误码（`AUTH_*`、`PACK_UNSUPPORTED`、`CORRUPT_PACK`）。
- `VfxSDK.list({ licensedOnly = true })` 的授权过滤语义移除。

### Added

- `VfxSDK.CatalogLoader`（`scripts/vfx_sdk/catalog_loader.lua`）：`fromManifest(table)` / `fromJson(text, decode?)`，把 `vfx-manifest/v1` 转成 `catalog` 表。
- `samples/`：5 个明文 starter 特效（741/341/4613/4786/141）的 `vfx_catalog.lua`、`manifest.json` 与 `textures/vfx` 资源。
- 文档与示例改为 Asset Server Token + MCP 获取流程 + `VfxSDK.init({ catalog })`。

### Unchanged

- `modify/reset/exportOverrides/importOverrides/preload/unload/createStage/update/destroyAll/shutdown`、参数白名单、渲染着色器与 `VfxSDK.spawn` 实例 API 保持兼容；`taptap-vfx-show` 的明文 catalog 播放器无需改动。

## 1.x

旧版（加密 `.vfxp` + HMAC `license.json` + `keyProvider`）仅保留在 `v1.x` 标签/分支，不再维护。
