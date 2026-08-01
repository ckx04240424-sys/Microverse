extends Node
## CombatSmoke.gd - 战斗系统冒烟测试（正式版，headless 场景模式）
## 验证：
##   ① 家老持蛊：9 名家老按堂口配蛊（gu_beasts），手蛊加攻/肩蛊加守
##   ② CombatSystem 数值：血量(80+转数×40)、战力含蛊加成、防御、伤害下限 2
##   ③ 威胁值规则端（AI 私有数据库，存于实体 threats，不显示在 UI）：
##      杀凡人 +1~2，杀有修为族人 +8~15，杀家老 +20~30，刑堂嬴武额外 +10，封顶 100
##   ④ 家老出手：begin_strike → _process_strikes 追击掉血；目标逃逸记恨 +5
##   ⑤ 玩家 J 键攻击：命中目标掉血
##   ⑥ 击杀结算：玩家死亡掉资质（元海成数 -2），自动入挂机池，静养恢复 +1
##   ⑦ 威胁值随存档保存（EntityData 序列化往返）
## 运行：godot --headless res://script/test/CombatSmoke.tscn

var _fails := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	# 造玩家身份 + 资质（正常流程由出生引导创建）
	EntityData.player_character = PlayerIdentity.create_identity("学堂", [])
	EntityData.player_character["qualification"] = {"tier": "乙", "yuanhai": 6, "base": 6, "lost": 0, "deaths": 0}
	MapRegistry.player_character_name = String(EntityData.player_character.get("name", ""))
	# 造一个有修为的随机 NPC（威胁规则"杀有修为族人"用）
	EntityData.random_npcs["tianbao"] = [{"name": "路人甲", "cultivation": {"realm": 1, "stage": 0, "path": "金道"}}]

	var packed = load("res://scene/maps/TianbaoCity.tscn")
	if packed == null:
		push_error("[CombatSmoke] 场景资源加载失败")
		get_tree().quit(1)
		return
	var city = packed.instantiate()
	get_tree().root.call_deferred("add_child", city)
	# 等 3 秒让场景与玩家就绪
	await get_tree().create_timer(3.0).timeout
	_run_checks()
	var ms := Time.get_ticks_msec() - t0
	if _fails == 0:
		print("COMBATSMOKE PASS (", ms, "ms)")
		get_tree().quit(0)
	else:
		print("COMBATSMOKE FAIL (", _fails, " fails, ", ms, "ms)")
		get_tree().quit(1)

func _run_checks() -> void:
	_check_elder_gu()
	_check_numbers()
	_check_threat_rules()
	_check_elder_strike()
	_check_player_attack()
	_check_death_pool()
	_check_threat_save()

# ---------- ① 家老持蛊 ----------
func _check_elder_gu() -> void:
	const ELDERS := ["嬴渊", "嬴战", "嬴武", "嬴富", "嬴仲", "嬴器", "嬴谷", "嬴草", "嬴礼"]
	for name in ELDERS:
		var beasts: Dictionary = EntityData.fixed_characters.get(name, {}).get("gu_beasts", {})
		if beasts.is_empty():
			_fail("[持蛊] %s 未配蛊" % name)
			continue
		var has_hand := false
		for gname in beasts:
			var b: Dictionary = beasts[gname]
			if String(b.get("slot", "")) == "hand":
				has_hand = true
		if not has_hand:
			_fail("[持蛊] %s 无手蛊（备战）" % name)
	print("[CombatSmoke] 家老持蛊：9 人全部配置手蛊")

# ---------- ② CombatSystem 数值 ----------
func _check_numbers() -> void:
	var pname := _player_name()
	# 玩家一转初阶金道 → 80+40=120；嬴战三转巅峰 → 80+120=200
	if CombatSystem.max_hp(pname) != 120:
		_fail("[数值] 玩家血量 = %d 应 120" % CombatSystem.max_hp(pname))
	if CombatSystem.max_hp("嬴战") != 200:
		_fail("[数值] 嬴战血量 = %d 应 200" % CombatSystem.max_hp("嬴战"))
	# 嬴战战力 ≥ 修为 390 + 手蛊 6
	var bp: float = CombatSystem.battle_power_of("嬴战")
	if bp < 390.0:
		_fail("[数值] 嬴战战力 = %.1f 应 ≥390（含蛊加成）" % bp)
	# 防御 ≥ 转数×3=9（肩蛊再加）
	if CombatSystem.defense_of("嬴战") < 9:
		_fail("[数值] 嬴战防御 = %d 应 ≥9" % CombatSystem.defense_of("嬴战"))
	# 伤害下限 2
	if CombatSystem.damage(0, 0) < 2:
		_fail("[数值] 伤害下限 < 2")
	# 家老/凡人判定
	if not CombatSystem.is_elder("嬴战") or CombatSystem.is_elder(pname):
		_fail("[数值] is_elder 判定错误")
	if not CombatSystem.is_mortal("凡人张三"):
		_fail("[数值] is_mortal 判定错误")
	print("[CombatSmoke] 数值模型：玩家120血/嬴战200血/战力%.0f/伤害下限2" % bp)

