-- scripts/vfx_sdk/vault.lua — .vfxp 加密资源包解析、签名校验、按需内存解密与纹理直载
-- 依赖：纯 Lua（crypto.lua + 可选 cjson/自定义 json 解码器 + 可选 UrhoX File/VectorBuffer/Image/Texture2D）

local Errors = require "scripts.vfx_sdk.errors"
local Version = require "scripts.vfx_sdk.version"
local Crypto = require "scripts.vfx_sdk.crypto"

local Vault = {}
Vault.__index = Vault

local MAGIC = "VFXP"
local HEADER_SIZE = 64
local SIG_SIZE = 32
local FLAG_ENCRYPTED = 0x0001

local function defaultJsonDecode(text)
	-- UrhoX 的引擎全局（cjson/cache/File 等）经 _ENV 代理暴露，rawget(_G, ...) 可能取不到
	if cjson and type(cjson.decode) == "function" then
		return cjson.decode(text)
	end
	error("no JSON decoder available; pass opts.jsonDecode")
end

-- 读取文件抽象：优先 UrhoX 资源缓存 cache:GetFile（随包/下载资源），再尝试存档 File，最后标准 Lua io.open（供离线测试）
local function openReader(path)
	-- 1) UrhoX 资源文件：随包/下载的 .vfxp 需通过 cache:GetFile 读取（File() 仅解析到存档目录）
	local cacheObj = cache
	if cacheObj == nil then cacheObj = rawget(_G, "cache") end
	if cacheObj and cacheObj.GetFile then
		local cf = cacheObj:GetFile(path)
		if not (cf and cf:IsOpen()) then
			-- 资源位于 asset_dirs 条目根下（如 ../packs 下的 sample_5.vfxp）时按文件名再试一次
			local base = path:match("([^/]+)$")
			if base and base ~= path then
				cf = cacheObj:GetFile(base)
			end
		end
		if cf and cf:IsOpen() then
			return {
				size = function() return cf:GetSize() end,
				readRange = function(offset, length)
					cf:Seek(offset)
					local buf = cf:Read(length)
					if not buf then return nil end
					if type(buf) == "string" then return buf end
					-- VectorBuffer -> string fallback
					local bytes = {}
					buf:Seek(0)
					for i = 1, length do
						bytes[i] = string.char(buf:ReadUByte())
					end
					return table.concat(bytes)
				end,
				close = function() cf:Close() end,
			}
		end
	end

	-- 2) UrhoX 存档目录 File
	local FileCtor = File
	if FileCtor == nil then FileCtor = rawget(_G, "File") end
	local FILE_READ_MODE = FILE_READ
	if FILE_READ_MODE == nil then FILE_READ_MODE = rawget(_G, "FILE_READ") end
	if FileCtor and FILE_READ_MODE then
		local f = FileCtor(path, FILE_READ_MODE)
		if f and f:IsOpen() then
			return {
				size = function() return f:GetSize() end,
				readRange = function(offset, length)
					f:Seek(offset)
					local buf = f:Read(length)
					if not buf then return nil end
					if type(buf) == "string" then return buf end
					-- VectorBuffer -> string fallback
					local bytes = {}
					buf:Seek(0)
					for i = 1, length do
						bytes[i] = string.char(buf:ReadUByte())
					end
					return table.concat(bytes)
				end,
				close = function() f:Close() end,
			}
		end
	end

	-- 3) 离线测试：标准 Lua io.open
	if io and io.open then
		local f = io.open(path, "rb")
		if f then
			local total = f:seek("end")
			return {
				size = function() return total end,
				readRange = function(offset, length)
					f:seek("set", offset)
					return f:read(length)
				end,
				close = function() f:close() end,
			}
		end
	end

	return nil
end

