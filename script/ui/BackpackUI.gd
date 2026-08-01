extends Control
## BackpackUI.gd - 三背包面板（装备栏 / 空窍 / 物品栏）
## ① 装备栏：身上穿的护体 + 手上持器，定攻防数值（出战胜负计入）
## ② 空窍：真元存量（上限=元海成数×50）+ 蛊虫三态（收空窍/拿手上/放肩上），容量=元海成数×2
## ③ 物品栏：随身之物，上限 10 格 + 额外背包×5，可穿装备

var _equip_label: Label
var _kongqiao_label: Label
var _item_label: Label
var _gu_rows: Array = []
var _msg_label: Label
var _refresh_pending := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()
	refresh()

func toggle() -> void:
	visible = not visible
	if visible:
		refresh()

# ──────────────────── 构建 UI ────────────────────
func _build_ui() -> void:
	var mask := ColorRect.new()
	mask.color = Color(0, 0, 0, 0.55)
	mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(mask)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(980, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.06, 0.04, 0.97)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_color = Color(0.75, 0.6, 0.2, 1)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 18.0
	style.content_margin_bottom = 18.0
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	# 标题行
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := Label.new()
	title.text = "身 上 · 空 窍 · 随 身"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	head.add_child(title)
	var close_btn := _make_button("关闭", Vector2(96, 38))
	close_btn.pressed.connect(func(): visible = false)
	head.add_child(close_btn)

	# 三栏
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)

	# ① 装备栏
	var equip_box := _make_column("① 身上穿的")
	row.add_child(equip_box)
	_equip_label = _make_info_label(equip_box)

	# ② 空窍
	var kq_box := _make_column("② 空窍（元海）")
	row.add_child(kq_box)
	_kongqiao_label = _make_info_label(kq_box)
	var gu_box := VBoxContainer.new()
	gu_box.add_theme_constant_override("separation", 6)
	kq_box.add_child(gu_box)
	_gu_rows = []

	# ③ 物品栏
	var item_box := _make_column("③ 随身之物")
	row.add_child(item_box)
	_item_label = _make_info_label(item_box)

	# 消息区
	_msg_label = Label.new()
	_msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg_label.custom_minimum_size = Vector2(0, 40)
	_msg_label.add_theme_font_size_override("font_size", 15)
	_msg_label.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	box.add_child(_msg_label)

