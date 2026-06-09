extends CharacterBody2D

const SPEED := 90.0
const PANIC_SPEED := 150.0
const SEPARATION_RADIUS := 52.0
const SEPARATION_WEIGHT := 1.8
const PLAYER_FEAR_RADIUS := 3.0
const COLLISION_ESCAPE_TIME := 0.55
var game: Node
var alive := true
var panic := false
var direction := Vector2.RIGHT
var direction_timer := 0.0
var rng := RandomNumberGenerator.new()
var body_polygon: Polygon2D
var collision_escape_timer := 0.0
var bullet_health := 3


func _ready() -> void:
	rng.randomize()
	add_to_group("civilians")
	_build_shape()
	_pick_direction()


func _physics_process(delta: float) -> void:
	if not alive or game.game_over:
		return

	if not panic:
		velocity = Vector2.ZERO
		_update_visuals()
		return

	collision_escape_timer = maxf(0.0, collision_escape_timer - delta)

	if is_instance_valid(game.player) and not game.player.invisible and global_position.distance_to(game.player.global_position) <= PLAYER_FEAR_RADIUS:
		var player_distance: float = global_position.distance_to(game.player.global_position)
		if collision_escape_timer <= 0.0 or player_distance > PLAYER_FEAR_RADIUS:
			var away_from_player: Vector2 = global_position - game.player.global_position
			if away_from_player.length_squared() < 0.001:
				away_from_player = Vector2.from_angle(rng.randf_range(0.0, TAU))
			direction = _pick_escape_direction(away_from_player.normalized(), game.player.global_position)
	else:
		direction_timer -= delta
		if direction_timer <= 0.0:
			_pick_direction()

	var speed := PANIC_SPEED if panic else SPEED
	velocity = direction * speed
	move_and_slide()

	if get_slide_collision_count() > 0:
		_handle_collision_redirect()

	_clamp_to_room()
	_update_visuals()


func _build_shape() -> void:
	body_polygon = Polygon2D.new()
	body_polygon.polygon = PackedVector2Array([
		Vector2(0.0, -24.0),
		Vector2(20.0, 0.0),
		Vector2(0.0, 24.0),
		Vector2(-20.0, 0.0)
	])
	body_polygon.color = Color(1.0, 0.9, 0.2)
	body_polygon.name = "Body"
	add_child(body_polygon)

	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 22.0
	collision.shape = shape
	add_child(collision)


func _pick_direction() -> void:
	direction = Vector2.from_angle(rng.randf_range(0.0, TAU)).normalized()
	direction_timer = 2.0


func _clamp_to_room() -> void:
	var new_pos := global_position.clamp(Vector2(game.EDGE_MARGIN, game.EDGE_MARGIN), game.get_room_rect().size - Vector2(game.EDGE_MARGIN, game.EDGE_MARGIN))
	if new_pos != global_position:
		global_position = new_pos
		_pick_direction()


func _update_visuals() -> void:
	if not is_instance_valid(game.player):
		return

	body_polygon.color = Color(1.0, 0.8, 0.8)


func enter_panic() -> void:
	panic = true
	_pick_direction()


func _pick_escape_direction(base_direction: Vector2, threat_position: Vector2) -> Vector2:
	var candidates := [
		base_direction,
		base_direction.rotated(0.55),
		base_direction.rotated(-0.55),
		base_direction.rotated(1.1),
		base_direction.rotated(-1.1)
	]
	var best_direction: Vector2 = base_direction
	var best_score: float = -INF
	var bounds: Rect2 = game.get_room_rect().grow(-game.EDGE_MARGIN)
	var neighbors := get_tree().get_nodes_in_group("civilians")

	for candidate in candidates:
		var lookahead: Vector2 = global_position + candidate * 110.0
		var clamped: Vector2 = lookahead.clamp(bounds.position, bounds.end)
		var wall_penalty: float = lookahead.distance_to(clamped)
		var score: float = clamped.distance_to(threat_position) - wall_penalty * 2.5
		score += _separation_score(candidate, neighbors)
		if score > best_score:
			best_score = score
			best_direction = candidate

	return best_direction.normalized()


func _separation_score(candidate: Vector2, neighbors: Array) -> float:
	var score := 0.0
	for neighbor in neighbors:
		if neighbor == self:
			continue
		var civilian := neighbor as CharacterBody2D
		if civilian == null:
			continue
		var to_neighbor: Vector2 = civilian.global_position - global_position
		var distance := to_neighbor.length()
		if distance <= 0.001 or distance > SEPARATION_RADIUS:
			continue
		var away_alignment := candidate.dot((-to_neighbor).normalized())
		score += away_alignment * (1.0 - distance / SEPARATION_RADIUS) * 100.0 * SEPARATION_WEIGHT
	return score


func _handle_collision_redirect() -> void:
	collision_escape_timer = COLLISION_ESCAPE_TIME
	var candidates := [
		direction.rotated(0.8),
		direction.rotated(-0.8),
		direction.rotated(1.4),
		direction.rotated(-1.4),
		-direction
	]
	var bounds: Rect2 = game.get_room_rect().grow(-game.EDGE_MARGIN)
	var best_direction: Vector2 = direction
	var best_score: float = -INF

	for candidate in candidates:
		var normalized_candidate: Vector2 = candidate.normalized()
		var lookahead: Vector2 = global_position + normalized_candidate * 95.0
		var clamped: Vector2 = lookahead.clamp(bounds.position, bounds.end)
		var wall_penalty: float = lookahead.distance_to(clamped)
		var score: float = -wall_penalty * 2.5
		if is_instance_valid(game.player) and not game.player.invisible:
			score += clamped.distance_to(game.player.global_position)
		else:
			score += clamped.distance_to(game.last_player_disappear_position)
		if score > best_score:
			best_score = score
			best_direction = normalized_candidate

	direction = best_direction


func die(killer: Node2D = null) -> void:
	if not alive:
		return
	alive = false
	game.spawn_corpse(global_position, rotation, Color(0.95, 0.75, 0.2))
	if killer != null:
		game.register_kill(self, killer)
	queue_free()


func take_bullet_hit(killer: Node2D = null) -> void:
	if not alive:
		return
	bullet_health -= 1
	if bullet_health <= 0:
		die(killer)
