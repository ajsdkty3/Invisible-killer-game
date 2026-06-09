extends Area2D

const SPEED := 430.0
const LIFETIME := 2.0
var direction := Vector2.RIGHT
var shooter: Node2D
var game: Node
var lifetime := LIFETIME


func _ready() -> void:
	monitoring = true
	body_entered.connect(_on_body_entered)

	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 4.0
	collision.shape = shape
	add_child(collision)
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 5.0, Color(1.0, 0.72, 0.18, 0.9))
	draw_circle(Vector2.ZERO, 2.5, Color(1.0, 0.95, 0.75, 1.0))


func _physics_process(delta: float) -> void:
	position += direction * SPEED * delta
	lifetime -= delta
	queue_redraw()
	if lifetime <= 0.0:
		queue_free()
		return

	if not game.get_room_rect().grow(80.0).has_point(global_position):
		queue_free()
		return


func _on_body_entered(body: Node) -> void:
	if is_instance_valid(shooter) and body == shooter:
		return
	if is_instance_valid(shooter) and shooter.is_in_group("guards") and body.is_in_group("guards"):
		return
	if body.has_method("take_bullet_hit"):
		var killer: Node2D = shooter if is_instance_valid(shooter) else null
		body.take_bullet_hit(killer)
	elif body.has_method("die"):
		var killer: Node2D = shooter if is_instance_valid(shooter) else null
		body.die(killer)
	queue_free()