func _make_column(title: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	var lab := Label.new()
	lab.text = title
	lab.add_theme_font_size_override("font_size", 19)
	lab.add_theme_color_override("font_color", Color(0.95, 0.85, 0.6))
	col.add_child(lab)
	return col

func _make_info_label(parent: Node) -> Label:
	var lab := Label.new()
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.add_theme_font_size_override("font_size", 14)
	lab.add_theme_color_override("font_color", Color(0.85, 0.82, 0.72))
	parent.add_child(lab)
	return lab

func _make_button(text: String, size: Vector2 = Vector2(120, 40)) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = size
	btn.add_theme_font_size_override("font_size", 15)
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

# ──────────────────── 刷新 ────────────────────
func refresh() -> void:
	var pc: Dictionary = EntityData.player_character
	if pc.is_empty():
		return
	_refresh_equip(pc)
	_refresh_kongqiao(pc)
	_refresh_items(pc)
	_refresh_gu_rows(pc)

func _refresh_equip(pc: Dictionary) -> void:
	var eq: Dictionary = pc.get("equipment", {})
	var stats := InventorySystem.equipment_stats()
	var lines := []
	for slot in InventorySystem.EQUIP_SLOTS:
		var name: String = String(eq.get(slot, ""))
		var slot_name := "护体" if slot == "护体" else "持器"
		if name == "":
			lines.append("%s：空" % slot_name)
			continue
		var e: Dictionary = InventorySystem.EQUIPMENT[name]
		lines.append("%s：%s（攻+%d 防+%d）" % [slot_name, name, int(e.get("atk", 0)), int(e.get("def", 0))])
	lines.append("")
	lines.append("合计：攻+%d　防+%d" % [int(stats.get("atk", 0)), int(stats.get("def", 0))])
	lines.append("战力加成会加入切磋胜负")
	_equip_label.text = "\n".join(lines)

func _refresh_kongqiao(pc: Dictionary) -> void:
	var qual: Dictionary = pc.get("qualification", {})
	var kq: Dictionary = pc.get("kongqiao", {})
	var zy: int = int(kq.get("zhenyuan", 0))
	var max_zy: int = InventorySystem.zhenyuan_max(qual)
	var used: int = InventorySystem.kongqiao_used()
	var cap: int = InventorySystem.kongqiao_capacity(qual)
	var qual_text: String = QualificationSystem.text(qual)
	_kongqiao_label.text = "%s\n真元：%d / %d（打坐可得）\n空窍容量：%d / %d 只蛊\n蛊虫可收空窍，或拿手上/放肩上" % [
		qual_text, zy, max_zy, used, cap]

func _refresh_items(pc: Dictionary) -> void:
	var inv: Dictionary = pc.get("inventory", {})
	var items: Dictionary = inv.get("items", {})
	var max_slots: int = InventorySystem.inventory_max(pc)
	var used_slots: int = InventorySystem.inventory_used(pc)
	var lines := []
	if items.is_empty():
		lines.append("空无一物")
	else:
		var names: Array = items.keys()
		names.sort()
		for n in names:
			lines.append("%s ×%d" % [n, int(items[n])])
	lines.append("")
	lines.append("格数：%d / %d" % [used_slots, max_slots])
	var bags: int = int(inv.get("extra_bags", 0))
	lines.append("额外背包：%d 个（每个 +5 格）" % bags)
	_item_label.text = "\n".join(lines)

# 蛊虫三态行（收空窍/拿手上/放肩上）
func _refresh_gu_rows(pc: Dictionary) -> void:
	# 清掉旧行
	for row in _gu_rows:
		if is_instance_valid(row):
			row.queue_free()
	_gu_rows = []
	var beasts: Dictionary = pc.get("gu_beasts", {})
	var names: Array = []
	for n in beasts:
		var b: Dictionary = beasts[n] if beasts[n] is Dictionary else {"count": int(beasts[n])}
		if int(b.get("count", 0)) > 0:
			names.append(n)
	names.sort()
	for n in names:
		var b: Dictionary = beasts[n] if beasts[n] is Dictionary else {"count": int(beasts[n])}
		var count: int = int(b.get("count", 0))
		var slot: String = InventorySystem.gu_slot(b)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var lab := Label.new()
		var slot_text: String = {"kongqiao": "空窍", "hand": "手上", "shoulder": "肩上"}.get(slot, "空窍")
		lab.text = "%s ×%d（%s）" % [n, count, slot_text]
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lab.add_theme_font_size_override("font_size", 13)
		row.add_child(lab)
		# 三态切换按钮
		for slot_key in ["kongqiao", "hand", "shoulder"]:
			if slot == slot_key:
				continue
			var slot_btn := _make_button({"kongqiao": "收", "hand": "上手", "shoulder": "上肩"}[slot_key], Vector2(46, 28))
			slot_btn.pressed.connect(func():
				var r: Dictionary = InventorySystem.set_gu_slot(n, slot_key)
				_show_msg(r)
			)
			row.add_child(slot_btn)
		(_kongqiao_label.get_parent() as VBoxContainer).add_child(row)
		_gu_rows.append(row)
		# 悬停说明
		lab.tooltip_text = "%s（%d转·%s）：%s" % [n, GuCatalog.realm(n), GuCatalog.path(n), GuCatalog.effect(n)]

func _show_msg(r: Dictionary) -> void:
	_msg_label.text = r.get("msg", "")
	if r.get("ok", false):
		_msg_label.add_theme_color_override("font_color", Color(0.5, 1, 0.5))
	else:
		_msg_label.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	refresh()
