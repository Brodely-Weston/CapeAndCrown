class_name Sitters
extends Node
## Stage 2.41: the pictures of the officers and captains who may be hired, and of those who serve (officers_panel.gd, captains_panel.gd). Each looks the same wherever and whenever he is met:
## his looks come of who he is, and the officer in the picture is the man who then stands by the helm (crew.gd). Taken one after another while the screen is open, and kept.

const KEEP := 80
const SEA_DRESS := ["iberia", "italy", "north", "isles", "baltic"]       # where a master goes in the doublet and cloak of the "shipmaster"

static var _have := {}                 # id -> picture, the last used last
var _next: Array = []                  # [who, picture frame]
var _busy := false


## Somebody's picture in its frame. `who`: an officer (Officers.market) or a captain (Captains.market).
func picture(parent: Node, who: Dictionary, size := Vector2(62, 74)) -> PanelContainer:
	var f := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.80, 0.72, 0.56)
	sb.border_color = Color(0.46, 0.33, 0.17)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(2)
	f.add_theme_stylebox_override("panel", sb)
	f.custom_minimum_size = size
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.name = "Portrait"
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	f.add_child(t)
	parent.add_child(f)
	var id := String(who.id)
	if _have.has(id):
		var had: Texture2D = _have[id]
		_have.erase(id)
		_have[id] = had
		t.texture = had
	elif DisplayServer.get_name() != "headless":
		_next.append([who, t])
		if not _busy: _take()
	return f


## What he looks like and what he has on, and the generator to make his face with: the same every time.
static func of(who: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	if who.has("role"):
		rng.seed = int(who.seed)
		return [Clothing.look(String(who.region), "man", String(Officers.info(who.role).look), rng), rng]
	rng.seed = hash("%s looks" % who.id)
	var region := String(who.get("region", Regions.of_nation(String(who.get("nation", "")))))
	var woman: bool = who.get("sex", "m") == "f"
	var dress := "shipmaster" if not woman and region in SEA_DRESS and rng.randf() < 0.65 else "rich"
	return [Clothing.look(region, "woman" if woman else "man", dress, rng), rng]


static func person(who: Dictionary) -> Dictionary:
	var l := of(who)
	var m := CharacterRig.spawn(l[0])
	CharacterRig.set_gait(m, "easy", l[1])
	CharacterRig.randomize_face(m, l[1])
	return m


func _take() -> void:
	_busy = true
	while not _next.is_empty():
		var who: Dictionary = _next[0][0]
		var t: Variant = _next[0][1]
		_next.pop_front()
		if not is_instance_valid(t): continue                  # (the screen has been drawn afresh since)
		var id := String(who.id)
		if not _have.has(id):
			var v := CaptainView._world(17.0, Vector3.ZERO)
			v.size = Vector2i(248, 296)
			add_child(v)
			var p := person(who)
			var m := Portraits.sitter(p, ["", "", "happy", "stern", "thoughtful"][absi(hash(id)) % 5])
			(p.node as Node3D).free()
			v.add_child(m.node)
			Portraits.frame(v.get_node("Cam"), m)
			v.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			if not is_inside_tree(): return
			var img := v.get_texture().get_image()
			img.generate_mipmaps()
			_have[id] = ImageTexture.create_from_image(img)
			v.queue_free()
			while _have.size() > KEEP: _have.erase(_have.keys()[0])
		if is_instance_valid(t): (t as TextureRect).texture = _have[id]
		await get_tree().process_frame
	_busy = false
