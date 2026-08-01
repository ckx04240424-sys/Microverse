extends Control
## GuAlchemyUI.gd - 炼蛊面板（工堂，纯代码构建）
## 蛊种列表（仅列当前修为可炼者）+ 双炼法（蛊引合炼/纯材孤炼）+ 成功率 + 材料需求 + 试炼进度 + 炼蛊。
## 世界观：配方靠千百次试错"试"出来，纵有配方也有成败；炼蛊在工堂（炉火之地）有地利加成。

var _gu_list: ItemList
var _method_group: ButtonGroup
var _method_a_btn: Button
var _method_b_btn: Button
var _detail_label: Label
var _craft_btn: Button
var _msg_label: Label
var _current: String = ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh()

func _build_ui() -> void:
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.size = Vector2(780, 580)
	panel.position = Vector2(-390, -290)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.05, 0.96)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.75, 0.6, 0.2, 1)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var title := Label.new()
	title.text = "炼 蛊 · 工 堂"
	title.position = Vector2(24, 14)
	title.size = Vector2(360, 36)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	panel.add_child(title)

	var hint := Label.new()
	hint.text = "配方是千百次试错试出来的，炼蛊成败皆有领会"
	hint.position = Vector2(24, 46)
	hint.size = Vector2(420, 22)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.65, 0.6, 0.5))
	panel.add_child(hint)

	# 蛊种列表（左）
	_gu_list = ItemList.new()
	_gu_list.position = Vector2(24, 76)
	_gu_list.size = Vector2(250, 400)
	_gu_list.add_theme_font_size_override("font_size", 15)
	_gu_list.item_selected.connect(_on_gu_selected)
	panel.add_child(_gu_list)

	# 炼法（右）
	var method_lab := Label.new()
	method_lab.text = "炼 法"
	method_lab.position = Vector2(300, 76)
	method_lab.size = Vector2(120, 24)
	method_lab.add_theme_font_size_override("font_size", 15)
	method_lab.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
	panel.add_child(method_lab)

	_method_group = ButtonGroup.new()
	_method_a_btn = _make_toggle(panel, "蛊引合炼（蛊虫为引）", Vector2(300, 104), Vector2(220, 36))
	_method_a_btn.toggled.connect(func(_on): _on_method_changed())
	_method_b_btn = _make_toggle(panel, "纯材孤炼（全蛊材）", Vector2(300, 146), Vector2(220, 36))
	_method_b_btn.toggled.connect(func(_on): _on_method_changed())
	_method_a_btn.button_pressed = true

	_detail_label = Label.new()
	_detail_label.position = Vector2(300, 190)
	_detail_label.size = Vector2(456, 240)
	_detail_label.add_theme_font_size_override("font_size", 15)
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_detail_label)

	_craft_btn = _make_button(panel, "开炉炼蛊", Vector2(300, 460), Vector2(160, 46), Color(0.45, 0.3, 0.12))
	_craft_btn.pressed.connect(_on_craft)

	_msg_label = Label.new()
	_msg_label.position = Vector2(24, 490)
	_msg_label.size = Vector2(600, 50)
	_msg_label.add_theme_font_size_override("font_size", 14)
	_msg_label.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	_msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_msg_label)

	var close_btn := _make_button(panel, "关 闭", Vector2(660, 520), Vector2(96, 40), Color(0.4, 0.3, 0.3))
	close_btn.pressed.connect(func(): hide())

