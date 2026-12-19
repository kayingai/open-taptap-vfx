# open-taptap-vfx

**SuperVfxSDK** 对外可分发示例包（面向 **TapTap Maker / UrhoX** 引擎与 **AI Agent** 一键接入）。

包含：
- 封装好的独立 **Lua VFX SDK**（`scripts/vfx_sdk/`，零宿主业务依赖）
- **5 个加密示例特效**（`packs/sample_5.vfxp`，仅 **2.44 MB**，无明文大图集）
- 示例授权凭证（`license.json`，HMAC-SHA256 签名）
- 3 个运行时着色器（`assets/shaders/blgl/`）
- 面向 AI Agent 的安装指南、API 手册、预览图与可一键复制的引入指令

---

## 一键引入到 TapTap Maker 项目（复制给 AI Agent）

> 点击下方代码块右上角的 **复制按钮**，直接粘贴给正在操作你 TapTap Maker 项目的 AI Agent 即可完成安装与接入。
>
> **TapTap Maker 提示**：Maker 构建只打包 `assets/` 与 `scripts/`（`build.asset_dirs` 须保持 `["../assets","../scripts"]`）。安装时需把 `packs/sample_5.vfxp` 镜像到 `assets/packs/sample_5.vfxp`，并在 `VfxSDK.init()` 前先 `cache:DownloadResource("packs/sample_5.vfxp", cb)` 等包就绪；详见 `docs/AGENT_INSTALL_GUIDE.md` Step 1 / Step 3。

```text
请帮我把开源 VFX 示例库 https://github.com/kayingai/open-taptap-vfx 接入到当前 TapTap Maker / UrhoX 项目中：
1. 若本地尚未获取该仓库，先克隆到临时目录（不要污染当前项目目录）。
2. 阅读该仓库的 AGENTS.md 和 docs/AGENT_INSTALL_GUIDE.md，严格按步骤安装。
3. 仅拷贝运行时必需文件到当前项目：
   - scripts/vfx_sdk/ -> 当前项目 scripts/vfx_sdk/
   - packs/sample_5.vfxp -> 当前项目 assets/packs/sample_5.vfxp（TapTap Maker 只打包 assets/ 与 scripts/，切勿修改 build.asset_dirs）
   - assets/shaders/blgl/*.shader -> 当前项目 assets/shaders/blgl/
   （不要拷贝 docs/、examples/、manifests/、README.md 或预览图）
4. 按 docs/AGENT_INSTALL_GUIDE.md 接线：启动时先 cache:DownloadResource("packs/sample_5.vfxp", cb)，回调成功后再用示例评估密钥调用 VfxSDK.init() 并 VfxSDK.preload({ 741 })；主循环每帧调用 VfxSDK.update(dt)，退出调用 VfxSDK.shutdown()；验证 VfxSDK.count() == 5。
5. 列出你修改/新增的文件清单，以及一个调用 VfxSDK.spawn(741, ...) 的播放示例位置。
```

---

## 内置 5 个示例特效（含预览与单独引入指令）

> 说明：以下预览图仅用于 README 效果展示（位于 `docs/previews/`），实际运行时特效由加密包 `packs/sample_5.vfxp` 在内存中按需解密渲染。

| 预览 | 中文名 | 编号 | 分类 | 元素 | 时长 | 帧数 | 默认循环 |
| :---: | --- | ---: | --- | --- | ---: | ---: | :---: |
| <img src="docs/previews/preview_741.png" width="88" alt="圣盾弹射" /> | **圣盾弹射** | `741` | 天罚圣光 | 光 | 1.68s | 64 | 否 |
| <img src="docs/previews/preview_341.png" width="88" alt="雪雾爆裂" /> | **雪雾爆裂** | `341` | 潮汐水舞 | 冰 | 1.40s | 64 | 否 |
| <img src="docs/previews/preview_4613.png" width="88" alt="裂空双陨" /> | **裂空双陨** | `4613` | 烈焰陨星 | 火 | 9.75s | 64 | 否 |
| <img src="docs/previews/preview_4786.png" width="88" alt="垂直雷柱" /> | **垂直雷柱** | `4786` | 雷霆电光 | 雷 | 2.40s | 64 | 是 |
| <img src="docs/previews/preview_141.png" width="88" alt="炼金毒雾" /> | **炼金毒雾** | `141` | 秘术法阵 | 毒 | 5.10s | 64 | 是 |

### 单独引入某个特效（点击复制给 AI Agent）

#### 1. 圣盾弹射（`#741` · 天罚圣光 / 光 / 单次 1.68s）

