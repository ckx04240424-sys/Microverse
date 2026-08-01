extends Node
## NpcSmoke.gd - 随机 NPC 生成与活跃行为冒烟（正式版）
## ① 每图生成 NPC_COUNT 个随机 NPC：性别/外观/work_place 匹配、无重名、均挂载 AIAgent
## ② 12 秒活跃行为定时器触发后，随机 NPC 按职业离开出生点去工作场所活动（移动/坐下）
## 运行：godot --headless res://script/test/NpcSmoke.tscn

var _failures := 0

func _ready() -> void:
	var packed = load("res://scene/maps/TianbaoCity.tscn")
	if packed == null:
		_fail("场景资源加载失败")
		return
	# 先造玩家身份（正常流程由出生引导创建）
	if EntityData.player_character.is_empty():
		EntityData.player_character = PlayerIdentity.create_identity("学堂", [])
		MapRegistry.player_character_name = EntityData.player_character.get("name", "")
	var city = packed.instantiate()
	get_tree().root.call_deferred("add_child", city)
	# 等 3 秒让场景与 NPC 生成就绪
	await get_tree().create_timer(3.0).timeout

	# ① 生成数量与数据完整性
	var npc_nodes: Array = get_tree().get_nodes_in_group("random_npc")
	var npcs: Array = EntityData.random_npcs.get("tianbao", [])
	_check(npc_nodes.size() == RandomNPCManager.NPC_COUNT,
		"场景随机 NPC 数量 = %d（实际 %d）" % [RandomNPCManager.NPC_COUNT, npc_nodes.size()])
	_check(npcs.size() == RandomNPCManager.NPC_COUNT,
		"实体随机 NPC 数量 = %d（实际 %d）" % [RandomNPCManager.NPC_COUNT, npcs.size()])
	var bad := 0
	var names := {}
	for npc in npcs:
		var n: String = String(npc.get("name", ""))
		if names.has(n):
			bad += 1
		names[n] = true
		var g: String = String(npc.get("gender", ""))
		if g == "女" and not String(npc.get("scene", "")).ends_with("/Lea.tscn"):
			bad += 1
		if String(npc.get("work_place", "")) == "":
			bad += 1
	_check(bad == 0, "NPC 实体字段完整（重名/性别外观/work_place 问题数 %d）" % bad)
	var no_ai := 0
	var start_pos := {}
	for node in npc_nodes:
		# AIAgent 是 CharacterController 的子节点（运行时 add_child，节点名非固定），经成员变量判断
		if node.ai_agent == null:
			no_ai += 1
		start_pos[String(node.name)] = node.global_position
	_check(no_ai == 0, "NPC 节点均挂载 AIAgent（活跃行为定时器）")

	# ② 活跃行为：等 12 秒定时器触发后，看 NPC 是否动起来（离开出生点 / 正在移动 / 已坐下）
	await get_tree().create_timer(12.0).timeout
	var moved := 0
	var moving := 0
	for node in npc_nodes:
		if not is_instance_valid(node):
			continue
		if node.navigation_path.size() > 0 or node.is_sitting:
			moving += 1
		var start: Vector2 = start_pos.get(String(node.name), Vector2.ZERO)
		if start.distance_to(node.global_position) > 12.0:
			moved += 1
	_check(moved + moving > 0,
		"活跃行为已触发（位置位移 %d 人 / 正在移动或坐下 %d 人）" % [moved, moving])

	if _failures > 0:
		print("[NpcSmoke] NPC FAIL：", _failures, " 项未通过")
		get_tree().quit(1)
		return
	print("[NpcSmoke] NPC PASS")
	get_tree().quit(0)

func _check(cond: bool, label: String) -> void:
	if cond:
		print("[NpcSmoke] OK  ", label)
	else:
		_failures += 1
		push_error("[NpcSmoke] FAIL  " + label)

func _fail(label: String) -> void:
	_failures += 1
	push_error("[NpcSmoke] FAIL  " + label)
	print("[NpcSmoke] NPC FAIL：", _failures, " 项未通过")
	get_tree().quit(1)
