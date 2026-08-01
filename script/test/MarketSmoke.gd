extends Node
## MarketSmoke.gd - 蛊市系统冒烟测试（指标函数 + 行情推进 + 交易）
## 运行：godot --headless res://script/test/MarketSmoke.tscn

var _fails := 0
var _total := 0

func _check(cond: bool, name: String) -> void:
	_total += 1
	if cond:
		print("[MarketSmoke] OK   ", name)
	else:
		_fails += 1
		push_error("[MarketSmoke] FAIL ", name)

func _approx(a: float, b: float, eps: float = 0.001) -> bool:
	return absf(a - b) < eps

func _ready() -> void:
	_test_indicators()
	_test_market()
	if _fails == 0:
		print("[MarketSmoke] MARKET PASS（%d 项全部通过）" % _total)
		get_tree().quit(0)
	else:
		push_error("[MarketSmoke] 失败 %d / %d 项" % [_fails, _total])
		get_tree().quit(1)

## 指标函数正确性（用户函数集：MA/EMA/SMA/WMA/HHV/LLV/REF/SUM/COUNT/CROSS/VAR/STD/CORR/BARSSINCE...）
func _test_indicators() -> void:
	var s: Array = [1.0, 2.0, 3.0, 4.0, 5.0]
	_check(_approx(IndicatorLib.ma(s, 5), 3.0), "MA(5)=3")
	_check(_approx(IndicatorLib.ma(s, 2), 4.5), "MA(2)=4.5")
	_check(_approx(IndicatorLib.ema(s, 3), 4.0625, 0.001), "EMA(3)")  # k=0.5: 1->2->3.5->4.25->4.625? 计算见下
	_check(_approx(IndicatorLib.sma(s, 3, 1), 3.395, 0.01), "SMA(3,1)")
	_check(_approx(IndicatorLib.wma(s, 3), (3 * 1 + 4 * 2 + 5 * 3) / 6.0), "WMA(3)")
	_check(_approx(IndicatorLib.hhv(s, 3), 5.0), "HHV(3)=5")
	_check(_approx(IndicatorLib.llv(s, 3), 3.0), "LLV(3)=3")
	_check(_approx(IndicatorLib.ref(s, 2), 3.0), "REF(2)=3")
	_check(is_nan(IndicatorLib.ref(s, 10)), "REF 越界=NAN")
	_check(_approx(IndicatorLib.sum(s, 3), 12.0), "SUM(3)=12")
	_check(IndicatorLib.sumbars(s, 12.0) == 3, "SUMBARS(12)=3")
	_check(IndicatorLib.sumbars(s, 99.0) == -1, "SUMBARS 不足=-1")
	# 条件类
	var cond: Array = [0.0, 1.0, 0.0, 1.0, 0.0]
	_check(IndicatorLib.count(cond, 5) == 2, "COUNT=2")
	_check(IndicatorLib.exist(cond, 2), "EXIST")
	_check(not IndicatorLib.every(cond, 5), "EVERY=false")
	_check(IndicatorLib.every([1.0, 1.0, 1.0], 3), "EVERY=true")
	_check(IndicatorLib.barssince(cond) == 1, "BARSSINCE=1")
	_check(IndicatorLib.barslast(cond) == 1, "BARSLAST=1")
	_check(IndicatorLib.barcount(s) == 5, "BARSCOUNT=5")
	# CROSS
	_check(IndicatorLib.cross([1.0, 2.0, 3.0], [3.0, 3.0, 2.0]), "CROSS 上穿")
	_check(not IndicatorLib.cross([1.0, 2.0, 3.0], [1.0, 2.0, 3.0]), "CROSS 未上穿")
	_check(IndicatorLib.between(2.0, 1.0, 3.0), "BETWEEN")
	_check(not IndicatorLib.last(cond, 1), "LAST(1)=false")
	_check(IndicatorLib.last([1.0, 1.0, 1.0, 1.0, 1.0], 3), "LAST(3)=true")
	# 统计
	_check(_approx(IndicatorLib.var_p(s, 5), 2.0), "VAR=2")
	_check(_approx(IndicatorLib.std(s, 5), sqrt(2.0)), "STD=sqrt2")
	_check(_approx(IndicatorLib.corr(s, s, 5), 1.0), "CORR 自相关=1")
	_check(_approx(IndicatorLib.corr(s, [5.0, 4.0, 3.0, 2.0, 1.0], 5), -1.0), "CORR 反相关=-1")
	_check(_approx(IndicatorLib.cov(s, s, 5), 2.0), "COV=2")
	# 数学
	_check(_approx(IndicatorLib.ma_series(s, 3)[4], 4.0), "MA 序列末值")
	_check(is_nan(IndicatorLib.ma_series(s, 3)[1]), "MA 序列前导 NAN")

