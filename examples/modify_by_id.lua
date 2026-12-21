-- examples/modify_by_id.lua — 按编号修改特效参数、导出覆写与错误处理演示
-- 前置：已初始化 VfxSDK.init({ catalog = Catalog })（catalog 需包含 #341）。

local VfxSDK = require "scripts.vfx_sdk.init"

local function demonstrateModifyById()
	-- 1. 修改 #341（雪雾爆裂）的全局默认参数，并同步到当前所有存活实例
	local ok, updated = VfxSDK.modify(341, {
		speed = 1.4,
		gain = 1.6,
		tint = "#7cc8ff",
		additive = true,
	}, { applyToActive = true })
	assert(ok, "modify should succeed")
	print("[vfx] updated #341 speed:", updated.speed)

	-- 2. 非法结构字段会被白名单拦截
	local badOk, badErr = VfxSDK.modify(341, { atlas = "hack.png" })
	assert(not badOk and badErr.code == VfxSDK.Errors.PARAM_FORBIDDEN)
	print("[vfx] blocked forbidden field:", badErr.code)

	-- 3. 导出/导入覆写补丁（便于美术调参后持久化）
	local patchMap = VfxSDK.exportOverrides()
	VfxSDK.reset(341, { applyToActive = true })
	VfxSDK.importOverrides(patchMap)
	print("[vfx] restored override for #341")

	-- 4. 访问不存在编号会返回明确错误码
	local meta, mErr = VfxSDK.getMeta(99999)
	assert(not meta and mErr.code == VfxSDK.Errors.INVALID_ID)
	print("[vfx] unknown id rejected:", mErr.code)
end

return { demonstrateModifyById = demonstrateModifyById }
