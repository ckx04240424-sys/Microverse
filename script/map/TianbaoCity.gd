extends Node2D
## TianbaoCity.gd - 游戏主场景（多地图通用地图场景）
## 启动流程：铺图 → 生成房间区域 → 生成角色（固定 AI + 随机 NPC）→ 出口交互
## 修炼系统：HUD「修炼」按钮 / V 键面板 / G 键切磋

var exit_label: Label = null
var cultivation_ui: CultivationUI = null
var gu_market_ui: Control = null
var gu_alchemy_ui: Control = null
var backpack_ui: Control = null
var idle_pool_ui: Control = null
var redeem_code_ui: Control = null
# 场所功能 HUD：所在房间标题 / 功能按钮 / 执行反馈
var _place_panel: Control = null
var _place_title: Label = null
var _place_buttons: VBoxContainer = null
var _place_msg: Label = null
var _place_msg_timer := 0.0
var _room_check_timer := 0.0
var _last_room_name := ""
var _spar_cooldown := 0.0
# 事件通报横幅（兽潮/随机事件，屏幕上方滚播）
var _banner_label: Label = null
var _banner_queue: Array = []
var _banner_timer := 0.0
var _banner_kind := ""
# 主线目标标签（顶部横幅下方，显示当前主线任务）
var _quest_label: Label = null
# 隐藏传承：提示标签 / CG 展示层 / 打字机状态
var _legacy_hint: Label = null
var _legacy_layer: Control = null
var _legacy_typing_done := true
var _legacy_body: Label = null
var _legacy_full_text := ""
var _legacy_tween: Tween = null

func _ready():
	# 战斗运行时：回城重置血量/倒地/打击状态
	CombatDirector.reset_all()

	# 铺图（按 MapRegistry.current_map_id）
	MapBuilder.build_map(self, MapRegistry.current_map_id)

	# 房间区域（供 RoomManager / AI 感知）
	_build_room_areas()

	# 相机初始位置（地图中心）
	_setup_camera()

	# 生成角色（固定 AI + 随机 NPC）并恢复跨地图状态
	_spawn_characters()

	# 出口提示标签
	exit_label = get_node_or_null("CanvasLayer/ExitHint")
	if exit_label == null:
		exit_label = _create_exit_label()

	# 修炼系统（HUD 按钮 + 面板）
	_setup_cultivation_system()

	# 蛊市（HUD 按钮 + 行情交易面板）
	_setup_gu_market_ui()

	# 炼蛊（HUD 按钮 + 工堂炼蛊面板）
	_setup_gu_alchemy_ui()

	# 背包（HUD 按钮 + 三背包面板：装备/空窍/物品）
	_setup_backpack_ui()

	# 挂机池（HUD 按钮 + 宗祠灵石池面板：死亡复活掉资质/静养恢复）
	_setup_idle_pool_ui()

	# 兑换码（HUD 按钮 + 兑换码面板：凭专属码领取活动赏赐，活动未开启）
	_setup_redeem_code_ui()

	# 场所功能（HUD 面板：检测所在房间 → 显示该处功能按钮）
	_setup_place_feature_ui()

	# 事件通报横幅（兽潮/随机事件）
	_setup_event_banner()

	# 主线目标标签（新手引导：拜学堂→领差役→逛蛊市→求传承蛊→剿兽潮）
	_setup_quest_ui()

	print("[TianbaoCity] 地图加载完成: ", MapRegistry.current_map_id)

# 运行时生成房间区域（RoomArea），RoomManager 会自动扫描 group "room_area"
# 房间定义按当前地图取（天宝城 / 北原官道 / 矿脉 / 梯田各自一套）
func _build_room_areas():
	var room_parent = Node2D.new()
	room_parent.name = "RoomArea"
	add_child(room_parent)
	for room_key in MapRegistry.get_room_defs(MapRegistry.current_map_id):
		var def: Dictionary = MapRegistry.get_room_defs(MapRegistry.current_map_id)[room_key]
		var rect_px: Rect2 = MapRegistry.room_pixel_rect(def["rect"])
		var area = Area2D.new()
		area.name = room_key + "Area"
		area.position = rect_px.position + rect_px.size / 2
		area.add_to_group("room_area")
		area.set_script(load("res://script/RoomArea.gd"))
		area.room_name = def["name"]
		area.room_desc = def["desc"]
		var shape = CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var rect_shape = RectangleShape2D.new()
		rect_shape.extents = rect_px.size / 2
		shape.shape = rect_shape
		area.add_child(shape)
		room_parent.add_child(area)

