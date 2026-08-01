extends Node
## CitySmoke.gd - 天宝城加载冒烟（正式版，含资质系统）
## 手动把 TianbaoCity 挂到 root（避免 change_scene 销毁自身导致协程死亡），
## 等待场景就绪后给玩家补资质、打坐一次，验证资质倍率链路，然后退出。
## 运行：godot --headless res://script/test/CitySmoke.tscn

func _ready() -> void:
	var packed = load("res://scene/maps/TianbaoCity.tscn")
	if packed == null:
		push_error("[CitySmoke] 场景资源加载失败")
		get_tree().quit(1)
		return
	# 先造玩家身份（正常流程由登录+出生引导创建）
	if EntityData.player_character.is_empty():
		EntityData.player_character = PlayerIdentity.create_identity("学堂", [])
		MapRegistry.player_character_name = EntityData.player_character.get("name", "")
	var city = packed.instantiate()
	get_tree().root.call_deferred("add_child", city)
	# 等 3 秒让场景与玩家就绪
	await get_tree().create_timer(3.0).timeout
	var cm = get_node_or_null("/root/CharacterManager")
	if cm and cm.current_character:
		EntityData.player_character["qualification"] = QualificationSystem.generate()
		print("[CitySmoke] 资质：", QualificationSystem.text(EntityData.player_character["qualification"]))
		var r: Dictionary = PlayerCultivation.cultivate()
		print("[CitySmoke] 打坐结果：", r.get("msg", ""))

		# 取消上帝模式验证：尝试接管一个非玩家的固定角色，必须被拒绝
		var player_node = cm.current_character
		var other: Node = null
		for c in get_tree().get_nodes_in_group("character"):
			if c != player_node:
				other = c
				break
		if other:
			cm.select_character(other)
			if cm.current_character == player_node:
				print("[CitySmoke] 拒绝操控独立人物 %s：OK" % other.name)
			else:
				push_error("[CitySmoke] 失败：可操控独立人物 %s" % other.name)
				get_tree().quit(1)
				return
		# 点击已选中的自己 = 取消选择；再次点击 = 重新选中玩家自身
		cm.select_character(player_node)
		if cm.current_character != null:
			push_error("[CitySmoke] 失败：取消选中未生效")
			get_tree().quit(1)
			return
		cm.select_character(player_node)
		if cm.current_character == player_node:
			print("[CitySmoke] 重新选中玩家自身：OK")
		else:
			push_error("[CitySmoke] 失败：无法重新选中玩家自身")
			get_tree().quit(1)
			return
	else:
		push_error("[CitySmoke] 玩家角色未就绪")
		get_tree().quit(1)
		return
	print("[CitySmoke] CITY PASS")
	get_tree().quit(0)
