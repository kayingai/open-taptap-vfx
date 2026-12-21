-- scripts/vfx_sdk/catalog_loader.lua — 把 vfx-manifest/v1 转成 VfxSDK catalog 表
-- 纯 Lua 模块：不依赖加密、网络或宿主业务代码。

local CatalogLoader = {}

local function copyEffect(e)
	local id = tonumber(e.id)
	return {
		id = id,
		cat = e.cat,
		title = e.title,
		short = e.short,
		element = e.element,
		kind = e.kind,
		desc = e.desc,
		duration = e.duration,
		columns = e.columns,
		rows = e.rows,
		frames = e.frames,
		loop = e.loop,
		accent = e.accent,
		colors = e.colors,
		atlas = e.atlas,
		thumb = e.thumb,
		bakedParams = e.bakedParams,
	}
end

-- manifest: vfx-manifest/v1 解码后的 Lua table
-- 返回 catalog 表, err；catalog 可直接传给 VfxSDK.init({ catalog = catalog })
function CatalogLoader.fromManifest(manifest)
	if type(manifest) ~= "table" or type(manifest.effects) ~= "table" then
		return nil, { code = "INVALID_ARG", message = "manifest must contain an effects array" }
	end
	local catalog = {}
	local seen = {}
	for i, e in ipairs(manifest.effects) do
		if type(e) ~= "table" then
			return nil, { code = "INVALID_ARG", message = "effect #" .. i .. " must be a table" }
		end
		local id = tonumber(e.id)
		if not id then
			return nil, { code = "INVALID_ARG", message = "effect #" .. i .. " is missing a numeric id" }
		end
		if type(e.atlas) ~= "string" or e.atlas == "" then
			return nil, { code = "INVALID_ARG", message = "effect " .. tostring(id) .. " is missing atlas" }
		end
		if seen[id] then
			return nil, { code = "INVALID_ARG", message = "duplicate effect id: " .. tostring(id) }
		end
		seen[id] = true
		catalog[#catalog + 1] = copyEffect(e)
	end
	return catalog, nil
end

-- text: manifest JSON 字符串；jsonDecode 可选（默认使用 cjson.decode / json.decode）
function CatalogLoader.fromJson(text, jsonDecode)
	if type(text) ~= "string" or text == "" then
		return nil, { code = "INVALID_ARG", message = "manifest JSON text is required" }
	end
	local decode = jsonDecode
	if not decode then
		if cjson and type(cjson.decode) == "function" then
			decode = cjson.decode
		elseif type(json) == "table" and type(json.decode) == "function" then
			decode = json.decode
		end
	end
	if type(decode) ~= "function" then
		return nil, { code = "INVALID_ARG", message = "no JSON decoder available; pass jsonDecode" }
	end
	local ok, manifest = pcall(decode, text)
	if not ok or type(manifest) ~= "table" then
		return nil, { code = "INVALID_ARG", message = "failed to decode manifest JSON" }
	end
	return CatalogLoader.fromManifest(manifest)
end

return CatalogLoader
