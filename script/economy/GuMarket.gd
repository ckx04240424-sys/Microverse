extends Node
## GuMarket.gd - 天宝城蛊市交易所（Autoload，单机/房主权威）
## 多商品蛊市：蛊虫/金砂/铁矿石/蛊麦/药材 各有一条日 K 线行情序列。
## 行情推进：游戏日结算（on_bar），价格 = 均值回归 + 随机扰动 + 事件冲击（预留）。
## 交易：玩家 buy/sell 按最新收盘价成交，账户 = 元石现金 + 各商品持仓。
## 对应玩家提供的函数集：OPEN/HIGH/LOW/CLOSE/VOL/AMOUNT（K 线字段）、
## buy/sell/get_accounts/subscribe、on_init/on_tick/on_bar（生命周期回调）。

signal on_bar                      # 每日结算完成（行情推进一根）
signal on_tick(instrument_id: String, price: float)  # 实时报价（预留，可做盯盘）

## K 线（对应 OPEN/HIGH/LOW/CLOSE/VOL/AMOUNT/DATE）
class Bar:
	var date: int = 0      # 游戏日序号
	var open: float = 0.0
	var high: float = 0.0
	var low: float = 0.0
	var close: float = 0.0
	var vol: int = 0       # 成交量
	var amount: float = 0.0  # 成交额

	func to_dict() -> Dictionary:
		return {"date": date, "open": open, "high": high, "low": low,
			"close": close, "vol": vol, "amount": amount}

## 交易品种
class Instrument:
	var id: String = ""
	var name: String = ""
	var unit: String = "只"
	var base_price: float = 1.0    # 基准价（均值回归锚点）
	var volatility: float = 0.04   # 日波动率
	var bars: Array = []           # Array[Bar]

	func price() -> float:
		if bars.is_empty():
			return base_price
		return bars[-1].close

	func change_pct() -> float:    # 较昨收涨跌幅
		if bars.size() < 2 or bars[-2].close == 0.0:
			return 0.0
		return (bars[-1].close - bars[-2].close) / bars[-2].close

## 商品注册表：id -> {name, unit, base, volatility}
const INSTRUMENTS := {
	"gu":     {"name": "蛊虫",   "unit": "只", "base": 30.0, "vol": 0.04},
	"jinsha": {"name": "金砂",   "unit": "两", "base": 12.0, "vol": 0.05},
	"ore":    {"name": "铁矿石", "unit": "块", "base": 5.0,  "vol": 0.06},
	"wheat":  {"name": "蛊麦",   "unit": "石", "base": 3.0,  "vol": 0.05},
	"herb":   {"name": "药材",   "unit": "份", "base": 8.0,  "vol": 0.07},
}

const HISTORY_BARS := 60   # 初始历史 K 线数
const HISTORY_STEP := 0.03 # 历史生成步长（初始价格扰动）

var instruments: Dictionary = {}  # id -> Instrument
var day: int = 0                  # 当前游戏日
var _subscribers: Array = []      # [Callable]

# 玩家账户：元石现金 + 各商品持仓
var account: Dictionary = {
	"cash": 200.0,
	"holdings": {"gu": 3, "jinsha": 5, "ore": 0, "wheat": 0, "herb": 0},
}

func _ready() -> void:
	on_init()

## on_init：初始化市场（注册商品 + 生成历史行情 + 恢复账户存档）
func on_init() -> void:
	for id in INSTRUMENTS:
		var cfg: Dictionary = INSTRUMENTS[id]
		var inst: Instrument = Instrument.new()
		inst.id = id
		inst.name = cfg["name"]
		inst.unit = cfg["unit"]
		inst.base_price = cfg["base"]
		inst.volatility = cfg["vol"]
		instruments[id] = inst
		# 生成初始历史行情
		var price := inst.base_price
		for i in range(HISTORY_BARS):
			var bar: Bar = Bar.new()
			bar.date = i + 1
			bar.open = price
			bar.close = price * (1.0 + randf_range(-HISTORY_STEP, HISTORY_STEP))
			bar.close = max(0.05, bar.close)
			bar.high = max(bar.open, bar.close) * (1.0 + randf_range(0.0, inst.volatility))
			bar.low = min(bar.open, bar.close) * (1.0 - randf_range(0.0, inst.volatility))
			bar.low = max(0.01, bar.low)
			bar.vol = randi_range(50, 500)
			bar.amount = bar.vol * (bar.open + bar.high + bar.low + bar.close) / 4.0
			inst.bars.append(bar)
			price = bar.close
	day = HISTORY_BARS
	_load_account()
	print("[GuMarket] 蛊市初始化完成：5 个品种，%d 根历史行情，账户元石 %.0f" % [HISTORY_BARS, account["cash"]])

## subscribe：订阅行情（id 为空则订阅全部，每次结算触发）
func subscribe(callback: Callable) -> void:
	_subscribers.append(callback)

## on_bar：每日结算，所有商品推进一根 K 线（含蛊虫饱食结算）
func advance_day() -> void:
	day += 1
	for id in instruments:
		var inst: Instrument = instruments[id]
		inst.bars.append(_next_bar(inst))
		emit_signal("on_tick", id, inst.price())
	emit_signal("on_bar")
	var hunger = get_node_or_null("/root/GuHunger")
	if hunger:
		hunger.settle_day()
	# 天宝历推进：兽潮/随机事件与行情同频结算
	var events = get_node_or_null("/root/EventSystem")
	if events:
		events.advance_day()

