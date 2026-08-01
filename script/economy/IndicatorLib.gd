class_name IndicatorLib
## IndicatorLib.gd - 指标函数库（静态工具类）
## 对应玩家提供的量化行情函数集：MA/EMA/SMA/WMA、HHV/LLV、REF/REFX、SUM/SUMBARS、
## COUNT/CROSS/BETWEEN/EXIST/EVERY/LAST、VAR/STD/CORR/COV、BARSSINCE/BARSLAST/BARSCOUNT 等。
## 约定：序列统一为 Array（float 数值）；标量函数返回 float，数据不足返回 NAN；
##       序列函数返回 Array，前 N-1 位为 NAN（历史不足）。

## ---------------- 移动平均 ----------------

## MA(X,N)：N 周期简单移动平均（当前值）
static func ma(s: Array, n: int) -> float:
	if n <= 0 or s.size() < n:
		return NAN
	var total := 0.0
	for i in range(s.size() - n, s.size()):
		total += float(s[i])
	return total / n

## MA 序列
static func ma_series(s: Array, n: int) -> Array:
	var out: Array = []
	for i in range(s.size()):
		if i + 1 < n:
			out.append(NAN)
		else:
			var total := 0.0
			for j in range(i - n + 1, i + 1):
				total += float(s[j])
			out.append(total / n)
	return out

## EMA(X,N)：N 周期指数移动平均（当前值），系数 2/(N+1)
static func ema(s: Array, n: int) -> float:
	if n <= 0 or s.is_empty():
		return NAN
	var k := 2.0 / (n + 1)
	var e := float(s[0])
	for i in range(1, s.size()):
		e = float(s[i]) * k + e * (1.0 - k)
	return e

## EMA 序列
static func ema_series(s: Array, n: int) -> Array:
	if n <= 0 or s.is_empty():
		return []
	var k := 2.0 / (n + 1)
	var e := float(s[0])
	var out: Array = [e]
	for i in range(1, s.size()):
		e = float(s[i]) * k + e * (1.0 - k)
		out.append(e)
	return out

## SMA(X,N,M)：通达信平滑均线 Y=(M*X+(N-M)*Y')/N，首值=X[0]
static func sma(s: Array, n: int, m: int = 1) -> float:
	if n <= 0 or s.is_empty():
		return NAN
	var y := float(s[0])
	for i in range(1, s.size()):
		y = (m * float(s[i]) + (n - m) * y) / n
	return y

## WMA(X,N)：加权移动平均（权重 1..N）
static func wma(s: Array, n: int) -> float:
	if n <= 0 or s.size() < n:
		return NAN
	var wsum := 0.0
	var total := 0.0
	for i in range(s.size() - n, s.size()):
		var w := float(i - (s.size() - n) + 1)
		total += float(s[i]) * w
		wsum += w
	return total / wsum

## ---------------- 高低点 / 引用 / 累计 ----------------

## HHV(X,N)：N 周期最高值
static func hhv(s: Array, n: int) -> float:
	if n <= 0 or s.size() < n:
		return NAN
	var best := -INF
	for i in range(s.size() - n, s.size()):
		best = max(best, float(s[i]))
	return best

## LLV(X,N)：N 周期最低值
static func llv(s: Array, n: int) -> float:
	if n <= 0 or s.size() < n:
		return NAN
	var best := INF
	for i in range(s.size() - n, s.size()):
		best = min(best, float(s[i]))
	return best

## REF(X,N)：N 周期前的值
static func ref(s: Array, n: int) -> float:
	if n < 0 or s.size() - 1 - n < 0:
		return NAN
	return float(s[s.size() - 1 - n])

## REFX(X,N)：N 周期后的值（未来函数，仅对已生成的完整序列可取）
static func refx(s: Array, n: int) -> float:
	if n < 0 or s.size() - 1 + n >= s.size():
		return NAN
	return float(s[s.size() - 1 + n])

## SUM(X,N)：N 周期累加和
static func sum(s: Array, n: int) -> float:
	if n <= 0 or s.size() < n:
		return NAN
	var total := 0.0
	for i in range(s.size() - n, s.size()):
		total += float(s[i])
	return total

