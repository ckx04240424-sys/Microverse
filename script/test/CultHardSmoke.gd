extends Node
## CultHardSmoke.gd - 修炼冒烟：全流派专属蛊材 + 限六转封顶 + 突破靠经验
## 运行：godot --headless --path D:\guzhenrenyouxi\Microverse res://script/test/CultHardSmoke.tscn

var _fail := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	# ── 限六转：玩家封顶（一转至六转，每转初阶/中阶/高阶/巅峰四境） ──
	_check(CultivationSystem.MAX_PLAYER_REALM == 6, "玩家封顶六转")
	_check(CultivationSystem.stage_xp_needed(1, 0) == 800, "一转初阶需 800 经验")
	_check(CultivationSystem.stage_xp_needed(1, 3) == 2600, "一转巅峰需 2600 经验")
	_check(CultivationSystem.stage_xp_needed(2, 0) == 1600, "二转初阶需 1600 经验")
	_check(CultivationSystem.stage_xp_needed(2, 3) == 4000, "二转巅峰需 4000 经验")
	_check(CultivationSystem.stage_xp_needed(5, 3) == 18000, "五转巅峰需 18000 经验")
	_check(CultivationSystem.stage_xp_needed(6, 0) == 13500, "六转初阶需 13500 经验")
	_check(CultivationSystem.stage_xp_needed(6, 3) == 25200, "六转巅峰需 25200 经验")
	_check(CultivationSystem.stage_xp_needed(9, 3) == CultivationSystem.stage_xp_needed(6, 3), "超出封顶转数按封顶数值返回")
	_check(CultivationSystem.breakthrough_xp_needed(1) == 4000, "一转→二转需 4000 经验")
	_check(CultivationSystem.breakthrough_xp_needed(2) == 8000, "二转→三转需 8000 经验")
	_check(CultivationSystem.breakthrough_xp_needed(5) == 64000, "五转→六转需 64000 经验")
	_check(absf(CultivationSystem.breakthrough_chance(1) - 0.6) < 0.001, "一转突破成功率 60%")
	_check(absf(CultivationSystem.breakthrough_chance(5) - 0.06) < 0.001, "五转突破成功率 6%")
	_check(CultivationSystem.CULTIVATE_COST.get("元石", 0) == 15, "打坐耗 15 元石")
	_check(CultivationSystem.cultivate_xp_gain(1) == 50, "一转打坐 +50 经验")
	# 未定道显示（低转不绑流派）
	_check(CultivationSystem.describe({"realm": 1, "stage": 0, "path": ""}) == "一转初阶（未定道）", "低转未定道显示")
	_check(CultivationSystem.describe({"realm": 4, "stage": 1, "path": "金道"}) == "四转中阶金道", "定道后显示流派")

	# ── 全流派专属蛊材（世界资源数据，定道后使用） ──
	_check(PathSystem.PATHS.size() == PathSystem.GU_MATERIALS.size(), "35 流派全部配齐专属蛊材")
	var mats := {}
	for p in PathSystem.PATHS:
		var m: String = PathSystem.gu_material(p)
		_check(m != "", "流派 %s 有专属蛊材" % p)
		_check(not mats.has(m), "蛊材不重名：%s" % m)
		mats[m] = true
	_check(PathSystem.gu_material("不存在的道") == "铁壁蛊", "未知流派回退铁壁蛊")
	var common: Array = PathSystem.common_paths()
	_check(common.size() == PathSystem.PATHS.size() - 2, "可选流派池 = 全部 - 人道/偷道")
	_check(not common.has("人道") and not common.has("偷道"), "人道/偷道需特殊途径")

	# ── 封顶测试：六转巅峰不可再练 / 不可突破 ──
	EntityData.player_character = {
		"name": "测试子弟", "resources": {"元石": 99999, "蛊虫": 999, "金砂": 99},
		"cultivation": {"realm": 6, "stage": 3, "path": ""},
		"xp": 999999, "qualification": {"tier": "甲", "yuanhai": 8},
	}
	var c_res: Dictionary = PlayerCultivation.cultivate()
	_check(not c_res.get("ok", true), "六转巅峰打坐被拒绝（封顶）")
	var a_res: Dictionary = PlayerCultivation.advance()
	_check(not a_res.get("ok", true), "六转巅峰突破被拒绝（封顶）")

	# ── 突破只靠经验：资源全空也能尝试突破（需空窍真元充足） ──
	EntityData.player_character = {
		"name": "测试子弟", "resources": {},
		"cultivation": {"realm": 1, "stage": 3, "path": ""},
		"xp": 999999, "qualification": {"tier": "甲", "yuanhai": 8},
		"kongqiao": {"zhenyuan": 999},
	}
	var adv: Dictionary = PlayerCultivation.advance()
	_check(adv.get("ok", false) or adv.get("failed", false), "突破不耗资源（经验圆满即判定，成功或失败都算正常）")

	# ── 经验不足提示 ──
	EntityData.player_character["cultivation"] = {"realm": 1, "stage": 3, "path": ""}
	EntityData.player_character["xp"] = 100
	EntityData.player_character["kongqiao"] = {"zhenyuan": 999}
	var need_msg: Dictionary = PlayerCultivation.advance()
	_check(not need_msg.get("ok", true), "经验不足无法突破")

	# ── 汲取元石 → 补空窍真元（元石乃天地元力凝结，可恢复催动蛊虫的真元） ──
	EntityData.player_character = {
		"name": "测试子弟", "resources": {"元石": 10},
		"cultivation": {"realm": 1, "stage": 0, "path": ""},
		"xp": 0, "qualification": {"tier": "甲", "yuanhai": 8},
		"kongqiao": {"zhenyuan": 5},
	}
	_check(PlayerCultivation.ABSORB_STONE_GAIN == 10, "每块元石恢复 10 真元")
	var ab: Dictionary = PlayerCultivation.absorb_stone()
	_check(ab.get("ok", false), "汲取元石成功")
	_check(int(EntityData.player_character["resources"].get("元石", 0)) == 9, "汲取扣除 1 块元石")
	_check(int(EntityData.player_character["kongqiao"]["zhenyuan"]) == 15, "真元 +10 入空窍")
	for i in range(9):
		PlayerCultivation.absorb_stone()
	var ab_empty: Dictionary = PlayerCultivation.absorb_stone()
	_check(not ab_empty.get("ok", true), "元石耗尽后无法再汲取")

	print("CULTHARD %s (%dms)" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fail == 0 else 1)

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