## 生成下一根 K 线（均值回归 + 随机扰动）
func _next_bar(inst: Instrument) -> Bar:
	var prev: float = inst.price()
	# 均值回归：偏离基准价越多，回拉力越大
	var drift := (inst.base_price - prev) / inst.base_price * 0.01
	var shock := randf_range(-1.0, 1.0) * inst.volatility
	var close: float = max(0.05, prev * (1.0 + drift + shock))
	var bar: Bar = Bar.new()
	bar.date = day
	bar.open = max(0.05, prev * (1.0 + randf_range(-0.01, 0.01)))
	bar.high = max(bar.open, close) * (1.0 + randf_range(0.0, inst.volatility))
	bar.low = max(0.01, min(bar.open, close) * (1.0 - randf_range(0.0, inst.volatility)))
	bar.vol = randi_range(60, 600)
	bar.amount = bar.vol * (bar.open + bar.high + bar.low + bar.close) / 4.0
	bar.close = close
	return bar

## quote：查询品种最新行情（对应 OPEN/HIGH/LOW/CLOSE/VOL/AMOUNT/DATE）
func quote(id: String) -> Dictionary:
	if not instruments.has(id):
		return {}
	var inst: Instrument = instruments[id]
	if inst.bars.is_empty():
		return {}
	return inst.bars[-1].to_dict()

## closes：取品种收盘价序列（供指标函数用，如 MA/EMA/HHV）
func closes(id: String) -> Array:
	if not instruments.has(id):
		return []
	var out: Array = []
	for b in instruments[id].bars:
		out.append(b.close)
	return out

## get_accounts：查询账户（元石现金 + 持仓 + 持仓市值 + 总资产）
func get_accounts() -> Dictionary:
	var holdings: Dictionary = account["holdings"]
	var market_value := 0.0
	for id in holdings:
		market_value += float(holdings[id]) * price_of(id)
	return {
		"cash": account["cash"],
		"holdings": holdings.duplicate(),
		"market_value": market_value,
		"total_assets": account["cash"] + market_value,
	}

func price_of(id: String) -> float:
	if instruments.has(id):
		return instruments[id].price()
	return 0.0

## buy：买入（按最新收盘价成交）
func buy(id: String, qty: int) -> Dictionary:
	if not instruments.has(id):
		return {"ok": false, "msg": "没有这个品种"}
	if qty <= 0:
		return {"ok": false, "msg": "数量要大于 0"}
	var price := price_of(id)
	var cost := price * qty
	if account["cash"] < cost:
		return {"ok": false, "msg": "元石不足，需要 %.0f 块，现有 %.0f 块" % [cost, account["cash"]]}
	account["cash"] -= cost
	account["holdings"][id] = int(account["holdings"].get(id, 0)) + qty
	_save_account()
	_play_coin()
	return {"ok": true, "msg": "买入 %s %d 只，花费 %.0f 块元石" % [name_of(id), qty, cost],
		"price": price, "qty": qty, "cost": cost}

## sell：卖出（按最新收盘价成交）
func sell(id: String, qty: int) -> Dictionary:
	if not instruments.has(id):
		return {"ok": false, "msg": "没有这个品种"}
	if qty <= 0:
		return {"ok": false, "msg": "数量要大于 0"}
	var held: int = int(account["holdings"].get(id, 0))
	if held < qty:
		return {"ok": false, "msg": "持仓不足，现持有 %d 只" % held}
	var price := price_of(id)
	var gain := price * qty
	account["cash"] += gain
	account["holdings"][id] = held - qty
	_save_account()
	_play_coin()
	return {"ok": true, "msg": "卖出 %s %d 只，入账 %.0f 块元石" % [name_of(id), qty, gain],
		"price": price, "qty": qty, "gain": gain}

func name_of(id: String) -> String:
	if instruments.has(id):
		return instruments[id].name
	return id

## 事件冲击（预留）：指定品种价格跳变，供任务/剧情事件调用
func shock(id: String, pct: float) -> void:
	if not instruments.has(id) or instruments[id].bars.is_empty():
		return
	var bar: Bar = instruments[id].bars[-1]
	bar.close = max(0.05, bar.close * (1.0 + pct))
	bar.high = max(bar.high, bar.close)
	print("[GuMarket] %s 受事件冲击，价格变动 %+.1f%%" % [name_of(id), pct * 100.0])

# ==================== 账户存档 ====================
const ACCOUNT_PATH := "user://gu_market_account.json"

# 交易成功提示音（AudioManager 程序合成）
func _play_coin() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am:
		am.play_sfx("coin")

func _save_account() -> void:
	var f := FileAccess.open(ACCOUNT_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(account))
		f.close()

func _load_account() -> void:
	var f := FileAccess.open(ACCOUNT_PATH, FileAccess.READ)
	if f == null:
		return
	var text := f.get_as_text()
	f.close()
	var data = JSON.parse_string(text)
	if data is Dictionary:
		account = data
		# 补默认持仓键
		for id in INSTRUMENTS:
			if not account.get("holdings", {}).has(id):
				account["holdings"][id] = 0
	print("[GuMarket] 已恢复账户存档")