# ---------- ③ 威胁值规则端 ----------
func _check_threat_rules() -> void:
	var pname := _player_name()
	# 基线清零
	for elder in EntityData.fixed_characters:
		ThreatSystem.reset(elder, pname)
	# 杀凡人：+1~2
	ThreatSystem.notify("kill", pname, "凡人张三")
	var yuan_threat: int = ThreatSystem.get_threat("嬴渊", pname)
	if yuan_threat < 1 or yuan_threat > 2:
		_fail("[威胁] 杀凡人嬴渊威胁 = %d 应 1~2" % yuan_threat)
	# 刑堂嬴武对命案额外 +10（杀凡人 1~2 + 10 = 11~12）
	var wu_threat: int = ThreatSystem.get_threat("嬴武", pname)
	if wu_threat < 11 or wu_threat > 12:
		_fail("[威胁] 刑堂加码失效：嬴武=%d 应 11~12（嬴渊=%d）" % [wu_threat, yuan_threat])
	# 杀有修为族人：+8~15
	var before: int = ThreatSystem.get_threat("嬴渊", pname)
	ThreatSystem.notify("kill", pname, "路人甲")
	var add2: int = ThreatSystem.get_threat("嬴渊", pname) - before
	if add2 < 8 or add2 > 15:
		_fail("[威胁] 杀有修为族人性增量 = %d 应 8~15" % add2)
	# 杀家老：+20~30
	var before3: int = ThreatSystem.get_threat("嬴渊", pname)
	ThreatSystem.notify("kill", pname, "嬴渊")
	var add3: int = ThreatSystem.get_threat("嬴渊", pname) - before3
	if add3 < 20 or add3 > 30:
		_fail("[威胁] 杀家老增量 = %d 应 20~30" % add3)
	# 封顶 100
	ThreatSystem.raise("嬴渊", pname, 500)
	if ThreatSystem.get_threat("嬴渊", pname) != 100:
		_fail("[威胁] 威胁值未封顶 100：%d" % ThreatSystem.get_threat("嬴渊", pname))
	# highest_target
	ThreatSystem.raise("嬴战", pname, 90)
	var top := ThreatSystem.highest_target("嬴战")
	if top.get("name", "") != pname or int(top.get("value", 0)) != 100:
		_fail("[威胁] highest_target 异常：%s" % str(top))
	print("[CombatSmoke] 威胁规则端：杀凡人+%d 刑堂+10 杀族亲+%d 杀家老+%d 封顶100" % [yuan_threat, add2, add3])

# ---------- ④ 家老出手 ----------
func _check_elder_strike() -> void:
	var pname := _player_name()
	var player_node := _find_char(pname)
	var elder := _find_char("嬴战")
	if player_node == null or elder == null:
		_fail("[打击] 场景缺角色节点（玩家/%s）" % "嬴战")
		return
	# 家老贴近目标（攻击距离内）
	elder.global_position = player_node.global_position + Vector2(30, 0)
	CombatDirector.begin_strike(elder, pname)
	if not CombatDirector.is_striking("嬴战"):
		_fail("[打击] begin_strike 未生效")
		return
	var hp_before: int = CombatDirector.current_hp(pname)
	for _i in range(3):
		CombatDirector._process_strikes(1.3)
	var hp_after: int = CombatDirector.current_hp(pname)
	if hp_after >= hp_before:
		_fail("[打击] 家老蛊虫打击未造成伤害 hp=%d→%d" % [hp_before, hp_after])
	# 目标逃逸：拉开距离（>320）后应收手并记恨 +5（先清空以免此前封顶值干扰）
	ThreatSystem.reset("嬴战", pname)
	var threat_before: int = ThreatSystem.get_threat("嬴战", pname)
	player_node.global_position = elder.global_position + Vector2(500, 0)
	CombatDirector._process_strikes(0.5)
	if CombatDirector.is_striking("嬴战"):
		_fail("[打击] 目标逃逸后仍在出手")
	var threat_after: int = ThreatSystem.get_threat("嬴战", pname)
	if threat_after - threat_before != 5:
		_fail("[打击] 逃逸未记恨+5：%d→%d" % [threat_before, threat_after])
	print("[CombatSmoke] 家老出手：伤害 %d→%d，逃逸记恨+5" % [hp_before, hp_after])

