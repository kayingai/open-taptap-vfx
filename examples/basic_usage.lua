-- examples/basic_usage.lua — 最小接入示例：独立舞台播放示例特效 #4786（垂直雷柱）
-- 注意：TapTap Maker 工程需把 packs/sample_5.vfxp 同时镜像到 assets/packs/sample_5.vfxp 随包打包；
--       且 .vfxp 属于自定义数据文件，引擎不会自动加载，需先 cache:DownloadResource 成功后再 VfxSDK.init()。
local VfxSDK = require "scripts.vfx_sdk.init"

-- 注意：以下密钥仅用于本仓库自带的评估包 packs/sample_5.vfxp。
-- 正式商业项目必须使用 keyProvider 回调从授权服务端动态获取密钥。
local SAMPLE_MASTER_KEY  = "53616d706c654f6e6c795666785061636b4b65793230323644656d6f30303031"
local SAMPLE_SIGNING_KEY = "53616d706c654f6e6c794c69635369676e4b65793230323644656d6f30303032"
local PACK_PATH = "packs/sample_5.vfxp"

local stage_ = nil
local fx_ = nil

local function startDemo()
	local ok, err = VfxSDK.init({
		packs = { PACK_PATH },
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

	-- 启动时预热 #4786 的 2560×2560 图集，避免首次 spawn 同步解密/解码造成卡顿
	VfxSDK.preload({ 4786 })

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
		-- #4786 已在 sample_5.vfxp 中固化 additive=true / gain=3.2 / saturation=1.2；
		-- 独立全屏 Stage 已自动铺满视口（103%–106%），scale 保持 1.0 避免上下裁切；
		-- 嵌入 3D 业务场景（如 baseSize=2.5）时可按需传 scale = 2.0 放大。
		params = {
			scale = 1.0,
		},
	})
end

function Start()
	-- .vfxp 必须先通过 cache:DownloadResource 就绪，成功后再 init
	if cache and cache.DownloadResource then
		local called = pcall(cache.DownloadResource, cache, PACK_PATH, function(success, errMsg)
			if not success then
				print("[demo] pack download failed:", errMsg, "(trying direct init)")
			end
			startDemo()
		end)
		if not called then startDemo() end
	else
		startDemo()
	end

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