![圣盾弹射 #741](docs/previews/preview_741.png)

```text
请帮我将 https://github.com/kayingai/open-taptap-vfx 中的示例特效「圣盾弹射」（ID: 741，单次 1.68s）单独接入到当前 TapTap Maker / UrhoX 项目：
1. 若项目尚未安装 SuperVfxSDK，先阅读该仓库的 AGENTS.md 和 docs/AGENT_INSTALL_GUIDE.md，仅拷贝 scripts/vfx_sdk/、assets/packs/sample_5.vfxp（TapTap Maker 需放 assets/packs/ 下参与打包，切勿改 build.asset_dirs）和 assets/shaders/blgl/*.shader（不要拷贝 docs/、examples/、manifests/）。
2. 确保启动时先 cache:DownloadResource("packs/sample_5.vfxp", cb)，成功后再 VfxSDK.init() 并 VfxSDK.preload({ 741 })；每帧调用 VfxSDK.update(dt)，退出调用 VfxSDK.shutdown()。
3. 在合适的触发位置调用 VfxSDK.spawn(741, { parent = targetNode, position = Vector3(0, 1.0, 0), baseSize = 2.0, loop = false, autoDestroy = true }) 播放「圣盾弹射」。
4. 完成后告诉我接入文件路径以及后续如何通过 VfxSDK.modify(741, { speed = ..., gain = ..., tint = ... }, { applyToActive = true }) 调整效果。
```

#### 2. 雪雾爆裂（`#341` · 潮汐水舞 / 冰 / 单次 1.40s）

![雪雾爆裂 #341](docs/previews/preview_341.png)

```text
请帮我将 https://github.com/kayingai/open-taptap-vfx 中的示例特效「雪雾爆裂」（ID: 341，单次 1.40s）单独接入到当前 TapTap Maker / UrhoX 项目：
1. 若项目尚未安装 SuperVfxSDK，先阅读该仓库的 AGENTS.md 和 docs/AGENT_INSTALL_GUIDE.md，仅拷贝 scripts/vfx_sdk/、assets/packs/sample_5.vfxp（TapTap Maker 需放 assets/packs/ 下参与打包，切勿改 build.asset_dirs）和 assets/shaders/blgl/*.shader（不要拷贝 docs/、examples/、manifests/）。
2. 确保启动时先 cache:DownloadResource("packs/sample_5.vfxp", cb)，成功后再 VfxSDK.init() 并 VfxSDK.preload({ 341 })；每帧调用 VfxSDK.update(dt)，退出调用 VfxSDK.shutdown()。
3. 在合适的触发位置调用 VfxSDK.spawn(341, { parent = targetNode, position = Vector3(0, 1.0, 0), baseSize = 2.0, loop = false, autoDestroy = true }) 播放「雪雾爆裂」。
4. 完成后告诉我接入文件路径以及后续如何通过 VfxSDK.modify(341, { speed = ..., gain = ..., tint = ... }, { applyToActive = true }) 调整效果。
```

#### 3. 裂空双陨（`#4613` · 烈焰陨星 / 火 / 单次 9.75s）

![裂空双陨 #4613](docs/previews/preview_4613.png)

```text
请帮我将 https://github.com/kayingai/open-taptap-vfx 中的示例特效「裂空双陨」（ID: 4613，单次 9.75s）单独接入到当前 TapTap Maker / UrhoX 项目：
1. 若项目尚未安装 SuperVfxSDK，先阅读该仓库的 AGENTS.md 和 docs/AGENT_INSTALL_GUIDE.md，仅拷贝 scripts/vfx_sdk/、assets/packs/sample_5.vfxp（TapTap Maker 需放 assets/packs/ 下参与打包，切勿改 build.asset_dirs）和 assets/shaders/blgl/*.shader（不要拷贝 docs/、examples/、manifests/）。
2. 确保启动时先 cache:DownloadResource("packs/sample_5.vfxp", cb)，成功后再 VfxSDK.init() 并 VfxSDK.preload({ 4613 })；每帧调用 VfxSDK.update(dt)，退出调用 VfxSDK.shutdown()。
3. 在合适的触发位置调用 VfxSDK.spawn(4613, { parent = targetNode, position = Vector3(0, 1.5, 0), baseSize = 3.0, loop = false, autoDestroy = true }) 播放「裂空双陨」。
4. 完成后告诉我接入文件路径以及后续如何通过 VfxSDK.modify(4613, { speed = ..., gain = ..., tint = ... }, { applyToActive = true }) 调整效果。
```

#### 4. 垂直雷柱（`#4786` · 雷霆电光 / 雷 / 循环 2.40s）

![垂直雷柱 #4786](docs/previews/preview_4786.png)

```text
请帮我将 https://github.com/kayingai/open-taptap-vfx 中的示例特效「垂直雷柱」（ID: 4786，循环 2.40s）单独接入到当前 TapTap Maker / UrhoX 项目：
1. 若项目尚未安装 SuperVfxSDK，先阅读该仓库的 AGENTS.md 和 docs/AGENT_INSTALL_GUIDE.md，仅拷贝 scripts/vfx_sdk/、assets/packs/sample_5.vfxp（TapTap Maker 需放 assets/packs/ 下参与打包，切勿改 build.asset_dirs）和 assets/shaders/blgl/*.shader（不要拷贝 docs/、examples/、manifests/）。
2. 确保启动时先 cache:DownloadResource("packs/sample_5.vfxp", cb)，成功后再 VfxSDK.init() 并 VfxSDK.preload({ 4786 })；每帧调用 VfxSDK.update(dt)，退出调用 VfxSDK.shutdown()。
3. 在合适的触发位置调用 VfxSDK.spawn(4786, { parent = targetNode, position = Vector3(0, 1.2, 0), baseSize = 2.5, loop = true, params = { additive = true, gain = 3.2, scale = 2.0, saturation = 1.2 } }) 播放「垂直雷柱」（细长雷柱需叠加发光并提亮放大才清晰；不需要时调用 inst:destroy()）。
4. 完成后告诉我接入文件路径以及后续如何通过 VfxSDK.modify(4786, { speed = ..., gain = ..., tint = ... }, { applyToActive = true }) 调整效果。
```

#### 5. 炼金毒雾（`#141` · 秘术法阵 / 毒 / 循环 5.10s）

![炼金毒雾 #141](docs/previews/preview_141.png)

```text
请帮我将 https://github.com/kayingai/open-taptap-vfx 中的示例特效「炼金毒雾」（ID: 141，循环 5.10s）单独接入到当前 TapTap Maker / UrhoX 项目：
1. 若项目尚未安装 SuperVfxSDK，先阅读该仓库的 AGENTS.md 和 docs/AGENT_INSTALL_GUIDE.md，仅拷贝 scripts/vfx_sdk/、assets/packs/sample_5.vfxp（TapTap Maker 需放 assets/packs/ 下参与打包，切勿改 build.asset_dirs）和 assets/shaders/blgl/*.shader（不要拷贝 docs/、examples/、manifests/）。
2. 确保启动时先 cache:DownloadResource("packs/sample_5.vfxp", cb)，成功后再 VfxSDK.init() 并 VfxSDK.preload({ 141 })；每帧调用 VfxSDK.update(dt)，退出调用 VfxSDK.shutdown()。
3. 在合适的触发位置调用 VfxSDK.spawn(141, { parent = targetNode, position = Vector3(0, 0.5, 0), baseSize = 3.0, loop = true }) 播放「炼金毒雾」（不需要时调用 inst:destroy()）。
4. 完成后告诉我接入文件路径以及后续如何通过 VfxSDK.modify(141, { speed = ..., gain = ..., tint = ... }, { applyToActive = true }) 调整效果。
```

---

## 目录结构

```text
open-taptap-vfx/
  AGENTS.md                        # AI Agent 入口指令
  README.md                        # 项目说明 + 预览 + 一键复制指令
  license.json                     # 示例授权凭证（仅限评估 5 个示例 ID）
  scripts/
    vfx_sdk/                       # SuperVfxSDK 运行时（唯一需要合入工程 scripts/ 的目录）
  assets/
    shaders/blgl/                  # 3 个运行时 Flipbook / 背景着色器
  packs/
    sample_5.vfxp                  # 加密示例特效包（5 个特效 + 内嵌签名索引）
  manifests/
    effects_sample_5.json          # 5 个示例特效的机器可读元数据
  examples/
    basic_usage.lua                # 最小接入：独立舞台播放单个特效
    multi_instance.lua             # 游戏嵌入：同场景多实例共享纹理播放
    modify_by_id.lua               # 编号改参：运行时修改、导出/导入与错误处理
  docs/
    AGENT_INSTALL_GUIDE.md         # AI Agent 逐步安装与验收手册
    API_REFERENCE.md               # API 签名、参数白名单与错误码
    previews/                      # README 专用 5 张特效缩略预览图（勿拷入游戏工程）
```

## 可见性调参提示

- `#4786`（垂直雷柱）已在 `packs/sample_5.vfxp` 中固化提亮默认参数（`additive = true`、`gain = 3.2`、`saturation = 1.2`），开箱即可清晰显示；嵌入 3D 业务场景时（如 `baseSize = 2.5`）可再按需传 `scale = 2.0` 放大，独立全屏 `Stage` 保持 `scale = 1.0` 即可避免上下裁切。
- 其他特效若在 3D 场景中显得偏淡，推荐通过 `spawn.params` 或 `VfxSDK.modify(id, { additive = true, gain = ..., saturation = ... }, { applyToActive = true })` 调整；并避免叠加自绘高亮实心光柱导致过曝遮住 SDK 序列帧本体。

## 商业化与完整特效库说明

- 本示例包中的 `packs/sample_5.vfxp` 与示例密钥**仅用于评估与联调测试**。
- 如需获取完整 **124+ 特效**、按 SKU 定制的加密 `.vfxp` 资源包、正式 `license.json`、在线租约密钥服务或 **L2 原生 C++ 解密插件**，请联系发行方获取商业授权。
