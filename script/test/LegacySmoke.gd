extends Node
## LegacySmoke.gd - 隐藏传承系统冒烟：定义齐全 / 坐标可达 / 探究门槛与发奖 / 状态流转 / 离线底稿
## 运行：godot --headless --path D:\guzhenrenyouxi\Microverse res://script/test/LegacySmoke.tscn

var _fail := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()

	# ── 4 处传承点定义齐全 ──
	_check(LegacySystem.LEGACIES.size() == 4, "共 4 处隐藏传承")
	for id in LegacySystem.LEGACIES:
		var l: Dictionary = LegacySystem.LEGACIES[id]
		_check(l.has("name") and l.has("map") and l.has("cell") and l.has("min_realm")
			and l.has("reward_desc") and l.has("reward") and l.has("hermit_realm"),
			"传承 %s 字段齐全" % id)
		_check(int(l.get("min_realm", 0)) >= 2, "传承 %s 有修为门槛（≥2转）" % id)
		for gu_name in l.get("reward", {}).get("gu", {}):
			_check(GuCatalog.is_valid(gu_name), "传承 %s 奖励 %s 在蛊谱中" % [id, gu_name])
	_check(int(LegacySystem.LEGACIES["mine_hermit"]["min_realm"]) == 3
		and int(LegacySystem.LEGACIES["mine_hermit"]["reward"]["gu"].get("不灭铁蛊", 0)) == 1,
		"矿脉传承为高级（五转供奉·四转蛊不灭铁蛊）")

	# ── 传承点坐标：位于所属地图内，且该格不是墙（可达） ──
	for id in LegacySystem.LEGACIES:
		var l: Dictionary = LegacySystem.LEGACIES[id]
		var data: Dictionary = MapRegistry.get_map_data(l.get("map", ""))
		var cell: Vector2i = l.get("cell", Vector2i.ZERO)
		var w: int = int(data.get("width", 0))
		var h: int = int(data.get("height", 0))
		_check(cell.x >= 1 and cell.y >= 1 and cell.x < w - 1 and cell.y < h - 1,
			"传承 %s 坐标 (%d,%d) 在地图内" % [id, cell.x, cell.y])
		var layers: Dictionary = data.get("layers", {})
		var wf: Dictionary = layers.get("WallAndFloor", {})
		var tile: Dictionary = wf.get("%d,%d" % [cell.x, cell.y], {})
		var atlas: String = String(tile.get("atlas", ""))
		_check(atlas != "" and not atlas.contains("wall"), "传承 %s 所在格 (%d,%d) 是地板可走（atlas=%s）" % [id, cell.x, cell.y, atlas])

	# ── get_legacy_at 定位 ──
	MapRegistry.current_map_id = "tianbao"
	_check(LegacySystem.get_legacy_at(LegacySystem.LEGACIES["ancestor_vault"]["cell"]) == "ancestor_vault",
		"天宝城宗祠格定位到传承")
	_check(LegacySystem.get_legacy_at(Vector2i(1, 1)) == "", "普通格子无传承")
	MapRegistry.current_map_id = "mine"
	_check(LegacySystem.get_legacy_at(LegacySystem.LEGACIES["mine_hermit"]["cell"]) == "mine_hermit", "矿脉格定位到传承")
	MapRegistry.current_map_id = "terrace"
	_check(LegacySystem.get_legacy_at(LegacySystem.LEGACIES["terrace_cellar"]["cell"]) == "terrace_cellar", "梯田格定位到传承")
	MapRegistry.current_map_id = "north_road"
	_check(LegacySystem.get_legacy_at(LegacySystem.LEGACIES["road_battlefield"]["cell"]) == "road_battlefield", "官道格定位到传承")
	MapRegistry.current_map_id = "tianbao"

	# ── 探究：修为不足 → 标记已发现，不发放 ──
	var pc: Dictionary = PlayerIdentity.create_identity("工堂", [])
	EntityData.player_character = pc
	pc["cultivation"]["realm"] = 1   # 玩家一转
	var result: Dictionary = LegacySystem.explore("ancestor_vault")
	_check(result.get("ok", false), "探究返回成功")
	_check(result.get("can_claim", true) == false, "一转玩家不可领取三转传承")
	_check(int(result.get("need_realm", 0)) == 3, "提示所需修为 3 转")
	_check(LegacySystem.state("ancestor_vault") == 1, "未达标标记为已探究")
	_check(not result.get("story", "").is_empty(), "探究返回故事（底稿兜底）")
	_check(not EntityData.player_character.get("gu_beasts", {}).has("玄铁印蛊"), "未达标不发放奖励")

	# ── 探究：修为达标 → 发奖 + 状态置已领取 ──
	pc["cultivation"]["realm"] = 3   # 玩家三转
	result = LegacySystem.explore("ancestor_vault")
	_check(result.get("can_claim", false), "三转玩家可领取传承")
	_check(result.get("claimed", false), "标记为已领取")
	_check(not result.get("granted", {}).get("gu", []).is_empty(), "发奖含蛊虫")
	var beasts: Dictionary = EntityData.player_character.get("gu_beasts", {})
	_check(int(beasts.get("玄铁印蛊", {}).get("count", 0)) == 1, "玄铁印蛊入背包")
	_check(int(beasts.get("玄铁印蛊", {}).get("realm", 0)) == GuCatalog.realm("玄铁印蛊"), "奖励蛊品级与蛊谱一致")
	_check(LegacySystem.state("ancestor_vault") == 2, "领取后状态为 2")

	# ── 已领取：再次探究不再重复发奖 ──
	var count_before: int = int(beasts.get("玄铁印蛊", {}).get("count", 0))
	result = LegacySystem.explore("ancestor_vault")
	_check(result.get("claimed", false), "已领取状态保留")
	_check(int(EntityData.player_character["gu_beasts"]["玄铁印蛊"]["count"]) == count_before, "不重复发放奖励")

	# ── 其余三处传承发放（修为拉满验证发放路径） ──
	pc["cultivation"]["realm"] = 4
	var gained := []
	for id in ["mine_hermit", "terrace_cellar", "road_battlefield"]:
		result = LegacySystem.explore(id)
		_check(result.get("can_claim", false), "%s 修为足够可领取" % id)
		for gu in result.get("granted", {}).get("gu", []):
			gained.append(gu)
	_check(gained.has("不灭铁蛊") and gained.has("固元蛊") and gained.has("剑胎蛊"), "三处传承奖励蛊全部到账")

	# ── 离线底稿：随机变体 + 合理年份 ──
	var s1: String = LegacySystem._fallback_story("mine_hermit")
	var s2: String = LegacySystem._fallback_story("mine_hermit")
	_check(not s1.is_empty() and s1.contains("天宝历"), "底稿含天宝历年份")
	_check(not s1 == s2, "底稿为随机变体（非固定文案）")
	_check(s1.length() >= 30, "底稿故事有篇幅")

	print("LEGACYSMOKE %s (%dms)" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fail == 0 else 1)

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
