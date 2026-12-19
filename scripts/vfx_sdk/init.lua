-- scripts/vfx_sdk/init.lua — Super VFX SDK 对外门面（唯一公共入口）
-- 依赖隔离：scripts/vfx_sdk/* 禁止 require 宿主项目的 scripts/data、scripts/systems、scripts/ui。

local Version = require "scripts.vfx_sdk.version"
local Errors = require "scripts.vfx_sdk.errors"
local Params = require "scripts.vfx_sdk.params"
local License = require "scripts.vfx_sdk.license"
local Registry = require "scripts.vfx_sdk.registry"
local Cache = require "scripts.vfx_sdk.cache"
local ShaderProvider = require "scripts.vfx_sdk.shader_provider"
local Instance = require "scripts.vfx_sdk.instance"
local Stage = require "scripts.vfx_sdk.stage"
local Vault = require "scripts.vfx_sdk.vault"

local VfxSDK = {}

VfxSDK.Version = Version
VfxSDK.Errors = Errors
VfxSDK.TINTS = Params.TINTS

local initialized_ = false
local activeInstances_ = {}
local vaults_ = {}
local vaultById_ = {}

local function closeVaults()
	for _, v in ipairs(vaults_) do
		pcall(function() v:close() end)
	end
	vaults_ = {}
	vaultById_ = {}
end

local function vaultTextureLoader(meta)
	local v = meta and vaultById_[meta.id]
	if not v then
		return nil, nil
	end
	local tex, key = v:loadTexture(meta.id)
	return tex, key
end

-- 初始化 SDK
-- opts: {
--   catalog = table (明文目录模式，仅内部开发/Showcase 使用),
--   packs = table (商业加密 .vfxp 资源包路径列表),
--   masterKey = string|nil (二进制或 64 位 hex 解密密钥),
--   keyProvider = function(packPath, licenseInfo) -> masterKey (Mode C 在线租约密钥回调),
--   license = table|nil,
--   signingKey = string|nil (License HMAC-SHA256 校验密钥),
--   appId = string|nil,
--   strict = boolean|nil,
--   strictVerify = boolean|nil,
--   jsonDecode = function|nil,
--   maxCachedTextures = number|nil,
--   shaders = table|nil,
--   textureLoader = function(meta) -> Texture2D, key,
-- }
function VfxSDK.init(opts)
	opts = opts or {}
	closeVaults()

	local okLic, errLic = License.configure({
		license = opts.license,
		signingKey = opts.signingKey,
		appId = opts.appId,
		now = opts.now,
		strict = opts.strict,
	})
	if not okLic then
		return false, errLic
	end

	ShaderProvider.configure(opts.shaders)
	Registry.clear()

	local loader = opts.textureLoader
	if type(opts.packs) == "table" and #opts.packs > 0 then
		local licInfo = License.getInfo()
		for _, packPath in ipairs(opts.packs) do
			local key = opts.masterKey
			if not key and type(opts.keyProvider) == "function" then
				key = opts.keyProvider(packPath, licInfo)
			end
			local v, vErr = Vault.open({
				path = packPath,
				masterKey = key,
				jsonDecode = opts.jsonDecode,
				strictVerify = opts.strictVerify,
			})
			if not v then
				closeVaults()
				return false, vErr
			end
			vaults_[#vaults_ + 1] = v
			local entries = v:getCatalogEntries()
			Registry.registerCatalog(entries)
			for _, e in ipairs(entries) do
				vaultById_[e.id] = v
			end
		end
		if not loader then
			loader = vaultTextureLoader
		end
	elseif opts.catalog then
		local okCat, errCat = Registry.registerCatalog(opts.catalog)
		if not okCat then
			return false, errCat
		end
	end

	Cache.configure({
		maxCachedTextures = opts.maxCachedTextures,
		loader = loader,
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

function VfxSDK.getLicenseInfo()
	return License.getInfo()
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

function VfxSDK.getVaultInfo()
	local out = {}
	for i, v in ipairs(vaults_) do
		out[i] = {
			path = v.path,
			packId = v.packId,
			entryCount = v.entryCount,
			buyerHash = v.buyerHash,
			licenseId = v.licenseId,
		}
	end
	return out
end

function VfxSDK.readAssetBytes(kind, idOrName)
	if not initialized_ then
		return nil, Errors.make(Errors.NOT_INITIALIZED)
	end
	if kind == "atlas" or kind == "thumb" then
		local okAuth, authErr = License.canUseId(idOrName)
		if not okAuth then return nil, authErr end
		local v = vaultById_[tonumber(idOrName)]
		if not v then return nil, Errors.make(Errors.ASSET_NOT_FOUND, "no vault contains id " .. tostring(idOrName)) end
		return v:readAssetBytes(kind, idOrName)
	end
	local v = vaults_[1]
	if not v then return nil, Errors.make(Errors.ASSET_NOT_FOUND, "no vault mounted") end
	return v:readAssetBytes(kind, idOrName)
end

function VfxSDK.shutdown()
	VfxSDK.destroyAll()
	Cache.clear()
	closeVaults()
	Registry.clear()
	License.reset()
	initialized_ = false
end

return VfxSDK
