-- scripts/vfx_sdk/version.lua — SDK 版本与 ABI 声明
-- 独立模块：禁止依赖宿主项目 scripts/data、scripts/systems、scripts/ui

local Version = {
	name = "SuperVfxSDK",
	major = 1,
	minor = 0,
	patch = 0,
	string = "1.0.0",
	packFormatVersion = 1,
	abiVersion = 1,
}

return Version
