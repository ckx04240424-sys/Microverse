extends Node
## DeathSmoke.gd - 死亡惩罚与重开冒烟测试
## 覆盖：① 城内战死不弹面板（维持挂机池复活轻惩罚）
##       ② 野外战死弹死亡面板（隐藏/停控/入 _down 哨兵，不进挂机池、不自动复活）
##       ③ 面板弹出后玩家再被攻击不重复弹层
##       ④ 回档存档：save_game("autosave") 写档 + 回档按钮可用
## 运行：godot --headless res://script/test/DeathSmoke.tscn

var _fail := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	EntityData.player_character = {
		"name": "嬴小试", "gender": "男", "branch": "二房铁脉", "aspiration": "学堂",
		"position": "嬴家子弟", "scene": "res://scene/characters/Tom.tscn",
		"cultivation": {"realm": 1, "stage": 0, "path": "金道"},
		"map": "tianbao", "pos": Vector2(0, 0), "facing": "down",
		"ai_state": {}, "tasks": [], "xp": 0, "qualification": {},
		"resources": {"元石": 200, "蛊虫": 3, "金砂": 5},
		"gu_beasts": {}, "recipes": {}, "alchemy_streak": 0,
		"spouse": "", "spouse_prospect": "",
		"equipment": {}, "kongqiao": {"zhenyuan": 0}, "inventory": {},
		"event_state": {}, "quest_state": {},
	}
	CombatDirector.reset_all()
	var dp = get_node_or_null("/root/DeathPanel")
	var gsm = get_node_or_null("/root/GameSaveManager")
	_check(dp != null, "DeathPanel Autoload 已注册")
	_check(gsm != null, "GameSaveManager Autoload 已注册")
	if dp == null or gsm == null:
		print("DEATHSMOKE FAIL (Autoload 缺失)")
		get_tree().quit(1)
		return

	# 玩家 + 击杀者节点（玩家名必须与实体一致，触发 _player_name() 分支）
	var player := _make_node("嬴小试")
	add_child(player)
	var killer := _make_node("铁背熊·三转")
	add_child(killer)

	# ── ① 城内战死（tianbao）：挂机池轻惩罚，不弹面板 ──
	MapRegistry.current_map_id = "tianbao"
	player.visible = true
	player.set_physics_process(true)
	CombatDirector._apply_hit(player, 99999, killer)
	_check(get_tree().root.get_node_or_null("DeathPanelLayer") == null, "城内战死不弹死亡面板")
	_check(CombatDirector.is_pooling(), "城内战死进挂机池（轻惩罚）")
	_check(CombatDirector._down.get(player.name, -1.0) == 10.0, "城内战死倒地 10 秒待复活")

	# 恢复现场，准备野外战死
	CombatDirector.reset_all()
	player.visible = true
	player.set_physics_process(true)

	# ── ④ 回档存档：先写 autosave，野外战死面板应可用回档 ──
	if gsm.get_save_files().has("autosave"):
		gsm.delete_save("autosave")
	_check(not gsm.get_save_files().has("autosave"), "预清理：无残留 autosave")
	_check(gsm.save_game("autosave"), "切图自动存档 autosave 写入成功")
	_check(gsm.get_save_files().has("autosave"), "存档列表含 autosave")
	_check(dp._has_rollback_save(), "检测到回档存档（_has_rollback_save）")

	# ── ② 野外战死（hunting_ground）：弹死亡面板 ──
	MapRegistry.current_map_id = "hunting_ground"
	CombatDirector._apply_hit(player, 99999, killer)
	await get_tree().process_frame  # DeathPanel 延迟挂树，等一帧
	_check(get_tree().root.get_node_or_null("DeathPanelLayer") != null, "野外战死弹出死亡面板")
	_check(not player.visible, "野外战死玩家隐藏")
	_check(not player.is_physics_processing(), "野外战死玩家停控")
	_check(not CombatDirector.is_pooling(), "野外战死不进挂机池")
	_check(CombatDirector._down.has(player.name), "野外战死入 _down 哨兵")
	_check(float(CombatDirector._down[player.name]) > 100000.0, "哨兵秒数极大（面板处置前不自动复活）")
	var panel := get_tree().root.get_node_or_null("DeathPanelLayer/DeathPanel")
	_check(panel != null, "死亡面板节点存在")
	var rollback_btn := panel.get_node_or_null("RollbackButton") if panel else null
	_check(rollback_btn != null and not rollback_btn.disabled, "有存档时回档按钮可用")

	# ── ③ 面板弹出后再次被攻击：不重复弹层 ──
	var before: int = _death_layers()
	CombatDirector._apply_hit(player, 10, killer)
	_check(_death_layers() == before, "死亡后重复攻击不重复弹层（_down 哨兵挡住）")

	# 清理：关面板、删测试存档
	dp._close_panel()
	await get_tree().process_frame
	_check(get_tree().root.get_node_or_null("DeathPanelLayer") == null, "关闭死亡面板")
	if gsm.get_save_files().has("autosave"):
		gsm.delete_save("autosave")
	CombatDirector.reset_all()
	player.queue_free()
	killer.queue_free()

	print("DEATHSMOKE %s (%dms)" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fail == 0 else 1)

# 构造角色节点（复用 Tom 角色场景，根脚本即 CharacterController）
func _make_node(nm: String) -> Node2D:
	var packed = load("res://scene/characters/Tom.tscn")
	var inst = packed.instantiate()
	inst.name = nm
	inst.add_to_group("character")
	inst.global_position = Vector2(0, 0)
	return inst

func _death_layers() -> int:
	var count := 0
	for c in get_tree().root.get_children():
		if c.name == "DeathPanelLayer":
			count += 1
	return count

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