## SUMBARS(X,A)：从当前往前累加，达到 A 所需周期数（不足返回 -1）
static func sumbars(s: Array, a: float) -> int:
	if s.is_empty():
		return -1
	var total := 0.0
	for i in range(s.size() - 1, -1, -1):
		total += float(s[i])
		if total >= a:
			return s.size() - 1 - i + 1
	return -1

## ---------------- 逻辑 / 条件 ----------------

## COUNT(X,N)：N 周期内满足条件（值 > 0）的次数
static func count(s: Array, n: int) -> int:
	if n <= 0 or s.size() < n:
		return 0
	var c := 0
	for i in range(s.size() - n, s.size()):
		if float(s[i]) > 0.0:
			c += 1
	return c

## CROSS(A,B)：A 上穿 B（昨 A<=昨 B 且 今 A>今 B）
static func cross(a: Array, b: Array) -> bool:
	if a.size() < 2 or b.size() < 2:
		return false
	return float(a[a.size() - 2]) <= float(b[b.size() - 2]) \
		and float(a[a.size() - 1]) > float(b[b.size() - 1])

## BETWEEN(A,B,C)：A 介于 B 与 C 之间（含边界）
static func between(a: float, b: float, c: float) -> bool:
	return a >= min(b, c) and a <= max(b, c)

## EXIST(X,N)：N 周期内存在满足条件
static func exist(s: Array, n: int) -> bool:
	if n <= 0:
		return false
	for i in range(max(0, s.size() - n), s.size()):
		if float(s[i]) > 0.0:
			return true
	return false

## EVERY(X,N)：N 周期内全部满足条件
static func every(s: Array, n: int) -> bool:
	if n <= 0 or s.size() < n:
		return false
	for i in range(s.size() - n, s.size()):
		if float(s[i]) <= 0.0:
			return false
	return true

## LAST(X,A,B)：从 A 周期前至 B 周期前持续满足（B 默认 0 = 当前）
static func last(s: Array, a: int, b: int = 0) -> bool:
	if a < b or s.size() - 1 - a < 0:
		return false
	for i in range(s.size() - 1 - a, s.size() - b):
		if float(s[i]) <= 0.0:
			return false
	return true

## ---------------- 统计 ----------------

## VAR(X,N)：总体方差
static func var_p(s: Array, n: int) -> float:
	if n <= 0 or s.size() < n:
		return NAN
	var m := ma(s, n)
	var total := 0.0
	for i in range(s.size() - n, s.size()):
		var d := float(s[i]) - m
		total += d * d
	return total / n

## STD(X,N)：标准差
static func std(s: Array, n: int) -> float:
	var v := var_p(s, n)
	if is_nan(v):
		return NAN
	return sqrt(v)

## COV(A,B,N)：协方差（总体）
static func cov(a: Array, b: Array, n: int) -> float:
	if n <= 0 or a.size() < n or b.size() < n:
		return NAN
	var ma_ := ma(a, n)
	var mb_ := ma(b, n)
	var total := 0.0
	for i in range(a.size() - n, a.size()):
		total += (float(a[i]) - ma_) * (float(b[i]) - mb_)
	return total / n

## CORR(A,B,N)：相关系数
static func corr(a: Array, b: Array, n: int) -> float:
	var sa := std(a, n)
	var sb := std(b, n)
	if is_nan(sa) or is_nan(sb) or sa == 0.0 or sb == 0.0:
		return NAN
	return cov(a, b, n) / (sa * sb)

## ---------------- 周期 / 其它 ----------------

## BARSSINCE(X)：第一次满足条件距当前的周期数（成立当根=0，从未成立返回 -1）
static func barssince(s: Array) -> int:
	for i in range(s.size() - 1, -1, -1):
		if float(s[i]) > 0.0:
			return s.size() - 1 - i
	return -1

## BARSLAST(X)：最近一次满足条件距当前的周期数（同 barssince 语义）
static func barslast(s: Array) -> int:
	return barssince(s)

## BARSCOUNT(X)：序列有效（非 NAN）周期数
static func barcount(s: Array) -> int:
	if s.is_empty():
		return 0
	for i in range(s.size()):
		var v = s[i]
		if v != null and not (typeof(v) == TYPE_FLOAT and is_nan(v)):
			return s.size() - i
	return 0
