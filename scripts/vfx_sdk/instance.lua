-- scripts/vfx_sdk/instance.lua — 多实例 3D 特效播放器（可挂载到任意 Scene/Node）

local Errors = require "scripts.vfx_sdk.errors"
local Params = require "scripts.vfx_sdk.params"
local Registry = require "scripts.vfx_sdk.registry"
local Cache = require "scripts.vfx_sdk.cache"
local ShaderProvider = require "scripts.vfx_sdk.shader_provider"

local Instance = {}
Instance.__index = Instance

local function createInstanceInternal(meta, tex, opts)
	local parent = opts.parent or opts.scene
	if not parent then
		return nil, Errors.make(Errors.INVALID_ARG, "parent node or scene is required")
	end

	local node = parent:CreateChild("VfxFX_" .. tostring(meta.id))
	local model = node:CreateComponent("StaticModel")
	model.model = PlaneGeometry(1, 1):ToModel()
	model.castShadows = false

	local matMix, matAdd, okMix, okAdd = ShaderProvider.createFlipbookMaterials()
	if not okMix or not okAdd then
		node:Remove()
		return nil, Errors.make(Errors.SHADER_INIT_FAILED, "failed to initialize flipbook shaders")
	end

	for _, mat in ipairs({ matMix, matAdd }) do
		mat:SetSurfaceTexture("atlas_tex", tex)
		mat:SetShaderParameter("columns", Variant((meta.columns or 1) + 0.0))
		mat:SetShaderParameter("rows", Variant((meta.rows or 1) + 0.0))
		mat:SetShaderParameter("frames", Variant((meta.frames or 1) + 0.0))
		mat:SetShaderParameter("duration", Variant((meta.duration or 1.0) + 0.0))
	end

	local instOverride = Params.clone(opts.params)
	if opts.loop ~= nil then instOverride.loop = opts.loop end
	if opts.scale ~= nil then instOverride.scale = opts.scale end

	local self = setmetatable({
		id = meta.id,
		meta = meta,
		node = node,
		model = model,
		matMix = matMix,
		matAdd = matAdd,
		tex = tex,
		baseSize = opts.baseSize or 1.0,
		basePos = opts.position or Vector3(0.0, 0.0, 0.0),
		baseRot = opts.rotation or Quaternion.IDENTITY,
		instanceOverride = instOverride,
		params = Registry.getResolvedParams(meta.id, instOverride),
		time = 0.0,
		wall = 0.0,
		playing = opts.autoplay ~= false,
		ended = false,
		autoDestroy = opts.autoDestroy == true,
		onComplete = type(opts.onComplete) == "function" and opts.onComplete or nil,
		destroyed = false,
		rev = 1,
	}, Instance)

	self:_applyParams()
	self:_pushAge()
	self:_applyTransform()
	return self, nil
end

function Instance.create(meta, tex, opts)
	return createInstanceInternal(meta, tex, opts or {})
end

function Instance:_applyParams()
	if self.destroyed then return end
	local p = self.params
	local tr, tg, tb = Params.resolveTintLinear(p.tint)
	local loop = p.loop and 1.0 or 0.0
	local blend = p.blendFrames and 1.0 or 0.0
	local mirror = p.mirror and 1.0 or 0.0
	for _, mat in ipairs({ self.matMix, self.matAdd }) do
		mat:SetShaderParameter("gain", Variant(p.gain + 0.0))
		mat:SetShaderParameter("saturation", Variant(p.saturation + 0.0))
		mat:SetShaderParameter("hue_shift", Variant(p.hue / 360.0))
		mat:SetShaderParameter("tint", Variant(Vector4(tr, tg, tb, 1.0)))
		mat:SetShaderParameter("loop", Variant(loop))
		mat:SetShaderParameter("interpolate", Variant(blend))
		mat:SetShaderParameter("mirror", Variant(mirror))
	end
	self.model:SetMaterial(p.additive and self.matAdd or self.matMix)
end

function Instance:_pushAge()
	if self.destroyed then return end
	local mat = self.params.additive and self.matAdd or self.matMix
	mat:SetShaderParameter("age_seconds", Variant(self.time + 0.0))
end