# 相机定位到当前地图中心（按地图实际宽高）
func _setup_camera():
	var camera = get_node_or_null("MainCamera")
	if camera == null:
		return
	var data = MapRegistry.get_map_data(MapRegistry.current_map_id)
	var center = Vector2(
		int(data.get("width", 36)) * MapRegistry.TILE_SIZE / 2,
		int(data.get("height", 19)) * MapRegistry.TILE_SIZE / 2
	)
	camera.position = center
	camera.original_position = center
	camera.manual_position = center

# 生成固定角色与随机 NPC，并恢复跨地图状态
func _spawn_characters():
	if NetworkManager.is_network_game and NetworkManager.is_client():
		# 联机客户端：世界由房主广播，本地只生成自己的玩家
		EntityData.sync_to_scene(self)
	else:
		# 单机/房主：正常生成全部角色（固定 AI + 随机 NPC）
		RandomNPCManager.spawn_random_npcs(self)

	# 联机：初始化远端容器并完成注册（客户端注册自己，房主准备广播）
	NetworkManager.on_scene_ready()

	# 恢复/默认选中玩家角色（家族子弟）：
	# 跨地图切换后按 MapRegistry.player_character_name 恢复；
	# 首次出生（新档）按 EntityData 中的玩家实体自动选中并记入注册表
	var cm = get_node_or_null("/root/CharacterManager")
	var player_name: String = MapRegistry.player_character_name
	if player_name == "" and not EntityData.player_character.is_empty():
		var pc_name: String = EntityData.player_character.get("name", "")
		if EntityData.player_character.get("map", "") == MapRegistry.current_map_id:
			player_name = pc_name
	if player_name != "" and cm:
		for c in get_tree().get_nodes_in_group("character"):
			if c.name == player_name:
				cm.select_character(c)
				MapRegistry.player_character_name = player_name
				break

	# 处理跨地图传送点
	if MapRegistry.pending_spawn != Vector2.INF:
		if cm and cm.current_character:
			cm.current_character.global_position = MapRegistry.pending_spawn
			_update_entity_pos(cm.current_character.name, MapRegistry.pending_spawn)
		MapRegistry.pending_spawn = Vector2.INF

# 把角色位置写回实体（固定角色 / 随机 NPC / 玩家角色）
func _update_entity_pos(character_name: String, pos: Vector2):
	if EntityData.fixed_characters.has(character_name):
		EntityData.fixed_characters[character_name]["pos"] = pos
		return
	for npc in EntityData.random_npcs.get(MapRegistry.current_map_id, []):
		if npc.get("name", "") == character_name:
			npc["pos"] = pos
			return
	if not EntityData.player_character.is_empty() and EntityData.player_character.get("name", "") == character_name:
		EntityData.player_character["pos"] = pos
		EntityData.player_character["map"] = MapRegistry.current_map_id

# 每帧检测出口交互
func _process(_delta):
	_check_exit_interaction()
	_check_legacy_interaction()
	_process_sparring(_delta)
	_process_cultivation_panel()
	_update_place_panel(_delta)
	_process_event_banners(_delta)
	_update_quest_label()
	# CG 展示层按键推进（E/空格/回车）
	if _legacy_layer != null and _legacy_layer.visible:
		if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept"):
			_legacy_advance()

# ==================== 事件通报横幅 ====================
# 顶部横幅：从 EventSystem 取待播通报，逐条展示（标题 + 正文，按事件类型配色）
func _setup_event_banner():
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		return
	_banner_label = Label.new()
	_banner_label.name = "EventBanner"
	_banner_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_label.position = Vector2(-640, 48)
	_banner_label.size = Vector2(1280, 96)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_label.add_theme_font_size_override("font_size", 24)
	_banner_label.modulate.a = 0.0
	canvas.add_child(_banner_label)
	_banner_queue = []
	_banner_timer = 0.0

