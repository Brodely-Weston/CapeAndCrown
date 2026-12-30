class_name UIKit
## Shared look for the menus: parchment panels with a brass edge (as the port screen), dark ink, big buttons.

const PARCHMENT := Color(0.96, 0.92, 0.82)
const EDGE := Color(0.54, 0.41, 0.23)
const INK := Color(0.17, 0.12, 0.07)
const NAVY := Color(0.09, 0.2, 0.32)
const GOLD := Color(0.6, 0.45, 0.15)


## Screens that take the mouse while shown (port screen, pause menu) join the group "modal_ui"; the cameras
## ignore the mouse wheel and drags while any of them is visible.
static func modal_open(tree: SceneTree) -> bool:
	for n in tree.get_nodes_in_group("modal_ui"):
		if (n is CanvasItem or n is CanvasLayer) and n.visible:
			return true
	return false


## Stage 2.59: whether the wheel is not for the camera now: a menu is open, or somebody is being talked to (`talking`), or any window of the HUD lies under the mouse.
static func wheel_taken(from: Node, event: InputEvent, talking := false) -> bool:
	if not event is InputEventMouseButton or not (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN): return false
	return talking or modal_open(from.get_tree()) or from.get_viewport().gui_get_hovered_control() is ScrollContainer


static func panel(min_w := 520.0) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PARCHMENT
	sb.border_color = EDGE
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 32; sb.content_margin_right = 32; sb.content_margin_top = 24; sb.content_margin_bottom = 24
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(min_w, 0)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	return p


static func label(parent: Node, text: String, size := 16, col := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


static func button(parent: Node, text: String, cb: Callable, height := 46.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


static func vbox(parent: Node, sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	parent.add_child(v)
	return v


static func dim(parent: Node, alpha := 0.55) -> ColorRect:
	var d := ColorRect.new()
	d.color = Color(0.03, 0.07, 0.12, alpha)
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(d)
	return d