# ---------- ⑤ 玩家攻击 ----------
func _check_player_attack() -> void:
	var pname := _player_name()
	var player_node := _find_char(pname)
	var elder := _find_char("嬴战")
	if player_node == null or elder == null:
		_fail("[攻击] 场景缺角色节点")
		return
	# 玩家站上方，目标在下方（facing 默认 down）
	player_node.global_position = elder.global_position + Vector2(0, -30)
	var hp_before: int = CombatDirector.current_hp("嬴战")
	CombatDirector.player_attack(player_node)
	var hp_after: int = CombatDirector.current_hp("嬴战")
	if hp_after >= hp_before:
		_fail("[攻击] 玩家 J 键攻击未命中（hp=%d→%d）" % [hp_before, hp_after])
	print("[CombatSmoke] 玩家攻击命中：嬴战 %d→%d" % [hp_before, hp_after])

# ---------- ⑥ 击杀结算 + 挂机池 ----------
func _check_death_pool() -> void:
	var pname := _player_name()
	var player_node := _find_char(pname)
	var killer := _find_char("嬴战")
	if player_node == null or killer == null:
		_fail("[死亡] 场景缺角色节点")
		return
	# 玩家 HP 压到 1 后击杀
	CombatDirector._hp[pname] = 1
	var yuanhai_before: int = int(EntityData.player_character["qualification"]["yuanhai"])
	CombatDirector._handle_death(player_node, killer)
	if not CombatDirector.is_dead(pname):
		_fail("[死亡] 玩家死亡未记录")
	if not CombatDirector.is_pooling():
		_fail("[死亡] 死亡后未自动入挂机池")
	var q: Dictionary = IdlePoolSystem.player_qualification()
	if int(q["yuanhai"]) != yuanhai_before - IdlePoolSystem.DEATH_LOSS:
		_fail("[死亡] 元海应 -%d：%d→%d" % [IdlePoolSystem.DEATH_LOSS, yuanhai_before, int(q["yuanhai"])])
	if int(q["lost"]) != IdlePoolSystem.DEATH_LOSS:
		_fail("[死亡] lost 记录错误：%d" % int(q["lost"]))
	# 挂机池静养恢复 +1
	var msg: String = IdlePoolSystem.pool_tick()
	var q2: Dictionary = IdlePoolSystem.player_qualification()
	if int(q2["yuanhai"]) != int(q["yuanhai"]) + 1 or int(q2["lost"]) != int(q["lost"]) - 1:
		_fail("[挂机池] 静养未恢复：%s" % msg)
	# 家老惩戒已了结：嬴战对玩家威胁清零
	if ThreatSystem.get_threat("嬴战", pname) != 0:
		_fail("[死亡] 惩戒后威胁未清零：%d" % ThreatSystem.get_threat("嬴战", pname))
	print("[CombatSmoke] 死亡结算：元海%d成→%d成（lost=%d），静养恢复%d成" % [
		yuanhai_before, int(q["yuanhai"]), int(q["lost"]), int(q2["yuanhai"])])

# ---------- ⑦ 威胁值存档往返 ----------
func _check_threat_save() -> void:
	var pname := _player_name()
	ThreatSystem.reset("嬴渊", pname)
	ThreatSystem.raise("嬴渊", pname, 7)
	var save: Dictionary = EntityData.to_save_data()
	var fixed_ser: Dictionary = save.get("fixed_characters", {})
	var threats_ser: Dictionary = fixed_ser.get("嬴渊", {}).get("threats", {})
	if int(threats_ser.get(pname, 0)) != 7:
		_fail("[存档] 威胁值未随档保存")
	EntityData.load_save_data(save)
	if ThreatSystem.get_threat("嬴渊", pname) != 7:
		_fail("[存档] 读档威胁值丢失")
	print("[CombatSmoke] 威胁值存档往返：保存/读档一致")

# ---------- 工具 ----------
func _fail(msg: String) -> void:
	_fails += 1
	push_error("[CombatSmoke] " + msg)

func _player_name() -> String:
	if EntityData.player_character.is_empty():
		return ""
	return String(EntityData.player_character.get("name", ""))

func _find_char(name: String) -> Node2D:
	for c in get_tree().get_nodes_in_group("character"):
		if c.name == name:
			return c
	return null