func _process_event_banners(delta: float) -> void:
	if _banner_label == null:
		return
	# 取待播通报
	if _banner_queue.is_empty():
		var events = get_node_or_null("/root/EventSystem")
		if events and events.has_method("take_banners"):
			_banner_queue = events.take_banners()
	if not _banner_queue.is_empty():
		_banner_timer += delta
		if _banner_timer >= 4.0:
			_banner_queue.pop_front()
			_banner_timer = 0.0
			_banner_label.modulate.a = 0.0
		else:
			var item: Dictionary = _banner_queue[0]
			_banner_label.text = "【%s】\n%s" % [item.get("title", ""), item.get("body", "")]
			_banner_label.add_theme_color_override("font_color", _banner_color(String(item.get("kind", "warn"))))
			_banner_label.modulate.a = _banner_alpha(_banner_timer)
	else:
		_banner_label.modulate.a = 0.0

func _banner_alpha(t: float) -> float:
	if t < 0.4:
		return t / 0.4
	if t > 3.2:
		return maxf(0.0, (4.0 - t) / 0.8)
	return 1.0

func _banner_color(kind: String) -> Color:
	match kind:
		"danger": return Color(1.0, 0.35, 0.28)
		"good": return Color(0.45, 0.95, 0.5)
		"bad": return Color(1.0, 0.6, 0.3)
		_: return Color(1.0, 0.9, 0.55)

# ==================== 主线目标标签（新手引导） ====================
func _setup_quest_ui():
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		return
	_quest_label = Label.new()
	_quest_label.name = "QuestLabel"
	_quest_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_quest_label.position = Vector2(-640, 156)
	_quest_label.size = Vector2(1280, 44)
	_quest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quest_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_quest_label.add_theme_font_size_override("font_size", 20)
	_quest_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.6))
	_quest_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_quest_label.add_theme_constant_override("outline_size", 3)
	canvas.add_child(_quest_label)

# 每帧刷新主线文本（数据源 QuestSystem）
func _update_quest_label() -> void:
	if _quest_label == null:
		return
	var qs = get_node_or_null("/root/QuestSystem")
	if qs == null:
		return
	var q: Dictionary = qs.current_quest()
	if q.is_empty():
		_quest_label.text = "【主线】家族试炼已通，可挑战兽潮后续（自由游历）"
		return
	_quest_label.text = "【主线·%s】%s" % [q.get("title", ""), q.get("desc", "")]

# ==================== 修炼系统 ====================

# 初始化修炼系统：HUD 修炼按钮 + 修炼面板 + 挂载玩家
func _setup_cultivation_system():
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "CanvasLayer"
		add_child(canvas)

	# 修炼面板
	var ui = CultivationUI.new()
	ui.name = "CultivationUI"
	canvas.add_child(ui)
	cultivation_ui = ui

	# HUD 修炼按钮（右下角）
	var btn = Button.new()
	btn.name = "CultivateButton"
	btn.text = "修 炼"
	btn.custom_minimum_size = Vector2(110, 44)
	btn.add_theme_font_size_override("font_size", 20)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.14, 0.11, 0.08, 0.9)
	normal.set_corner_radius_all(8)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.75, 0.6, 0.2, 1)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.24, 0.18, 0.1, 0.95)
	hover.border_color = Color(1, 0.85, 0.4, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal.duplicate())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.position = Vector2(-140, -70)
	btn.pressed.connect(func():
		cultivation_ui.setup(_find_player_node())
		cultivation_ui.toggle()
	)
	canvas.add_child(btn)

	# 初次挂载玩家节点（供特效定位）
	cultivation_ui.setup(_find_player_node())

# 初始化蛊市：HUD「蛊市」按钮 + 行情交易面板
func _setup_gu_market_ui():
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "CanvasLayer"
		add_child(canvas)

	# 行情交易面板
	var ui = load("res://script/ui/GuMarketUI.gd").new()
	ui.name = "GuMarketUI"
	canvas.add_child(ui)
	ui.visible = false
	gu_market_ui = ui

	# HUD 蛊市按钮（右下角，修炼按钮上方）
	var btn = Button.new()
	btn.name = "GuMarketButton"
	btn.text = "蛊 市"
	btn.custom_minimum_size = Vector2(110, 44)
	btn.add_theme_font_size_override("font_size", 20)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.1, 0.13, 0.1, 0.9)
	normal.set_corner_radius_all(8)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.45, 0.7, 0.35, 1)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.18, 0.24, 0.16, 0.95)
	hover.border_color = Color(0.65, 0.9, 0.5, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal.duplicate())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.position = Vector2(-140, -125)
	btn.pressed.connect(func():
		ui.visible = not ui.visible
		# 主线：逛蛊市（打开蛊市面板即达成）
		var qs = get_node_or_null("/root/QuestSystem")
		if qs and qs.has_method("notify"):
			qs.notify("market_opened")
	)
	canvas.add_child(btn)

