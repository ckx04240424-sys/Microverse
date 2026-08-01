extends Control
## GuMarketUI.gd - 蛊市行情交易面板（纯代码构建）
## 商品列表 + K 线详情（开高低收量额 + MA 指标）+ 买卖下单 + 账户 + 日结算推进。

var _item_list: ItemList
var _detail_label: Label
var _qty_spin: SpinBox
var _account_label: Label
var _close_button: Button
var _next_day_button: Button
var _buy_button: Button
var _sell_button: Button
var _current_id: String = "gu"

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	GuMarket.on_bar.connect(_on_market_refresh)
	_refresh()

func _build_ui() -> void:
	# 半透明底板
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.size = Vector2(760, 560)
	panel.position = Vector2(-380, -280)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.05, 0.96)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.75, 0.6, 0.2, 1)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	# 标题
	var title := Label.new()
	title.text = "蛊 市 · 天宝城坊市"
	title.position = Vector2(24, 14)
	title.size = Vector2(300, 36)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	panel.add_child(title)

	# 商品列表（左）
	_item_list = ItemList.new()
	_item_list.position = Vector2(24, 60)
	_item_list.size = Vector2(240, 320)
	_item_list.add_theme_font_size_override("font_size", 16)
	_item_list.item_selected.connect(_on_item_selected)
	panel.add_child(_item_list)

	# 行情详情（右）
	_detail_label = Label.new()
	_detail_label.position = Vector2(290, 60)
	_detail_label.size = Vector2(440, 240)
	_detail_label.add_theme_font_size_override("font_size", 17)
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_detail_label)

	# 数量输入
	var qty_label := Label.new()
	qty_label.text = "数量："
	qty_label.position = Vector2(290, 320)
	qty_label.size = Vector2(60, 36)
	qty_label.add_theme_font_size_override("font_size", 16)
	panel.add_child(qty_label)
	_qty_spin = SpinBox.new()
	_qty_spin.position = Vector2(350, 320)
	_qty_spin.size = Vector2(140, 36)
	_qty_spin.min_value = 1
	_qty_spin.max_value = 999
	_qty_spin.value = 1
	panel.add_child(_qty_spin)

	# 买卖按钮
	_buy_button = _make_button(panel, "买 入", Vector2(510, 316), Vector2(100, 44), Color(0.25, 0.5, 0.25))
	_buy_button.pressed.connect(_on_buy)
	_sell_button = _make_button(panel, "卖 出", Vector2(630, 316), Vector2(100, 44), Color(0.55, 0.3, 0.22))
	_sell_button.pressed.connect(_on_sell)

	# 账户
	_account_label = Label.new()
	_account_label.position = Vector2(24, 400)
	_account_label.size = Vector2(700, 90)
	_account_label.add_theme_font_size_override("font_size", 16)
	_account_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.8))
	_account_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_account_label)

	# 下一天 / 关闭
	_next_day_button = _make_button(panel, "下一天（结算行情）", Vector2(24, 500), Vector2(200, 40), Color(0.3, 0.35, 0.5))
	_next_day_button.pressed.connect(func():
		GuMarket.advance_day()
	)
	_close_button = _make_button(panel, "关 闭", Vector2(640, 500), Vector2(96, 40), Color(0.4, 0.3, 0.3))
	_close_button.pressed.connect(func(): hide())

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
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", normal.duplicate())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(btn)
	return btn

func _on_item_selected(index: int) -> void:
	var ids: Array = GuMarket.instruments.keys()
	if index >= 0 and index < ids.size():
		_current_id = ids[index]
		_refresh()

func _on_market_refresh() -> void:
	_refresh()

func _refresh() -> void:
	_refresh_item_list()
	_refresh_detail()
	_refresh_account()

func _refresh_item_list() -> void:
	_item_list.clear()
	for id in GuMarket.instruments:
		var inst: GuMarket.Instrument = GuMarket.instruments[id]
		var pct: float = inst.change_pct() * 100.0
		_item_list.add_item("%s　%.0f 块/%s　%+.1f%%" % [inst.name, inst.price(), inst.unit, pct])

func _refresh_detail() -> void:
	var q: Dictionary = GuMarket.quote(_current_id)
	if q.is_empty():
		_detail_label.text = "暂无行情"
		return
	var closes: Array = GuMarket.closes(_current_id)
	var ma5: float = IndicatorLib.ma(closes, 5)
	var ma20: float = IndicatorLib.ma(closes, 20)
	var pct: float = 0.0
	var inst: GuMarket.Instrument = GuMarket.instruments[_current_id]
	var last_bar: GuMarket.Bar = inst.bars[-1]
	if inst.bars.size() >= 2:
		var prev: float = inst.bars[-2].close
		if prev != 0.0:
			pct = (last_bar.close - prev) / prev * 100.0
	var color := Color(0.9, 0.35, 0.3) if pct < 0 else Color(0.3, 0.8, 0.4)
	_detail_label.add_theme_color_override("font_color", color)
	_detail_label.text = "%s（第 %d 个游戏日）\n\n开 %.2f　高 %.2f　低 %.2f　收 %.2f\n成交 %d　金额 %.0f 块\n\n今日 %+.2f%%　　MA5 %.2f　　MA20 %.2f\n\nMA5 上穿 MA20（金叉）判定：%s" % [
		inst.name, q["date"],
		q["open"], q["high"], q["low"], q["close"],
		q["vol"], q["amount"],
		pct, ma5, ma20,
		"是" if IndicatorLib.cross(closes_ma(5), closes_ma(20)) else "否",
	]

func _refresh_account() -> void:
	var acc: Dictionary = GuMarket.get_accounts()
	var holdings_text := ""
	for id in acc["holdings"]:
		var qty: int = acc["holdings"][id]
		if qty > 0:
			holdings_text += "  %s×%d" % [GuMarket.name_of(id), qty]
	_account_label.text = "账户：元石 %.0f 块　持仓市值 %.0f 块　总资产 %.0f 块　持仓：%s" % [
		acc["cash"], acc["market_value"], acc["total_assets"],
		holdings_text if holdings_text != "" else "空",
	]

func closes_ma(n: int) -> Array:
	return IndicatorLib.ma_series(GuMarket.closes(_current_id), n)

func _on_buy() -> void:
	var r: Dictionary = GuMarket.buy(_current_id, int(_qty_spin.value))
	_notify(r.get("msg", ""), r.get("ok", false))
	_refresh()

func _on_sell() -> void:
	var r: Dictionary = GuMarket.sell(_current_id, int(_qty_spin.value))
	_notify(r.get("msg", ""), r.get("ok", false))
	_refresh()

func _notify(msg: String, ok: bool) -> void:
	print("[GuMarketUI] ", msg)
	# 简单提示：直接刷新账户即可，详细提示走 print
	if not ok:
		_account_label.text += "\n（%s）" % msg
