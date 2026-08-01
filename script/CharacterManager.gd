extends Node

var current_character: CharacterBody2D = null
var dialog_manager: Node
const DIALOG_DISTANCE = 100.0  # 触发对话的距离阈值

func _ready():
	dialog_manager = get_node("/root/DialogManager")  # 获取对话管理器引用
	# 获取所有可控制的角色
	for character in get_tree().get_nodes_in_group("controllable_characters"):
		character.set_selected(false)

func _unhandled_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# 将屏幕坐标转换为全局坐标
		var camera = get_viewport().get_camera_2d()
		var click_position = event.position
		if camera:
			click_position = get_viewport().get_canvas_transform().affine_inverse() * click_position
			
		var clicked_character = get_clicked_character(click_position)
		var clicked_chair = get_clicked_chair(click_position)
		
		if clicked_character:
			# 个人视角：只能操控自己的家族子弟，其他人是独立人物
			if _is_player_character(clicked_character):
				select_character(clicked_character)
			else:
				print("[CharacterManager] %s 是独立人物，不可操控" % clicked_character.name)
		elif clicked_chair and current_character:
			# 点击了椅子，让当前角色移动到椅子并自动坐下
			if current_character.has_method("move_to_chair"):
				if current_character.move_to_chair(clicked_chair):
					print("[CharacterManager] %s 开始移动到椅子 %s" % [current_character.name, clicked_chair.name])
				else:
					print("[CharacterManager] %s 无法移动到椅子 %s（可能已被占用）" % [current_character.name, clicked_chair.name])
			else:
				# 兼容旧版本，直接移动到椅子位置
				current_character.move_to(clicked_chair.global_position)
		elif current_character:
			current_character.move_to(click_position)

func get_clicked_character(click_position):
	var space = get_tree().root.get_world_2d().direct_space_state
	var query = PhysicsPointQueryParameters2D.new()
	query.position = click_position
	query.collision_mask = 1  # 设置适当的碰撞层
	query.collide_with_areas = false
	query.collide_with_bodies = true
	
	var result = space.intersect_point(query)
	for collision in result:
		var collider = collision.collider
		if collider.is_in_group("controllable_characters"):
			return collider
	return null

# 获取点击位置的椅子
func get_clicked_chair(click_position):
	# 获取场景中所有椅子
	var chairs = get_tree().get_nodes_in_group("chairs")
	for chair in chairs:
		if chair.has_method("is_clicked_on") and chair.is_clicked_on(click_position):
			return chair
	return null

# 获取指定角色附近的其他角色
func get_nearby_character(character: CharacterBody2D) -> CharacterBody2D:
	for other in get_tree().get_nodes_in_group("controllable_characters"):
		if other != character:
			var distance = character.global_position.distance_to(other.global_position)
			if distance <= DIALOG_DISTANCE:
				return other
	return null

func select_character(character: CharacterBody2D):
	# 个人视角：只允许操控玩家自己的家族子弟，其他角色不可切换控制
	if character != null and not _is_player_character(character):
		print("[CharacterManager] 拒绝操控独立人物：", character.name)
		return

	# 如果点击的是当前选中的角色，则取消选择并回到全局视图
	if character == current_character:
		current_character.set_selected(false)
		current_character = null
		
		# 相机回到全局视图
		var camera = get_viewport().get_camera_2d()
		if camera and camera.has_method("follow_character"):
			camera.follow_character(null)
		return
	
	# 选择新角色
	if current_character:
		current_character.set_selected(false)
	
	current_character = character
	current_character.set_selected(true)
	
	# 相机跟随新选中的角色
	var camera = get_viewport().get_camera_2d()
	if camera and camera.has_method("follow_character"):
		camera.follow_character(character)

# 判断角色是否为玩家自己的家族子弟（个人视角：仅此人可被操控）
func _is_player_character(character: Node) -> bool:
	if character == null:
		return false
	var pc_name: String = ""
	if not EntityData.player_character.is_empty():
		pc_name = String(EntityData.player_character.get("name", ""))
	if pc_name == "":
		pc_name = MapRegistry.player_character_name
	if pc_name == "":
		return false
	return character.name == pc_name