# 初始化炼蛊：HUD「炼蛊」按钮 + 工堂炼蛊面板
func _setup_gu_alchemy_ui():
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "CanvasLayer"
		add_child(canvas)

	# 炼蛊面板
	var ui = load("res://script/ui/GuAlchemyUI.gd").new()
	ui.name = "GuAlchemyUI"
	canvas.add_child(ui)
	ui.visible = false
	gu_alchemy_ui = ui

	# HUD 炼蛊按钮（右下角，蛊市按钮上方）
	var btn = Button.new()
	btn.name = "GuAlchemyButton"
	btn.text = "炼 蛊"
	btn.custom_minimum_size = Vector2(110, 44)
	btn.add_theme_font_size_override("font_size", 20)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.16, 0.12, 0.06, 0.9)
	normal.set_corner_radius_all(8)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.8, 0.6, 0.2, 1)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.26, 0.19, 0.1, 0.95)
	hover.border_color = Color(1, 0.85, 0.4, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal.duplicate())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.position = Vector2(-140, -180)
	btn.pressed.connect(func():
		ui.visible = not ui.visible
	)
	canvas.add_child(btn)

# 初始化背包：HUD「背包」按钮 + 三背包面板（装备/空窍/物品）
func _setup_backpack_ui():
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "CanvasLayer"
		add_child(canvas)

	var ui = load("res://script/ui/BackpackUI.gd").new()
	ui.name = "BackpackUI"
	canvas.add_child(ui)
	ui.visible = false
	backpack_ui = ui

	var btn = Button.new()
	btn.name = "BackpackButton"
	btn.text = "背 包"
	btn.custom_minimum_size = Vector2(110, 44)
	btn.add_theme_font_size_override("font_size", 20)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.16, 0.12, 0.06, 0.9)
	normal.set_corner_radius_all(8)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.8, 0.6, 0.2, 1)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.26, 0.19, 0.1, 0.95)
	hover.border_color = Color(1, 0.85, 0.4, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal.duplicate())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.position = Vector2(-140, -235)
	btn.pressed.connect(func():
		ui.visible = not ui.visible
		if ui.visible:
			ui.refresh()
	)
	canvas.add_child(btn)

# 快捷键 V：开关修炼面板
func _process_cultivation_panel():
	if Input.is_action_just_pressed("cultivation_panel"):
		cultivation_ui.setup(_find_player_node())
		cultivation_ui.toggle()

# 初始化挂机池：HUD「挂机池」按钮 + 宗祠灵石池面板（死亡复活掉资质/静养恢复）
func _setup_idle_pool_ui():
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "CanvasLayer"
		add_child(canvas)

	var ui = load("res://script/ui/IdlePoolUI.gd").new()
	ui.name = "IdlePoolUI"
	canvas.add_child(ui)
	ui.visible = false
	idle_pool_ui = ui

	var btn = Button.new()
	btn.name = "IdlePoolButton"
	btn.text = "挂机池"
	btn.custom_minimum_size = Vector2(110, 44)
	btn.add_theme_font_size_override("font_size", 20)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.1, 0.13, 0.16, 0.9)
	normal.set_corner_radius_all(8)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.45, 0.7, 0.85, 1)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.18, 0.24, 0.3, 0.95)
	hover.border_color = Color(0.65, 0.9, 1.0, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal.duplicate())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.position = Vector2(-140, -290)
	btn.pressed.connect(func():
		ui.visible = not ui.visible
		if ui.visible:
			ui.refresh()
	)
	canvas.add_child(btn)

