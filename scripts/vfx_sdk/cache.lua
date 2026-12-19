-- scripts/vfx_sdk/cache.lua — Texture2D 引用计数 + LRU 淘汰缓存
-- 支持注入自定义 loader(meta) -> Texture2D, cacheKey（供 Phase 3 .vfxp 内存解密直载无缝接入）

local Errors = require "scripts.vfx_sdk.errors"

local Cache = {}

local maxEntries_ = 16
local entries_ = {}  -- [id] = { tex, key, refCount, lastUsed, managed }
local clock_ = 0
local customLoader_ = nil

local function releaseEntry(id, entry)
	if entry and entry.tex and entry.managed and entry.key then
		pcall(function()
			cache:ReleaseResource("Texture2D", entry.key, true)
		end)
	end
	entries_[id] = nil
end

local function evictIfNeeded()
	local count = 0
	for _ in pairs(entries_) do count = count + 1 end
	while count > maxEntries_ do
		local oldestId, oldestTick = nil, nil
		for id, entry in pairs(entries_) do
			if entry.refCount <= 0 then
				if oldestTick == nil or entry.lastUsed < oldestTick then
					oldestId = id
					oldestTick = entry.lastUsed
				end
			end
		end
		if not oldestId then break end
		releaseEntry(oldestId, entries_[oldestId])
		count = count - 1
	end
end

function Cache.configure(opts)
	if type(opts) ~= "table" then return end
	if type(opts.maxCachedTextures) == "number" and opts.maxCachedTextures >= 1 then
		maxEntries_ = math.floor(opts.maxCachedTextures)
	end
	if type(opts.loader) == "function" then
		customLoader_ = opts.loader
	end
end

function Cache.acquire(meta)
	if not meta or not meta.id then
		return nil, Errors.make(Errors.INVALID_ARG, "invalid effect meta")
	end
	local id = meta.id
	clock_ = clock_ + 1
	local existing = entries_[id]
	if existing then
		existing.refCount = existing.refCount + 1
		existing.lastUsed = clock_
		return existing.tex, nil
	end

	local tex, key, managed = nil, nil, true
	if customLoader_ then
		tex, key = customLoader_(meta)
		managed = false
	else
		key = meta.atlas
		if key then
			tex = cache:GetResource("Texture2D", key)
		end
	end

	if not tex then
		return nil, Errors.make(Errors.ASSET_NOT_FOUND, "missing atlas texture for id " .. tostring(id))
	end

	entries_[id] = {
		tex = tex,
		key = key,
		refCount = 1,
		lastUsed = clock_,
		managed = managed,
	}
	evictIfNeeded()
	return tex, nil
end

function Cache.release(id)
	local entry = entries_[id]
	if not entry then return end
	entry.refCount = math.max(0, entry.refCount - 1)
	clock_ = clock_ + 1
	entry.lastUsed = clock_
	evictIfNeeded()
end

function Cache.unload(id)
	local entry = entries_[id]
	if not entry or entry.refCount > 0 then return false end
	releaseEntry(id, entry)
	return true
end

function Cache.clear()
	local ids = {}
	for id in pairs(entries_) do ids[#ids + 1] = id end
	for _, id in ipairs(ids) do
		releaseEntry(id, entries_[id])
	end
	clock_ = 0
end

function Cache.stats()
	local total, pinned = 0, 0
	for _, entry in pairs(entries_) do
		total = total + 1
		if entry.refCount > 0 then pinned = pinned + 1 end
	end
	return { total = total, pinned = pinned, max = maxEntries_ }
end

return Cache
