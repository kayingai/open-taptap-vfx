-- scripts/vfx_sdk/crypto.lua — 可移植纯 Lua 加密后端（L1：CTR(SHA-256) + HMAC-SHA256）
-- 零外部依赖，兼容 Lua 5.1 / 5.3 / 5.4 / LuaJIT。
-- 接口契约固定，后续 L2 可无缝替换为 C++ 原生 AES-256-GCM / ChaCha20-Poly1305 插件。

local Crypto = {}

local floor = math.floor
local byte = string.byte
local char = string.char
local sub = string.sub
local concat = table.concat
local format = string.format

local MOD = 4294967296
local bitlib = bit32 or bit or rawget(_G, "bit32") or rawget(_G, "bit")

-- 预计算 4-bit 查找表（避免依赖位运算符语法）
local AND_NIB = {}
local XOR_NIB = {}
for a = 0, 15 do
	for b = 0, 15 do
		local av, bv, andV, xorV, p = a, b, 0, 0, 1
		for _ = 1, 4 do
			local ab, bb = av % 2, bv % 2
			if ab == 1 and bb == 1 then andV = andV + p end
			if ab ~= bb then xorV = xorV + p end
			av = floor(av / 2)
			bv = floor(bv / 2)
			p = p * 2
		end
		local idx = a * 16 + b
		AND_NIB[idx] = andV
		XOR_NIB[idx] = xorV
	end
end

-- 预计算单字节 XOR 查找表（提速流解密）
local XOR_BYTE = {}
for a = 0, 255 do
	local row = {}
	local ah, al = floor(a / 16), a % 16
	for b = 0, 255 do
		local bh, bl = floor(b / 16), b % 16
		row[b] = XOR_NIB[ah * 16 + bh] * 16 + XOR_NIB[al * 16 + bl]
	end
	XOR_BYTE[a] = row
end

local function norm(v)
	return v % MOD
end

local function binOp(a, b, tbl)
	a, b = norm(a), norm(b)
	local res, mul = 0, 1
	for _ = 1, 8 do
		res = res + tbl[(a % 16) * 16 + (b % 16)] * mul
		a = floor(a / 16)
		b = floor(b / 16)
		mul = mul * 16
	end
	return res
end

local band, bxor, bnot, rshift, lshift, ror
-- Lua 5.3/5.4 原生位运算快速路径（通过 load 编译，Lua 5.1/LuaJIT 不会报语法错误）
local nativeBitOk, nativeOps = pcall(function()
	local loader = loadstring or load or rawget(_G, "loadstring") or rawget(_G, "load")
	if not loader then return nil end
	local fn = loader([[
		return {
			band = function(a, b) return (a & b) & 0xffffffff end,
			bxor = function(a, b, c)
				if c ~= nil then return (a ~ b ~ c) & 0xffffffff end
				return (a ~ b) & 0xffffffff
			end,
			bnot = function(a) return (~a) & 0xffffffff end,
			rshift = function(a, n) return (a & 0xffffffff) >> n end,
			lshift = function(a, n) return (a << n) & 0xffffffff end,
			ror = function(a, n)
				a = a & 0xffffffff
				return ((a >> n) | (a << (32 - n))) & 0xffffffff
			end,
		}
	]])
	if not fn then return nil end
	return fn()
end)

if nativeBitOk and type(nativeOps) == "table" then
	band = nativeOps.band
	bxor = nativeOps.bxor
	bnot = nativeOps.bnot
	rshift = nativeOps.rshift
	lshift = nativeOps.lshift
	ror = nativeOps.ror
elseif bitlib then
	band = function(a, b) return norm(bitlib.band(a, b)) end
	bxor = function(a, b, ...)
		local r = norm(bitlib.bxor(a, b))
		if select("#", ...) > 0 then return bxor(r, ...) end
		return r
	end
	bnot = function(a) return norm(bitlib.bnot(a)) end
	rshift = function(a, n)
		local fn = bitlib.rshift or bitlib.brshift
		return norm(fn(a, n))
	end
	lshift = function(a, n)
		local fn = bitlib.lshift or bitlib.blshift
		return norm(fn(a, n))
	end
	ror = function(a, n)
		if bitlib.rrotate then return norm(bitlib.rrotate(a, n)) end
		if bitlib.ror then return norm(bitlib.ror(a, n)) end
		return norm(rshift(a, n) + lshift(a, 32 - n))
	end
