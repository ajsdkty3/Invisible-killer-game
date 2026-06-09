extends Node2D

signal killed(victim)

const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const CIVILIAN_SCRIPT := preload("res://scripts/civilian.gd")
const GUARD_SCRIPT := preload("res://scripts/guard.gd")
const CORPSE_SCRIPT := preload("res://scripts/corpse.gd")
const CROWD_NOISE := preload("res://assets/sounds/sfx/crowd noise.mp3")
const CROWD_PANIC := preload("res://assets/sounds/sfx/crowd panic.mp3")
const FEMALE_SCREAM := preload("res://assets/sounds/sfx/female_scream.wav")
const MALE_SCREAM := preload("res://assets/sounds/sfx/male_scream.mp3")
const ROOM_SCALE := 1.0
const ROOM_RECT := Rect2(Vector2.ZERO, Vector2(1600.0, 900.0) * ROOM_SCALE)
const PLAYER_START := Vector2(800.0, 450.0) * ROOM_SCALE
const CIVILIAN_COUNT := 48
const GUARD_COUNT := 6
const WALL_THICKNESS := 40.0 * ROOM_SCALE
const PLAYER_DETECTION_RANGE := 480.0 * ROOM_SCALE
const EDGE_MARGIN := 60.0 * ROOM_SCALE
const SPAWN_MARGIN := 120.0 * ROOM_SCALE

var rng := RandomNumberGenerator.new()
var player: CharacterBody2D
var kill_count := 0
var last_murder_position := PLAYER_START
var last_player_disappear_position := PLAYER_START
var game_over := false
var obstacle_rects: Array[Rect2] = []
var room_rect := ROOM_RECT
var player_detection_range := PLAYER_DETECTION_RANGE

@onready var walls: Node2D = $Walls
@onready var obstacles: Node2D = $Obstacles
@onready var actors: Node2D = $Actors
@onready var corpses: Node2D = $Corpses
@onready var bullets: Node2D = $Bullets
@onready var thermal_modulate: CanvasModulate = $CanvasModulate
@onready var bgm_player: AudioStreamPlayer = $BGMPlayer
@onready var ambient_player: AudioStreamPlayer = $AmbientPlayer
@onready var thermal_overlay: ColorRect = $UI/ThermalOverlay
@onready var edge_top: ColorRect = $UI/EdgeTop
@onready var edge_bottom: ColorRect = $UI/EdgeBottom
@onready var edge_left: ColorRect = $UI/EdgeLeft
@onready var edge_right: ColorRect = $UI/EdgeRight
@onready var remaining_label: Label = $UI/RemainingLabel
@onready var invisible_label: Label = $UI/InvisibleLabel
@onready var state_label: Label = $UI/StateLabel


func _ready() -> void:
	rng.randomize()
	_ensure_input_map()
	_build_room()
	actors.z_index = 20
	bullets.z_index = 25
	corpses.z_index = 6
	_spawn_player()
	_spawn_population()
	if not bgm_player.playing:
		bgm_player.play()
	if not ambient_player.playing:
		ambient_player.play()
	_update_ui()
	_update_thermal_mode()


func _process(_delta: float) -> void:
	_update_ui()
	_update_thermal_mode()
	if game_over:
		return

	if _remaining_targets() <= 0:
		game_over = true
		state_label.text = "YOU WIN"


func _ensure_input_map() -> void:
	_add_action("move_up", KEY_W)
	_add_action("move_down", KEY_S)
	_add_action("move_left", KEY_A)
	_add_action("move_right", KEY_D)

	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
	if not _mouse_button_bound("attack", MOUSE_BUTTON_LEFT):
		var mouse_event := InputEventMouseButton.new()
		mouse_event.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack", mouse_event)


