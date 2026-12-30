class_name HullShape
extends Resource
## Stage 2.59: how broad every hull is along her length and up her side (made by tools/ships/hull_shapes.gd). The ocean isn't drawn inside a hull; till now
## it was left out of an oval as broad as her rail, which stood off a hull that narrows toward the water: from above one saw a dry gap all round her.

@export var ships := {}               # type -> [[which hull, half its length, lowest height, highest], ...] (a double canoe has two)
@export var shape: Image

static var _all: HullShape
static var _tex: ImageTexture


static func all() -> HullShape:
	if _all == null: _all = load("res://data/hull_shapes.res")
	return _all


static func texture() -> ImageTexture:
	if _tex == null: _tex = ImageTexture.create_from_image(all().shape)
	return _tex


## What the ocean needs to know of this type's n-th hull: where in the picture, half its length, its lowest and highest height.
static func of(type: String, n := 0) -> Vector4:
	var l: Array = all().ships.get(type, [])
	return Vector4(l[n][0], l[n][1], l[n][2], l[n][3]) if n < l.size() else Vector4(-1.0, 0.0, 0.0, 0.0)
