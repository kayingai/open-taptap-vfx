-- examples/basic_usage.lua — 最小接入示例：独立舞台播放示例特效 #4786（垂直雷柱）
-- 前置：scripts/vfx_sdk/、assets/shaders/blgl/*.shader、assets/textures/vfx/ 与 scripts/data/vfx_catalog.lua 已按指南安装。
local VfxSDK = require "scripts.vfx_sdk.init"
local Catalog = require "scripts.data.vfx_catalog"

local stage_ = nil
local fx_ = nil

function Start()
	local ok, err = VfxSDK.init({
		catalog = Catalog,
		maxCachedTextures = 4,
	})
	if not ok then
		print("[demo] init failed:", err and err.code, err and err.message)
		return
	end

	VfxSDK.preload({ 4786 })

	stage_ = VfxSDK.createStage({
		stageTop = 0.0,
		stageBottom = 1.0,
		backdrop = true,
		attachViewport = true,
	})

	local baseSize, basePos = stage_:getPlacement()
	local meta = VfxSDK.getMeta(4786)
	if meta and meta.accent then stage_:setAccent(meta.accent) end

	fx_ = VfxSDK.spawn(4786, {
		scene = stage_.scene,
		baseSize = baseSize,
		position = basePos,
		params = {
			scale = 1.0,
			additive = true,
			gain = 3.2,
		},
	})

	SubscribeToEvent("Update", "HandleUpdate")
end

function HandleUpdate(eventType, eventData)
	local dt = eventData["TimeStep"]:GetFloat()
	if stage_ and stage_:refreshLayout() and fx_ then
		local baseSize, basePos = stage_:getPlacement()
		fx_:setBaseTransform(baseSize, basePos)
	end
	VfxSDK.update(dt)
end

function Stop()
	VfxSDK.shutdown()
	if stage_ then
		stage_:destroy()
		stage_ = nil
	end
	fx_ = nil
end
