class_name DrawnGround
extends RefCounted
## Stage 2.29: the ground as terrain.gd draws it near by: a smooth curve through the height map, with a vertex every half cell. On a hillside
## it stands up to half a metre off World.height_at(), which goes straight from one point of the map to the next; what is laid on the
## ground (a town's lanes, the foot of a house) goes by this. Heights once worked out are remembered.

var _h := {}


## The height of a vertex of the drawn ground (ix, iz: half cells from the map's corner).
func vertex(ix: int, iz: int) -> float:
	var k := Vector2i(ix, iz)
	if not _h.has(k):
		var j := iz >> 1
		_h[k] = _across(ix, j) if iz & 1 == 0 else (-_across(ix, j - 1) + 9.0 * _across(ix, j) + 9.0 * _across(ix, j + 1) - _across(ix, j + 2)) / 16.0
	return _h[k]


static func _across(ix: int, j: int) -> float:
	var i := ix >> 1
	if ix & 1 == 0: return World.cell_height(i, j)
	return (-World.cell_height(i - 1, j) + 9.0 * World.cell_height(i, j) + 9.0 * World.cell_height(i + 1, j) - World.cell_height(i + 2, j)) / 16.0


## The height of the drawn ground at a place: on the very triangle that is drawn there.
func at(q: Vector2) -> float:
	var fx := (q.x - World.x0) / World.cell * 2.0
	var fz := (q.y - World.z0) / World.cell * 2.0
	var i := floori(fx)
	var j := floori(fz)
	fx -= i
	fz -= j
	var b := vertex(i + 1, j)
	var c := vertex(i, j + 1)
	if fx + fz <= 1.0:
		var a := vertex(i, j)
		return a + (b - a) * fx + (c - a) * fz
	var d := vertex(i + 1, j + 1)
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)


func normal(ix: int, iz: int) -> Vector3:
	return Vector3(vertex(ix - 1, iz) - vertex(ix + 1, iz), World.cell, vertex(ix, iz - 1) - vertex(ix, iz + 1)).normalized()