func _add_action(action: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if _action_has_key(action, keycode):
		return
	var key_event := InputEventKey.new()
	key_event.physical_keycode = keycode
	InputMap.action_add_event(action, key_event)


func _action_has_key(action: StringName, keycode: Key) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode == keycode:
			return true
	return false


func _mouse_button_bound(action: StringName, button_index: MouseButton) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton and event.button_index == button_index:
			return true
	return false


func _build_room() -> void:
	var floor := Polygon2D.new()
	floor.polygon = PackedVector2Array([
		Vector2.ZERO,
		Vector2(ROOM_RECT.size.x, 0.0),
		ROOM_RECT.size,
		Vector2(0.0, ROOM_RECT.size.y)
	])
	floor.color = Color("21181b")
	add_child(floor)
	move_child(floor, 0)

	_create_block(walls, "WallTop", Vector2(ROOM_RECT.size.x * 0.5, WALL_THICKNESS * 0.5), Vector2(ROOM_RECT.size.x, WALL_THICKNESS), Color("5c3945"))
	_create_block(walls, "WallBottom", Vector2(ROOM_RECT.size.x * 0.5, ROOM_RECT.size.y - WALL_THICKNESS * 0.5), Vector2(ROOM_RECT.size.x, WALL_THICKNESS), Color("5c3945"))
	_create_block(walls, "WallLeft", Vector2(WALL_THICKNESS * 0.5, ROOM_RECT.size.y * 0.5), Vector2(WALL_THICKNESS, ROOM_RECT.size.y), Color("5c3945"))
	_create_block(walls, "WallRight", Vector2(ROOM_RECT.size.x - WALL_THICKNESS * 0.5, ROOM_RECT.size.y * 0.5), Vector2(WALL_THICKNESS, ROOM_RECT.size.y), Color("5c3945"))
	_add_obstacle("TableA", Vector2(470.0, 250.0) * ROOM_SCALE, Vector2(150.0, 70.0) * ROOM_SCALE, Color("3d566e"))
	_add_obstacle("TableB", Vector2(1120.0, 270.0) * ROOM_SCALE, Vector2(160.0, 70.0) * ROOM_SCALE, Color("3d566e"))
	_add_obstacle("Bar", Vector2(810.0, 710.0) * ROOM_SCALE, Vector2(320.0, 90.0) * ROOM_SCALE, Color("6f4e37"))
	_add_obstacle("Booth", Vector2(260.0, 650.0) * ROOM_SCALE, Vector2(170.0, 80.0) * ROOM_SCALE, Color("6b2d5c"))
	_add_obstacle("Booth2", Vector2(1350.0, 610.0) * ROOM_SCALE, Vector2(170.0, 80.0) * ROOM_SCALE, Color("6b2d5c"))

func _create_block(parent: Node, node_name: String, center: Vector2, size: Vector2, color: Color) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = node_name
	body.position = center

	var collision := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = size
	collision.shape = rect_shape
	body.add_child(collision)

	var polygon := Polygon2D.new()
	polygon.polygon = PackedVector2Array([
		Vector2(-size.x * 0.5, -size.y * 0.5),
		Vector2(size.x * 0.5, -size.y * 0.5),
		Vector2(size.x * 0.5, size.y * 0.5),
		Vector2(-size.x * 0.5, size.y * 0.5)
	])
	polygon.color = color
	body.add_child(polygon)

	parent.add_child(body)
	return body


func _add_obstacle(node_name: String, center: Vector2, size: Vector2, color: Color) -> void:
	_create_block(obstacles, node_name, center, size, color)
	obstacle_rects.append(Rect2(center - size * 0.5, size))


func _spawn_player() -> void:
	player = CharacterBody2D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	player.set("game", self)
	player.position = PLAYER_START
	actors.add_child(player)


func _spawn_population() -> void:
	for i in range(CIVILIAN_COUNT):
		var civilian := CharacterBody2D.new()
		civilian.name = "Civilian%d" % i
		civilian.set_script(CIVILIAN_SCRIPT)
		civilian.set("game", self)
		civilian.position = _find_spawn_position(140.0 * ROOM_SCALE)
		actors.add_child(civilian)

	for i in range(GUARD_COUNT):
		var guard := CharacterBody2D.new()
		guard.name = "Guard%d" % i
		guard.set_script(GUARD_SCRIPT)
		guard.set("game", self)
		guard.position = _find_guard_spawn_position(i)
		actors.add_child(guard)


func _find_spawn_position(min_distance_from_player: float) -> Vector2:
	for _attempt in range(80):
		var candidate := Vector2(
			rng.randf_range(SPAWN_MARGIN, ROOM_RECT.size.x - SPAWN_MARGIN),
			rng.randf_range(SPAWN_MARGIN, ROOM_RECT.size.y - SPAWN_MARGIN)
		)
		if candidate.distance_to(PLAYER_START) < min_distance_from_player:
			continue
		if _point_hits_obstacle(candidate):
			continue
		return candidate
	return PLAYER_START + Vector2(rng.randf_range(-240.0, 240.0), rng.randf_range(-240.0, 240.0)) * ROOM_SCALE


func _point_hits_obstacle(point: Vector2) -> bool:
	for rect in obstacle_rects:
		if rect.grow(32.0 * ROOM_SCALE).has_point(point):
			return true
	return false


func _find_guard_spawn_position(index: int) -> Vector2:
	var margin := EDGE_MARGIN * 1.2
	var edge_points := [
		Vector2(margin, margin),
		Vector2(ROOM_RECT.size.x - margin, margin),
		Vector2(margin, ROOM_RECT.size.y - margin),
		Vector2(ROOM_RECT.size.x - margin, ROOM_RECT.size.y - margin),
		Vector2(ROOM_RECT.size.x * 0.5, margin),
		Vector2(ROOM_RECT.size.x * 0.5, ROOM_RECT.size.y - margin),
		Vector2(margin, ROOM_RECT.size.y * 0.5),
		Vector2(ROOM_RECT.size.x - margin, ROOM_RECT.size.y * 0.5)
	]

	for offset in range(edge_points.size()):
		var candidate: Vector2 = edge_points[(index + offset) % edge_points.size()]
		if candidate.distance_to(PLAYER_START) >= 170.0 * ROOM_SCALE and not _point_hits_obstacle(candidate):
			return candidate

	return edge_points[index % edge_points.size()]


func register_kill(victim: Node2D, killer: Node2D) -> void:
	last_murder_position = victim.global_position
	kill_count += 1
	_play_random_scream(victim.global_position)
	emit_signal("killed", victim)

	if killer == player and is_instance_valid(player):
		player.call("refresh_invisibility")

	if kill_count == 1:
		_switch_ambient_to_panic()
		for civilian in get_tree().get_nodes_in_group("civilians"):
			civilian.call("enter_panic")


func spawn_corpse(position: Vector2, rotation_value: float, tint: Color) -> void:
	var corpse := Node2D.new()
	corpse.set_script(CORPSE_SCRIPT)
	corpse.set("tint", tint)
	corpse.position = position
	corpse.rotation = rotation_value
	corpses.add_child(corpse)

	var blood := Polygon2D.new()
	blood.polygon = PackedVector2Array([
		Vector2(-20.0, 0.0),
		Vector2(-8.0, -14.0),
		Vector2(15.0, -12.0),
		Vector2(24.0, 6.0),
		Vector2(3.0, 18.0)
	])
	blood.color = Color(0.4, 0.0, 0.03, 0.82)
	blood.position = position + Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(-8.0, 8.0))
	corpses.add_child(blood)


