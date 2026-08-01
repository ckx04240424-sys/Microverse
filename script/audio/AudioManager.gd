extends Node
## AudioManager.gd - 音效与背景音乐（Autoload，程序合成，无外部素材）
## 全部音效/BGM 运行时用 AudioStreamWAV 合成（16-bit PCM，22050Hz 单声道）：
##   SFX：click 点击 / meditate 打坐 / hit 受击 / swing 挥击 / kill 毙命 / coin 交易 / levelup 进阶 / alert 通报
##   BGM：8 秒循环古风氛围铺底（Am-F-C-G 和弦垫 + 高音钟磬点缀），启动即循环
## 全局钩子：所有 Button 自动接点击音（node_added）。

const MIX_RATE := 22050

var _sfx_player: AudioStreamPlayer
var _bgm_player: AudioStreamPlayer
var _cache: Dictionary = {}   # SFX 名 -> AudioStreamWAV（首次合成后缓存）
var _played_log: Array = []   # 最近播放的 SFX 名（调试/测试用，环形 20 条）

func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxPlayer"
	_sfx_player.max_polyphony = 8
	add_child(_sfx_player)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BgmPlayer"
	add_child(_bgm_player)
	# 任意按钮自动接点击音
	get_tree().node_added.connect(_on_node_added)
	play_bgm()
	print("[AudioManager] 程序合成音效就绪（8 种 SFX + 循环 BGM）")

# ==================== 播放 ====================
func _on_node_added(node: Node) -> void:
	if node is Button:
		node.pressed.connect(func(): play_sfx("click"))

func play_sfx(name: String) -> void:
	if not _cache.has(name):
		var stream := _synth(name)
		if stream == null:
			return
		_cache[name] = stream
	_played_log.append(name)
	if _played_log.size() > 20:
		_played_log.pop_front()
	_sfx_player.stream = _cache[name]
	_sfx_player.play()

func play_bgm() -> void:
	if _bgm_player.stream == null:
		_bgm_player.stream = _synth_bgm()
	if not _bgm_player.playing:
		_bgm_player.play()

func stop_bgm() -> void:
	_bgm_player.stop()

# ==================== 合成分发 ====================
func _synth(name: String) -> AudioStreamWAV:
	match name:
		"click": return _tone(1200.0, 0.06, 0.30, [[2.0, 0.3]])
		"meditate": return _tone(523.25, 0.55, 0.28, [[1.5, 0.35], [2.0, 0.18]])
		"hit": return _synth_hit()
		"swing": return _synth_swing()
		"kill": return _synth_kill()
		"coin": return _synth_coin()
		"levelup": return _synth_arpeggio()
		"alert": return _synth_alert()
	return null

