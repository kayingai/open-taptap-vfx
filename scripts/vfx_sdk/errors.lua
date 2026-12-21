-- scripts/vfx_sdk/errors.lua — SDK 统一错误码

local Errors = {
	OK = "OK",
	NOT_INITIALIZED = "NOT_INITIALIZED",
	INVALID_ARG = "INVALID_ARG",
	INVALID_ID = "INVALID_ID",
	PARAM_FORBIDDEN = "PARAM_FORBIDDEN",
	PARAM_INVALID = "PARAM_INVALID",
	ASSET_NOT_FOUND = "ASSET_NOT_FOUND",
	SHADER_INIT_FAILED = "SHADER_INIT_FAILED",
}

function Errors.make(code, message)
	return {
		code = code,
		message = message or code,
	}
end

return Errors
