extends Node
## FeatureSmoke.gd - 性别/场所功能冒烟测试
## 覆盖：① 开局性别创建（create_identity 的 gender 参数与兜底）
## ② 场所功能（功能表映射 / 通用扣费发奖 / 每日限次 / 特殊面板分发）
## 运行：godot --headless res://script/test/FeatureSmoke.tscn

var _failures := 0

func _ready() -> void:
	# ==================== ① 性别创建 ====================
	_check(PlayerIdentity.create_identity("学堂", [], "女").get("gender", "") == "女",
		"create_identity 女 性别写入")
	_check(PlayerIdentity.create_identity("商堂", [], "男").get("gender", "") == "男",
		"create_identity 男 性别写入")
	_check(PlayerIdentity.create_identity("兵堂", [], "妖").get("gender", "") == "男",
		"create_identity 非法性别兜底为男")
	var male := PlayerIdentity.create_identity("客堂", [], "男")
	_check(male.get("gender", "") == "男", "客堂男角色创建")
	var female := PlayerIdentity.create_identity("学堂", [], "女")
	_check(female.get("gender", "") == "女", "学堂女角色创建")

	# 用女角色作为玩家（覆盖全体玩家字段）
	EntityData.player_character = female
	var pname: String = String(female.get("name", ""))
	# 注资，供场所功能扣费
	var res: Dictionary = EntityData.player_character.get("resources", {})
	res["元石"] = 1000
	EntityData.player_character["resources"] = res
	EntityData.player_character["xp"] = 0

	# ==================== ② 场所功能 ====================
	# 功能表映射
	_check(PlaceFeatureSystem.features_of("证婚所").is_empty(), "证婚所已移除功能入口（1.0 不上婚配）")
	_check(PlaceFeatureSystem.features_of("工堂").size() == 1, "工堂炼蛊功能")
	_check(String(PlaceFeatureSystem.features_of("刑堂")[0].get("id", "")) == "duty", "刑堂领差役")
	_check(PlaceFeatureSystem.features_of("无此地").is_empty(), "未知场所无功能")

	# 通用：学堂温书（-10 元石 +40 经验）
	var study_cfg: Dictionary = PlaceFeatureSystem.features_of("学堂")[0]
	var xp_before: int = int(EntityData.player_character.get("xp", 0))
	var study: Dictionary = PlaceFeatureSystem.execute("study", study_cfg)
	_check(study.get("ok", false), "温书成功：" + String(study.get("msg", "")))
	_check(int(EntityData.player_character.get("xp", 0)) == xp_before + 40, "温书经验 +40")
	_check(int(EntityData.player_character.get("resources", {}).get("元石", 0)) == 1000 - 10,
		"温书扣 10 元石")

	# 每日限次：刑堂领差役，第二次拒绝
	var duty_cfg: Dictionary = PlaceFeatureSystem.features_of("刑堂")[0]
	var duty1: Dictionary = PlaceFeatureSystem.execute("duty", duty_cfg)
	_check(duty1.get("ok", false), "领差役成功：" + String(duty1.get("msg", "")))
	var duty2: Dictionary = PlaceFeatureSystem.execute("duty", duty_cfg)
	_check(not duty2.get("ok", false) and String(duty2.get("msg", "")).contains("今日已办"),
		"差役每日一次：" + String(duty2.get("msg", "")))

	# 特殊：蛊市 / 炼蛊 / 送礼 / 疗伤
	var mkt: Dictionary = PlaceFeatureSystem.execute("market", PlaceFeatureSystem.features_of("商堂")[0])
	_check(String(mkt.get("open", "")) == "market", "商堂对账打开蛊市")
	var alc: Dictionary = PlaceFeatureSystem.execute("alchemy", PlaceFeatureSystem.features_of("工堂")[0])
	_check(String(alc.get("open", "")) == "alchemy", "工堂炼蛊打开面板")
	var gift: Dictionary = PlaceFeatureSystem.execute("gift", PlaceFeatureSystem.features_of("客堂")[0])
	_check(gift.get("ok", false), "送礼消解戒心：" + String(gift.get("msg", "")))
	CombatDirector._hp[pname] = 1
	var heal: Dictionary = PlaceFeatureSystem.execute("heal", PlaceFeatureSystem.features_of("医庐")[0])
	_check(heal.get("ok", false), "疗伤成功：" + String(heal.get("msg", "")))
	_check(int(CombatDirector._hp.get(pname, 0)) == CombatDirector.max_hp_of(pname), "疗伤后气血回满")

	# ==================== ⑤ 新图场所功能（18 张新图逐一可执行） ====================
	var new_map_feats := {
		"西市主街": "market", "商堂账房": "market", "宗祠大殿": "incense", "蛊虫库": "heirloom",
		"府邸正厅": "sword", "藏书阁": "borrow", "左牢区": "probe", "客栈": "rest",
		"马厩": "stable", "赤金矿区": "pan_gold", "银星矿区": "silver", "村街": "village_fair",
		"牧场": "herd", "猎场": "hunt", "哨所木寨": "patrol", "赵家堡": "recon",
		"周家堡": "visit_zhou", "松林": "log", "渡口": "porter", "水寨": "toll", "雪岭古道": "snow_probe",
	}
	for room in new_map_feats:
		var feats: Array = PlaceFeatureSystem.features_of(room)
		_check(not feats.is_empty(), "新图场所 %s 有功能（%d 个）" % [room, feats.size()])
	# 每个新功能都能执行（重新注资，逐个跑一遍）
	var pc_r: Dictionary = EntityData.player_character.get("resources", {})
	pc_r["元石"] = 500
	pc_r["金砂"] = 3
	EntityData.player_character["resources"] = pc_r
	EntityData.player_character["kongqiao"] = {"zhenyuan": 80}
	for room in new_map_feats:
		var feats: Array = PlaceFeatureSystem.features_of(room)
		if feats.is_empty():
			continue
		var r: Dictionary = PlaceFeatureSystem.execute(String(feats[0].get("id", "")), feats[0])
		_check(r.get("ok", false), "执行 [%s] %s：" % [room, String(r.get("msg", ""))])

	# ==================== ④ 性别外观 / NPC 生成 ====================
	# 女性玩家外观 = 嬴武(Lea)（唯一女性精灵）
	var female_scene: String = String(female.get("scene", ""))
	_check(female_scene.ends_with("/Lea.tscn"), "女性玩家外观用女性精灵 Lea：" + female_scene)
	var male_pc: Dictionary = PlayerIdentity.create_identity("兵堂", [], "男")
	EntityData.player_character = male_pc
	_check(String(male_pc.get("scene", "")).ends_with("/Tom.tscn"), "男性玩家外观按志向选（兵堂→Tom）")

	# 随机 NPC 生成：每图 20 个，性别与名字/外观匹配，work_place 齐全，无重名
	var npc_list: Array = RandomNPCManager._generate_npcs("tianbao")
	_check(npc_list.size() == RandomNPCManager.NPC_COUNT,
		"随机 NPC 每图 %d 个（实际 %d）" % [RandomNPCManager.NPC_COUNT, npc_list.size()])
	var npc_names := {}
	var npc_bad := 0
	for npc in npc_list:
		var n: String = String(npc.get("name", ""))
		if npc_names.has(n):
			npc_bad += 1
		npc_names[n] = true
		var g: String = String(npc.get("gender", ""))
		var s: String = String(npc.get("scene", ""))
		var wp: String = String(npc.get("work_place", ""))
		if g == "女" and not s.ends_with("/Lea.tscn"):
			npc_bad += 1
		if g == "男" and s.ends_with("/Lea.tscn"):
			npc_bad += 1
		if wp == "" or not RandomNPCManager.WORK_PLACE_BY_JOB.values().has(wp):
			npc_bad += 1
	_check(npc_bad == 0, "NPC 无重名、性别外观匹配、work_place 映射齐全（问题数 %d）" % npc_bad)
	_check(String(npc_list[1].get("gender", "")) == "女", "间隔性别分配（第 2 个为女）")

	if _failures > 0:
		print("[FeatureSmoke] FEATURE FAIL：", _failures, " 项未通过")
		get_tree().quit(1)
		return
	print("[FeatureSmoke] FEATURE PASS")
	get_tree().quit(0)

func _check(cond: bool, label: String) -> void:
	if cond:
		print("[FeatureSmoke] OK  ", label)
	else:
		_failures += 1
		push_error("[FeatureSmoke] FAIL  " + label)
