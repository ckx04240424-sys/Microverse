extends Node2D
## HopeGarden.gd - 希望蛊园（资质演出场景）
## 出生引导（15 岁）结束后自动进入：园中散落发光的希望蛊虫，玩家走动收集（纯演出）。
## 收集满或限时结束 → 白闪转场 → 资质揭晓：由 QualificationSystem.generate() 纯随机抽档
## （12 个抽奖函数随机挑一个），与收集数量无关。揭晓后进入主菜单。
## 环境变量 HOPE_GARDEN_OFFLINE=1：headless 测试模式，自动收满并打印资质，不切场景。

enum Phase { PLAYING, REVEAL, DONE }

const GARDEN_SIZE := Vector2(1500, 940)
const GU_COUNT := 15          # 园中希望蛊虫数量
const TIME_LIMIT := 30.0      # 限时（秒）
const GU_RADIUS := 16.0       # 蛊虫判定半径

var _phase: int = Phase.PLAYING
var _player: CharacterBody2D = null
var _camera: Camera2D = null
var _gu_list: Array = []      # 未收集的蛊虫
var _collected := 0
var _time_left := TIME_LIMIT
var _offline := OS.get_environment("HOPE_GARDEN_OFFLINE") == "1"
var _count_label: Label
var _time_label: Label
var _hint_label: Label
var _flash: ColorRect
var _reveal_panel: Control = null

# 希望蛊虫：发光金色光点（Area2D 判定 + 自绘光晕呼吸）
class HopeGu extends Area2D:
	var _phase_offset: float = 0.0
	func _init() -> void:
		collision_layer = 0
		collision_mask = 1
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 14.0
		shape.shape = circle
		add_child(shape)
		_phase_offset = randf() * TAU
		z_index = 5
	func _process(delta: float) -> void:
		var t := Time.get_ticks_msec() / 1000.0
		var pulse := 1.0 + sin(t * 2.5 + _phase_offset) * 0.12
		scale = Vector2(pulse, pulse)
		rotation += delta * 0.8
		queue_redraw()
	func _draw() -> void:
		draw_circle(Vector2.ZERO, 18.0, Color(1.0, 0.85, 0.35, 0.18))
		draw_circle(Vector2.ZERO, 12.0, Color(1.0, 0.92, 0.55, 0.45))
		draw_circle(Vector2.ZERO, 7.0, Color(1.0, 0.98, 0.8, 0.9))
		draw_circle(Vector2.ZERO, 3.0, Color(1.0, 1.0, 0.95, 1.0))

func _ready() -> void:
	_build_ground()
	_build_gu()
	_spawn_player()
	_build_ui()
	if _offline:
		# 测试模式：直接收满蛊虫
		for gu in _gu_list.duplicate():
			_collect_gu(gu)
		_finish_garden()

# ================= 场景构建 =================
func _build_ground() -> void:
	# 深色园地
	var ground := Polygon2D.new()
	var half := GARDEN_SIZE / 2.0
	ground.polygon = PackedVector2Array([
		-half, -half, half, -half, half, half, -half, half,
	])
	ground.color = Color(0.05, 0.07, 0.05, 1.0)
	add_child(ground)
	# 金色光晕边框（希望蛊的光映出的边界）
	var border := Line2D.new()
	border.points = PackedVector2Array([
		Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
		Vector2(half.x, half.y), Vector2(-half.x, half.y),
		Vector2(-half.x, -half.y),
	])
	border.width = 6.0
	border.default_color = Color(1.0, 0.8, 0.35, 0.35)
	add_child(border)
	# 背景漂浮光点（氛围）
	for i in range(40):
		var dot := Node2D.new()
		dot.position = Vector2(randf_range(-half.x + 30, half.x - 30), randf_range(-half.y + 30, half.y - 30))
		dot.set_script(load("res://script/qualification/FloatingDot.gd"))
		add_child(dot)

func _build_gu() -> void:
	for i in range(GU_COUNT):
		var gu := HopeGu.new()
		gu.name = "HopeGu%d" % i
		var half := GARDEN_SIZE / 2.0
		gu.position = Vector2(
			randf_range(-half.x + 60, half.x - 60),
			randf_range(-half.y + 60, half.y - 60)
		)
		gu.body_entered.connect(_on_gu_body_entered.bind(gu))
		add_child(gu)
		_gu_list.append(gu)

func _spawn_player() -> void:
	if EntityData.player_character.is_empty():
		return
	var scene_path: String = EntityData.player_character.get("scene", "res://scene/characters/Joe.tscn")
	var packed = load(scene_path)
	if packed == null:
		return
	var inst = packed.instantiate()
	inst.name = EntityData.player_character.get("name", "player")
	inst.global_position = Vector2(0, GARDEN_SIZE.y / 2.0 - 80)
	inst.add_to_group("character")
	add_child(inst)
	_player = inst
	# 键盘控制 + 相机跟随
	var cm = get_node_or_null("/root/CharacterManager")
	if cm:
		cm.select_character(inst)
	# 相机
	_camera = Camera2D.new()
	_camera.name = "Camera"
	_camera.position = inst.global_position
	_camera.zoom = Vector2(1.3, 1.3)
	_camera.make_current()
	add_child(_camera)

func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "UI"
	add_child(canvas)
	# 顶部信息条
	_count_label = _make_label(Vector2(20, 16), "已收集 0 / %d" % GU_COUNT, 22, Color(1, 0.9, 0.5))
	canvas.add_child(_count_label)
	_time_label = _make_label(Vector2(20, 52), "", 22, Color(1, 0.9, 0.5))
	canvas.add_child(_time_label)
	_hint_label = _make_label(Vector2(20, 100), "靠近发光的希望蛊虫即可收集", 17, Color(0.8, 0.78, 0.7))
	canvas.add_child(_hint_label)
	# 白闪
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 1)
	_flash.modulate.a = 0.0
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(_flash)

