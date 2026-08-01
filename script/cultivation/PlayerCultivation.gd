extends RefCounted
class_name PlayerCultivation
## PlayerCultivation.gd - 玩家修炼玩法（正式版核心）
## 打坐修炼（耗蛊虫+元石 得经验）→ 精进（升阶段）→ 突破（升转数，有成功率）
## 切磋：靠近族人按 G，按修为判定胜负，胜得元石、负损元石。

# 打坐修炼一次（产经验 + 产真元入空窍）
static func cultivate() -> Dictionary:
	var pc: Dictionary = EntityData.player_character
	var realm: int = int(pc.get("cultivation", {}).get("realm", 1))
	var stage: int = int(pc.get("cultivation", {}).get("stage", 0))
	# 封顶：六转巅峰为修行之巅，六转之上暂未开放
	if realm >= CultivationSystem.MAX_PLAYER_REALM and stage >= 3:
		return {"ok": false, "msg": "修为已至六转巅峰，再进一步需破境机缘（六转之上暂未开放）"}
	var res: Dictionary = pc.get("resources", {})
	if not CultivationSystem.has_resources(res, CultivationSystem.CULTIVATE_COST):
		return {"ok": false, "msg": "修炼需 1 只蛊虫 + 15 元石，资源不足"}
	# 资质加成修炼速度：元海成数越高，每次打坐得的经验越多
	var gain: int = int(CultivationSystem.cultivate_xp_gain(realm) * QualificationSystem.xp_mult(pc.get("qualification", {})))
	pc["resources"] = CultivationSystem.deduct_resources(res, CultivationSystem.CULTIVATE_COST)
	pc["xp"] = int(pc.get("xp", 0)) + gain
	# 打坐产真元：入空窍（上限=元海成数×50；一转初阶打坐一次约得 5~10 点）
	var qual: Dictionary = pc.get("qualification", {})
	var gain_zy: int = 4 + int(qual.get("yuanhai", 5))
	var kq: Dictionary = pc.get("kongqiao", {})
	var max_zy: int = InventorySystem.zhenyuan_max(qual)
	kq["zhenyuan"] = clamp(int(kq.get("zhenyuan", 0)) + gain_zy, 0, max_zy)
	pc["kongqiao"] = kq
	_play_sfx("meditate")
	return {"ok": true, "msg": "蛊虫附体，金气入脉，修为经验 +%d，真元 +%d" % [gain, gain_zy], "gain": gain, "gain_zy": gain_zy}

# 汲取元石：1 块元石 → 真元 +10
# 世界观：元石乃天地元力凝结的玉石，蛊师可从中抽出纯净真元补充空窍元海——真元正是催动蛊虫、施展术法的根本。
const ABSORB_STONE_GAIN := 10

static func absorb_stone() -> Dictionary:
	var pc: Dictionary = EntityData.player_character
	if pc.is_empty():
		return {"ok": false, "msg": "尚无身份"}
	var res: Dictionary = pc.get("resources", {})
	if int(res.get("元石", 0)) < 1:
		return {"ok": false, "msg": "需 1 块元石，囊中羞涩"}
	res["元石"] = int(res.get("元石", 0)) - 1
	pc["resources"] = res
	var kq: Dictionary = pc.get("kongqiao", {})
	var max_zy: int = InventorySystem.zhenyuan_max(pc.get("qualification", {}))
	var before: int = int(kq.get("zhenyuan", 0))
	kq["zhenyuan"] = clamp(before + ABSORB_STONE_GAIN, 0, max_zy)
	pc["kongqiao"] = kq
	var gained: int = int(kq.get("zhenyuan", 0)) - before
	_play_sfx("meditate")
	return {"ok": true, "msg": "你汲取一块元石中的天地元力，真元 +%d（%d/%d）" % [gained, kq["zhenyuan"], max_zy]}

# 精进（升阶段）/ 突破（升转数）
static func advance() -> Dictionary:
	var pc: Dictionary = EntityData.player_character
	var cult: Dictionary = pc.get("cultivation", {}).duplicate()
	var realm: int = int(cult.get("realm", 1))
	var stage: int = int(cult.get("stage", 0))
	# 封顶：六转巅峰不可再突破（六转之上暂未开放）
	if realm >= CultivationSystem.MAX_PLAYER_REALM and stage >= 3:
		return {"ok": false, "msg": "已臻六转巅峰，六转之上暂未开放"}
	var xp: int = int(pc.get("xp", 0))
	var needed: int = CultivationSystem.current_xp_needed(cult)
	if xp < needed:
		return {"ok": false, "msg": "修为尚浅，还差 %d 点经验（%d/%d）" % [needed - xp, xp, needed]}
	var path: String = cult.get("path", "")
	if stage < 3:
		# 精进阶段：不耗资源
		pc["cultivation"] = {"realm": realm, "stage": stage + 1, "path": path}
		pc["xp"] = 0
		_play_sfx("meditate")
		return {"ok": true, "kind": "stage", "msg": "境界精进！踏入%s" % CultivationSystem.describe(pc["cultivation"])}
	# 突破转数：只靠经验圆满 + 成功率判定；需消耗空窍真元（开窍后蓄元方可冲关）
	var cult2: Dictionary = pc.get("cultivation", {})
	var realm_now: int = int(cult2.get("realm", 1))
	var kq: Dictionary = pc.get("kongqiao", {})
	var need_zy: int = _breakthrough_zhenyuan_cost(realm_now)
	if int(kq.get("zhenyuan", 0)) < need_zy:
		return {"ok": false, "msg": "空窍真元不足，突破需 %d 点真元（现 %d/%d），继续打坐蓄元" % [
			need_zy, int(kq.get("zhenyuan", 0)), InventorySystem.zhenyuan_max(pc.get("qualification", {}))]}
	var chance: float = clampf(
		CultivationSystem.breakthrough_chance(realm)
		+ QualificationSystem.breakthrough_bonus(pc.get("qualification", {})), 0.03, 0.97)
	if randf() < chance:
		kq["zhenyuan"] = int(kq.get("zhenyuan", 0)) - need_zy
		pc["kongqiao"] = kq
		pc["cultivation"] = {"realm": realm + 1, "stage": 0, "path": path}
		pc["xp"] = 0
		_play_sfx("levelup")
		return {"ok": true, "kind": "breakthrough", "msg": "突破成功！踏入%s，真元耗尽一半（-%d），金气冲天" % [CultivationSystem.describe(pc["cultivation"]), need_zy]}
	# 突破失败：真元耗损、经验折半；四成概率气血反噬，跌落一个小阶段（修行艰难，一着不慎前功尽弃）
	kq["zhenyuan"] = max(0, int(kq.get("zhenyuan", 0)) - int(need_zy * 0.5))
	pc["kongqiao"] = kq
	pc["xp"] = int(pc["xp"] * 0.5)
	var dropped: bool = false
	if stage > 0 and randf() < 0.4:
		pc["cultivation"] = {"realm": realm, "stage": stage - 1, "path": path}
		dropped = true
	if dropped:
		_play_sfx("alert")
		return {"ok": false, "failed": true, "msg": "突破失败，气血反噬跌回%s！经验折损一半（成功率 %.0f%%）" % [CultivationSystem.describe(pc["cultivation"]), chance * 100.0]}
	_play_sfx("alert")
	return {"ok": false, "failed": true, "msg": "突破失败……气血翻涌，经验折损一半（成功率 %.0f%%）" % (chance * 100.0)}