# 初始化兑换码：HUD「兑换码」按钮 + 兑换码面板（凭专属码领取活动赏赐，活动未开启仅界面）
func _setup_redeem_code_ui():
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "CanvasLayer"
		add_child(canvas)

	var ui = load("res://script/ui/RedeemCodeUI.gd").new()
	ui.name = "RedeemCodeUI"
	canvas.add_child(ui)
	ui.visible = false
	redeem_code_ui = ui

	var btn = Button.new()
	btn.name = "RedeemCodeButton"
	btn.text = "兑换码"
	btn.custom_minimum_size = Vector2(110, 44)
	btn.add_theme_font_size_override("font_size", 20)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.14, 0.12, 0.09, 0.9)
	normal.set_corner_radius_all(8)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.75, 0.62, 0.3, 1)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.24, 0.2, 0.12, 0.95)
	hover.border_color = Color(1, 0.85, 0.5, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal.duplicate())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.position = Vector2(-140, -345)
	btn.pressed.connect(func():
		ui.visible = not ui.visible
		if ui.visible and ui.has_method("reset"):
			ui.reset()
	)
	canvas.add_child(btn)

# ==================== 场所功能 ====================

# 初始化场所功能：左下角面板（房间标题 + 功能按钮）
func _setup_place_feature_ui():
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "CanvasLayer"
		add_child(canvas)

	# 场所功能面板（左下角常驻，检测所在房间后显示）
	var panel := Panel.new()
	panel.name = "PlaceFeaturePanel"
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.position = Vector2(16, -238)
	panel.size = Vector2(252, 222)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.05, 0.92)
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.75, 0.6, 0.2, 1)
	panel.add_theme_stylebox_override("panel", sb)
	canvas.add_child(panel)
	_place_panel = panel

	_place_title = Label.new()
	_place_title.text = ""
	_place_title.position = Vector2(14, 8)
	_place_title.size = Vector2(224, 30)
	_place_title.add_theme_font_size_override("font_size", 18)
	_place_title.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	panel.add_child(_place_title)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(14, 42)
	scroll.size = Vector2(224, 132)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_place_buttons = VBoxContainer.new()
	_place_buttons.custom_minimum_size = Vector2(206, 0)
	_place_buttons.add_theme_constant_override("separation", 6)
	scroll.add_child(_place_buttons)

	_place_msg = Label.new()
	_place_msg.position = Vector2(14, 178)
	_place_msg.size = Vector2(224, 40)
	_place_msg.add_theme_font_size_override("font_size", 13)
	_place_msg.add_theme_color_override("font_color", Color(0.95, 0.85, 0.6))
	_place_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_place_msg)

	_place_panel.visible = false

# 每帧：检测玩家所在房间 → 刷新场所功能按钮（房间变化才重建）
func _update_place_panel(delta: float) -> void:
	if _place_panel == null:
		return
	# 执行反馈提示计时
	if _place_msg_timer > 0.0:
		_place_msg_timer -= delta
		if _place_msg_timer <= 0.0 and _place_msg:
			_place_msg.text = ""
	# 联机第一版：固定天宝城，场所面板照常可用
	var cm = get_node_or_null("/root/CharacterManager")
	if cm == null or cm.current_character == null:
		if _place_panel.visible:
			_place_panel.visible = false
		return
	_room_check_timer -= delta
	if _room_check_timer > 0.0:
		return
	_room_check_timer = 0.25
	var room_manager = get_node_or_null("RoomManager")
	var room = null
	if room_manager:
		room = room_manager.get_current_room(room_manager.rooms, cm.current_character.global_position)
	var room_name: String = room.name if room != null else ""
	if room_name == _last_room_name:
		_place_panel.visible = (room_name != "")
		return
	_last_room_name = room_name
	_place_panel.visible = (room_name != "")
	if room_name == "":
		return
	# 主线：拜学堂（进入学堂房间即达成）
	if room_name == "学堂":
		var qs = get_node_or_null("/root/QuestSystem")
		if qs and qs.has_method("notify"):
			qs.notify("enter_school_room")
	_place_title.text = room_name
	_refresh_place_buttons(room_name)

