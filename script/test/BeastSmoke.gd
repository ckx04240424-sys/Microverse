extends Node
## BeastSmoke.gd - 野外兽群战斗冒烟测试
## 覆盖：① 兽潮爆发时战场地图生成兽群（大兽潮 6 千兽王·三转 + 1 万兽王·四转，组 character/beast）
##       ② 野兽战斗数值（血量/防御按修为走 CombatSystem 查询）
##       ③ 玩家 J 键攻击可命中野兽（player_attack 真实链路）
##       ④ 击杀野兽走野兽分支（不入复活队列），全部剿灭发悬赏（元石/经验）
## 兽王谱系：野兽(0转)/十兽王(一转)/百兽王(二转)/千兽王(三转)/万兽王(四转)/兽皇(五转)
## 运行：godot --headless res://script/test/BeastSmoke.tscn

var _fail := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	# 构造玩家（战斗数值/奖励结算依赖玩家实体）
	EntityData.player_character = {
		"name": "嬴小试", "gender": "男", "branch": "二房铁脉", "aspiration": "学堂",
		"position": "嬴家子弟", "scene": "res://scene/characters/Tom.tscn",
		"cultivation": {"realm": 1, "stage": 0, "path": "金道"},
		"map": "hunting_ground", "pos": Vector2(0, 0), "facing": "down",
		"ai_state": {}, "tasks": [], "xp": 0, "qualification": {},
		"resources": {"元石": 200, "蛊虫": 3, "金砂": 5},
		"gu_beasts": {"玄金蛊": {"count": 3, "satiety": 80.0, "realm": 1, "starve": 0, "slot": "kongqiao"}},
		"recipes": {}, "alchemy_streak": 0, "spouse": "", "spouse_prospect": "",
		"equipment": {}, "kongqiao": {"zhenyuan": 0}, "inventory": {},
		"event_state": {"day_count": 354, "great_left": 2, "small_left": 0},
	}
	MapRegistry.current_map_id = "hunting_ground"
	# 清掉历史通报，避免干扰剿灭通报断言
	var es = get_node_or_null("/root/EventSystem")
	_check(es != null, "EventSystem Autoload 已注册")
	var bm = get_node_or_null("/root/BeastManager")
	_check(bm != null, "BeastManager Autoload 已注册")
	if es == null or bm == null:
		print("BEASTSMOKE FAIL (Autoload 缺失)")
		get_tree().quit(1)
		return
	es.take_banners()

	# ── ① 兽潮爆发：生成兽群 ──
	var player := _make_player()
	add_child(player)
	# 等 BeastManager._process 检测到兽潮并生成（多等几帧）
	for i in range(5):
		await get_tree().process_frame
	var beasts := get_tree().get_nodes_in_group("beast")
	_check(bm._beasts.size() == 7, "大兽潮生成 7 只野兽（实际 %d）" % bm._beasts.size())
	_check(beasts.size() == 7, "场景中 7 个野兽节点")
	var king_count := 0
	var realm3_count := 0
	# 兽王谱系：按转数断言名字里的称呼（一转=十兽王…四转=万兽王）
	var titles := {1: "十兽王", 2: "百兽王", 3: "千兽王", 4: "万兽王", 5: "兽皇"}
	for b in beasts:
		var r: int = b.realm
		if r == 4:
			king_count += 1
		elif r == 3:
			realm3_count += 1
		_check(String(b.name).contains(titles.get(r, "野兽")), "野兽名字带谱系称呼（%s）：%s" % [titles.get(r, "野兽"), b.name])
		_check(b.is_in_group("character"), "%s 加入 character 组（可被 J 键命中）" % b.name)
		_check(CombatSystem.max_hp(b.name) == 80 + r * 40, "%s 血量 %d 按修为" % [b.name, CombatSystem.max_hp(b.name)])
		_check(CombatSystem.defense_of(b.name) == r * 3, "%s 防御 %d 按修为" % [b.name, CombatSystem.defense_of(b.name)])
	_check(king_count == 1, "万兽王（四转兽潮头领）1 只")
	_check(realm3_count == 6, "千兽王（三转）6 只")

	# ── ③ 玩家攻击命中（真实链路）：把一只野兽放到玩家面前 ──
	var target: Node2D = beasts[0]
	target.global_position = Vector2(0, 32)
	var hp_before: int = CombatDirector.current_hp(target.name)
	CombatDirector.player_attack(player)
	var hp_after: int = CombatDirector.current_hp(target.name)
	_check(hp_after < hp_before, "J 键攻击命中野兽（HP %d → %d）" % [hp_before, hp_after])

	# ── ④ 击杀 + 剿灭奖励 ──
	var stones_before: int = int(EntityData.player_character["resources"].get("元石", 0))
	var xp_before: int = int(EntityData.player_character.get("xp", 0))
	# 逐个击杀（用 _apply_hit 大额伤害快速了结；避免挂机池复活判定）
	for b in beasts:
		if is_instance_valid(b):
			CombatDirector._apply_hit(b, 99999, player)
	await get_tree().process_frame
	_check(bm._beasts.is_empty(), "全部击杀后兽群清空")
	_check(CombatDirector._down.is_empty(), "野兽不入复活队列（_down 空）")
	_check(int(EntityData.player_character["resources"].get("元石", 0)) == stones_before + 150, "剿灭大兽潮：元石 +150")
	_check(int(EntityData.player_character.get("xp", 0)) == xp_before + 150, "剿灭大兽潮：经验 +150")
	_check(bm._cleared_map == "hunting_ground", "剿灭战场标记")
	# 剿灭后 BeastManager 不再刷新（_process 下一帧不重生）
	var cleared_count: int = bm._beasts.size()
	for i in range(3):
		await get_tree().process_frame
	_check(bm._beasts.size() == cleared_count, "剿灭后不刷新兽群")
	var banners: Array = es.take_banners()
	var has_clear := false
	for bb in banners:
		if String(bb.get("title", "")).contains("剿灭"):
			has_clear = true
	_check(has_clear, "已发剿灭通报")

	print("BEASTSMOKE %s (%dms)" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fail == 0 else 1)

# 构造玩家节点（真实角色场景 + 加入 character 组，facing 默认 down）
func _make_player() -> Node2D:
	var packed = load("res://scene/characters/Tom.tscn")
	var inst = packed.instantiate()
	inst.name = "嬴小试"
	inst.add_to_group("character")
	inst.global_position = Vector2(0, 0)
	return inst

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
