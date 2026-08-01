extends Node
## CombatDirector.gd - 战斗运行时（Autoload）
## 实时战斗总控：血量维护、玩家攻击（J 键）、家老打击（威胁值触发）、
## 死亡与复活（玩家→挂机池掉资质；NPC/家老→医庐疗伤）、击杀事件（威胁值规则端）。
## 血量运行时持有（不入档；读档/回城 reset_all 后回满）。

const ATTACK_RANGE := 56.0        # 玩家攻击距离
const ATTACK_ANGLE_DOT := 0.25    # 朝向判定（点积）
const STRIKE_ATTACK_CD := 1.1     # 家老出手间隔（秒）
const ESCAPE_RADIUS := 320.0      # 逃离判定（超过即家老收手）
const RETREAT_HP_RATIO := 0.3     # 家老血量低于此比例收手
const RESPAWN_SECONDS := 10.0     # 倒地疗伤/复活时间（秒）
const POOL_TICK := 6.0            # 挂机池恢复间隔（秒）
const STRIKE_COOLDOWN := 30.0     # 家老两次出手最小间隔（秒）
const RESPAWN_POS := Vector2(1568, 544)  # 医庐（NPC/家老疗伤处）
# 城内安全地图（在此战死走挂机池轻惩罚）；其余地图一律视为野外（战死弹死亡面板：回档/重开）
const CITY_MAPS := ["tianbao", "west_market", "ancestral_hall", "patriarch_manor", "library", "dungeon"]
# 野外战死倒地哨兵秒数（极大值：面板未处置前不自动复活；回档/重开时 reset_all 清除）
const WILD_DEATH_SENTINEL := 1.0e9

var _hp := {}          # 角色名 -> 当前 HP
var _down := {}        # 角色名 -> 倒地剩余秒（>0 = 死亡待复活）
var _strikes := {}     # 家老名 -> {"target": 目标名, "cd": 出手计时}
var _chase_timer := {} # 家老名 -> 追击重寻路计时
var _strike_cd := {}   # 家老名 -> 出手冷却剩余秒
var _pooling := false  # 玩家是否在挂机池静养
var _pool_timer := 0.0

# 场景重载/回城时重置（血量回满、清除倒地/战斗状态）
func reset_all() -> void:
	_hp.clear()
	_down.clear()
	_strikes.clear()
	_chase_timer.clear()
	_strike_cd.clear()
	_pooling = false
	_pool_timer = 0.0

# ==================== 血量 ====================
func max_hp_of(character_name: String) -> int:
	return CombatSystem.max_hp(character_name)

func current_hp(character_name: String) -> int:
	return int(_hp.get(character_name, CombatSystem.max_hp(character_name)))

func is_dead(character_name: String) -> bool:
	return _down.has(character_name)

# ==================== 玩家攻击（J 键） ====================
func player_attack(player_node: Node2D) -> void:
	if NetworkManager.is_network_game:
		return
	if _down.has(player_node.name):
		return
	var am := get_node_or_null("/root/AudioManager")
	if am:
		am.play_sfx("swing")
	var dir := facing_vector(player_node)
	var best: Node2D = null
	var best_dot := ATTACK_ANGLE_DOT
	for c in player_node.get_tree().get_nodes_in_group("character"):
		if c == player_node or _down.has(c.name):
			continue
		var to: Vector2 = c.global_position - player_node.global_position
		var dist: float = to.length()
		if dist > ATTACK_RANGE or dist < 1.0:
			continue
		var d: float = to.normalized().dot(dir)
		if d >= best_dot:
			best_dot = d
			best = c
	if best == null:
		CultivationFX.floating_text(player_node, "挥空了", Color(0.7, 0.7, 0.7))
		return
	var dmg: int = CombatSystem.damage(InventorySystem.player_battle_power(), CombatSystem.defense_of(best.name))
	_apply_hit(best, dmg, player_node)

func facing_vector(node: Node2D) -> Vector2:
	var cc := node.get_node_or_null("CharacterController")
	var f: String = cc.facing_direction if cc else "down"
	match f:
		"up": return Vector2.UP
		"down": return Vector2.DOWN
		"left": return Vector2.LEFT
		"right": return Vector2.RIGHT
	return Vector2.DOWN

# ==================== 野兽撕咬 ====================
# 野兽近身攻击玩家（BeastController 调用）：伤害按野兽战力 vs 玩家防御结算
func beast_attack_player(beast: Node2D, player: Node2D) -> void:
	if _down.has(player.name):
		return
	var dmg: int = CombatSystem.damage(CombatSystem.battle_power_of(beast.name), CombatSystem.defense_of(player.name))
	_apply_hit(player, dmg, beast)

