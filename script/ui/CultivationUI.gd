extends Control
class_name CultivationUI
## CultivationUI.gd - 修炼面板（正式版）
## 古风暗金风格，代码构建。显示境界/进度/资源，提供【打坐修炼】【精进修为/尝试突破】。

var _player_node: Node2D = null
var _realm_label: Label
var _qual_label: Label
var _xp_label: Label
var _res_label: Label
var _gu_label: Label
var _gu_option: OptionButton
var _feed_wheat_btn: Button
var _feed_gold_btn: Button
var _absorb_btn: Button
var _gu_names: Array = []
var _msg_label: Label
var _progress_bar: ProgressBar
var _cultivate_btn: Button
var _advance_btn: Button

var _is_busy := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()
	refresh()

func setup(player_node: Node2D) -> void:
	_player_node = player_node

func toggle() -> void:
	visible = not visible
	if visible:
		refresh()

# 玩家当前流派（特效配色用）
func _player_path() -> String:
	return String(EntityData.player_character.get("cultivation", {}).get("path", "金道"))

func _build_ui() -> void:
	# 半透明背景遮罩
	var mask := ColorRect.new()
	mask.color = Color(0, 0, 0, 0.55)
	mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(mask)
	mask.gui_input.connect(func(_e): pass)

	# 面板容器（居中）
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(420, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.07, 0.05, 0.97)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_color = Color(0.75, 0.6, 0.2, 1)
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 22.0
	style.content_margin_bottom = 22.0
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	# 标题
	var title := Label.new()
	title.text = "修 炼"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	title.add_theme_constant_override("outline_size", 4)
	box.add_child(title)

	# 当前境界
	_realm_label = Label.new()
	_realm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_realm_label.add_theme_font_size_override("font_size", 22)
	_realm_label.add_theme_color_override("font_color", Color(1, 0.95, 0.75))
	box.add_child(_realm_label)

	# 资质（元海成数，影响修炼速度与突破成功率）
	_qual_label = Label.new()
	_qual_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qual_label.add_theme_font_size_override("font_size", 16)
	box.add_child(_qual_label)

	# 修炼进度条
	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(0, 18)
	_progress_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.15, 0.12, 0.08, 1)
	bg.set_corner_radius_all(9)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.9, 0.7, 0.25, 1)
	fill.set_corner_radius_all(9)
	_progress_bar.add_theme_stylebox_override("background", bg)
	_progress_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_progress_bar)

	_xp_label = Label.new()
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp_label.add_theme_font_size_override("font_size", 14)
	_xp_label.add_theme_color_override("font_color", Color(0.8, 0.75, 0.6))
	box.add_child(_xp_label)

	# 资源
	_res_label = Label.new()
	_res_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_label.add_theme_font_size_override("font_size", 17)
	_res_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	box.add_child(_res_label)

	# 蛊虫背包（蛊谱见 GuCatalog；悬停查看每只蛊的功效/品级）
	_gu_label = Label.new()
	_gu_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gu_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gu_label.add_theme_font_size_override("font_size", 14)
	_gu_label.add_theme_color_override("font_color", Color(0.75, 0.8, 0.65))
	box.add_child(_gu_label)

	# 蛊虫喂养行：选择蛊虫 + 蛊麦/元石 喂食（饱食不足会跌落/饿死）
	var feed_row := HBoxContainer.new()
	feed_row.add_theme_constant_override("separation", 8)
	feed_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(feed_row)

	var feed_lab := Label.new()
	feed_lab.text = "喂养："
	feed_lab.add_theme_font_size_override("font_size", 14)
	feed_lab.add_theme_color_override("font_color", Color(0.85, 0.8, 0.65))
	feed_row.add_child(feed_lab)

	_gu_option = OptionButton.new()
	_gu_option.custom_minimum_size = Vector2(150, 32)
	_gu_option.add_theme_font_size_override("font_size", 14)
	feed_row.add_child(_gu_option)

	_feed_wheat_btn = _make_button("蛊麦 +25")
	_feed_wheat_btn.custom_minimum_size = Vector2(88, 32)
	_feed_wheat_btn.pressed.connect(func():
		if _gu_names.size() > 0:
			_feed_current(int(_gu_option.get_selected_id()), "蛊麦")
	)
	feed_row.add_child(_feed_wheat_btn)

	_feed_gold_btn = _make_button("元石 +8")
	_feed_gold_btn.custom_minimum_size = Vector2(88, 32)
	_feed_gold_btn.pressed.connect(func():
		if _gu_names.size() > 0:
			_feed_current(int(_gu_option.get_selected_id()), "元石")
	)
	feed_row.add_child(_feed_gold_btn)

	# 汲取元石：元石蕴天地元力，抽补空窍真元（真元用于催动蛊虫/施展术法）
	var absorb_row := HBoxContainer.new()
	absorb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(absorb_row)
	_absorb_btn = _make_button("汲取元石（1块→真元+10）")
	_absorb_btn.custom_minimum_size = Vector2(240, 36)
	_absorb_btn.pressed.connect(_on_absorb)
	absorb_row.add_child(_absorb_btn)

	# 消息区
	_msg_label = Label.new()
	_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg_label.custom_minimum_size = Vector2(0, 46)
	_msg_label.add_theme_font_size_override("font_size", 15)
	_msg_label.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	box.add_child(_msg_label)

	# 按钮行
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(btn_row)

	_cultivate_btn = _make_button("打坐修炼")
	_cultivate_btn.pressed.connect(_on_cultivate)
	btn_row.add_child(_cultivate_btn)

	_advance_btn = _make_button("精进修为")
	_advance_btn.pressed.connect(_on_advance)
	btn_row.add_child(_advance_btn)

	var close_btn := _make_button("关闭")
	close_btn.pressed.connect(func(): visible = false)
	btn_row.add_child(close_btn)

