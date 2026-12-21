# open-taptap-vfx

**SuperVfxSDK 0.2.0** 是面向 **TapTap Maker / UrhoX** 专项优化和定制的 2D Flipbook 特效播放器与特效文件规范，封装为可直接引入项目的 Lua SDK，内置运行时着色器与示例资源。

- **特效播放器**：`scripts/vfx_sdk/`（`VfxSDK`，提供加载、实例播放、参数调节、生命周期管理与纹理缓存）
- **特效文件规范**：`vfx-manifest/v1`（`catalog` 索引 + `manifest.json` + 明文图集 `atlas_<id>.png/.xml` + 缩略图），支持按单特效 zip 分发
- **运行时着色器**：`assets/shaders/blgl/`（`vfx_flipbook.shader`、`vfx_flipbook_add.shader`、`vfx_backdrop.shader`）
- **Starter 示例**：`samples/`（含 `vfx_catalog.lua`、`manifest.json` 与 5 个示例特效资源）
- **文档与示例**：`AGENTS.md`、`docs/`、`examples/`

---

## 给 AI Agent 的接入指令（点击复制，粘贴即可）

```text
请将开源项目 open-taptap-vfx（https://github.com/kayingai/open-taptap-vfx）中的 SuperVfxSDK 0.2.0 接入当前 TapTap Maker / UrhoX 项目，并按以下步骤执行：

1. 安装运行时与 starter 资源（可从仓库直接获取，或 git clone 到临时目录后拷贝；不要把临时仓库或 docs/、examples/ 放进游戏运行目录）：
   - scripts/vfx_sdk/ → <项目>/scripts/vfx_sdk/
   - assets/shaders/blgl/*.shader → <项目>/assets/shaders/blgl/
   - samples/textures/vfx/ → <项目>/assets/textures/vfx/
   - samples/vfx_catalog.lua → <项目>/scripts/data/vfx_catalog.lua

2. Token 获取与本地保存（按 IP 自动分配）：
   - Asset Server：https://api.mini.kayingai.com/asset-server；HTTP MCP：https://api.mini.kayingai.com/asset-server/mcp
   - 先检查本地保存的 Token 文件（例如 ~/.kaying-vfx/token.json，包含 token 与 expiresAt）；存在且未过期时直接作为 Authorization: Bearer <token> 使用。
   - 若本地没有 Token，或请求返回 401/410（无 Token / Token 过期 / 被吊销），或 MCP 响应中包含 tokenHint：
     - 调用 HTTP MCP 工具 get_vfx_token（等价 REST：POST https://api.mini.kayingai.com/asset-server/v1/vfx/token/auto），响应返回 token、tokenId、expiresAt、quotaTotal、quotaUsed、remaining、tokenPageUrl、hint；
     - 立即用系统浏览器打开 tokenPageUrl（素材库页面 · Token 管理），页面会显示该 Token；点击「复制 Token」并按提示妥善保存；
     - 将 token 与 expiresAt 保存到本地文件（例如 ~/.kaying-vfx/token.json），下次自动读取复用；Token 过期或失效时重复本步骤获取新 Token 并覆盖保存。

3. 搜索与下载所需特效（预览图无需鉴权）：
   - HTTP MCP：调用 search_assets(query="…", types=["vfx"]) 找到 kayingvfx:<id>，get_asset(id) 查看元数据与 entitlement
   - HTTP 下载：curl -H "Authorization: Bearer <token>" -o vfx_<id>.zip "https://api.mini.kayingai.com/asset-server/v1/assets/kayingvfx%3A<id>/download"
   - 解压到 <项目>/assets/，得到 manifest.json 与 textures/vfx/atlas_<id>.png/.xml、textures/vfx/thumbs/thumb_<id>.png
   - 将下载 zip 中 manifest.json 的 effects 条目合并进 scripts/data/vfx_catalog.lua（或在运行时用 VfxSDK.CatalogLoader.fromJson 生成 catalog）

4. catalog 条目字段与 samples/vfx_catalog.lua 一致：id, cat, title, short, element, kind, desc, duration, columns, rows, frames, loop, accent, colors, atlas, thumb；atlas/thumb 从 <项目>/assets/ 根写起（例如 textures/vfx/atlas_741.png）。

5. 业务代码接入（只通过 require "scripts.vfx_sdk.init" 调用，不要 require 内部模块）：
   - 启动：local VfxSDK = require "scripts.vfx_sdk.init"; local Catalog = require "scripts.data.vfx_catalog"; local ok, err = VfxSDK.init({ catalog = Catalog, maxCachedTextures = 4 }); 建议随后调用 VfxSDK.preload({ <目标ID> })
   - 每帧：VfxSDK.update(dt)
   - 退出：VfxSDK.shutdown()
   - 播放：VfxSDK.spawn(<目标ID>, { parent = targetNode, position = Vector3(0, 1.2, 0), baseSize = 2.0, loop = false, autoDestroy = true })
   - 调参：VfxSDK.modify(<目标ID>, { speed = 1.2, gain = 1.3, tint = "#7cc8ff", additive = true }, { applyToActive = true })；可改参数为 speed/scale/gain/saturation/hue/tint/additive/loop/blendFrames/mirror/sway，禁止修改 id/atlas/columns/rows/frames/duration
   - 0.2.0 只接受明文 catalog，禁止传入 packs/masterKey/license/keyProvider/strict/signingKey 等 1.x 参数
   - 保持 TapTap Maker 的 .project/settings.json 中 build.asset_dirs 为 ["../assets","../scripts"]

6. 完成标准：scripts/vfx_sdk/、assets/shaders/blgl/*.shader、assets/textures/vfx/、scripts/data/vfx_catalog.lua 均已就位；VfxSDK.init 返回 true；VfxSDK.getMeta(<目标ID>) 可读；触发位置调用 VfxSDK.spawn 可播放。完成后汇报修改/新增的文件路径与播放调用位置。

现在需要的素材编号为 4786。
```