else
	band = function(a, b) return binOp(a, b, AND_NIB) end
	bxor = function(a, b, ...)
		local r = binOp(a, b, XOR_NIB)
		if select("#", ...) > 0 then return bxor(r, ...) end
		return r
	end
	bnot = function(a) return 4294967295 - norm(a) end
	rshift = function(a, n) return floor(norm(a) / (2 ^ n)) end
	lshift = function(a, n) return norm(a * (2 ^ n)) end
	ror = function(a, n) return norm(rshift(a, n) + lshift(a, 32 - n)) end
end

local K = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

local function u32be(v)
	v = norm(v)
	return char(
		floor(v / 16777216) % 256,
		floor(v / 65536) % 256,
		floor(v / 256) % 256,
		v % 256
	)
end

function Crypto.readU16LE(s, pos)
	local b1, b2 = byte(s, pos, pos + 1)
	return b1 + b2 * 256
end

function Crypto.readU32LE(s, pos)
	local b1, b2, b3, b4 = byte(s, pos, pos + 3)
	return b1 + b2 * 256 + b3 * 65536 + b4 * 16777216
end

function Crypto.readU64LE(s, pos)
	local lo = Crypto.readU32LE(s, pos)
	local hi = Crypto.readU32LE(s, pos + 4)
	return lo + hi * MOD
end

function Crypto.toHex(bin)
	local out = {}
	for i = 1, #bin do
		out[i] = format("%02x", byte(bin, i))
	end
	return concat(out)
end