func _make_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(108, 40)
	btn.add_theme_font_size_override("font_size", 16)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.14, 0.11, 0.08, 1)
	normal.set_corner_radius_all(6)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.45, 0.38, 0.22, 1)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.22, 0.17, 0.1, 1)
	hover.border_color = Color(0.85, 0.7, 0.3, 1)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.1, 0.09, 0.08, 1)
	disabled.border_color = Color(0.25, 0.24, 0.2, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal.duplicate())
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return btn

func refresh() -> void:
	var pc: Dictionary = EntityData.player_character
	if pc.is_empty():
		return
	var cult: Dictionary = pc.get("cultivation", {})
	_realm_label.text = CultivationSystem.describe(cult)
	# 资质行：按世界观分级显示（如"乙等资质·元海六成"）；悬停看死亡掉落详情（挂机池可恢复）
	var qualification: Dictionary = pc.get("qualification", {})
	_qual_label.text = QualificationSystem.text(qualification)
	_qual_label.add_theme_color_override("font_color", QualificationSystem.color(qualification))
	_qual_label.tooltip_text = QualificationSystem.text_detailed(qualification)
	var xp: int = int(pc.get("xp", 0))
	var needed: int = CultivationSystem.current_xp_needed(cult)
	_progress_bar.max_value = max(1.0, float(needed))
	_progress_bar.value = clampf(float(xp), 0.0, float(max(1, needed)))
	_xp_label.text = "修炼进度　%d / %d" % [xp, needed]
	var res: Dictionary = pc.get("resources", {})
	_res_label.text = "元石 %d　蛊虫 %d　金砂 %d" % [int(res.get("元石", 0)), int(res.get("蛊虫", 0)), int(res.get("金砂", 0))]
	_update_gu_label(pc)
	_update_gu_options(pc)
	# 汲取元石按钮状态
	var max_zy: int = InventorySystem.zhenyuan_max(pc.get("qualification", {}))
	var cur_zy: int = int(pc.get("kongqiao", {}).get("zhenyuan", 0))
	_absorb_btn.disabled = int(res.get("元石", 0)) < 1 or cur_zy >= max_zy
	_absorb_btn.tooltip_text = "汲取一块元石中的天地元力，恢复真元 10（真元 %d/%d，用于催动蛊虫与施展金道术法）" % [cur_zy, max_zy]
	# 按钮状态
	var stage: int = int(cult.get("stage", 0))
	if xp >= needed:
		_advance_btn.text = "尝试突破" if stage >= 3 else "精进修为"
		_advance_btn.disabled = false
	else:
		_advance_btn.text = "精进修为" if stage < 3 else "尝试突破"
		_advance_btn.disabled = true
	_cultivate_btn.disabled = not CultivationSystem.has_resources(res, CultivationSystem.CULTIVATE_COST)
	_cultivate_btn.tooltip_text = "消耗 1 只蛊虫 + 15 元石，修炼金气获得经验"
	_advance_btn.tooltip_text = ("经验圆满后可尝试突破，成功率 %.0f%%（含资质加成），失败折半经验" % (clampf(
		CultivationSystem.breakthrough_chance(int(cult.get("realm", 1)))
		+ QualificationSystem.breakthrough_bonus(qualification), 0.03, 0.97) * 100.0)) if stage >= 3 else "经验圆满后精进至下一阶段"