func spawn_bullet(origin: Vector2, direction: Vector2, shooter: Node2D) -> void:
	var bullet := Area2D.new()
	bullet.set_script(preload("res://scripts/bullet.gd"))
	bullet.position = origin
	bullet.set("direction", direction.normalized())
	bullet.set("game", self)
	bullet.set("shooter", shooter)
	bullets.add_child(bullet)


func notify_player_died() -> void:
	if game_over:
		return
	if is_instance_valid(player):
		_play_random_scream(player.global_position)
	game_over = true
	get_tree().reload_current_scene()


func _update_ui() -> void:
	remaining_label.text = "Remaining: %d" % _remaining_targets()
	if is_instance_valid(player) and player.get("invisible"):
		invisible_label.text = "Invisible: %.1fs" % player.get("invisible_timer")
	else:
		invisible_label.text = "Invisible: 0.0s"


func _update_thermal_mode() -> void:
	thermal_modulate.color = Color(1.0, 1.0, 1.0, 1.0)
	if is_instance_valid(player) and player.get("invisible"):
		thermal_overlay.visible = true
		var pulse: float = sin(Time.get_ticks_msec() * 0.004) * 0.5 + 0.5
		thermal_overlay.color = Color(0.70, 0.82, 0.98, 0.05 + pulse * 0.04)
		_set_invisibility_edges(true, 0.10 + pulse * 0.10)
	else:
		thermal_overlay.visible = false
		_set_invisibility_edges(false, 0.0)


func _remaining_targets() -> int:
	return get_tree().get_nodes_in_group("civilians").size() + get_tree().get_nodes_in_group("guards").size()


func is_player_detectable() -> bool:
	return is_instance_valid(player) and player.get("alive") and not player.get("invisible") and kill_count > 0


func is_combat_mode() -> bool:
	return kill_count >= 2


func has_alert_started() -> bool:
	return kill_count >= 1


func get_room_rect() -> Rect2:
	return room_rect


func get_player_detection_range() -> float:
	return player_detection_range


func notify_player_became_invisible(position: Vector2) -> void:
	last_player_disappear_position = position


func _set_invisibility_edges(visible_state: bool, alpha: float) -> void:
	var edge_color := Color(0.72, 0.9, 1.0, alpha)
	edge_top.visible = visible_state
	edge_bottom.visible = visible_state
	edge_left.visible = visible_state
	edge_right.visible = visible_state
	edge_top.color = edge_color
	edge_bottom.color = edge_color
	edge_left.color = edge_color
	edge_right.color = edge_color


func _switch_ambient_to_panic() -> void:
	if ambient_player.stream == CROWD_PANIC:
		return
	ambient_player.stream = CROWD_PANIC
	ambient_player.play()


func _play_random_scream(position: Vector2) -> void:
	var scream_player := AudioStreamPlayer2D.new()
	scream_player.stream = FEMALE_SCREAM if rng.randf() < 0.5 else MALE_SCREAM
	scream_player.position = position
	scream_player.volume_db = -2.0
	add_child(scream_player)
	scream_player.finished.connect(scream_player.queue_free)
	scream_player.play()
