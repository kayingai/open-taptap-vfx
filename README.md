# open-taptap-vfx

**SuperVfxSDK** 对外可分发示例包（面向 UrhoX 引擎与 AI Agent 自动接入）。

包含：
- 封装好的独立 **Lua VFX SDK**（`scripts/vfx_sdk/`，零宿主业务依赖）
- **5 个加密示例特效**（`packs/sample_5.vfxp`，仅 **2.44 MB**，无明文 PNG）
- 示例授权凭证（`license.json`，HMAC-SHA256 签名）
- 3 个运行时着色器（`assets/shaders/blgl/`）
- 面向 AI Agent 的安装指南、API 手册与机器可读清单

## 目录结构

```text
open-taptap-vfx/
  AGENTS.md                        # AI Agent 入口指令
  README.md                        # 项目说明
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
```

## 5 个示例特效

| ID | 名称 | 分类 | 元素 | 时长 | 帧数 | 默认循环 |
| ---: | --- | --- | --- | ---: | ---: | :---: |
| `741` | 圣盾弹射 | 天罚圣光 | 光 | 1.68s | 64 | 否 |
| `341` | 雪雾爆裂 | 潮汐水舞 | 冰 | 1.40s | 64 | 否 |
| `4613` | 裂空双陨 | 烈焰陨星 | 火 | 9.75s | 64 | 否 |
| `4786` | 垂直雷柱 | 雷霆电光 | 雷 | 2.40s | 64 | 是 |
| `141` | 炼金毒雾 | 秘术法阵 | 毒 | 5.10s | 64 | 是 |

## 快速开始

- **给 AI Agent**：直接让 Agent 阅读 `AGENTS.md` 和 `docs/AGENT_INSTALL_GUIDE.md`，即可自动完成安装、接入与验证。
- **人工查阅**：先看 `examples/basic_usage.lua` 与 `docs/API_REFERENCE.md`。

## 商业化与完整特效库说明

- 本示例包中的 `packs/sample_5.vfxp` 与示例密钥**仅用于评估与联调测试**。
- 如需获取完整 **124+ 特效**、按 SKU 定制的加密 `.vfxp` 资源包、正式 `license.json`、在线租约密钥服务或 **L2 原生 C++ 解密插件**，请联系发行方获取商业授权。
