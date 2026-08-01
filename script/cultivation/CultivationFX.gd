extends RefCounted
class_name CultivationFX
## CultivationFX.gd - 修炼特效（程序生成，无美术依赖）
## 颜色/风格按 PathSystem 流派配置驱动：color=主题色，light=亮色，一套引擎全流派通用。
## 柔光纹理用 Image 生成径向渐变缓存复用，粒子用 CPUParticles2D（GL 兼容渲染可用）。

const GOLD := Color(1.0, 0.82, 0.28)
const GOLD_LIGHT := Color(1.0, 0.93, 0.55)

static var _glow_cache: Dictionary = {}

# 生成径向渐变柔光纹理（缓存）
static func _radial_texture(size: int, color: Color) -> ImageTexture:
	var key := "%d_%s" % [size, color.to_html(false)]
	if _glow_cache.has(key):
		return _glow_cache[key]
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := size * 0.5
	for y in size:
		for x in size:
			var d: float = Vector2(x, y).distance_to(Vector2(half, half)) / half
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a *= a
			img.set_pixel(x, y, Color(color.r, color.g, color.b, a))
	var tex := ImageTexture.create_from_image(img)
	_glow_cache[key] = tex
	return tex

# 附着灵气粒子（常驻环绕，颜色随流派；可用于高境界角色）
static func attach_aura(character: Node2D, path := "金道") -> CPUParticles2D:
	var l := PathSystem.light(path)
	var p := CPUParticles2D.new()
	p.name = "CultivationAura"
	p.one_shot = false
	p.emitting = false
	p.amount = 14
	p.lifetime = 1.4
	p.texture = _radial_texture(32, l)
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.gravity = Vector2(0, -14)
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 36.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 0.8
	p.color = l
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 18.0
	p.z_index = 5
	character.add_child(p)
	return p

# 打坐修炼特效：灵气升腾（颜色随流派）
static func cultivate_fx(character: Node2D, path := "金道") -> void:
	var parent := character.get_parent()
	if parent == null:
		return
	var l := PathSystem.light(path)
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 26
	p.lifetime = 0.9
	p.texture = _radial_texture(24, l)
	p.direction = Vector2(0, -1)
	p.spread = 26.0
	p.gravity = Vector2(0, -26)
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 55.0
	p.scale_amount_min = 0.3
	p.scale_amount_max = 0.65
	p.color = l
	p.z_index = 5
	p.global_position = character.global_position + Vector2(0, -12)
	parent.add_child(p)
	_auto_free(p, 2.0)

# 突破/精进特效：光环扩散 + 粒子爆发（颜色随流派）
static func breakthrough_fx(character: Node2D, path := "金道") -> void:
	var parent := character.get_parent()
	if parent == null:
		return
	var c := PathSystem.color(path)
	var l := PathSystem.light(path)
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 60
	p.lifetime = 1.1
	p.texture = _radial_texture(32, l)
	p.direction = Vector2.ZERO
	p.spread = 180.0
	p.gravity = Vector2(0, 20)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 130.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.color = c
	p.z_index = 6
	p.global_position = character.global_position
	parent.add_child(p)
	_auto_free(p, 2.5)

	var ring := Sprite2D.new()
	ring.texture = _radial_texture(128, c)
	ring.scale = Vector2(0.3, 0.3)
	ring.modulate = Color(1, 1, 1, 0.9)
	ring.z_index = 6
	ring.global_position = character.global_position
	parent.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(4.5, 4.5), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.7)
	tw.tween_callback(ring.queue_free)

# 战斗特效：双方流派对撞（主色=攻方，辅光=守方）
static func spar_fx(a: Node2D, b: Node2D, path_a := "金道", path_b := "金道") -> void:
	var parent := a.get_parent()
	if parent == null:
		return
	var mid := (a.global_position + b.global_position) * 0.5
	var c := PathSystem.color(path_a)
	var l := PathSystem.light(path_b)
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 42
	p.lifetime = 0.8
	p.texture = _radial_texture(24, l)
	p.direction = Vector2.ZERO
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 80.0
	p.initial_velocity_max = 150.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.0
	p.color = c
	p.z_index = 6
	p.global_position = mid
	parent.add_child(p)
	_auto_free(p, 2.0)

	var ring := Sprite2D.new()
	ring.texture = _radial_texture(128, l)
	ring.scale = Vector2(0.2, 0.2)
	ring.modulate = Color(1, 1, 1, 0.8)
	ring.z_index = 6
	ring.global_position = mid
	parent.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(3.0, 3.0), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.5)
	tw.tween_callback(ring.queue_free)

# 头顶飘字（境界变化/结果提示）
static func floating_text(character: Node2D, text: String, color: Color = GOLD_LIGHT) -> void:
	var parent := character.get_parent()
	if parent == null:
		return
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 4)
	label.z_index = 10
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.global_position = character.global_position + Vector2(-60, -72)
	label.size = Vector2(120, 30)
	parent.add_child(label)
	var tw := label.create_tween()
	tw.tween_property(label, "position:y", label.position.y - 42.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 1.0).set_delay(0.4)
	tw.tween_callback(label.queue_free)

static func _auto_free(node: Node, delay: float) -> void:
	node.get_tree().create_timer(delay).timeout.connect(func():
		if is_instance_valid(node):
			node.queue_free()
	)
