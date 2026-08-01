extends Control
## IdlePoolUI.gd - 挂机池面板（纯代码构建）
## 宗祠灵石池：生命只有一条，死亡复活会掉落元海资质（每次 -2 成）。
## 入池静养可恢复"因死亡而掉落的资质"（每 6 秒 1 成，并回满气血）；
## 先天缺失的资质（出生值以上的元海）补不回来。

var _info_label: Label
var _pool_btn: Button
var _hint_label: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()
	refresh()

func toggle() -> void:
	visible = not visible
	if visible:
		refresh()

func _build_ui() -> void:
	# 半透明背景遮罩
	var mask := ColorRect.new()
	mask.color = Color(0, 0, 0, 0.5)
	mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(mask)
	mask.gui_input.connect(func(_e): pass)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(480, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.1, 0.97)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_color = Color(0.45, 0.75, 0.9, 1)
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 22.0
	style.content_margin_bottom = 22.0
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var title := Label.new()
	title.text = "挂 机 池 · 宗祠灵石池"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	title.add_theme_constant_override("outline_size", 4)
	box.add_child(title)

	_info_label = Label.new()
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_label.add_theme_font_size_override("font_size", 17)
	_info_label.add_theme_color_override("font_color", Color(0.92, 0.95, 0.9))
	box.add_child(_info_label)

	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.add_theme_color_override("font_color", Color(0.7, 0.8, 0.85))
	box.add_child(_hint_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(btn_row)

	_pool_btn = _make_button("入池静养")
	_pool_btn.custom_minimum_size = Vector2(150, 42)
	_pool_btn.pressed.connect(_on_pool_btn)
	btn_row.add_child(_pool_btn)

	var close_btn := _make_button("关 闭")
	close_btn.custom_minimum_size = Vector2(120, 42)
	close_btn.pressed.connect(func(): visible = false)
	btn_row.add_child(close_btn)

func _make_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(108, 40)
	btn.add_theme_font_size_override("font_size", 16)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.16, 0.2, 1)
	normal.set_corner_radius_all(6)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.3, 0.5, 0.65, 1)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.18, 0.25, 0.32, 1)
	hover.border_color = Color(0.55, 0.85, 1.0, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal.duplicate())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return btn

func _on_pool_btn() -> void:
	if CombatDirector.is_pooling():
		CombatDirector.exit_pool()
	else:
		CombatDirector.enter_pool()
	refresh()

func refresh() -> void:
	_info_label.text = IdlePoolSystem.describe_pool()
	var pooling: bool = CombatDirector.is_pooling()
	_pool_btn.text = "出 池" if pooling else "入池静养"
	_hint_label.text = "命只有一条，死后入池复活会掉落 %d 成元海资质。\n入池静养每 %d 秒恢复 1 成（仅恢复死亡掉落，先天缺失补不回），并回满气血。" % [
		IdlePoolSystem.DEATH_LOSS, int(CombatDirector.POOL_TICK)]