func _make_label(pos: Vector2, text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	l.add_theme_constant_override("outline_size", 4)
	return l

# ================= 收集逻辑 =================
func _on_gu_body_entered(body: Node2D, gu: Area2D) -> void:
	if _phase != Phase.PLAYING:
		return
	if body != _player:
		return
	if not is_instance_valid(gu) or not _gu_list.has(gu):
		return
	_collect_gu(gu)

func _collect_gu(gu: Area2D) -> void:
	_gu_list.erase(gu)
	_collected += 1
	if is_instance_valid(gu):
		_burst_fx(gu.global_position)
		gu.queue_free()
	_count_label.text = "已收集 %d / %d" % [_collected, GU_COUNT]
	# 飘字
	if _player:
		var float_label := Label.new()
		float_label.text = "希望蛊 +1"
		float_label.add_theme_font_size_override("font_size", 18)
		float_label.add_theme_color_override("font_color", Color(1, 0.95, 0.6))
		float_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
		float_label.add_theme_constant_override("outline_size", 3)
		float_label.position = _player.global_position + Vector2(0, -70)
		get_tree().root.call_deferred("add_child", float_label)
		var tween := float_label.create_tween()
		tween.tween_property(float_label, "position:y", float_label.position.y - 50, 1.0)
		tween.tween_callback(float_label.queue_free)
	if _collected >= GU_COUNT:
		_finish_garden()

# 收集光效（金色光爆）
func _burst_fx(at: Vector2) -> void:
	var fx := Node2D.new()
	fx.position = at
	fx.set_script(load("res://script/qualification/BurstFx.gd"))
	add_child(fx)

# ================= 流程控制 =================
func _process(delta: float) -> void:
	if _phase != Phase.PLAYING:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_time_left = 0.0
		_time_label.text = "时间到"
		_finish_garden()
		return
	_time_label.text = "剩余 %.0f 秒" % _time_left
	# 玩家限制在园内
	if _player:
		var half := GARDEN_SIZE / 2.0
		_player.global_position = Vector2(
			clampf(_player.global_position.x, -half.x + 40, half.x - 40),
			clampf(_player.global_position.y, -half.y + 40, half.y - 40)
		)
	if _camera and _player:
		_camera.position = _camera.position.lerp(_player.global_position, delta * 5.0)

func _finish_garden() -> void:
	if _phase != Phase.PLAYING:
		return
	_phase = Phase.REVEAL
	# 生成资质（纯随机，12 函数随机挑一个）
	var qualification: Dictionary = QualificationSystem.generate()
	if not EntityData.player_character.is_empty():
		EntityData.player_character["qualification"] = qualification
	MapRegistry.player_character_name = EntityData.player_character.get("name", "")
	print("[HopeGarden] 资质揭晓：", QualificationSystem.text(qualification),
		"（档位 ", qualification.get("tier", ""), "，元海 ", qualification.get("yuanhai", 0), " 成）")
	if _offline:
		_phase = Phase.DONE
		print("[HopeGarden] OFFLINE 测试完成")
		get_tree().quit(0)
		return
	_do_flash(func(): _show_reveal(qualification))

func _do_flash(after: Callable) -> void:
	_flash.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_flash, "modulate:a", 1.0, 0.5)
	tween.tween_interval(0.4)
	tween.tween_property(_flash, "modulate:a", 0.0, 0.8)
	await tween.finished
	after.call()

# 资质揭晓面板
func _show_reveal(qualification: Dictionary) -> void:
	_phase = Phase.REVEAL
	_reveal_panel = Control.new()
	_reveal_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reveal_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	get_node("UI").add_child(_reveal_panel)

	var mask := ColorRect.new()
	mask.color = Color(0, 0, 0, 0.85)
	mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reveal_panel.add_child(mask)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	_reveal_panel.add_child(box)

	var title := _reveal_label("资 质 揭 晓", 40, Color(1, 0.9, 0.5))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var qual_text := QualificationSystem.text(qualification)
	var qual_color := QualificationSystem.color(qualification)
	var big := _reveal_label(qual_text, 56, qual_color)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(big)

	var yuanhai := int(qualification.get("yuanhai", 0))
	var mult := 0.5 + yuanhai * 0.05
	var bonus := clampf(float(yuanhai - 5) * 0.03, -0.15, 0.15)
	var effect := _reveal_label(
		"修炼速度 ×%.2f　突破成功率 %s%d%%" % [mult, "+" if bonus >= 0 else "", int(bonus * 100)],
		20, Color(0.85, 0.83, 0.75))
	effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(effect)

	var note := _reveal_label("希望蛊虫的光已汇入元海，这便是你的根骨", 18, Color(0.6, 0.6, 0.58))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)

	var btn := Button.new()
	btn.text = "踏入天宝城"
	btn.custom_minimum_size = Vector2(220, 54)
	btn.add_theme_font_size_override("font_size", 22)
	btn.pressed.connect(_to_main_menu)
	box.add_child(btn)

func _reveal_label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	l.add_theme_constant_override("outline_size", 5)
	return l

func _to_main_menu() -> void:
	if _phase != Phase.REVEAL:
		return
	_phase = Phase.DONE
	# 出生引导/资质抽取结束：服务器已就绪，直接进入天宝城
	get_tree().change_scene_to_file("res://scene/maps/TianbaoCity.tscn")
