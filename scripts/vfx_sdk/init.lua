-- scripts/vfx_sdk/init.lua — SuperVfxSDK 0.2.x 对外门面（唯一公共入口，明文 catalog 模式）
-- 依赖隔离：scripts/vfx_sdk/* 禁止 require 宿主项目的 scripts/data、scripts/systems、scripts/ui。

local Version = require "scripts.vfx_sdk.version"
local Errors = require "scripts.vfx_sdk.errors"
local Params = require "scripts.vfx_sdk.params"
local Registry = require "scripts.vfx_sdk.registry"
local Cache = require "scripts.vfx_sdk.cache"
local ShaderProvider = require "scripts.vfx_sdk.shader_provider"
local Instance = require "scripts.vfx_sdk.instance"
local Stage = require "scripts.vfx_sdk.stage"
local CatalogLoader = require "scripts.vfx_sdk.catalog_loader"

local VfxSDK = {}

VfxSDK.Version = Version
VfxSDK.Errors = Errors
VfxSDK.TINTS = Params.TINTS
VfxSDK.CatalogLoader = CatalogLoader

local initialized_ = false
local activeInstances_ = {}

-- 初始化 SDK
-- opts: {
--   catalog = table (明文目录，字段见 docs/API_REFERENCE.md),
--   maxCachedTextures = number|nil,
--   shaders = table|nil,
--   textureLoader = function(meta) -> Texture2D, key,
-- }
-- 注意：0.2.0 起不再支持加密 .vfxp / masterKey / license / keyProvider。
function VfxSDK.init(opts)
	opts = opts or {}
	if opts.packs ~= nil or opts.masterKey ~= nil or opts.keyProvider ~= nil or opts.license ~= nil then
		return false, Errors.make(Errors.INVALID_ARG, "encrypted packs were removed in SuperVfxSDK 0.2.0; pass opts.catalog instead")
	end

	ShaderProvider.configure(opts.shaders)
	Registry.clear()

	if opts.catalog then
		local okCat, errCat = Registry.registerCatalog(opts.catalog)
		if not okCat then
			return false, errCat
		end
	end

	Cache.configure({
		maxCachedTextures = opts.maxCachedTextures,
		loader = opts.textureLoader,
	})

	initialized_ = true
	return true, nil
end

function VfxSDK.isInitialized()
	return initialized_
end

function VfxSDK.registerCatalog(catalog)
	return Registry.registerCatalog(catalog)
end

-- 查询
function VfxSDK.getMeta(id)
	if not initialized_ then return nil, Errors.make(Errors.NOT_INITIALIZED) end
	return Registry.getMeta(id)
end

function VfxSDK.list(filter)
	if not initialized_ then return {} end
	return Registry.list(filter)
end

function VfxSDK.count()
	return Registry.count()
end

function VfxSDK.getIdByIndex(index)
	return Registry.getIdByIndex(index)
end

function VfxSDK.getIndexById(id)
	return Registry.getIndexById(id)
end

function VfxSDK.getCacheStats()
	return Cache.stats()
end

-- 创建并播放指定编号特效
function VfxSDK.spawn(id, opts)
	if not initialized_ then
		return nil, Errors.make(Errors.NOT_INITIALIZED, "call VfxSDK.init() first")
	end
	local meta, errMeta = Registry.getMeta(id)
	if not meta then
		return nil, errMeta
	end
	local tex, errTex = Cache.acquire(meta)
	if not tex then
		return nil, errTex
	end
	local inst, errInst = Instance.create(meta, tex, opts)
	if not inst then
		Cache.release(meta.id)
		return nil, errInst
	end
	activeInstances_[#activeInstances_ + 1] = inst
	return inst, nil
end

-- 修改指定编号的 SDK 默认表现参数（不改结构字段）
-- opts: { applyToActive = boolean }
function VfxSDK.modify(id, patch, opts)
	if not initialized_ then
		return false, Errors.make(Errors.NOT_INITIALIZED)
	end
	local ok, res = Registry.modify(id, patch)
	if not ok then
		return false, res
	end
	if opts and opts.applyToActive then
		local nid = tonumber(id)
		for _, inst in ipairs(activeInstances_) do
			if not inst.destroyed and inst.id == nid then
				inst:syncResolvedParams()
			end
		end
	end
	return true, res
end

function VfxSDK.reset(id, opts)
	if not initialized_ then
		return false, Errors.make(Errors.NOT_INITIALIZED)
	end
	local ok, err = Registry.reset(id)
	if not ok then return false, err end
	if opts and opts.applyToActive then
		local nid = id and tonumber(id) or nil
		for _, inst in ipairs(activeInstances_) do
			if not inst.destroyed and (nid == nil or inst.id == nid) then
				inst:syncResolvedParams()
			end
		end
	end
	return true, nil
end

function VfxSDK.exportOverrides()
	return Registry.exportOverrides()
end

function VfxSDK.importOverrides(patchMap)
	return Registry.importOverrides(patchMap)
end

function VfxSDK.preload(ids)
	if not initialized_ or type(ids) ~= "table" then return 0 end
	local loaded = 0
	for _, id in ipairs(ids) do
		local meta = Registry.getMeta(id)
		if meta then
			local tex = Cache.acquire(meta)
			if tex then
				loaded = loaded + 1
				Cache.release(meta.id)
			end
		end
	end
	return loaded
end

function VfxSDK.unload(id)
	return Cache.unload(tonumber(id))
end

-- 可选：创建独立预览舞台
function VfxSDK.createStage(opts)
	return Stage.create(opts)
end

function VfxSDK.update(dt)
	local write = 1
	for i = 1, #activeInstances_ do
		local inst = activeInstances_[i]
		if inst and not inst.destroyed then
			local alive = inst:update(dt)
			if alive and not inst.destroyed then
				activeInstances_[write] = inst
				write = write + 1
			end
		end
	end
	for i = write, #activeInstances_ do
		activeInstances_[i] = nil
	end
end

function VfxSDK.destroyAll()
	for i = #activeInstances_, 1, -1 do
		local inst = activeInstances_[i]
		if inst and not inst.destroyed then
			inst:destroy()
		end
		activeInstances_[i] = nil
	end
end

function VfxSDK.shutdown()
	VfxSDK.destroyAll()
	Cache.clear()
	Registry.clear()
	initialized_ = false
end

return VfxSDK
