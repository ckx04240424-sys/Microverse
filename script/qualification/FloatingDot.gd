extends Node2D
## FloatingDot.gd - 园中背景漂浮光点（希望蛊光的余韵，纯装饰）

var _speed := randf_range(6.0, 16.0)
var _dir := Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
var _phase := randf() * TAU
var _radius := randf_range(1.5, 3.5)

func _ready() -> void:
	z_index = -1

func _process(delta: float) -> void:
	position += _dir * _speed * delta
	# 边界反弹
	var half := Vector2(750, 470)
	if abs(position.x) > half.x or abs(position.y) > half.y:
		_dir = _dir.reflect(Vector2(
			1.0 if abs(position.x) > half.x else 0.0,
			1.0 if abs(position.y) > half.y else 0.0))
	queue_redraw()

func _draw() -> void:
	var a := 0.25 + 0.2 * sin(Time.get_ticks_msec() / 1000.0 * 2.0 + _phase)
	draw_circle(Vector2.ZERO, _radius, Color(1.0, 0.85, 0.4, a))
