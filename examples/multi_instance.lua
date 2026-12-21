-- examples/multi_instance.lua — 在已有 3D 游戏场景中并发挂载多个独立特效实例
-- 相同 ID 的多个实例共享同一张缓存 Texture2D，材质与参数相互独立。
-- 前置：已按 AGENT_INSTALL_GUIDE 安装 SDK/着色器/特效资源，并初始化 VfxSDK.init({ catalog = Catalog })。

local VfxSDK = require "scripts.vfx_sdk.init"

local function spawnSkillBurst(gameScene, enemyNode)
	-- 在敌人位置播放一次性的圣盾弹射（#741），播完自动销毁
	local hitFx, err = VfxSDK.spawn(741, {
		parent = enemyNode,
		position = Vector3(0, 1.0, 0),
		baseSize = 2.0,
		loop = false,
		autoDestroy = true,
		onComplete = function(inst)
			print("[vfx] hit effect finished:", inst.id)
		end,
		params = {
			speed = 1.25,
			gain = 1.3,
			additive = true,
		},
	})
	if not hitFx then
		print("[vfx] spawn failed:", err and err.code, err and err.message)
	end

	-- 同时在场景原点播放绿色调的炼金毒雾（#141）
	local fogFx = VfxSDK.spawn(141, {
		scene = gameScene,
		position = Vector3(2.5, 0.0, 0),
		baseSize = 3.0,
		loop = true,
		params = { tint = "#80ffc2", speed = 0.8 },
	})

	-- 另一处播放原色炼金毒雾（#141）—— 与上一个实例共享纹理，但颜色互不影响
	local fogFx2 = VfxSDK.spawn(141, {
		scene = gameScene,
		position = Vector3(-2.5, 0.0, 0),
		baseSize = 3.0,
		loop = true,
		params = { tint = "#bb99ff", speed = 1.2 },
	})

	return hitFx, fogFx, fogFx2
end

return { spawnSkillBurst = spawnSkillBurst }