func _make_toggle(parent: Node, text: String, pos: Vector2, size: Vector2) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.position = pos
	btn.size = size
	btn.toggle_mode = true
	btn.button_group = _method_group
	btn.add_theme_font_size_override("font_size", 14)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.1, 0.07, 1)
	normal.set_corner_radius_all(6)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.45, 0.38, 0.22, 1)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.2, 0.16, 0.1, 1)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.35, 0.25, 0.1, 1)
	pressed.border_color = Color(1, 0.85, 0.4, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(btn)
	return btn

func _make_button(parent: Node, text: String, pos: Vector2, size: Vector2, color: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.position = pos
	btn.size = size
	btn.add_theme_font_size_override("font_size", 16)
	var normal := StyleBoxFlat.new()
	normal.bg_color = color
	normal.set_corner_radius_all(6)
	normal.set_border_width_all(1)
	normal.border_color = Color(0.9, 0.85, 0.7, 0.8)
	var hover := normal.duplicate()
	hover.bg_color = color.lightened(0.15)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.1, 0.09, 0.08, 1)
	disabled.border_color = Color(0.25, 0.24, 0.2, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal.duplicate())
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(btn)
	return btn

# ── 刷新 ──
func _refresh() -> void:
	_refresh_gu_list()
	_refresh_detail()

func _current_method() -> int:
	return GuAlchemy.METHOD_A if _method_a_btn.button_pressed else GuAlchemy.METHOD_B

func _refresh_gu_list() -> void:
	_gu_list.clear()
	var pc: Dictionary = EntityData.player_character
	var realm: int = int(pc.get("cultivation", {}).get("realm", 0))
	# 一转未到法一门槛，自动落到纯材孤炼
	if realm < 2 and _method_a_btn.button_pressed:
		_method_b_btn.button_pressed = true
	var names: Array = GuAlchemy.refinable(realm)
	for i in range(names.size()):
		var n: String = names[i]
		var gu_realm: int = GuCatalog.realm(n)
		var pg: int = GuAlchemy.progress(n)
		var learned := pg >= GuAlchemy.FULL_LEARN
		var mark := "悟透" if learned else "%d/%d" % [pg, GuAlchemy.FULL_LEARN]
		_gu_list.add_item("%s转·%s　%s" % [gu_realm, n, mark])
	if names.size() > 0:
		var keep := names.find(_current)
		_gu_list.select(max(0, keep))
		_current = names[max(0, keep)]
	_on_gu_selected(max(0, names.find(_current)))

func _on_gu_selected(index: int) -> void:
	var names: Array = GuAlchemy.refinable(int(EntityData.player_character.get("cultivation", {}).get("realm", 0)))
	if index >= 0 and index < names.size():
		_current = names[index]
	_refresh_detail()

func _refresh_detail() -> void:
	if _detail_label == null or _craft_btn == null:
		return
	var pc: Dictionary = EntityData.player_character
	var realm: int = int(pc.get("cultivation", {}).get("realm", 0))
	var gu_names: Array = GuAlchemy.refinable(realm)
	if gu_names.size() == 0 or _current == "":
		_detail_label.text = "当前修为无可炼之蛊"
		_craft_btn.disabled = true
		return
	var n: String = _current
	var method: int = _current_method()
	var gu_realm: int = GuCatalog.realm(n)
	var can_a: bool = realm >= 2
	# 法一按钮在修为不足时禁用并提示
	_method_a_btn.disabled = not can_a
	_method_b_btn.disabled = false
	_method_a_btn.tooltip_text = "蛊引合炼需二转以上压住蛊性" if not can_a else ""
	var chance: float = GuAlchemy.success_chance(n, method, {"workshop": true})
	var chance_b: float = GuAlchemy.success_chance(n, GuAlchemy.METHOD_B, {"workshop": true})
	var method_name: String = "蛊引合炼" if method == GuAlchemy.METHOD_A else "纯材孤炼"
	var method_desc: String = "以蛊虫为引，成功率稳，需二转以上压住蛊性" if method == GuAlchemy.METHOD_A else "全蛊材堆炼，不需蛊引，成功率折损"
	var other_chance: String = ""
	if method == GuAlchemy.METHOD_A:
		other_chance = "　（纯材孤炼约 %.0f%%）" % (chance_b * 100.0)
	var needs: Dictionary = GuAlchemy.method_a_needs(n) if method == GuAlchemy.METHOD_A else GuAlchemy.method_b_needs(n)
	var lacks: Array = []
	for m in needs:
		if int(pc.get("resources", {}).get(m, 0)) < int(needs[m]):
			lacks.append(m)
	var pg: int = GuAlchemy.progress(n)
	var learned := pg >= GuAlchemy.FULL_LEARN
	var realm_name := "%d转" % gu_realm
	var detail := "%s（%s·%s）\n\n%s\n来源：%s\n\n炼法：%s（%s）\n\n成功率：%.0f%%%s\n\n所需材料：%s%s\n\n试炼领会：%d/%d%s" % [
		n, realm_name, GuCatalog.path(n),
		GuCatalog.effect(n), GuCatalog.source(n),
		method_name, method_desc,
		chance * 100.0, other_chance,
		_format_needs(needs),
		"　缺：" + "、".join(lacks) if lacks.size() > 0 else "",
		pg, GuAlchemy.FULL_LEARN,
		"（配方已悟透）" if learned else "（每次炼蛊积累领会，失败%d/成功%d）" % [GuAlchemy.PROGRESS_PER_ATTEMPT, GuAlchemy.PROGRESS_ON_SUCCESS],
	]
	_detail_label.text = detail
	_craft_btn.disabled = lacks.size() > 0 or not can_a
	_craft_btn.tooltip_text = ("缺少材料，可去蛊市购买" if lacks.size() > 0 else ("二转以上方可蛊引合炼" if not can_a else "开炉炼蛊"))

func _format_needs(needs: Dictionary) -> String:
	var parts := []
	for m in needs:
		parts.append("%s×%d" % [m, int(needs[m])])
	return "　".join(parts) if parts.size() > 0 else "无"

func _on_method_changed() -> void:
	_refresh_detail()

func _on_craft() -> void:
	if _current == "":
		return
	var r: Dictionary = GuAlchemy.refine(_current, _current_method(), {"workshop": true})
	_msg_label.text = r.get("msg", "")
	if r.get("success", false):
		_msg_label.add_theme_color_override("font_color", Color(0.5, 1, 0.5))
	else:
		_msg_label.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	_refresh()