## 蛊市运行（行情推进 + 交易 + 账户）
func _test_market() -> void:
	# 重置账户（防止存档残留影响断言）
	GuMarket.account = {"cash": 200.0, "holdings": {"gu": 3, "jinsha": 5, "ore": 0, "wheat": 0, "herb": 0}}
	_check(GuMarket.instruments.size() == 5, "5 个品种注册")
	var ok := true
	for id in GuMarket.instruments:
		if GuMarket.instruments[id].bars.size() != 60:
			ok = false
	_check(ok, "每品种 60 根历史行情")

	# 行情字段（OPEN/HIGH/LOW/CLOSE/VOL/AMOUNT）
	var q: Dictionary = GuMarket.quote("gu")
	_check(q.has("open") and q.has("high") and q.has("low") and q.has("close") \
		and q.has("vol") and q.has("amount") and q.has("date"), "quote 字段齐全")

	# 推进 30 天（on_bar）
	var received := [false]
	GuMarket.on_bar.connect(func(): received[0] = true)
	for i in range(30):
		GuMarket.advance_day()
	_check(received[0], "on_bar 信号触发")
	_check(GuMarket.instruments["gu"].bars.size() == 90, "推进 30 天后 90 根")
	_check(GuMarket.day == 90, "游戏日=90")

	# 指标应用到真实行情
	var closes: Array = GuMarket.closes("gu")
	_check(closes.size() == 90, "closes 序列 90")
	_check(not is_nan(IndicatorLib.ma(closes, 5)), "行情 MA5 可算")

	# 交易：买入
	var cash0: float = GuMarket.account["cash"]
	var held0: int = GuMarket.account["holdings"]["gu"]
	var r: Dictionary = GuMarket.buy("gu", 1)
	_check(r.get("ok", false), "买入 1 只蛊虫成功")
	_check(_approx(GuMarket.account["cash"], cash0 - float(r["cost"])), "买入扣元石")
	_check(GuMarket.account["holdings"]["gu"] == held0 + 1, "买入加持仓")

	# 交易：余额不足
	var r2: Dictionary = GuMarket.buy("gu", 9999)
	_check(not r2.get("ok", false), "余额不足拒绝")

	# 交易：卖出
	var held1: int = GuMarket.account["holdings"]["gu"]
	var r3: Dictionary = GuMarket.sell("gu", 1)
	_check(r3.get("ok", false), "卖出 1 只蛊虫成功")
	_check(GuMarket.account["holdings"]["gu"] == held1 - 1, "卖出减持仓")

	# 交易：持仓不足
	var r4: Dictionary = GuMarket.sell("gu", 9999)
	_check(not r4.get("ok", false), "持仓不足拒绝")

	# 账户
	var acc: Dictionary = GuMarket.get_accounts()
	_check(_approx(acc["total_assets"], acc["cash"] + acc["market_value"]), "总资产=现金+市值")
	_check(int(acc["holdings"]["gu"]) == held0, "持仓回归初始")

	# 事件冲击（预留接口）
	var p0: float = GuMarket.price_of("gu")
	GuMarket.shock("gu", 0.1)
	_check(GuMarket.price_of("gu") > p0, "事件冲击抬价 10%")
