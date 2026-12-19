-- scripts/vfx_sdk/license.lua — 商业授权校验骨架（Mode B 离线签名 / Mode C 在线租约）
-- Phase 1 校验 appId、expiresAt、allowedIds 白名单与离线宽限字段；
-- Phase 3 接入 tools/sdk/sign_license.py 生成的真实 HMAC/签名校验与在线 keyProvider 租约。

local Errors = require "scripts.vfx_sdk.errors"
local Crypto = require "scripts.vfx_sdk.crypto"

local License = {}

local active_ = nil
local allowedMap_ = nil
local verifier_ = nil

local function canonicalLicensePayload(lic)
	local ids = {}
	if type(lic.allowedIds) == "table" then
		for _, v in ipairs(lic.allowedIds) do
			local n = tonumber(v)
			if n then ids[#ids + 1] = n end
		end
		table.sort(ids)
	end
	local idStrs = {}
	for i, n in ipairs(ids) do idStrs[i] = tostring(n) end
	return table.concat({
		tostring(lic.licenseId or ""),
		tostring(lic.buyerId or ""),
		tostring(lic.appId or ""),
		tostring(lic.packId or ""),
		table.concat(idStrs, ","),
		tostring(lic.issuedAt or ""),
		tostring(lic.expiresAt or ""),
		tostring(lic.maxOfflineHours or ""),
		tostring(lic.fingerprint or ""),
	}, "|")
end

function License.canonicalPayload(lic)
	return canonicalLicensePayload(lic)
end

-- 使用 HMAC-SHA256 校验 license.signature（与 tools/sdk/sign_license.py 一致）
function License.makeHmacVerifier(signingKey)
	local key = signingKey
	if type(key) == "string" and #key == 64 and key:match("^%x+$") then
		key = Crypto.fromHex(key)
	end
	return function(lic)
		if type(lic.signature) ~= "string" or lic.signature == "" then
			return false, "missing license signature"
		end
		if type(key) ~= "string" or #key == 0 then
			return false, "missing signing key"
		end
		local expected = Crypto.hmacSha256Hex(key, canonicalLicensePayload(lic))
		if not Crypto.constantTimeEqual(expected, string.lower(lic.signature)) then
			return false, "license signature mismatch"
		end
		return true, nil
	end
end

local function buildAllowedMap(list)
	if type(list) ~= "table" then return nil end
	local map = {}
	local hasAny = false
	for _, id in ipairs(list) do
		local n = tonumber(id)
		if n then
			map[n] = true
			hasAny = true
		end
	end
	return hasAny and map or nil
end

function License.reset()
	active_ = nil
	allowedMap_ = nil
	verifier_ = nil
end

function License.setSignatureVerifier(fn)
	if type(fn) == "function" then
		verifier_ = fn
	end
end

-- config: { license = table|nil, appId = string|nil, now = number|nil, strict = boolean|nil }
function License.configure(config)
	License.reset()
	if type(config) ~= "table" then
		return true, nil
	end
	local lic = config.license
	if not lic then
		if config.strict then
			return false, Errors.make(Errors.AUTH_REQUIRED, "license is required in strict mode")
		end
		return true, nil
	end
	if type(lic) ~= "table" then
		return false, Errors.make(Errors.INVALID_ARG, "license must be a table")
	end

	-- 签名校验（显式 verifier 或内置 HMAC signingKey）
	local activeVerifier = verifier_
	if not activeVerifier and config.signingKey then
		activeVerifier = License.makeHmacVerifier(config.signingKey)
	end
	if activeVerifier then
		local ok, reason = activeVerifier(lic)
		if not ok then
			return false, Errors.make(Errors.AUTH_SIGNATURE_INVALID, reason or "invalid license signature")
		end
	elseif config.strict then
		return false, Errors.make(Errors.AUTH_SIGNATURE_INVALID, "signature verifier or signingKey required in strict mode")
	end

	-- AppID 绑定校验
	if lic.appId and config.appId and lic.appId ~= config.appId then
		return false, Errors.make(Errors.AUTH_APP_MISMATCH, "license appId mismatch")
	end

	-- 有效期校验
	local now = config.now
	if now == nil and os and os.time then
		now = os.time()
	end
	if lic.expiresAt and now and now > lic.expiresAt then
		return false, Errors.make(Errors.AUTH_EXPIRED, "license has expired")
	end

	active_ = lic
	allowedMap_ = buildAllowedMap(lic.allowedIds)
	return true, nil
end

function License.canUseId(id)
	if not active_ then
		return true, nil
	end
	local nid = tonumber(id)
	if not nid then
		return false, Errors.make(Errors.INVALID_ID, "invalid effect id")
	end
	if allowedMap_ and not allowedMap_[nid] then
		return false, Errors.make(Errors.AUTH_ID_DENIED, "effect id not licensed: " .. tostring(nid))
	end
	return true, nil
end

function License.getInfo()
	if not active_ then return nil end
	return {
		licenseId = active_.licenseId,
		buyerId = active_.buyerId,
		appId = active_.appId,
		packId = active_.packId,
		expiresAt = active_.expiresAt,
		maxOfflineHours = active_.maxOfflineHours,
		fingerprint = active_.fingerprint,
	}
end

return License
