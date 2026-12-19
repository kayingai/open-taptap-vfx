-- scripts/vfx_sdk/shader_provider.lua — 着色器统一供给层
-- Phase 1 使用资源路径加载；Phase 3 可切换为 .vfxp 内嵌/校验后加载。

local ShaderProvider = {}

local DEFAULT_MIX = "shaders/blgl/vfx_flipbook.shader"
local DEFAULT_ADD = "shaders/blgl/vfx_flipbook_add.shader"
local DEFAULT_BACKDROP = "shaders/blgl/vfx_backdrop.shader"

local config_ = {
	mix = DEFAULT_MIX,
	add = DEFAULT_ADD,
	backdrop = DEFAULT_BACKDROP,
}

function ShaderProvider.configure(opts)
	if type(opts) ~= "table" then return end
	if type(opts.mix) == "string" then config_.mix = opts.mix end
	if type(opts.add) == "string" then config_.add = opts.add end
	if type(opts.backdrop) == "string" then config_.backdrop = opts.backdrop end
end

function ShaderProvider.createFlipbookMaterials()
	local matMix = Material:new()
	local okMix = matMix:SetSurfaceShader(config_.mix)
	local matAdd = Material:new()
	local okAdd = matAdd:SetSurfaceShader(config_.add)
	return matMix, matAdd, okMix, okAdd
end

function ShaderProvider.createBackdropMaterial()
	local mat = Material:new()
	local ok = mat:SetSurfaceShader(config_.backdrop)
	return mat, ok
end

return ShaderProvider