# ==================== 家老打击 ====================
# AIAgent 决策"3. 出手惩戒"时调用；威胁值由 ThreatSystem 维护（AI 私有数据库）
func begin_strike(aggressor: Node2D, target_name: String) -> void:
	var aname: String = aggressor.name
	if _strikes.has(aname):
		return
	if float(_strike_cd.get(aname, 0.0)) > 0.0:
		return
	_strikes[aname] = {"target": target_name, "cd": 1.2}
	_chase_timer[aname] = 0.0
	_strike_cd[aname] = 0.0
	CultivationFX.floating_text(aggressor, "%s：贼子，今日饶你不得！" % aname, Color(1, 0.5, 0.35))

func is_striking(character_name: String) -> bool:
	return _strikes.has(character_name)

func _process_strikes(delta: float) -> void:
	if _strikes.is_empty():
		return
	for aname in _strikes.keys():
		var a := _find_node(aname)
		var d: Dictionary = _strikes[aname]
		var tname: String = String(d.get("target", ""))
		var t := _find_node(tname)
		if a == null or t == null or _down.has(aname) or _down.has(tname):
			_end_strike(aname, "interrupted")
			continue
		var dist: float = a.global_position.distance_to(t.global_position)
		if dist > ESCAPE_RADIUS:
			_end_strike(aname, "escape")
			continue
		if current_hp(aname) <= float(CombatSystem.max_hp(aname)) * RETREAT_HP_RATIO:
			_end_strike(aname, "retreat")
			continue
		if dist > ATTACK_RANGE:
			_chase_timer[aname] = float(_chase_timer.get(aname, 0.0)) - delta
			if _chase_timer[aname] <= 0.0:
				_chase_timer[aname] = 0.3
				if a.has_method("move_to"):
					a.move_to(t.global_position)
		else:
			d["cd"] = float(d.get("cd", 1.2)) - delta
			if d["cd"] <= 0.0:
				d["cd"] = STRIKE_ATTACK_CD
				var dmg: int = CombatSystem.damage(CombatSystem.battle_power_of(aname), CombatSystem.defense_of(tname))
				_apply_hit(t, dmg, a)

func _end_strike(aname: String, reason: String) -> void:
	var d: Dictionary = _strikes.get(aname, {})
	_strikes.erase(aname)
	_chase_timer.erase(aname)
	_strike_cd[aname] = STRIKE_COOLDOWN
	var tname: String = String(d.get("target", ""))
	if tname == "":
		return
	var a := _find_node(aname)
	match reason:
		"escape":
			ThreatSystem.raise(aname, tname, 5)  # 让其跑了，更记恨
			if a:
				CultivationFX.floating_text(a, "哼，逃得了一时，逃不了一世", Color(1, 0.6, 0.4))
		"retreat":
			ThreatSystem.raise(aname, tname, 3)
			if a:
				CultivationFX.floating_text(a, "今日且饶你一命", Color(1, 0.6, 0.4))
		"kill":
			ThreatSystem.reset(aname, tname)  # 已惩戒，了结
		_:
			pass

# ==================== 挂机池 ====================
func is_pooling() -> bool:
	return _pooling

func enter_pool() -> void:
	if _pooling:
		return
	_pooling = true
	_pool_timer = 0.0
	_sit_player(true)

func exit_pool() -> void:
	if not _pooling:
		return
	_pooling = false
	_pool_timer = 0.0
	_sit_player(false)

func _sit_player(sit: bool) -> void:
	var node := _find_node(_player_name())
	if node == null:
		return
	var cc := node.get_node_or_null("CharacterController")
	if cc and cc.has_method("toggle_sit"):
		if (sit and not cc.is_sitting) or (not sit and cc.is_sitting):
			cc.toggle_sit()

func _process_pool(delta: float) -> void:
	if not _pooling:
		return
	_pool_timer += delta
	if _pool_timer < POOL_TICK:
		return
	_pool_timer = 0.0
	var pn := _player_name()
	if pn == "":
		return
	_hp[pn] = CombatSystem.max_hp(pn)  # 静养回满血
	var msg: String = IdlePoolSystem.pool_tick()
	var node := _find_node(pn)
	if msg != "" and node:
		CultivationFX.floating_text(node, msg, Color(1, 0.9, 0.6))

# ==================== 伤害结算 ====================
func _apply_hit(victim: Node2D, dmg: int, attacker: Node2D) -> void:
	if _down.has(victim.name):
		return
	var am := get_node_or_null("/root/AudioManager")
	if am:
		am.play_sfx("hit")
	var cur: int = current_hp(victim.name)
	var nh: int = maxi(0, cur - dmg)
	_hp[victim.name] = nh
	CultivationFX.floating_text(victim, "-%d" % dmg, Color(1.0, 0.45, 0.35))
	CultivationFX.spar_fx(attacker, victim, _path_of(attacker), _path_of(victim))
	if nh <= 0:
		_handle_death(victim, attacker)
	elif attacker.name == _player_name() and victim.name != _player_name() and not victim.is_in_group("beast"):
		# 玩家伤人：所有家老威胁值 +1（规则端；杀人由死亡事件单独加码；野兽不算伤人）
		ThreatSystem.notify("hurt", attacker.name, victim.name)

