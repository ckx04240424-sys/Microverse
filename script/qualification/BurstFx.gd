extends Node2D
## BurstFx.gd - 收集希望蛊时的金色光爆（一次性的演出特效，播完自毁）

var _life := 0.6
var _phase := randf() * TAU

func _ready() -> void:
	z_index = 6

func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var t := 1.0 - _life / 0.6
	var r := 6.0 + t * 40.0
	var a := (1.0 - t) * 0.9
	draw_circle(Vector2.ZERO, r, Color(1.0, 0.9, 0.5, a * 0.3))
	draw_circle(Vector2.ZERO, r * 0.5, Color(1.0, 0.97, 0.8, a * 0.6))
	# 光线
	for i in range(8):
		var ang := _phase + float(i) / 8.0 * TAU
		var dir := Vector2(cos(ang), sin(ang))
		var len := r * 1.4 * (0.6 + 0.4 * sin(_phase + t * 6.0 + i))
		draw_line(Vector2.ZERO, dir * len, Color(1.0, 0.9, 0.55, a * 0.5), 2.0)
