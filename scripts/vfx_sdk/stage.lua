-- scripts/vfx_sdk/stage.lua — 可选独立 3D 预览舞台（供 Showcase App 或编辑器工具使用）
-- 外部业务游戏直接用 VfxSDK.spawn() 嵌入自身场景，无需创建 Stage。

local Params = require "scripts.vfx_sdk.params"
local ShaderProvider = require "scripts.vfx_sdk.shader_provider"

local Stage = {}
Stage.__index = Stage

local DEFAULT_DISTANCE = 7.0
local DEFAULT_FOV = 40.0

function Stage.create(opts)
	opts = opts or {}
	local distance = opts.cameraDistance or DEFAULT_DISTANCE
	local fov = opts.cameraFov or DEFAULT_FOV
	local stageTop = opts.stageTop or 0.0
	local stageBottom = opts.stageBottom or 1.0

	local scene = Scene()
	scene:CreateComponent("Octree")

	local cameraNode = scene:CreateChild("VfxStageCamera")
	cameraNode.position = Vector3(0.0, 0.0, -distance)
	local camera = cameraNode:CreateComponent("Camera")
	camera.fov = fov
	camera.nearClip = 0.1
	camera.farClip = 80.0

	local zoneNode = scene:CreateChild("VfxStageZone")
	local zone = zoneNode:CreateComponent("Zone")
	zone.boundingBox = BoundingBox(Vector3(-80, -80, -80), Vector3(80, 80, 80))
	zone.fogColor = Color(0.02, 0.025, 0.06, 1.0)
	zone.priority = 1
	pcall(function()
		zone.depthFogEnable = false
		zone.ambientSource = AMBIENT_COLOR
		zone.ambientColor = Color(0.0, 0.0, 0.0, 1.0)
		if TONEMAP_MODE_NONE then zone.tonemapMode = TONEMAP_MODE_NONE end
		zone.bloomWeight = 0.0
	end)

	if opts.attachViewport ~= false then
		renderer:SetViewport(0, Viewport:new(scene, camera))
	end

	local backdropNode, backdropMat = nil, nil
	if opts.backdrop ~= false then
		backdropNode = scene:CreateChild("VfxStageBackdrop")
		backdropNode.position = Vector3(0.0, 0.0, 2.5)
		backdropNode.scale = Vector3(20.0, 12.0, 1.0)
		local backdropModel = backdropNode:CreateComponent("StaticModel")
		backdropModel.model = PlaneGeometry(1, 1):ToModel()
		backdropModel.castShadows = false
		local okBackdrop
		backdropMat, okBackdrop = ShaderProvider.createBackdropMaterial()
		if not okBackdrop then
			print("[vfx_sdk] warning: failed to load backdrop shader")
		end
		backdropModel:SetMaterial(backdropMat)
	end

	local self = setmetatable({
		scene = scene,
		cameraNode = cameraNode,
		camera = camera,
		zone = zone,
		backdropNode = backdropNode,
		backdropMat = backdropMat,
		distance = distance,
		fov = fov,
		stageTop = stageTop,
		stageBottom = stageBottom,
		viewW = 0,
		viewH = 0,
		baseSize = 3.0,
		baseX = 0.0,
		baseY = 0.0,
	}, Stage)

	self:refreshLayout()
	return self
end

function Stage:refreshLayout()
	local w, h = graphics:GetWidth(), graphics:GetHeight()
	if not w or not h or w <= 0 or h <= 0 then return false end
	if w == self.viewW and h == self.viewH then return false end
	self.viewW, self.viewH = w, h

	local aspect = w / h
	local visibleH = 2.0 * self.distance * math.tan(math.rad(self.fov * 0.5))
	local visibleW = visibleH * aspect
	local centerFrac = (self.stageTop + self.stageBottom) * 0.5
	local bandH = visibleH * (self.stageBottom - self.stageTop)
	self.baseSize = math.max(visibleW * 1.03, bandH * 1.06)
	self.baseX = 0.0
	self.baseY = visibleH * (0.5 - centerFrac)

	if self.backdropMat and self.backdropNode then
		local depth = self.distance + 2.5
		local visibleAtDepth = 2.0 * depth * math.tan(math.rad(self.fov * 0.5))
		self.backdropNode.position = Vector3(0.0, 0.0, 2.5)
		self.backdropNode.scale = Vector3(visibleAtDepth * aspect * 1.25, visibleAtDepth * 1.25, 1.0)
		self.backdropMat:SetShaderParameter("aspect", Variant(aspect))
	end
	return true
end

function Stage:setAccent(hex)
	if not self.backdropMat then return end
	local ar, ag, ab = Params.hexToLinear(hex or "#8090ff")
	self.backdropMat:SetShaderParameter("accent", Variant(Vector4(ar * 0.85, ag * 0.85, ab * 0.85, 1.0)))
end

function Stage:getPlacement()
	return self.baseSize, Vector3(self.baseX, self.baseY, 0.0)
end

function Stage:destroy()
	if self.scene then
		pcall(function() self.scene:RemoveAllChildren() end)
		self.scene = nil
	end
	self.cameraNode = nil
	self.camera = nil
	self.zone = nil
	self.backdropNode = nil
	self.backdropMat = nil
end

return Stage
