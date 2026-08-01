extends CharacterBody2D
## BeastController.gd - 野兽控制（兽潮兽群）
## 兽潮期间在野外地图生成：游荡 + 玩家靠近追击 + 近身撕咬玩家。
## 被玩家击杀后由 CombatDirector 判野兽分支 → BeastManager 累计剿灭数。
## 外观：默认复用现有角色精灵帧（AnimatedSprite2D 子节点）；
##       品种专属精灵表生成后（asset/characters/beasts/<品种>.png）在 _ready 自动替换。

var realm := 1        # 野兽修为（决定血量/战力/防御，生成时写入）
var speed := 70.0
var is_king := false  # 万兽王（四转·兽潮头领，体型略大/血更多）
var base_species := "" # 品种（野狼/黑风兽/…，生成时写入，用于挂专属精灵表）

const SHEET_DIR := "res://asset/characters/beasts/"
const SHEET_NAMES := {"野狼": "wolf", "黑风兽": "dark_wind", "铁背熊": "bear", "荒原豹": "leopard", "岩猪": "boar", "雪狐": "fox"}

var _wander_dir := Vector2.ZERO
var _wander_timer := 0.0
var _attack_cd := 0.0
var _hp_bar: ProgressBar = null

func _ready():
	add_to_group("beast")
	add_to_group("character")   # 玩家 J 键按 group 命中
	_create_hp_bar()
	_wander_timer = randf_range(0.5, 2.0)
	_swap_beast_sprite()

# 品种专属兽形精灵表：与角色表同布局（6列x4行 32x64 帧，行序 下/上/左/右，每行 6 帧行走），
# 用户 GPT Image 出图 + 切格工具处理后放入 asset/characters/beasts/<品种>.png 即生效；未生成时回退角色精灵。
func _swap_beast_sprite() -> void:
	var sheet_file: String = SHEET_NAMES.get(base_species, "")
	if sheet_file == "" or not ResourceLoader.exists(SHEET_DIR + sheet_file + ".png"):
		return
	var tex: Texture2D = load(SHEET_DIR + sheet_file + ".png")
	if tex == null:
		return
	var spr := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if spr == null:
		return
	var sf := SpriteFrames.new()
	var dirs := ["down", "up", "left", "right"]
	for r in 4:
		var d: String = dirs[r]
		var y := r * 64
		var idle_tex := AtlasTexture.new()
		idle_tex.atlas = tex
		idle_tex.region = Rect2(0, y, 32, 64)
		sf.add_animation("idle_" + d)
		sf.set_animation_loop("idle_" + d, true)
		sf.add_frame("idle_" + d, idle_tex)
		sf.add_animation("run_" + d)
		sf.set_animation_loop("run_" + d, true)
		for c in 6:
			var f := AtlasTexture.new()
			f.atlas = tex
			f.region = Rect2(c * 32, y, 32, 64)
			sf.add_frame("run_" + d, f)
	spr.sprite_frames = sf
	spr.play("idle_down")

func _physics_process(delta):
	var player := _nearest_player()
	if player != null:
		var to_player: Vector2 = player.global_position - global_position
		var dist: float = to_player.length()
		if dist < 200.0:
			# 追击玩家（兽潮凶性：嗅到生人气息即扑）
			_wander_dir = to_player.normalized()
			_wander_timer = 0.0
			velocity = _wander_dir * speed
		else:
			_wander(delta)
			velocity = _wander_dir * speed
		# 近身撕咬
		_attack_cd -= delta
		if dist < 30.0 and _attack_cd <= 0.0:
			_attack_cd = 1.2
			CombatDirector.beast_attack_player(self, player)
	else:
		_wander(delta)
		velocity = _wander_dir * speed

	_update_anim()
	move_and_slide()
	_update_hp_bar()

# 随机游荡：每 1.5~4 秒换一个方向走 1~2 秒
func _wander(delta: float) -> void:
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_dir = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
		_wander_timer = randf_range(1.5, 4.0)
		# 偶尔原地停驻（概率小，避免全场僵尸走）
		if randf() < 0.15:
			_wander_dir = Vector2.ZERO

func _nearest_player() -> Node2D:
	if EntityData.player_character.is_empty():
		return null
	var pname: String = String(EntityData.player_character.get("name", ""))
	if pname == "":
		return null
	for c in get_tree().get_nodes_in_group("character"):
		if c.name == pname:
			return c
	return null

func _update_anim() -> void:
	var spr := get_node_or_null("AnimatedSprite2D")
	if spr == null:
		return
	if velocity.length_squared() < 1.0:
		spr.play("idle_" + _facing)
	else:
		if abs(velocity.x) > abs(velocity.y):
			if velocity.x > 0:
				spr.play("run_right")
				_face("right")
			else:
				spr.play("run_left")
				_face("left")
		else:
			if velocity.y > 0:
				spr.play("run_down")
				_face("down")
			else:
				spr.play("run_up")
				_face("up")

var _facing := "down"
func _face(d: String) -> void:
	_facing = d

func facing_direction() -> String:
	return _facing

# 头顶血条（血量不满时显示；野兽血条红色）
func _create_hp_bar() -> void:
	_hp_bar = ProgressBar.new()
	_hp_bar.name = "HPBar"
	_hp_bar.custom_minimum_size = Vector2(38, 5)
	_hp_bar.show_percentage = false
	_hp_bar.position = Vector2(-19, -58)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.05, 0.05, 0.85)
	bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.9, 0.15, 0.1, 0.95)
	fill.set_corner_radius_all(2)
	_hp_bar.add_theme_stylebox_override("background", bg)
	_hp_bar.add_theme_stylebox_override("fill", fill)
	add_child(_hp_bar)

func _update_hp_bar() -> void:
	if _hp_bar == null:
		return
	var mh: int = CombatDirector.max_hp_of(name)
	var hp: int = CombatDirector.current_hp(name)
	_hp_bar.max_value = maxf(1.0, float(mh))
	_hp_bar.value = float(hp)
	_hp_bar.visible = hp < mh