# ==================== 基础合成 ====================
# 单音（正弦 + 泛音列，快起音 + 指数衰减）
func _tone(freq: float, dur: float, vol: float, harmonics: Array = [], attack := 0.004) -> AudioStreamWAV:
	var n: int = int(MIX_RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t: float = float(i) / MIX_RATE
		var env: float = _envelope(t, dur, attack)
		var s: float = sin(TAU * freq * t)
		for h in harmonics:
			s += float(h[1]) * sin(TAU * float(h[0]) * freq * t)
		s *= env * vol
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav(data, false)

func _envelope(t: float, dur: float, attack: float) -> float:
	var a := clampf(t / maxf(attack, 0.001), 0.0, 1.0)
	var decay := exp(-4.0 * t / maxf(dur, 0.001))
	return a * decay

# 受击：低频闷响 + 噪声尾
func _synth_hit() -> AudioStreamWAV:
	var dur := 0.2
	var n: int = int(MIX_RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t: float = float(i) / MIX_RATE
		var env := _envelope(t, dur, 0.002)
		var s: float = sin(TAU * 95.0 * t) * env * 0.5
		s += randf_range(-1.0, 1.0) * env * 0.30 * exp(-16.0 * t)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav(data, false)

# 挥击：中段最响的噪声扫过
func _synth_swing() -> AudioStreamWAV:
	var dur := 0.14
	var n: int = int(MIX_RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t: float = float(i) / MIX_RATE
		var env: float = sin(PI * clampf(t / dur, 0.0, 1.0))
		var s: float = randf_range(-1.0, 1.0) * env * 0.22
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav(data, false)

# 毙命：下坠低频 + 噪声
func _synth_kill() -> AudioStreamWAV:
	var dur := 0.4
	var n: int = int(MIX_RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t: float = float(i) / MIX_RATE
		var pos: float = clampf(t / dur, 0.0, 1.0)
		var env := _envelope(t, dur, 0.003)
		var s: float = sin(TAU * (160.0 - 110.0 * pos) * t) * env * 0.55
		s += randf_range(-1.0, 1.0) * env * 0.18 * exp(-10.0 * t)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav(data, false)

# 交易入账：两短一高一低叮咚
func _synth_coin() -> AudioStreamWAV:
	var seg := 0.09
	var n: int = int(MIX_RATE * seg * 2.0)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t: float = float(i) / MIX_RATE
		var pos: float = t / seg
		var seg_idx := int(pos)
		var lt: float = t - float(seg_idx) * seg
		var f: float = 1318.5 if seg_idx == 0 else 1760.0
		var env := _envelope(lt, seg, 0.003)
		var s: float = sin(TAU * f * t) * env * 0.35
		s += sin(TAU * f * 2.0 * t) * env * 0.12
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav(data, false)

# 进阶：上行的四音琶音
func _synth_arpeggio() -> AudioStreamWAV:
	var notes := [523.25, 659.26, 783.99, 1046.5]
	var step := 0.12
	var n: int = int(MIX_RATE * step * float(notes.size()))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t: float = float(i) / MIX_RATE
		var idx: int = mini(int(t / step), notes.size() - 1)
		var lt: float = t - float(idx) * step
		var f: float = float(notes[idx])
		var env := _envelope(lt, step, 0.003)
		var s: float = sin(TAU * f * t) * env * 0.32
		s += sin(TAU * f * 2.0 * t) * env * 0.10
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav(data, false)

# 通报：双音警示
func _synth_alert() -> AudioStreamWAV:
	var notes := [660.0, 880.0]
	var step := 0.12
	var n: int = int(MIX_RATE * step * 2.0)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t: float = float(i) / MIX_RATE
		var idx: int = int(t / step)
		var lt: float = t - float(idx) * step
		var f: float = float(notes[idx])
		var env := _envelope(lt, step, 0.003)
		var s: float = sin(TAU * f * t) * env * 0.30
		s += sin(TAU * f * 3.0 * t) * env * 0.15
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav(data, false)

# ==================== 背景音乐 ====================
# 8 秒循环：Am-F-C-G 和弦垫（各 2 秒，段首尾交叉淡化避免爆音）+ 低音 Drone + 高音钟磬点缀
func _synth_bgm() -> AudioStreamWAV:
	var dur := 8.0
	var seg := 2.0
	var n: int = int(MIX_RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var chords := [
		[220.0, 261.63, 329.63],   # Am
		[174.61, 220.0, 261.63],   # F
		[261.63, 329.63, 392.0],   # C
		[196.0, 246.94, 293.66],   # G
	]
	for i in n:
		var t: float = float(i) / MIX_RATE
		var seg_idx: int = int(t / seg) % 4
		var lt: float = t - float(int(t / seg)) * seg
		var chord: Array = chords[seg_idx]
		var env := _seg_env(lt, seg)
		var s: float = sin(TAU * 110.0 * t) * 0.10   # 低音 Drone（A2）
		for f in chord:
			s += sin(TAU * float(f) * t) * 0.16
			s += sin(TAU * float(f) * 2.0 * t) * 0.05
		s *= env
		# 段首钟磬点缀（高音）
		var bell_f: float = 659.26 if seg_idx % 2 == 0 else 880.0
		if lt < 0.8:
			s += sin(TAU * bell_f * t) * exp(-5.0 * lt) * 0.10
		s *= 0.7
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav(data, true)

# 段内淡入淡出（首尾各 0.4s）
func _seg_env(lt: float, seg: float) -> float:
	var fade := 0.4
	var a := clampf(lt / fade, 0.0, 1.0)
	var b := clampf((seg - lt) / fade, 0.0, 1.0)
	return minf(a, b)

# ==================== 封装 ====================
func _wav(data: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = MIX_RATE
	s.stereo = false
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = data.size() / 2
	return s