-- 打开并校验 .vfxp 包
-- opts: { path, masterKey (binary or 64-char hex), jsonDecode?, strictVerify? }
function Vault.open(opts)
	if type(opts) ~= "table" or type(opts.path) ~= "string" then
		return nil, Errors.make(Errors.INVALID_ARG, "vault path is required")
	end

	local masterKey = opts.masterKey
	if type(masterKey) == "string" and #masterKey == 64 and masterKey:match("^%x+$") then
		masterKey = Crypto.fromHex(masterKey)
	end
	if type(masterKey) ~= "string" or #masterKey == 0 then
		return nil, Errors.make(Errors.AUTH_REQUIRED, "master key is required to open .vfxp")
	end

	local reader = opts.reader or openReader(opts.path)
	if not reader then
		return nil, Errors.make(Errors.ASSET_NOT_FOUND, "cannot open pack: " .. opts.path)
	end

	local fileSize = reader.size()
	if not fileSize or fileSize < HEADER_SIZE + SIG_SIZE then
		reader.close()
		return nil, Errors.make(Errors.CORRUPT_PACK, "pack file truncated")
	end

	local header = reader.readRange(0, HEADER_SIZE)
	if not header or #header ~= HEADER_SIZE then
		reader.close()
		return nil, Errors.make(Errors.CORRUPT_PACK, "failed to read pack header")
	end

	if string.sub(header, 1, 4) ~= MAGIC then
		reader.close()
		return nil, Errors.make(Errors.CORRUPT_PACK, "invalid pack magic")
	end

	local version = Crypto.readU16LE(header, 5)
	if version ~= Version.packFormatVersion then
		reader.close()
		return nil, Errors.make(Errors.PACK_UNSUPPORTED, "unsupported pack version: " .. tostring(version))
	end

	local flags = Crypto.readU16LE(header, 7)
	if flags ~= FLAG_ENCRYPTED then
		reader.close()
		return nil, Errors.make(Errors.PACK_UNSUPPORTED, "unsupported pack flags: " .. tostring(flags))
	end

	local packId = Crypto.readU32LE(header, 9)
	local entryCount = Crypto.readU32LE(header, 13)
	local salt = string.sub(header, 17, 32)
	local indexOffset = Crypto.readU64LE(header, 33)
	local indexSize = Crypto.readU32LE(header, 41)
	local sigOffset = Crypto.readU64LE(header, 45)

	if indexOffset + indexSize > fileSize or sigOffset + SIG_SIZE > fileSize then
		reader.close()
		return nil, Errors.make(Errors.CORRUPT_PACK, "pack offsets out of range")
	end

	local indexChunk = reader.readRange(indexOffset, indexSize)
	local sigBlock = reader.readRange(sigOffset, SIG_SIZE)
	if not indexChunk or #indexChunk ~= indexSize or not sigBlock or #sigBlock ~= SIG_SIZE then
		reader.close()
		return nil, Errors.make(Errors.CORRUPT_PACK, "failed to read index or signature")
	end

	-- 包级签名校验（Header + Encrypted Index）
	local sigKey = Crypto.deriveSubkey(masterKey, "VFXP-SIG", salt, packId, "")
	local expectedSig = Crypto.hmacSha256Raw(sigKey, header .. indexChunk)
	if not Crypto.constantTimeEqual(sigBlock, expectedSig) then
		reader.close()
		return nil, Errors.make(Errors.CORRUPT_PACK, "pack signature mismatch (wrong key or tampered)")
	end

	-- 解密并校验索引
	local indexJson, idxErr = Crypto.openChunk(masterKey, salt, packId, "INDEX", indexChunk)
	if not indexJson then
		reader.close()
		return nil, Errors.make(Errors.CORRUPT_PACK, "index decrypt failed: " .. tostring(idxErr))
	end

	local decode = opts.jsonDecode or defaultJsonDecode
	local okJson, index = pcall(decode, indexJson)
	if not okJson or type(index) ~= "table" or type(index.entries) ~= "table" then
		reader.close()
		return nil, Errors.make(Errors.CORRUPT_PACK, "invalid pack index JSON")
	end

	local byId = {}
	local catalogEntries = {}
	for _, entry in ipairs(index.entries) do
		local id = tonumber(entry.id)
		if id then
			entry.id = id
			entry.packId = packId
			byId[id] = entry
			catalogEntries[#catalogEntries + 1] = entry
		end
	end

	return setmetatable({
		path = opts.path,
		reader = reader,
		masterKey = masterKey,
		packId = packId,
		entryCount = entryCount,
		salt = salt,
		buyerHash = index.buyerHash,
		licenseId = index.licenseId,
		createdAt = index.createdAt,
		byId = byId,
		catalogEntries = catalogEntries,
		shaders = index.shaders or {},
		strictVerify = opts.strictVerify ~= false,
	}, Vault), nil
end

function Vault:getCatalogEntries()
	return self.catalogEntries
end

function Vault:hasId(id)
	return self.byId[tonumber(id)] ~= nil
end

-- 按需读取并解密单个资源字节流（全程内存操作，不落明文盘）
function Vault:readAssetBytes(kind, idOrName)
	local label, chunkInfo
	if kind == "atlas" or kind == "thumb" then
		local entry = self.byId[tonumber(idOrName)]
		if not entry or not entry[kind] then
			return nil, Errors.make(Errors.ASSET_NOT_FOUND, kind .. " missing for id " .. tostring(idOrName))
		end
		chunkInfo = entry[kind]
		label = kind .. ":" .. tostring(entry.id)
	elseif kind == "shader" then
		chunkInfo = self.shaders[idOrName]
		if not chunkInfo then
			return nil, Errors.make(Errors.ASSET_NOT_FOUND, "shader missing: " .. tostring(idOrName))
		end
		label = "shader:" .. tostring(idOrName)
	else
		return nil, Errors.make(Errors.INVALID_ARG, "unknown asset kind: " .. tostring(kind))
	end

	local rawChunk = self.reader.readRange(chunkInfo.offset, chunkInfo.size)
	if not rawChunk or #rawChunk ~= chunkInfo.size then
		return nil, Errors.make(Errors.CORRUPT_PACK, "failed to read chunk: " .. label)
	end

	local plain, decErr = Crypto.openChunk(self.masterKey, self.salt, self.packId, label, rawChunk)
	if not plain then
		return nil, Errors.make(Errors.CORRUPT_PACK, "chunk decrypt failed (" .. label .. "): " .. tostring(decErr))
	end

	if self.strictVerify and chunkInfo.sha256 then
		local got = Crypto.sha256Hex(plain)
		if got ~= chunkInfo.sha256 then
			return nil, Errors.make(Errors.CORRUPT_PACK, "chunk sha256 mismatch: " .. label)
		end
	end

	return plain, nil
end

-- UrhoX 运行时内存纹理加载：解密 bytes -> VectorBuffer -> Image:Load -> Texture2D:SetData
function Vault:loadTexture(id)
	local bytes, err = self:readAssetBytes("atlas", id)
	if not bytes then return nil, err end

	local VectorBufferCtor = VectorBuffer
	if VectorBufferCtor == nil then VectorBufferCtor = rawget(_G, "VectorBuffer") end
	local ImageCtor = Image
	if ImageCtor == nil then ImageCtor = rawget(_G, "Image") end
	local Texture2DCtor = Texture2D
	if Texture2DCtor == nil then Texture2DCtor = rawget(_G, "Texture2D") end
	if not (VectorBufferCtor and ImageCtor and Texture2DCtor) then
		return nil, Errors.make(Errors.SHADER_INIT_FAILED, "UrhoX memory texture APIs unavailable")
	end

	-- UrhoX(tolua++) 的 Image:Load 形参类型检查只认 "Deserializer"，而 VectorBuffer 的绑定未登记
	-- 「VectorBuffer : Deserializer」继承链；用 tolua.cast 转成 Deserializer 后即可正常解码。
	local toluaLib = tolua
	local castFn = type(toluaLib) == "table" and toluaLib.cast or nil

	-- VectorBuffer:SetData 仅接受 Deserializer，这里按小端 4 字节打包写入（末尾不足 4 字节用 WriteUByte 补齐）
	local vb = VectorBufferCtor()
	local n = #bytes
	local i = 1
	while i + 3 <= n do
		local a, b, c, d = string.byte(bytes, i, i + 3)
		vb:WriteUInt(a + b * 256 + c * 65536 + d * 16777216)
		i = i + 4
	end
	while i <= n do
		vb:WriteUByte(string.byte(bytes, i))
		i = i + 1
	end
	vb:Seek(0)

	local src = vb
	if castFn then
		local okCast, casted = pcall(castFn, vb, "Deserializer")
		if okCast and casted then src = casted end
	end

	local img = ImageCtor()
	local okL, resL = pcall(function() return img:Load(src) end)
	if not (okL and resL == true) then
		return nil, Errors.make(Errors.CORRUPT_PACK, "failed to decode PNG from memory for id " .. tostring(id))
	end

	local tex = Texture2DCtor()
	-- 图集 PNG 为 sRGB 编码，SurfaceShader 的 atlas_tex 声明了 source_color，纹理需标记 sRGB
	if tex.SetSRGB then tex:SetSRGB(true) end
	tex:SetData(img, true)
	return tex, "vault:" .. tostring(self.packId) .. ":" .. tostring(id)
end

function Vault:close()
	if self.reader then
		pcall(self.reader.close)
		self.reader = nil
	end
end

return Vault