func _handle_death(victim: Node2D, killer: Node2D) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am:
		am.play_sfx("kill")
	# 野兽：不入挂机池/医庐复活，直接移除节点，由 BeastManager 计剿灭数
	if victim.is_in_group("beast"):
		var bm := get_node_or_null("/root/BeastManager")
		if bm:
			bm.on_beast_killed(victim, killer)
		return
	var vn: String = victim.name
	var kn: String = killer.name
	# 玩家野外战死：隐藏并停控，弹死亡面板（回档/重开），不自动复活
	if vn == _player_name() and _is_wild_map():
		_down[vn] = WILD_DEATH_SENTINEL
		victim.visible = false
		victim.set_physics_process(false)
		CultivationFX.floating_text(killer, "毙命！", Color(1, 0.4, 0.3))
		var dp := get_node_or_null("/root/DeathPanel")
		if dp:
			dp.open_death_panel(kn, true)
		return
	_down[vn] = RESPAWN_SECONDS
	victim.visible = false
	var cc := victim.get_node_or_null("CharacterController")
	if cc:
		cc.set_physics_process(false)
	CultivationFX.floating_text(killer, "毙命！", Color(1, 0.4, 0.3))
	if vn == _player_name():
		# 玩家身死：挂机池复活，掉落资质（先天的补不回，死亡的掉可静养恢复）
		var r: Dictionary = IdlePoolSystem.on_player_death()
		_pooling = true
		if r.get("ok", false):
			CultivationFX.floating_text(killer, r.get("msg", ""), Color(1, 0.85, 0.4))
		# 家老惩戒已了结；杀玩家者若是家老，威胁清零
		if EntityData.fixed_characters.has(kn):
			ThreatSystem.reset(kn, vn)
	else:
		# 有人被杀：按死者身份触发规则端威胁（杀凡人 +1~2，杀家老天理难容）
		if kn == _player_name():
			ThreatSystem.notify("kill", kn, vn)

# ==================== 复活 ====================
func _process_respawns(delta: float) -> void:
	if _down.is_empty():
		return
	for vn in _down.keys():
		_down[vn] = float(_down[vn]) - delta
		if _down[vn] <= 0.0:
			_respawn(vn)

func _respawn(vn: String) -> void:
	_down.erase(vn)
	var node := _find_node(vn)
	var is_player: bool = vn == _player_name()
	if is_player:
		# 玩家残血复活在堂口，自动入挂机池静养（回血 + 恢复掉落资质）
		_hp[vn] = maxi(1, int(float(CombatSystem.max_hp(vn)) * 0.3))
		_pooling = true
		_pool_timer = 0.0
	else:
		_hp[vn] = CombatSystem.max_hp(vn)
	if node:
		node.visible = true
		var cc := node.get_node_or_null("CharacterController")
		if cc:
			cc.set_physics_process(true)
			if cc.is_sitting:
				cc.toggle_sit()
		if is_player:
			var asp: String = String(EntityData.player_character.get("aspiration", "学堂"))
			node.global_position = PlayerIdentity.SPAWN_BY_ASPIRATION.get(asp, Vector2(576, 352))
			CultivationFX.floating_text(node, "魂魄归体，残血入挂机池静养", Color(1, 0.85, 0.4))
		else:
			node.global_position = RESPAWN_POS
			CultivationFX.floating_text(node, "重伤难支，回医庐疗伤", Color(0.85, 0.85, 0.85))

# ==================== 每帧 ====================
func _process(delta: float) -> void:
	if NetworkManager.is_network_game:
		return  # 联机第一版不开放战斗
	# 出手冷却计时
	if not _strike_cd.is_empty():
		for aname in _strike_cd.keys():
			_strike_cd[aname] = float(_strike_cd[aname]) - delta
			if _strike_cd[aname] <= 0.0:
				_strike_cd.erase(aname)
	_process_pool(delta)
	_process_strikes(delta)
	_process_respawns(delta)

# ==================== 工具 ====================
func _player_name() -> String:
	if EntityData.player_character.is_empty():
		return ""
	return String(EntityData.player_character.get("name", ""))

# 当前是否野外地图（城内安全地图之外一律野外：战死弹死亡面板）
func _is_wild_map() -> bool:
	var mid: String = MapRegistry.current_map_id
	return not CITY_MAPS.has(mid)

func _find_node(character_name: String) -> Node2D:
	for c in get_tree().get_nodes_in_group("character"):
		if c.name == character_name:
			return c
	return null

func _path_of(node: Node2D) -> String:
	var nm: String = node.name
	if EntityData.fixed_characters.has(nm):
		return String(EntityData.fixed_characters[nm].get("cultivation", {}).get("path", "金道"))
	for map_id in EntityData.random_npcs:
		for npc in EntityData.random_npcs[map_id]:
			if npc.get("name", "") == nm:
				return String(npc.get("cultivation", {}).get("path", "金道"))
	return String(EntityData.player_character.get("cultivation", {}).get("path", "金道"))