# 重建当前场所的功能按钮（每日限次已办的置灰）
func _refresh_place_buttons(room_name: String) -> void:
	for child in _place_buttons.get_children():
		child.queue_free()
	var feats: Array = PlaceFeatureSystem.features_of(room_name)
	if feats.is_empty():
		var hint := Label.new()
		hint.text = "此处暂无差事"
		hint.add_theme_font_size_override("font_size", 14)
		hint.add_theme_color_override("font_color", Color(0.75, 0.75, 0.7))
		_place_buttons.add_child(hint)
		return
	for f in feats:
		var cfg: Dictionary = f
		var btn := Button.new()
		btn.text = "　%s　" % String(cfg.get("name", ""))
		btn.custom_minimum_size = Vector2(206, 38)
		btn.add_theme_font_size_override("font_size", 16)
		btn.tooltip_text = String(cfg.get("desc", ""))
		var can := PlaceFeatureSystem.can_use(String(cfg.get("id", "")), cfg)
		if not can.get("ok", false):
			btn.disabled = true
			btn.text += "（今日已办）"
		btn.pressed.connect(_on_place_feature.bind(cfg))
		_place_buttons.add_child(btn)

# 点击场所功能：执行 → 提示 → 特殊功能打开对应面板
func _on_place_feature(cfg: Dictionary) -> void:
	var result: Dictionary = PlaceFeatureSystem.execute(String(cfg.get("id", "")), cfg)
	_show_place_msg(String(result.get("msg", "")))
	# 主线：领差役（完成任一场所差事即达成）
	var qs = get_node_or_null("/root/QuestSystem")
	if qs and qs.has_method("notify"):
		qs.notify("do_chore")
	var open: String = String(result.get("open", ""))
	if open == "market":
		if gu_market_ui:
			gu_market_ui.visible = not gu_market_ui.visible
	elif open == "alchemy":
		if gu_alchemy_ui:
			gu_alchemy_ui.visible = not gu_alchemy_ui.visible
	# 刷新按钮（每日限次后置灰）
	_refresh_place_buttons(_last_room_name)

# 场所功能执行反馈（3 秒）
func _show_place_msg(text: String) -> void:
	if _place_msg == null:
		return
	_place_msg.text = text
	_place_msg_timer = 3.0

# 找玩家角色节点（EntityData.player_character 对应场景节点）
func _find_player_node() -> Node2D:
	var pname: String = EntityData.player_character.get("name", "")
	if pname == "":
		return null
	for c in get_tree().get_nodes_in_group("character"):
		if c.name == pname:
			return c
	return null

# 节点对应流派（特效配色用；固定角色/随机NPC/玩家）
func _path_of(node: Node2D) -> String:
	var nm: String = node.name
	if EntityData.fixed_characters.has(nm):
		return String(EntityData.fixed_characters[nm].get("cultivation", {}).get("path", "金道"))
	for map_id in EntityData.random_npcs:
		for npc in EntityData.random_npcs[map_id]:
			if npc.get("name", "") == nm:
				return String(npc.get("cultivation", {}).get("path", "金道"))
	return String(EntityData.player_character.get("cultivation", {}).get("path", "金道"))

# 切磋（G 键）：与附近族人交手，按修为判定胜负
func _process_sparring(delta):
	if _spar_cooldown > 0.0:
		_spar_cooldown -= delta
		return
	if not Input.is_action_just_pressed("spar"):
		return
	_spar_cooldown = 0.8
	# 对话中不触发
	var dm = get_node_or_null("/root/DialogManager")
	if dm and dm.is_in_conversation:
		return
	var player = _find_player_node()
	if player == null:
		return
	var target = _find_nearest_npc(player, 72.0)
	if target == null or target == player:
		CultivationFX.floating_text(player, "附近没有可切磋的人", Color(0.8, 0.8, 0.8))
		return
	var result: Dictionary = PlayerCultivation.spar_with(target.name)
	if result.get("ok", false) or result.has("won"):
		CultivationFX.spar_fx(player, target, _path_of(player), _path_of(target))
	if result.get("won", false):
		CultivationFX.floating_text(player, "切磋取胜！元石入账", Color(1, 0.85, 0.4))
		CultivationFX.floating_text(target, "甘拜下风", Color(0.85, 0.85, 0.85))
	elif result.has("won"):
		CultivationFX.floating_text(player, "切磋落败……", Color(0.85, 0.5, 0.4))
		CultivationFX.floating_text(target, "承让了", Color(0.85, 0.85, 0.85))
	else:
		CultivationFX.floating_text(player, result.get("msg", ""), Color(0.85, 0.85, 0.85))
	if cultivation_ui:
		cultivation_ui.refresh()

