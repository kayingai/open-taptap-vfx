# open-taptap-vfx — AI Agent 使用指令

本仓库是 **SuperVfxSDK** 对外可分发示例包（含封装好的 Lua SDK、5 个加密示例特效 `.vfxp`、运行时着色器与示例授权）。
远端仓库：`https://github.com/kayingai/open-taptap-vfx`

## 核心规则（AI Agent 必读）
1. **只通过公共入口调用**：`local VfxSDK = require "scripts.vfx_sdk.init"`。禁止直接 `require` 内部子模块（如 `vault.lua`、`crypto.lua`、`cache.lua`）。
2. **完整安装清单**：接入目标 TapTap Maker / UrhoX 工程时，必须且仅拷贝以下运行时文件：
   - `scripts/vfx_sdk/` → `<target>/scripts/vfx_sdk/`
   - `packs/sample_5.vfxp` → `<target>/packs/sample_5.vfxp`
   - `assets/shaders/blgl/*.shader` → `<target>/assets/shaders/blgl/`
   - （可选）`license.json` → `<target>/license.json`
   - **禁止拷贝** `docs/`（含 `docs/previews/` 预览图）、`examples/`、`manifests/`、`README.md` 到目标游戏运行目录。
3. **只使用已授权编号**：本示例包仅包含 5 个特效编号（详见 `manifests/effects_sample_5.json`）：
   - `741` 圣盾弹射（光 / 单次）
   - `341` 雪雾爆裂（冰 / 单次）
   - `4613` 裂空双陨（火 / 单次）
   - `4786` 垂直雷柱（雷 / 循环）
   - `141` 炼金毒雾（毒 / 循环）
   禁止编造其他编号。
4. **支持按单特效接入**：如果用户指令只要求引入某个编号（如 `741`），仍需安装共享运行时（`scripts/vfx_sdk/` + `packs/sample_5.vfxp` + `assets/shaders/blgl/`），然后仅在业务代码中 `VfxSDK.spawn(<ID>, ...)` 调用该编号即可。
5. **参数修改走白名单**：只用 `VfxSDK.modify(id, patch, opts)` 或 `fx:setParam(key, value)` 修改表现参数（`speed`/`scale`/`gain`/`saturation`/`hue`/`tint`/`additive`/`loop`/`blendFrames`/`mirror`/`sway`）。禁止尝试修改 `id`/`atlas`/`columns`/`rows`/`frames`/`duration`。
6. **每帧驱动与清理**：主循环每帧必须调用 `VfxSDK.update(dt)`；退出时必须调用 `VfxSDK.shutdown()`。
7. **商业密钥区分**：本仓库内置的示例密钥仅用于本地评估 `packs/sample_5.vfxp`，**严禁用于正式商业包**；正式商业项目必须通过 `keyProvider` 回调从授权服务端动态获取密钥。

## 推荐阅读顺序
1. [docs/AGENT_INSTALL_GUIDE.md](docs/AGENT_INSTALL_GUIDE.md) — 逐步安装、全量/单特效接线与验收清单
2. [docs/API_REFERENCE.md](docs/API_REFERENCE.md) — 完整 API、参数范围与错误码
3. [manifests/effects_sample_5.json](manifests/effects_sample_5.json) — 5 个示例特效的机器可读清单
4. [examples/basic_usage.lua](examples/basic_usage.lua) — 最小可运行接入代码