---

## 效果预览

| 预览 | 名称 | 编号 | 分类 | 元素 | 时长 | 默认循环 |
| --- | --- | ---: | --- | --- | ---: | :---: |
| <img src="docs/previews/preview_741.png" width="88" alt="圣盾弹射" /> | 圣盾弹射 | `741` | 天罚圣光 | 光 | 1.68s | 否 |
| <img src="docs/previews/preview_341.png" width="88" alt="雪雾爆裂" /> | 雪雾爆裂 | `341` | 潮汐水舞 | 冰 | 1.40s | 否 |
| <img src="docs/previews/preview_4613.png" width="88" alt="裂空双陨" /> | 裂空双陨 | `4613` | 烈焰陨星 | 火 | 9.75s | 否 |
| <img src="docs/previews/preview_4786.png" width="88" alt="垂直雷柱" /> | 垂直雷柱 | `4786` | 雷霆电光 | 雷 | 2.40s | 是 |
| <img src="docs/previews/preview_141.png" width="88" alt="炼金毒雾" /> | 炼金毒雾 | `141` | 秘术法阵 | 毒 | 5.10s | 是 |

---

## 版本与文档

- 当前版本 `0.2.0`，使用明文 `catalog` 与 `vfx-manifest/v1` 资源规范；旧版加密方案位于 `v1.x` 分支。
- 接入指南：[docs/AGENT_INSTALL_GUIDE.md](docs/AGENT_INSTALL_GUIDE.md)
- API 参考：[docs/API_REFERENCE.md](docs/API_REFERENCE.md)
- 示例代码：[examples/basic_usage.lua](examples/basic_usage.lua)、[examples/multi_instance.lua](examples/multi_instance.lua)、[examples/modify_by_id.lua](examples/modify_by_id.lua)