function Crypto.fromHex(hex)
	if type(hex) ~= "string" then return nil end
	local clean = hex:gsub("%s+", "")
	if (#clean % 2) ~= 0 then return nil end
	local out = {}
	for i = 1, #clean, 2 do
		local n = tonumber(sub(clean, i, i + 1), 16)
		if not n then return nil end
		out[#out + 1] = char(n)
	end
	return concat(out)
end

function Crypto.constantTimeEqual(a, b)
	if type(a) ~= "string" or type(b) ~= "string" or #a ~= #b then
		return false
	end
	local diff = 0
	for i = 1, #a do
		diff = diff + XOR_BYTE[byte(a, i)][byte(b, i)]
	end
	return diff == 0
end

local function sha256Raw(msg)
	local msgLen = #msg
	local bitLen = msgLen * 8
	local padLen = (56 - (msgLen + 1) % 64) % 64
	local hiLen = floor(bitLen / MOD)
	local loLen = bitLen % MOD
	local padded = msg .. char(0x80) .. string.rep(char(0), padLen) .. u32be(hiLen) .. u32be(loLen)

	local h0, h1, h2, h3 = 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a
	local h4, h5, h6, h7 = 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
	local w = {}

	for offset = 1, #padded, 64 do
		for i = 0, 15 do
			local p = offset + i * 4
			local b1, b2, b3, b4 = byte(padded, p, p + 3)
			w[i + 1] = b1 * 16777216 + b2 * 65536 + b3 * 256 + b4
		end
		for i = 17, 64 do
			local v15 = w[i - 15]
			local v2 = w[i - 2]
			local s0 = bxor(ror(v15, 7), ror(v15, 18), rshift(v15, 3))
			local s1 = bxor(ror(v2, 17), ror(v2, 19), rshift(v2, 10))
			w[i] = norm(w[i - 16] + s0 + w[i - 7] + s1)
		end

		local a, b, c, d, e, f, g, h = h0, h1, h2, h3, h4, h5, h6, h7
		for i = 1, 64 do
			local s1 = bxor(ror(e, 6), ror(e, 11), ror(e, 25))
			local ch = bxor(band(e, f), band(bnot(e), g))
			local temp1 = norm(h + s1 + ch + K[i] + w[i])
			local s0 = bxor(ror(a, 2), ror(a, 13), ror(a, 22))
			local maj = bxor(band(a, b), band(a, c), band(b, c))
			local temp2 = norm(s0 + maj)

			h = g
			g = f
			f = e
			e = norm(d + temp1)
			d = c
			c = b
			b = a
			a = norm(temp1 + temp2)
		end

		h0 = norm(h0 + a)
		h1 = norm(h1 + b)
		h2 = norm(h2 + c)
		h3 = norm(h3 + d)
		h4 = norm(h4 + e)
		h5 = norm(h5 + f)
		h6 = norm(h6 + g)
		h7 = norm(h7 + h)
	end

	return u32be(h0) .. u32be(h1) .. u32be(h2) .. u32be(h3)
		.. u32be(h4) .. u32be(h5) .. u32be(h6) .. u32be(h7)
end

Crypto.sha256Raw = sha256Raw

function Crypto.sha256Hex(msg)
	return Crypto.toHex(sha256Raw(msg))
end

local function hmacSha256Raw(key, msg)
	if #key > 64 then
		key = sha256Raw(key)
	end
	if #key < 64 then
		key = key .. string.rep(char(0), 64 - #key)
	end
	local oPad, iPad = {}, {}
	for i = 1, 64 do
		local kb = byte(key, i)
		oPad[i] = char(XOR_BYTE[kb][0x5c])
		iPad[i] = char(XOR_BYTE[kb][0x36])
	end
	local inner = sha256Raw(concat(iPad) .. msg)
	return sha256Raw(concat(oPad) .. inner)
end

Crypto.hmacSha256Raw = hmacSha256Raw

function Crypto.hmacSha256Hex(key, msg)
	return Crypto.toHex(hmacSha256Raw(key, msg))
end

-- 子密钥派生（每包每 chunk 独立）
function Crypto.deriveSubkey(masterKey, purpose, salt, packId, label)
	return hmacSha256Raw(masterKey, purpose .. ":" .. salt .. u32be(packId) .. (label or ""))
end

-- CTR 流加解密（与 Python build_pack.py 完全一致）
function Crypto.ctrCrypt(key, nonce, data)
	local len = #data
	if len == 0 then return "" end
	local out = {}
	local counter = 0
	local pos = 1
	local chunkBuf = {}
	local chunkIdx = 0

	while pos <= len do
		local ks = sha256Raw(key .. nonce .. u32be(counter))
		local take = len - pos + 1
		if take > 32 then take = 32 end
		for i = 1, take do
			chunkIdx = chunkIdx + 1
			chunkBuf[chunkIdx] = char(XOR_BYTE[byte(data, pos + i - 1)][byte(ks, i)])
		end
		if chunkIdx >= 4096 then
			out[#out + 1] = concat(chunkBuf, "", 1, chunkIdx)
			chunkIdx = 0
		end
		pos = pos + take
		counter = counter + 1
	end
	if chunkIdx > 0 then
		out[#out + 1] = concat(chunkBuf, "", 1, chunkIdx)
	end
	return concat(out)
end

-- 解密并校验 Encrypt-then-MAC chunk: nonce(12B) | cipher | tag(32B)
function Crypto.openChunk(masterKey, salt, packId, label, rawChunk)
	if type(rawChunk) ~= "string" or #rawChunk < 44 then
		return nil, "chunk too short"
	end
	local nonce = sub(rawChunk, 1, 12)
	local tagOffset = #rawChunk - 31
	local cipher = sub(rawChunk, 13, tagOffset - 1)
	local tag = sub(rawChunk, tagOffset)

	local macKey = Crypto.deriveSubkey(masterKey, "VFXP-MAC", salt, packId, label)
	local expected = hmacSha256Raw(macKey, nonce .. cipher)
	if not Crypto.constantTimeEqual(tag, expected) then
		return nil, "chunk authentication failed"
	end

	local encKey = Crypto.deriveSubkey(masterKey, "VFXP-ENC", salt, packId, label)
	local plain = Crypto.ctrCrypt(encKey, nonce, cipher)
	return plain, nil
end

return Crypto
