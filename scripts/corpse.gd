extends Node2D

var tint := Color(0.8, 0.8, 0.8)


func _ready() -> void:
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(-14.0, -7.0),
		Vector2(16.0, -3.0),
		Vector2(12.0, 8.0),
		Vector2(-10.0, 12.0)
	])
	body.color = tint.darkened(0.35)
	add_child(body)
