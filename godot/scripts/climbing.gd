class_name Climbing
extends RefCounted
## Stage 2.54: getting up onto things, and out of holes. find() looks for an edge before somebody that he can get his hands on, with room to stand on top; along() is where he is on
## his way over it. For the captain (player.gd) and for the townsfolk (townsfolk.gd); the posture is TownPoses.climb.

const LOW := 0.30                 # lower than this is a step
const HIGH := 1.75                # as high as he can reach and pull himself up
const EDGE := 2 | 8               # (TownWalk.EDGE_LAYER, the unseen fence round where one may go; and DOOR_LAYER)

static var _body: PhysicsShapeQueryParameters3D


## {} or {"top": where he would stand, "high": metres above his feet}
static func find(sp: PhysicsDirectSpaceState3D, feet: Vector3, dir: Vector3, high := HIGH, low := LOW) -> Dictionary:
	dir = Vector3(dir.x, 0, dir.z).normalized()
	if dir == Vector3.ZERO: return {}
	if _body == null:
		_body = PhysicsShapeQueryParameters3D.new()
		var c := CapsuleShape3D.new()
		c.radius = 0.22
		c.height = 1.55
		_body.shape = c
		_body.collision_mask = 1 | EDGE
	for far: float in [0.35, 0.5, 0.65, 0.8, 1.0]:
		var q := feet + dir * far
		var r := PhysicsRayQueryParameters3D.create(q + Vector3(0, high + 0.05, 0), q + Vector3(0, low, 0), 1)
		var hit := sp.intersect_ray(r)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.7: continue
		var top: Vector3 = hit.position
		_body.transform.origin = top + Vector3(0, 0.06 + 0.775, 0)
		if not sp.intersect_shape(_body, 1).is_empty(): continue
		# room over him to rise in, and nothing between there and the top
		var up := feet + Vector3(0, top.y - feet.y + 0.9, 0)
		if sp.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3(0, 0.9, 0), up, 1 | EDGE)): return {}
		var over := up + dir * (far + 0.1)
		if sp.intersect_ray(PhysicsRayQueryParameters3D.create(up, over, 1 | EDGE)) or sp.intersect_ray(PhysicsRayQueryParameters3D.create(over, up, 1 | EDGE)): continue
		return {"top": top, "high": top.y - feet.y}
	return {}


static func lasts(high: float) -> float:
	return 0.42 + 0.42 * high


## u: 0 .. 1
static func along(from: Vector3, top: Vector3, u: float) -> Vector3:
	var y := smoothstep(0.02, 0.72, u)
	var on := smoothstep(0.48, 1.0, u)
	return Vector3(lerpf(from.x, top.x, on), lerpf(from.y, top.y, y), lerpf(from.z, top.z, on))


## A leap from one place to another, `high` metres over the straight line.
static func arc(from: Vector3, to: Vector3, high: float, u: float) -> Vector3:
	return from.lerp(to, u) + Vector3(0, 4.0 * high * u * (1.0 - u), 0)