# 找最近的 NPC（范围内）
func _find_nearest_npc(from: Node2D, range_px: float) -> Node2D:
	var best: Node2D = null
	var best_d := range_px
	for c in get_tree().get_nodes_in_group("character"):
		if c == from:
			continue
		var d: float = from.global_position.distance_to(c.global_position)
		if d < best_d:
			best_d = d
			best = c
	return best

func _check_exit_interaction():
	# 联机第一版：固定天宝城，禁用出口切换
	if NetworkManager.is_network_game:
		if exit_label:
			exit_label.visible = false
		return
	var cm = get_node_or_null("/root/CharacterManager")
	if cm == null or cm.current_character == null:
		if exit_label:
			exit_label.visible = false
		return
	var pos = cm.current_character.global_position
	var cell = Vector2i(floor(pos.x / MapRegistry.TILE_SIZE), floor(pos.y / MapRegistry.TILE_SIZE))
	var exit_data = MapRegistry.get_exit_at(cell)
	if not exit_data.is_empty():
		if exit_label:
			exit_label.text = exit_data["label"] + "　[E] 出发"
			exit_label.visible = true
		if Input.is_action_just_pressed("interact"):
			_switch_map(exit_data)
	else:
		if exit_label:
			exit_label.visible = false

# 每帧检测隐藏传承交互（传承点格 → 提示 → E 探究 → CG 展示）
func _check_legacy_interaction():
	if _legacy_layer != null and _legacy_layer.visible:
		return
	if NetworkManager.is_network_game:
		if _legacy_hint:
			_legacy_hint.visible = false
		return
	var cm = get_node_or_null("/root/CharacterManager")
	if cm == null or cm.current_character == null:
		if _legacy_hint:
			_legacy_hint.visible = false
		return
	var pos = cm.current_character.global_position
	var cell = Vector2i(floor(pos.x / MapRegistry.TILE_SIZE), floor(pos.y / MapRegistry.TILE_SIZE))
	var legacy_id = LegacySystem.get_legacy_at(cell)
	if legacy_id != "":
		if _legacy_hint == null:
			_legacy_hint = _create_legacy_label()
		var st: int = LegacySystem.state(legacy_id)
		if st >= 2:
			_legacy_hint.text = "此处传承已被取走"
		else:
			_legacy_hint.text = "此处似有古物气息　[E] 探究"
		_legacy_hint.visible = true
		if Input.is_action_just_pressed("interact"):
			var result: Dictionary = LegacySystem.explore(legacy_id)
			# 主线：求传承蛊（成功探究一处传承即达成）
			if result.get("ok", false):
				var qs = get_node_or_null("/root/QuestSystem")
				if qs and qs.has_method("notify"):
					qs.notify("legacy")
			_show_legacy_cg(result)
	else:
		if _legacy_hint:
			_legacy_hint.visible = false

func _create_legacy_label() -> Label:
	var label = Label.new()
	label.name = "LegacyHint"
	label.text = ""
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 4)
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "CanvasLayer"
		add_child(canvas)
	label.position = Vector2(0, 90)
	canvas.add_child(label)
	return label

