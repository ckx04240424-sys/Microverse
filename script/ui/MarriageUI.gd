extends Control
## MarriageUI.gd - 证婚所·姻缘簿面板（纯代码构建）
## 展示婚姻状态 + 姻缘簿候选（旁支散脉适婚子弟）+ 定亲/拜堂完婚操作。

var _status_label: Label
var _candidate_box: VBoxContainer
var _msg_label: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh()

func _build_ui() -> void:
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.size = Vector2(640, 480)
	panel.position = Vector2(-320, -240)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.06, 0.05, 0.97)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.85, 0.4, 0.35, 1)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var title := Label.new()
	title.text = "证婚所 · 姻缘簿"
	title.position = Vector2(24, 14)
	title.size = Vector2(400, 36)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1, 0.75, 0.6))
	panel.add_child(title)

	_status_label = Label.new()
	_status_label.position = Vector2(24, 58)
	_status_label.size = Vector2(590, 44)
	_status_label.add_theme_font_size_override("font_size", 16)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_status_label)

	var sub := Label.new()
	sub.text = "—— 旁支散脉适婚子弟（无字无根，婚入嬴家正好扎根）——"
	sub.position = Vector2(24, 110)
	sub.size = Vector2(590, 26)
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.75, 0.7, 0.65))
	panel.add_child(sub)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(24, 140)
	scroll.size = Vector2(590, 240)
	panel.add_child(scroll)
	_candidate_box = VBoxContainer.new()
	_candidate_box.custom_minimum_size = Vector2(560, 0)
	_candidate_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_candidate_box)

	_msg_label = Label.new()
	_msg_label.position = Vector2(24, 396)
	_msg_label.size = Vector2(470, 40)
	_msg_label.add_theme_font_size_override("font_size", 15)
	_msg_label.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	_msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_msg_label)

	var wed_btn := _make_button(panel, "拜堂完婚（聘礼 100 元石）", Vector2(300, 388), Vector2(220, 44), Color(0.75, 0.3, 0.28))
	wed_btn.pressed.connect(_on_wed)
	var close_btn := _make_button(panel, "关 闭", Vector2(536, 424), Vector2(80, 36), Color(0.2, 0.2, 0.24))
	close_btn.pressed.connect(func(): hide())

func _refresh() -> void:
	_status_label.text = MarriageSystem.describe()
	# 重建候选行
	for child in _candidate_box.get_children():
		child.queue_free()
	var pc: Dictionary = EntityData.player_character
	var betrothed: String = String(pc.get("spouse_prospect", ""))
	var married: bool = String(pc.get("spouse", "")) != ""
	var player_gender: String = String(pc.get("gender", "男"))
	var suitor_word := "公子" if player_gender == "女" else "姑娘"
	for name in MarriageSystem.ledger():
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(560, 34)
		var name_label := Label.new()
		name_label.text = "　%s　（旁支散脉·%s）" % [name, suitor_word]
		name_label.custom_minimum_size = Vector2(280, 34)
		name_label.add_theme_font_size_override("font_size", 16)
		row.add_child(name_label)
		var betro := Button.new()
		betro.text = "定亲"
		betro.custom_minimum_size = Vector2(90, 32)
		if married or betrothed != "":
			betro.disabled = true
			betro.tooltip_text = "已婚或已定亲，不能再议"
		betro.pressed.connect(_on_betro.bind(name))
		row.add_child(betro)
		_candidate_box.add_child(row)

func _on_betro(target: String) -> void:
	var r: Dictionary = MarriageSystem.betroth(target)
	_show_msg(String(r.get("msg", "")))
	if r.get("ok", false):
		_refresh()

func _on_wed() -> void:
	var r: Dictionary = MarriageSystem.wed()
	_show_msg(String(r.get("msg", "")))
	if r.get("ok", false):
		_refresh()

func _show_msg(text: String) -> void:
	_msg_label.text = text
	var timer := get_tree().create_timer(4.0)
	timer.timeout.connect(func():
		if is_instance_valid(_msg_label):
			_msg_label.text = "")

func _make_button(parent: Control, text: String, pos: Vector2, size: Vector2, color: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.position = pos
	btn.size = size
	btn.add_theme_font_size_override("font_size", 15)
	var normal := StyleBoxFlat.new()
	normal.bg_color = color
	normal.set_corner_radius_all(6)
	normal.set_border_width_all(1)
	normal.border_color = Color(1, 1, 1, 0.25)
	var hover := normal.duplicate()
	hover.bg_color = color.lightened(0.15)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(btn)
	return btn