# 蛊虫背包行 + 悬停说明（品级规则：蛊师只能驾驭不超过自身转数的蛊虫）
func _update_gu_label(pc: Dictionary) -> void:
	var gu_beasts: Dictionary = pc.get("gu_beasts", {})
	if gu_beasts.is_empty():
		_gu_label.text = "蛊虫背包：无"
		_gu_label.tooltip_text = "蛊虫按转分品，蛊师只能驾驭不超过自身转数的蛊虫。可向工堂、蛊市求购。"
		return
	var parts := []
	var tip := ""
	for name in gu_beasts:
		var b: Dictionary = gu_beasts[name] if gu_beasts[name] is Dictionary else {"count": int(gu_beasts[name])}
		var count: int = int(b.get("count", 0))
		if count <= 0:
			continue
		var gu_realm: int = GuHunger.current_realm(name, b)
		var satiety: float = float(b.get("satiety", GuHunger.INIT_SATIETY))
		parts.append("%s×%d（%s）" % [name, count, GuHunger.satiety_text(satiety)])
		var realm_name := "特殊" if gu_realm <= 0 else "%d转" % gu_realm
		var base_realm := GuCatalog.realm(name)
		var drop_mark := "（自%d转跌落）" % base_realm if gu_realm < base_realm and base_realm > 0 else ""
		tip += "%s（%s%s·%s）：%s（%s）\n" % [name, realm_name, drop_mark, GuCatalog.path(name), GuCatalog.effect(name), GuCatalog.source(name)]
	_gu_label.text = "蛊虫背包：" + "　".join(parts) if parts.size() > 0 else "蛊虫背包：无"
	_gu_label.tooltip_text = tip.strip_edges()

# 喂养下拉选项（蛊名列表），保留当前选中蛊
func _update_gu_options(pc: Dictionary) -> void:
	var beasts: Dictionary = pc.get("gu_beasts", {})
	var names: Array = []
	for name in beasts:
		var b: Dictionary = beasts[name] if beasts[name] is Dictionary else {"count": int(beasts[name])}
		if int(b.get("count", 0)) > 0:
			names.append(name)
	names.sort()
	var prev := ""
	if _gu_names.size() > 0 and _gu_option.get_selected_id() >= 0:
		var idx: int = _gu_option.get_selected_id()
		if idx >= 0 and idx < _gu_names.size():
			prev = String(_gu_names[idx])
	_gu_names = names
	_gu_option.clear()
	for i in range(names.size()):
		var b: Dictionary = beasts[names[i]] if beasts[names[i]] is Dictionary else {}
		var gu_realm: int = GuHunger.current_realm(names[i], b)
		_gu_option.add_item("%s（%d转）" % [names[i], gu_realm])
	var keep := names.find(prev)
	_gu_option.select(max(0, keep))
	var has_gu: bool = names.size() > 0
	_feed_wheat_btn.disabled = not has_gu
	_feed_gold_btn.disabled = not has_gu

# 喂养当前选中蛊（蛊麦/元石），结果写入消息区
func _feed_current(index: int, item: String) -> void:
	if index < 0 or index >= _gu_names.size():
		_show_result({"msg": "没有可喂养的蛊虫"})
		return
	var r: Dictionary = GuHunger.feed(String(_gu_names[index]), item)
	_show_result(r)
	refresh()

# 汲取元石：抽补空窍真元（元石→真元，用于催动蛊虫/施展术法）
func _on_absorb() -> void:
	var r: Dictionary = PlayerCultivation.absorb_stone()
	_show_result(r)
	if r.get("ok", false) and _player_node:
		CultivationFX.cultivate_fx(_player_node, _player_path())
	refresh()

func _on_cultivate() -> void:
	if _is_busy:
		return
	_is_busy = true
	var r: Dictionary = PlayerCultivation.cultivate()
	_show_result(r)
	if r.get("ok", false) and _player_node:
		CultivationFX.cultivate_fx(_player_node, _player_path())
	refresh()
	_is_busy = false

func _on_advance() -> void:
	if _is_busy:
		return
	_is_busy = true
	var r: Dictionary = PlayerCultivation.advance()
	_show_result(r)
	if r.get("ok", false) and _player_node:
		CultivationFX.breakthrough_fx(_player_node, _player_path())
		CultivationFX.floating_text(_player_node, r.get("msg", ""))
	refresh()
	_is_busy = false

func _show_result(r: Dictionary) -> void:
	var msg: String = r.get("msg", "")
	_msg_label.text = msg
	if r.get("failed", false):
		_msg_label.add_theme_color_override("font_color", Color(1, 0.55, 0.4))
	else:
		_msg_label.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