function Instance:_applyTransform()
	if self.destroyed then return end
	local p = self.params
	local s = self.baseSize * p.scale
	local px, py, pz = self.basePos.x, self.basePos.y, self.basePos.z
	local rot = self.baseRot
	if p.sway then
		local tt = self.wall
		local rotY = math.sin(tt * 0.55) * 6.0
		local rotX = math.sin(tt * 0.42 + 1.3) * 3.0
		px = px + math.sin(tt * 0.31) * self.baseSize * 0.018
		rot = rot * Quaternion(rotY, Vector3.UP) * Quaternion(rotX, Vector3.RIGHT)
	end
	self.node.position = Vector3(px, py, pz)
	self.node.rotation = rot
	self.node.scale = Vector3(s, s, s)
end

-- 全局编号参数变化后刷新该实例
function Instance:syncResolvedParams()
	if self.destroyed then return end
	self.params = Registry.getResolvedParams(self.id, self.instanceOverride)
	local dur = self.meta.duration or 1.0
	if self.params.loop then
		if self.ended then
			self.time = 0.0
			self.ended = false
			self.playing = true
		end
	elseif self.time >= dur then
		self.time = dur
		self.playing = false
		self.ended = true
	end
	self.rev = self.rev + 1
	self:_applyParams()
	self:_pushAge()
	self:_applyTransform()
end

function Instance:setBaseTransform(baseSize, position, rotation)
	if self.destroyed then return end
	if baseSize ~= nil then self.baseSize = baseSize end
	if position ~= nil then self.basePos = position end
	if rotation ~= nil then self.baseRot = rotation end
	self:_applyTransform()
end

function Instance:setParam(key, value)
	if self.destroyed then return false, Errors.make(Errors.INVALID_ARG, "instance destroyed") end
	local ok, norm, err = Params.validateOne(key, value)
	if not ok then return false, err end
	self.instanceOverride[key] = norm
	self.params[key] = norm
	if key == "loop" then
		local dur = self.meta.duration or 1.0
		if norm then
			if self.ended then
				self.time = 0.0
				self.ended = false
				self.playing = true
			end
		elseif self.time >= dur then
			self.time = dur
			self.playing = false
			self.ended = true
		end
	end
	self.rev = self.rev + 1
	self:_applyParams()
	self:_pushAge()
	self:_applyTransform()
	return true, nil
end

function Instance:resetInstanceParams()
	if self.destroyed then return end
	self.instanceOverride = {}
	self:syncResolvedParams()
end

function Instance:play()
	if self.destroyed then return end
	if self.ended then
		self.time = 0.0
		self.ended = false
	end
	self.playing = true
end

function Instance:pause()
	if self.destroyed then return end
	self.playing = false
end

function Instance:togglePlay()
	if self.destroyed then return end
	local dur = self.meta.duration or 1.0
	if self.ended or ((not self.params.loop) and self.time >= dur) then
		self:replay()
	else
		self.playing = not self.playing
	end
end

function Instance:replay()
	if self.destroyed then return end
	self.time = 0.0
	self.ended = false
	self.playing = true
	self:_pushAge()
end

function Instance:seek(seconds)
	if self.destroyed then return end
	local dur = self.meta.duration or 1.0
	local t = math.max(0.0, math.min(dur, seconds or 0.0))
	self.time = t
	if (not self.params.loop) and t >= dur then
		self.playing = false
		self.ended = true
	else
		self.ended = false
	end
	self:_pushAge()
end

function Instance:seekFraction(fraction)
	local dur = self.meta.duration or 1.0
	self:seek((fraction or 0.0) * dur)
end

function Instance:update(dt)
	if self.destroyed then return false end
	local step = dt or 0.0
	if step < 0 then step = 0 end
	self.wall = self.wall + step

	local dur = self.meta.duration or 1.0
	local justEnded = false
	if self.playing then
		self.time = self.time + step * self.params.speed
		if self.params.loop then
			if dur > 0 and self.time >= dur then
				self.time = self.time % dur
			end
		elseif self.time >= dur then
			self.time = dur
			self.playing = false
			self.ended = true
			justEnded = true
		end
	end

	self:_pushAge()
	self:_applyTransform()

	if justEnded then
		if self.onComplete then
			pcall(self.onComplete, self)
		end
		if self.autoDestroy then
			self:destroy()
			return false
		end
	end
	return true
end

function Instance:destroy()
	if self.destroyed then return end
	self.destroyed = true
	if self.node then
		pcall(function() self.node:Remove() end)
		self.node = nil
	end
	self.model = nil
	self.matMix = nil
	self.matAdd = nil
	self.tex = nil
	Cache.release(self.id)
end

return Instance
