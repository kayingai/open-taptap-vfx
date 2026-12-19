-- scripts/vfx_sdk/params.lua — 特效参数 Schema、默认值、白名单校验与颜色转换
-- 仅允许修改表现层参数；结构字段（atlas/columns/rows/frames/duration）禁止通过运行时 API 修改。

local Errors = require "scripts.vfx_sdk.errors"

local Params = {}

Params.TINTS = {
	{ name = "原色", hex = "#ffffff" },
	{ name = "炽焰", hex = "#ffb266" },
	{ name = "冰蓝", hex = "#7cc8ff" },
	{ name = "紫电", hex = "#bb99ff" },
	{ name = "翠光", hex = "#80ffc2" },
	{ name = "绯红", hex = "#ff8099" },
}

Params.DEFAULTS = {
	speed = 1.0,
	scale = 1.0,
	gain = 1.0,
	saturation = 1.0,
	hue = 0.0,
	tint = 1,
	additive = false,
	loop = true,
	blendFrames = true,
	mirror = false,
	sway = true,
}

local SCHEMA = {
	speed       = { type = "number",  min = 0.0,    max = 8.0 },
	scale       = { type = "number",  min = 0.05,   max = 10.0 },
	gain        = { type = "number",  min = 0.0,    max = 6.0 },
	saturation  = { type = "number",  min = 0.0,    max = 3.0 },
	hue         = { type = "number",  min = -360.0, max = 360.0 },
	tint        = { type = "tint" },
	additive    = { type = "boolean" },
	loop        = { type = "boolean" },
	blendFrames = { type = "boolean" },
	mirror      = { type = "boolean" },
	sway        = { type = "boolean" },
}

local FORBIDDEN_STRUCT_KEYS = {
	id = true,
	atlas = true,
	thumb = true,
	columns = true,
	rows = true,
	frames = true,
	duration = true,
}

function Params.hexToLinear(hex)
	if type(hex) ~= "string" or #hex < 7 then
		return 1.0, 1.0, 1.0
	end
	local r = tonumber(string.sub(hex, 2, 3), 16) or 255
	local g = tonumber(string.sub(hex, 4, 5), 16) or 255
	local b = tonumber(string.sub(hex, 6, 7), 16) or 255
	return (r / 255) ^ 2.2, (g / 255) ^ 2.2, (b / 255) ^ 2.2
end

function Params.resolveTintLinear(tintValue)
	if type(tintValue) == "string" then
		return Params.hexToLinear(tintValue)
	end
	local idx = tonumber(tintValue) or 1
	local preset = Params.TINTS[idx] or Params.TINTS[1]
	return Params.hexToLinear(preset.hex)
end

local function isValidHex(s)
	return type(s) == "string" and s:match("^#%x%x%x%x%x%x$") ~= nil
end

function Params.validateOne(key, value)
	if FORBIDDEN_STRUCT_KEYS[key] then
		return false, nil, Errors.make(Errors.PARAM_FORBIDDEN, "structural field cannot be modified: " .. tostring(key))
	end
	local rule = SCHEMA[key]
	if not rule then
		return false, nil, Errors.make(Errors.PARAM_INVALID, "unknown param: " .. tostring(key))
	end
	if rule.type == "number" then
		if type(value) ~= "number" or value ~= value then
			return false, nil, Errors.make(Errors.PARAM_INVALID, key .. " must be a number")
		end
		local v = value
		if rule.min and v < rule.min then v = rule.min end
		if rule.max and v > rule.max then v = rule.max end
		return true, v, nil
	elseif rule.type == "boolean" then
		if type(value) ~= "boolean" then
			return false, nil, Errors.make(Errors.PARAM_INVALID, key .. " must be a boolean")
		end
		return true, value, nil
	elseif rule.type == "tint" then
		if type(value) == "number" then
			local idx = math.floor(value)
			if idx < 1 then idx = 1 end
			if idx > #Params.TINTS then idx = #Params.TINTS end
			return true, idx, nil
		elseif isValidHex(value) then
			return true, value, nil
		end
		return false, nil, Errors.make(Errors.PARAM_INVALID, "tint must be preset index or #RRGGBB hex")
	end
	return false, nil, Errors.make(Errors.PARAM_INVALID, "unsupported rule for: " .. tostring(key))
end

function Params.validatePatch(patch)
	if type(patch) ~= "table" then
		return nil, Errors.make(Errors.INVALID_ARG, "patch must be a table")
	end
	local clean = {}
	for k, v in pairs(patch) do
		local ok, norm, err = Params.validateOne(k, v)
		if not ok then
			return nil, err
		end
		clean[k] = norm
	end
	return clean, nil
end

function Params.clone(src)
	local out = {}
	if type(src) == "table" then
		for k, v in pairs(src) do
			out[k] = v
		end
	end
	return out
end

-- 三层参数合并：DEFAULTS <- baked <- globalOverride <- instanceOverride
function Params.merge(baked, globalOverride, instanceOverride)
	local out = {}
	for k, v in pairs(Params.DEFAULTS) do
		out[k] = v
	end
	local function applyLayer(layer)
		if type(layer) ~= "table" then return end
		for k, v in pairs(layer) do
			if SCHEMA[k] ~= nil then
				local ok, norm = Params.validateOne(k, v)
				if ok then out[k] = norm end
			end
		end
	end
	applyLayer(baked)
	applyLayer(globalOverride)
	applyLayer(instanceOverride)
	return out
end

function Params.isAllowedKey(key)
	return SCHEMA[key] ~= nil
end

return Params
