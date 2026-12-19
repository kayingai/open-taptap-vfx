-- scripts/vfx_sdk/registry.lua — 特效 ID 索引、包内固化层与运行时覆写层（Overlay Patch）

local Errors = require "scripts.vfx_sdk.errors"
local Params = require "scripts.vfx_sdk.params"
local License = require "scripts.vfx_sdk.license"

local Registry = {}

local list_ = {}      -- 顺序数组（供分类/UI 浏览）
local byId_ = {}      -- [number id] = { meta = ..., baked = ... }
local overrides_ = {} -- [number id] = validated patch table

local function copyMeta(entry)
	return {
		id = entry.id,
		cat = entry.cat,
		atlas = entry.atlas,
		thumb = entry.thumb,
		short = entry.short,
		title = entry.title,
		element = entry.element,
		kind = entry.kind,
		desc = entry.desc,
		duration = entry.duration,
		columns = entry.columns,
		rows = entry.rows,
		frames = entry.frames,
		loop = entry.loop,
		accent = entry.accent,
		colors = entry.colors,
		packId = entry.packId,
	}
end

function Registry.clear()
	list_ = {}
	byId_ = {}
	overrides_ = {}
end

function Registry.registerCatalog(catalog)
	if type(catalog) ~= "table" then
		return false, Errors.make(Errors.INVALID_ARG, "catalog must be a table")
	end
	for _, entry in ipairs(catalog) do
		local id = tonumber(entry and entry.id)
		if id then
			local meta = copyMeta(entry)
			meta.id = id
			local baked = nil
			if type(entry.bakedParams) == "table" then
				local clean = Params.validatePatch(entry.bakedParams)
				baked = clean
			end
			if not byId_[id] then
				list_[#list_ + 1] = id
			end
			byId_[id] = { meta = meta, baked = baked }
		end
	end
	return true, nil
end

function Registry.getRecord(id)
	local nid = tonumber(id)
	if not nid then return nil end
	return byId_[nid]
end

function Registry.getMeta(id)
	local rec = Registry.getRecord(id)
	if not rec then return nil, Errors.make(Errors.INVALID_ID, "unknown effect id: " .. tostring(id)) end
	local ok, err = License.canUseId(rec.meta.id)
	if not ok then return nil, err end
	local out = copyMeta(rec.meta)
	out.bakedParams = Params.clone(rec.baked)
	out.overrideParams = Params.clone(overrides_[rec.meta.id])
	return out, nil
end

function Registry.getResolvedParams(id, instanceOverride)
	local rec = Registry.getRecord(id)
	if not rec then
		return Params.merge(nil, nil, instanceOverride)
	end
	return Params.merge(rec.baked, overrides_[rec.meta.id], instanceOverride)
end

function Registry.getOverride(id)
	local nid = tonumber(id)
	if not nid or not overrides_[nid] then return nil end
	return Params.clone(overrides_[nid])
end

function Registry.modify(id, patch)
	local nid = tonumber(id)
	local rec = nid and byId_[nid] or nil
	if not rec then
		return false, Errors.make(Errors.INVALID_ID, "unknown effect id: " .. tostring(id))
	end
	local okAuth, authErr = License.canUseId(nid)
	if not okAuth then return false, authErr end

	local clean, err = Params.validatePatch(patch)
	if not clean then
		return false, err
	end
	local cur = overrides_[nid]
	if not cur then
		cur = {}
		overrides_[nid] = cur
	end
	for k, v in pairs(clean) do
		cur[k] = v
	end
	return true, Params.clone(cur)
end

function Registry.reset(id)
	if id == nil then
		overrides_ = {}
		return true, nil
	end
	local nid = tonumber(id)
	if not nid or not byId_[nid] then
		return false, Errors.make(Errors.INVALID_ID, "unknown effect id: " .. tostring(id))
	end
	overrides_[nid] = nil
	return true, nil
end

function Registry.exportOverrides()
	local out = {}
	for id, patch in pairs(overrides_) do
		if next(patch) ~= nil then
			out[tostring(id)] = Params.clone(patch)
		end
	end
	return out
end

function Registry.importOverrides(patchMap)
	if type(patchMap) ~= "table" then
		return false, Errors.make(Errors.INVALID_ARG, "patchMap must be a table")
	end
	for rawId, patch in pairs(patchMap) do
		local nid = tonumber(rawId)
		if nid and byId_[nid] and type(patch) == "table" then
			local clean = {}
			for k, v in pairs(patch) do
				if Params.isAllowedKey(k) then
					local ok, norm = Params.validateOne(k, v)
					if ok then clean[k] = norm end
				end
			end
			if next(clean) ~= nil then
				overrides_[nid] = clean
			end
		end
	end
	return true, nil
end

function Registry.count()
	return #list_
end

function Registry.getIdByIndex(index)
	return list_[index]
end

function Registry.getIndexById(id)
	local nid = tonumber(id)
	if not nid then return nil end
	for i, v in ipairs(list_) do
		if v == nid then return i end
	end
	return nil
end

-- filter: { cat = string, element = string, licensedOnly = boolean }
function Registry.list(filter)
	local out = {}
	local cat = filter and filter.cat
	local element = filter and filter.element
	local licensedOnly = filter and filter.licensedOnly
	for _, id in ipairs(list_) do
		local rec = byId_[id]
		if rec then
			local match = true
			if cat and rec.meta.cat ~= cat then match = false end
			if element and rec.meta.element ~= element then match = false end
			if licensedOnly and not License.canUseId(id) then match = false end
			if match then
				out[#out + 1] = id
			end
		end
	end
	return out
end

return Registry