# 突破所需真元：转数越高消耗越大（1转→2转 60，2转→3转 120，…5转→6转 960）
static func _breakthrough_zhenyuan_cost(realm: int) -> int:
	return 30 * int(pow(2, clamp(realm, 1, 5)))

# 切磋：按修为判定胜负（战力含装备攻防 + 手上/肩上蛊虫加成）
static func spar_with(target_name: String) -> Dictionary:
	var target_cult: Dictionary = _target_cultivation(target_name)
	if target_cult.is_empty():
		return {"ok": false, "msg": "对方身上没有修为气息，切磋不得"}
	var my_bp: float = InventorySystem.player_battle_power()
	var t_bp: float = CultivationSystem.battle_power(target_cult)
	var win_chance: float = clampf(my_bp / (my_bp + t_bp), 0.08, 0.92)
	var won: bool = randf() < win_chance
	var t_name_desc: String = CultivationSystem.describe(target_cult)
	if won:
		var realm: int = int(target_cult.get("realm", 1))
		var reward := {"元石": 40 + realm * 30}
		_grant(reward)
		return {"ok": true, "won": true, "msg": "你击败了对方（%s），赢得 %d 元石" % [t_name_desc, reward["元石"]], "reward": reward}
	var loss := {"元石": 20}
	_deduct(loss)
	return {"ok": false, "won": false, "msg": "技不如人，败给对方（%s），损失 %d 元石" % [t_name_desc, loss["元石"]], "loss": loss}

# 玩家修为字符串（面板/飘字）
static func player_cultivation_text() -> String:
	return CultivationSystem.describe(EntityData.player_character.get("cultivation", {}))

# 玩家资源字符串（面板用）
static func player_resources_text() -> String:
	var res: Dictionary = EntityData.player_character.get("resources", {})
	return "元石 %d　蛊虫 %d　金砂 %d" % [int(res.get("元石", 0)), int(res.get("蛊虫", 0)), int(res.get("金砂", 0))]

# 修炼进度字符串
static func player_xp_text() -> String:
	var pc: Dictionary = EntityData.player_character
	var xp: int = int(pc.get("xp", 0))
	var needed: int = CultivationSystem.current_xp_needed(pc.get("cultivation", {}))
	return "%d / %d" % [xp, needed]

# 修炼进度比例（0~1）
static func player_xp_ratio() -> float:
	var pc: Dictionary = EntityData.player_character
	var needed: float = float(CultivationSystem.current_xp_needed(pc.get("cultivation", {})))
	if needed <= 0.0:
		return 0.0
	return clampf(float(int(pc.get("xp", 0))) / needed, 0.0, 1.0)

# 目标修为（固定角色 / 随机 NPC）
static func _target_cultivation(target_name: String) -> Dictionary:
	if EntityData.fixed_characters.has(target_name):
		return EntityData.fixed_characters[target_name].get("cultivation", {})
	for map_id in EntityData.random_npcs:
		for npc in EntityData.random_npcs[map_id]:
			if npc.get("name", "") == target_name:
				return npc.get("cultivation", {})
	return {}

static func _grant(res: Dictionary) -> void:
	var pc: Dictionary = EntityData.player_character
	var cur: Dictionary = pc.get("resources", {})
	for k in res:
		cur[k] = int(cur.get(k, 0)) + int(res[k])
	pc["resources"] = cur

static func _deduct(res: Dictionary) -> void:
	var pc: Dictionary = EntityData.player_character
	var cur: Dictionary = pc.get("resources", {})
	for k in res:
		cur[k] = max(0, int(cur.get(k, 0)) - int(res[k]))
	pc["resources"] = cur

# 播放音效（AudioManager 程序合成；静态类经 SceneTree 访问 Autoload）
static func _play_sfx(name: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var am = tree.root.get_node_or_null("AudioManager")
	if am:
		am.play_sfx(name)
