extends CharacterBody2D

const PATROL_SPEED := 108.0
const CHASE_SPEED := 147.0
const FIRE_INTERVAL := 0.24
const SHOOT_RANGE := 720.0
var game: Node
var alive := true
var move_target := Vector2.ZERO
var direction_timer := 0.0
var fire_timer := 0.0
var target: Node2D
var rng := RandomNumberGenerator.new()
var combat_wander_target := Vector2.ZERO
var body_polygon: Polygon2D
var speed_multiplier := 1.0
var fire_interval_multiplier := 1.0
var status_label: Label
var exclamation_timer := 0.0
var bullet_health := 3


func _ready() -> void:
	rng.randomize()
	speed_multiplier = rng.randf_range(0.75, 1.25)
	fire_interval_multiplier = rng.randf_range(0.7, 1.35)
	add_to_group("guards")
	_build_shape()
	_pick_patrol_target()
	_pick_combat_wander_target()
	game.killed.connect(_on_killed)


func _physics_process(delta: float) -> void:
	if not alive or game.game_over:
		return

	fire_timer = maxf(0.0, fire_timer - delta)
	direction_timer -= delta
	exclamation_timer = maxf(0.0, exclamation_timer - delta)

	if game.is_player_detectable() and global_position.distance_to(game.player.global_position) <= game.get_player_detection_range():
		target = game.player
	else:
		target = null

	if target != null:
		_move_toward(target.global_position, CHASE_SPEED * speed_multiplier)
		if global_position.distance_to(target.global_position) <= SHOOT_RANGE:
			_try_shoot(target.global_position)
	elif game.has_alert_started():
		if direction_timer <= 0.0 or global_position.distance_to(combat_wander_target) < 20.0:
			_pick_combat_wander_target()
		_move_toward(combat_wander_target, PATROL_SPEED * speed_multiplier)
		if is_instance_valid(game.player) and not game.player.invisible:
			_try_shoot(game.player.global_position)
	else:
		velocity = Vector2.ZERO

	if get_slide_collision_count() > 0 and target == null:
		if game.has_alert_started():
			_pick_combat_wander_target()
		else:
			_pick_patrol_target()

	rotation = 0.0
	_update_visuals()


func _build_shape() -> void:
	body_polygon = Polygon2D.new()
	body_polygon.polygon = PackedVector2Array([
		Vector2(-12.0, -12.0),
		Vector2(12.0, -12.0),
		Vector2(12.0, 12.0),
		Vector2(-12.0, 12.0)
	])
	body_polygon.color = Color(0.2, 0.45, 1.0)
	add_child(body_polygon)

	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 12.0
	collision.shape = shape
	add_child(collision)

	status_label = Label.new()
	status_label.position = Vector2(-10.0, -38.0)
	status_label.visible = false
	status_label.text = ""
	add_child(status_label)


func _pick_patrol_target() -> void:
	move_target = Vector2(
		rng.randf_range(game.EDGE_MARGIN * 1.5, game.get_room_rect().size.x - game.EDGE_MARGIN * 1.5),
		rng.randf_range(game.EDGE_MARGIN * 1.5, game.get_room_rect().size.y - game.EDGE_MARGIN * 1.5)
	)
	direction_timer = rng.randf_range(1.3, 2.4)


func _pick_combat_wander_target() -> void:
	combat_wander_target = Vector2(
		rng.randf_range(game.EDGE_MARGIN * 1.5, game.get_room_rect().size.x - game.EDGE_MARGIN * 1.5),
		rng.randf_range(game.EDGE_MARGIN * 1.5, game.get_room_rect().size.y - game.EDGE_MARGIN * 1.5)
	)
	direction_timer = rng.randf_range(0.9, 1.8)


func _move_toward(destination: Vector2, speed: float) -> void:
	var move_dir := global_position.direction_to(destination)
	velocity = move_dir * speed
	move_and_slide()


func _try_shoot(destination: Vector2) -> void:
	if fire_timer > 0.0:
		return
	fire_timer = FIRE_INTERVAL * fire_interval_multiplier
	var dir := global_position.direction_to(destination)
	game.spawn_bullet(global_position + dir * 18.0, dir, self)


func _on_killed(_victim: Node) -> void:
	if game.kill_count == 1:
		exclamation_timer = 1.0
	if game.has_alert_started():
		_pick_combat_wander_target()


func _update_visuals() -> void:
	body_polygon.color = Color(0.75, 0.85, 1.0)
	if exclamation_timer > 0.0:
		status_label.visible = true
		status_label.text = "!"
		status_label.modulate = Color(1.0, 0.92, 0.3)
	elif game.has_alert_started() and is_instance_valid(game.player) and game.player.invisible:
		status_label.visible = true
		status_label.text = "?"
		status_label.modulate = Color(0.9, 0.95, 1.0)
	else:
		status_label.visible = false

func die(killer: Node2D = null) -> void:
	if not alive:
		return
	alive = false
	game.spawn_corpse(global_position, rotation, Color(0.25, 0.5, 1.0))
	if killer != null:
		game.register_kill(self, killer)
	queue_free()


func take_bullet_hit(killer: Node2D = null) -> void:
	if not alive:
		return
	bullet_health -= 1
	if bullet_health <= 0:
		die(killer)
