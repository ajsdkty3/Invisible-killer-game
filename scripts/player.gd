extends CharacterBody2D

const SPEED := 220.0
const ATTACK_RANGE := 34.0
const ATTACK_OFFSET := 28.0
const ATTACK_COOLDOWN := 0.24
const INVISIBILITY_DURATION := 2.0
const INVISIBLE_SHADER := preload("res://shaders/player_invisible.gdshader")

var game: Node
var alive := true
var invisible := false
var invisible_timer := 0.0
var attack_timer := 0.0
var bullet_health := 3
var body_polygon: Polygon2D
var invisible_material: ShaderMaterial
var was_invisible := false


func _ready() -> void:
	_build_shape()
	_build_camera()


func _physics_process(delta: float) -> void:
	if not alive or game.game_over:
		velocity = Vector2.ZERO
		return

	attack_timer = maxf(0.0, attack_timer - delta)
	if invisible:
		invisible_timer = maxf(0.0, invisible_timer - delta)
		if invisible_timer <= 0.0:
			invisible = false

	if invisible and not was_invisible:
		game.notify_player_became_invisible(global_position)
	was_invisible = invisible

	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = input_vec * SPEED
	move_and_slide()

	global_position = global_position.clamp(Vector2(game.EDGE_MARGIN, game.EDGE_MARGIN), game.get_room_rect().size - Vector2(game.EDGE_MARGIN, game.EDGE_MARGIN))
	look_at(get_global_mouse_position())

	if Input.is_action_just_pressed("attack") and attack_timer <= 0.0:
		attack_timer = ATTACK_COOLDOWN
		_perform_attack()

	_update_visuals()


func _build_shape() -> void:
	body_polygon = Polygon2D.new()
	body_polygon.name = "Body"
	body_polygon.polygon = PackedVector2Array([
		Vector2(0.0, -16.0),
		Vector2(12.0, 12.0),
		Vector2(-12.0, 12.0)
	])
	body_polygon.color = Color(1.0, 1.0, 1.0)
	invisible_material = ShaderMaterial.new()
	invisible_material.shader = INVISIBLE_SHADER
	invisible_material.set_shader_parameter("invisible_amount", 0.0)
	body_polygon.material = invisible_material
	add_child(body_polygon)

	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 12.0
	collision.shape = shape
	add_child(collision)


func _build_camera() -> void:
	var camera := Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	camera.enabled = true
	add_child(camera)


func _perform_attack() -> void:
	var attack_position := global_position + Vector2.RIGHT.rotated(rotation) * ATTACK_OFFSET
	var shape := CircleShape2D.new()
	shape.radius = ATTACK_RANGE

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, attack_position)
	query.collide_with_bodies = true
	query.exclude = [self]

	var results := get_world_2d().direct_space_state.intersect_shape(query, 16)
	for result in results:
		var collider: Object = result.get("collider")
		if collider != null and collider.has_method("die"):
			collider.call("die", self)


func refresh_invisibility() -> void:
	invisible = true
	invisible_timer = INVISIBILITY_DURATION


func _update_visuals() -> void:
	if invisible:
		modulate = Color(1.0, 1.0, 1.0, 0.42)
		if invisible_material != null:
			invisible_material.set_shader_parameter("invisible_amount", 1.0)
	else:
		modulate = Color(1.0, 1.0, 1.0, 1.0)
		if invisible_material != null:
			invisible_material.set_shader_parameter("invisible_amount", 0.0)


func die(_killer: Node2D = null) -> void:
	if not alive:
		return
	alive = false
	game.spawn_corpse(global_position, rotation, Color(1.0, 1.0, 1.0))
	game.notify_player_died()
	queue_free()


func take_bullet_hit(killer: Node2D = null) -> void:
	if not alive:
		return
	bullet_health -= 1
	if bullet_health <= 0:
		die(killer)