# 传承 CG 展示：全屏暗金底 + 标题 + 正文字幕（打字机）+ 奖励/门槛
func _show_legacy_cg(result: Dictionary):
	if result.is_empty() or not result.get("ok", false):
		return
	if _legacy_layer != null:
		return
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "CanvasLayer"
		add_child(canvas)
	var layer = Control.new()
	layer.name = "LegacyCG"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.add_child(layer)
	_legacy_layer = layer
	_legacy_typing_done = false

	# 背景
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.03, 0.02, 0.98)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)

	# CG 插画（素材位 res://asset/cg/<id>.png，用户自备；无则纯文字暗金底）
	var cg_path := "res://asset/cg/%s.png" % result.get("id", "")
	if ResourceLoader.exists(cg_path):
		var cg := TextureRect.new()
		cg.texture = load(cg_path)
		cg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cg.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(cg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.custom_minimum_size = Vector2(760, 0)
	vbox.add_theme_constant_override("separation", 18)
	layer.add_child(vbox)

	# 标题
	var title := Label.new()
	title.text = "传　承　·　%s" % result.get("name", "")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	title.add_theme_constant_override("outline_size", 4)
	vbox.add_child(title)

	# 正文（打字机）
	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(760, 320)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 19)
	body.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78))
	vbox.add_child(body)
	_legacy_body = body

	# 状态行（奖励 / 门槛）
	var status := Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 18)
	if result.get("claimed", false):
		status.text = "已得：%s" % result.get("reward", "")
		status.add_theme_color_override("font_color", Color(0.9, 0.75, 0.35))
	elif result.get("can_claim", false):
		status.text = "所得：%s" % result.get("reward", "")
		status.add_theme_color_override("font_color", Color(0.9, 0.75, 0.35))
	else:
		status.text = "此传承需 %d 转方可开启（当前 %d 转），先记下此处" % [int(result.get("need_realm", 3)), int(result.get("player_realm", 0))]
		status.add_theme_color_override("font_color", Color(0.85, 0.55, 0.4))
	vbox.add_child(status)

	var hint := Label.new()
	hint.text = "—— 点击任意处继续 ——"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.6, 0.58, 0.5))
	vbox.add_child(hint)

	# 点击继续（全屏透明按钮）
	var clicker := Button.new()
	clicker.set_anchors_preset(Control.PRESET_FULL_RECT)
	clicker.flat = true
	clicker.mouse_filter = Control.MOUSE_FILTER_STOP
	clicker.focus_mode = Control.FOCUS_NONE
	clicker.pressed.connect(_legacy_advance)
	layer.add_child(clicker)

	_start_typewriter(body, str(result.get("story", "")))

# 打字机逐字显示
func _start_typewriter(label: Label, text: String) -> void:
	_legacy_typing_done = false
	_legacy_full_text = text
	if text.is_empty():
		_legacy_typing_done = true
		return
	var tween := create_tween()
	_legacy_tween = tween
	for i in range(1, text.length() + 1):
		tween.tween_callback(func(): label.text = text.substr(0, i))
		tween.tween_interval(0.015)
	tween.tween_callback(func(): _legacy_typing_done = true)

# 推进 CG：打字中→显示全文；已打完→关闭
func _legacy_advance() -> void:
	if _legacy_layer == null:
		return
	if not _legacy_typing_done:
		if _legacy_tween:
			_legacy_tween.kill()
		_legacy_typing_done = true
		if _legacy_body and _legacy_full_text != "":
			_legacy_body.text = _legacy_full_text
		return
	_legacy_layer.queue_free()
	_legacy_layer = null
	_legacy_typing_done = true

# 切换地图（跨地图传送）
func _switch_map(exit_data: Dictionary):
	var cm = get_node_or_null("/root/CharacterManager")
	if cm and cm.current_character:
		MapRegistry.player_character_name = cm.current_character.name
	# 保存当前地图所有角色状态回实体
	EntityData.collect_from_scene(self)
	# 切图前写自动存档（野外战死回档点：回到进图前；回档/重开共用 autosave）
	var gsm := get_node_or_null("/root/GameSaveManager")
	if gsm:
		gsm.save_game("autosave")
	# 设置目标传送点与目标地图
	var target_cell: Vector2i = exit_data["target_cell"]
	MapRegistry.pending_spawn = Vector2(target_cell) * MapRegistry.TILE_SIZE + Vector2(16, 16)
	MapRegistry.current_map_id = exit_data["target_map"]
	EntityData.current_map_id = exit_data["target_map"]
	# 切场景（同场景文件，按 current_map_id 重铺）
	get_tree().change_scene_to_file("res://scene/maps/TianbaoCity.tscn")

# 出口提示标签（若场景中未预置）
func _create_exit_label() -> Label:
	var label = Label.new()
	label.name = "ExitHint"
	label.text = ""
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 0.95, 0.6))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 4)
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		canvas = CanvasLayer.new()
		canvas.name = "CanvasLayer"
		add_child(canvas)
	canvas.add_child(label)
	label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label.position = Vector2(-300, -60)
	label.size = Vector2(600, 40)
	label.visible = false
	return label
