extends "res://scripts/player.gd"
## The captain's body and the way it moves (scripts/player.gd), without the man: a crowd of them goes through a town in tests/town_ways_test.gd.

func _ready() -> void:
	super()
	rig.node.visible = false


func _physics_process(delta: float) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z).lerp(Vector3(auto_move.x, 0, auto_move.y) * 5.0, minf(1.0, ACCEL * delta))
	velocity = Vector3(hv.x, -0.5 if is_on_floor() else velocity.y - _gravity * delta, hv.z)
	var from := global_position
	move_and_slide()
	if is_on_floor() and auto_move != Vector2.ZERO and (is_on_wall() or from.distance_to(global_position) < WALK * delta * 0.02): _step_up(Vector3(auto_move.x, 0, auto_move.y))
