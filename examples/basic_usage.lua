-- examples/basic_usage.lua — 最小接入示例：独立舞台播放示例特效 #4786（垂直雷柱）
local VfxSDK = require "scripts.vfx_sdk.init"

-- 注意：以下密钥仅用于本仓库自带的评估包 packs/sample_5.vfxp。
-- 正式商业项目必须使用 keyProvider 回调从授权服务端动态获取密钥。
local SAMPLE_MASTER_KEY  = "53616d706c654f6e6c795666785061636b4b65793230323644656d6f30303031"
local SAMPLE_SIGNING_KEY = "53616d706c654f6e6c794c69635369676e4b65793230323644656d6f30303032"

local stage_ = nil
local fx_ = nil

function Start()
	local ok, err = VfxSDK.init({
		packs = { "packs/sample_5.vfxp" },
		masterKey = SAMPLE_MASTER_KEY,
		signingKey = SAMPLE_SIGNING_KEY,
		appId = "com.example.urhox-game",
		strictVerify = true,
		maxCachedTextures = 5,
	})
	if not ok then
		print("[demo] init failed:", err and err.code, err and err.message)
		return
	end

	stage_ = VfxSDK.createStage({
		stageTop = 0.0,
		stageBottom = 1.0,
		backdrop = true,
		attachViewport = true,
	})

	local baseSize, basePos = stage_:getPlacement()
	local meta = VfxSDK.getMeta(4786)
	if meta then stage_:setAccent(meta.accent) end

	fx_ = VfxSDK.spawn(4786, {
		scene = stage_.scene,
		baseSize = baseSize,
		position = basePos,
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
