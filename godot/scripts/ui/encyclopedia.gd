extends Control
## Stage 2.19: the encyclopedia (its button is in the settings screen, so it can be read from the start menu and in the game). Everything the game shows, with its history: ships, weapons, places, peoples, goods,
## provisions, shipbuilding, dress, life at sea and the world of 1502. Left, what there is, by category and group, or whatever holds the word looked for; right, the entry: its picture, when it was in use, what
## the game says of it, its history, a few figures, and what belongs with it, to go on to. The texts: data/encyclopedia.json (tools/encyclopedia); the figures are the game's own.

signal closed

const FILE := "res://data/encyclopedia.json"
const PAPER := Color(0.99, 0.96, 0.88)
const NOTE := Color(0.45, 0.33, 0.12)
const FLAGS := preload("res://scripts/npc_ships.gd").FLAGS

static var _data := {}
static var _by_id := {}
static var _last := ""                  # the entry last read: it opens there again

var _cat := "ships"
var _shown := ""                        # the entry shown
var _back: Array = []                   # those read before it
var _tabs := {}                         # category -> its button
var _find: LineEdit
var _count: Label
var _tree: Tree
var _page: VBoxContainer
var _scroll: ScrollContainer
var _back_button: Button
var _rows := {}                         # entry id -> its line in the tree


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		for e: Array in _data.entries: _by_id[e[0]] = e
	return _data


static func entry(id: String) -> Array:
	data()
	return _by_id.get(id, [])


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIKit.dim(self, 0.75)
	var p := UIKit.panel(0.0)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.offset_left = 60; p.offset_right = -60; p.offset_top = 36; p.offset_bottom = -36
	add_child(p)
	var v := UIKit.vbox(p, 10)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	UIKit.label(head, "Encyclopedia", 34, UIKit.NAVY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back_button = _small(head, "‹  Back", _go_back)
	_small(head, "Close  (Esc)", close)
	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 6)
	bar.add_theme_constant_override("v_separation", 6)
	v.add_child(bar)
	for c: Array in data().categories:
		var b := _small(bar, c[1], func(): _choose(c[0]))
		b.toggle_mode = true
		for state in ["pressed", "hover_pressed"]:
			var on := StyleBoxFlat.new()
			on.bg_color = UIKit.NAVY
			on.border_color = Color(0.86, 0.68, 0.28)
			on.border_width_bottom = 3
			on.set_corner_radius_all(4)
			on.set_content_margin_all(4)
			b.add_theme_stylebox_override(state, on)
		_tabs[c[0]] = b
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	var left := UIKit.vbox(body, 6)
	left.custom_minimum_size.x = 380
	_find = LineEdit.new()
	_find.placeholder_text = "Search everything…"
	_find.clear_button_enabled = true
	_find.custom_minimum_size.y = 36
	_find.text_changed.connect(func(_t: String): _fill())
	left.add_child(_find)
	_tree = Tree.new()
	_tree.hide_root = true
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.add_theme_stylebox_override("panel", _sheet())
	_tree.add_theme_color_override("font_color", UIKit.INK)
	_tree.add_theme_color_override("font_selected_color", Color.WHITE)
	_tree.add_theme_color_override("font_hovered_color", UIKit.NAVY)
	_tree.add_theme_color_override("guide_color", Color(0, 0, 0, 0))
	var sel := StyleBoxFlat.new()
	sel.bg_color = UIKit.NAVY
	sel.set_corner_radius_all(4)
	for s in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]: _tree.add_theme_stylebox_override(s, sel)
	_tree.add_theme_font_size_override("font_size", 16)
	_tree.add_theme_constant_override("v_separation", 3)
	_tree.item_selected.connect(_picked)
	left.add_child(_tree)
	_count = UIKit.label(left, "", 13, NOTE)
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", _sheet(18.0))
	body.add_child(right)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	_page = UIKit.vbox(_scroll, 10)
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _last != "" and not entry(_last).is_empty(): show_entry(_last)
	else: _choose("ships")


func _small(parent: Node, text: String, cb: Callable) -> Button:
	var b := UIKit.button(parent, text, cb, 36.0)
	b.add_theme_font_size_override("font_size", 16)
	return b


func _sheet(margin := 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = PAPER
	s.border_color = UIKit.EDGE
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(margin)
	return s


func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") or (e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()


# ------------------------------------------------------------------ what there is
func _choose(cat: String) -> void:
	_cat = cat
	_find.text = ""
	_fill()
	for e: Array in data().entries:
		if e[1] == cat:
			show_entry(_rows.keys()[0] if not _rows.is_empty() else e[0])
			return


func _fill() -> void:
	var word := _plain(_find.text.strip_edges())
	for c in _tabs: (_tabs[c] as Button).set_pressed_no_signal(c == _cat and word == "")
	_tree.clear()
	_rows.clear()
	var root := _tree.create_item()
	var groups := {}
	var found: Array = []
	for e: Array in data().entries:
		if word == "":
			if e[1] == _cat: found.append(e)
		elif _plain(e[2]).contains(word): found.append(e)
	if word.length() > 2:                      # (then those that only speak of it)
		for e: Array in data().entries:
			if not _plain(e[2]).contains(word) and (_plain(e[5]).contains(word) or _plain(lead(e)).contains(word)): found.append(e)
	if word == "" and _cat in ["places", "peoples", "goods"]: found.sort_custom(func(a: Array, b: Array) -> bool: return _plain(a[2]) < _plain(b[2]))
	var order: Array = []
	for e: Array in found:
		var g: String = e[3] if word == "" else _cat_name(e[1])
		if not groups.has(g):
			groups[g] = []
			order.append(g)
		groups[g].append(e)
	if word == "":                               # (the regions from Lisbon outward; other groups as the texts have them)
		var first: Array = _GROUPS.duplicate()
		if not _cat in ["places", "peoples"]:
			first = []
			for e: Array in data().entries: if e[1] == _cat and not e[3] in first: first.append(e[3])
		order.sort_custom(func(a: String, b: String) -> bool: return first.find(a) < first.find(b))
	for g: String in order:
		var h := _tree.create_item(root)
		h.set_text(0, "%s  (%d)" % [g, groups[g].size()])
		h.set_selectable(0, false)
		h.set_custom_color(0, UIKit.GOLD)
		h.collapsed = word == "" and order.size() > 1 and groups[g].size() > 6 and not groups[g].any(func(e: Array) -> bool: return e[0] == _shown) and g != order[0]
		for e: Array in groups[g]:
			var it := _tree.create_item(h)
			it.set_text(0, e[2])
			it.set_metadata(0, e[0])
			_rows[e[0]] = it
	_count.text = "%d entries" % found.size() if not found.is_empty() else "Nothing by that name."
	_mark()


const _GROUPS := ["Iberia", "The Atlantic islands", "Western Europe", "Scandinavia and the Baltic", "Russia", "Italy and the Adriatic", "Greece and the Levant", "Ottoman lands and Egypt", "North Africa", "West Africa", "East and southern Africa", "Arabia, the Gulf and the Horn", "India and Ceylon", "Mainland South-East Asia",
	"Malaya, Sumatra and Java", "Borneo, the Philippines and the Moluccas", "China and Dai Viet", "Japan, Korea and Ryukyu", "Polynesia and Micronesia", "Melanesia", "Pacific North America", "Mexico and the Maya lands", "The Andes", "The Caribbean", "Brazil and Tierra Firme",
	"Eastern North America", "Patagonia and the far South"]


static func _cat_name(c: String) -> String:
	for k: Array in data().categories: if k[0] == c: return k[1]
	return c


const _FOLD := {"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "å": "a", "ā": "a", "é": "e", "è": "e", "ê": "e", "ë": "e", "ē": "e", "í": "i", "î": "i", "ï": "i", "ī": "i", "ó": "o", "ô": "o", "õ": "o", "ö": "o", "ø": "o", "ō": "o", "ú": "u", "û": "u", "ü": "u", "ū": "u", "ç": "c", "ñ": "n", "ý": "y",
	"æ": "ae", "ß": "ss", "ð": "d", "đ": "d", "š": "s", "ʻ": "", "'": "", "’": ""}
static var _folded := {}

## In small letters, without accents: so that "sao tome" finds São Tomé.
static func _plain(s: String) -> String:
	if _folded.has(s): return _folded[s]
	var out := s.to_lower()
	for k: String in _FOLD: if out.contains(k): out = out.replace(k, _FOLD[k])
	if _folded.size() < 4000: _folded[s] = out
	return out


func _picked() -> void:
	var it := _tree.get_selected()
	if it and it.get_metadata(0) != null and it.get_metadata(0) != _shown: show_entry(it.get_metadata(0))


func _mark() -> void:
	if not _rows.has(_shown): return
	var it: TreeItem = _rows[_shown]
	it.get_parent().collapsed = false
	if _tree.get_selected() != it: it.select(0)
	_tree.scroll_to_item(it.get_parent() if it.get_prev() == null else it)


# ------------------------------------------------------------------ an entry
func _go_back() -> void:
	if _back.is_empty(): return
	var id: String = _back.pop_back()
	_shown = ""
	show_entry(id)


func show_entry(id: String) -> void:
	var e := entry(id)
	if e.is_empty(): return
	if _shown != "" and _shown != id: _back.append(_shown)
	_shown = id
	_last = id
	_back_button.disabled = _back.is_empty()
	if not _rows.has(id):
		_cat = e[1]
		_find.text = ""
		_fill()
	else: _mark()
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	_page.add_child(top)
	var frame_ := PanelContainer.new()
	frame_.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var sb := _sheet(5.0)
	sb.bg_color = Color(0.93, 0.87, 0.72)
	sb.set_border_width_all(2)
	frame_.add_theme_stylebox_override("panel", sb)
	top.add_child(frame_)
	var pic := TextureRect.new()
	pic.texture = picture(e)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var wide: bool = pic.texture != null and pic.texture.get_width() > pic.texture.get_height() * 1.2
	pic.custom_minimum_size = Vector2(480, 270) if wide else Vector2(280, 280)
	frame_.add_child(pic)
	var side := UIKit.vbox(top, 6)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(side, e[2], 30, UIKit.NAVY)
	_text(side, "%s   ·   %s" % [_cat_name(e[1]), e[3]], 15, UIKit.GOLD)
	if e[4] != "": _text(side, ("In use: " if e[1] in ["ships", "arms"] else "") + String(e[4]), 18, UIKit.INK)
	var flag := flag_of(e)
	if flag:
		var f := TextureRect.new()
		f.texture = flag
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		f.custom_minimum_size = Vector2(110, 72)
		side.add_child(f)
	for line: String in facts(e): _text(side, line, 16, UIKit.INK)
	var says := lead(e)
	if says != "": _text(_page, "“%s”" % says if e[1] != "places" else says, 20, NOTE)
	_text(_page, e[5], 21, UIKit.INK)
	var more := related(e)
	if not more.is_empty():
		_page.add_child(HSeparator.new())
		_text(_page, "See also", 15, UIKit.GOLD)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 6)
		_page.add_child(flow)
		for r: String in more: _small(flow, entry(r)[2], func(): show_entry(r))


func _text(parent: Node, s: String, size_: int, col: Color) -> Label:
	var l := UIKit.label(parent, s, size_, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static var _pics: Dictionary = {}


static func picture(e: Array) -> Texture2D:
	var p: String = e[6]
	if p.begins_with("gun:"): return Guns.picture(p.substr(4))
	if p.begins_with("pic:"):                    # (a place on one of the sheets: tools/encyclopedia/pack.py)
		if _pics.is_empty(): _pics = JSON.parse_string(FileAccess.get_file_as_string("res://data/encyclopedia_pictures.json"))
		var w: Array = _pics.get(p.substr(4), [])
		if w.is_empty(): return null
		var t := AtlasTexture.new()
		t.atlas = load("res://assets/encyclopedia/%s.webp" % w[0])
		t.region = Rect2(w[1], w[2], w[3], w[4])
		return t
	return load(p) if ResourceLoader.exists(p) else null


static func _what(e: Array) -> String:
	return String(e[0]).substr(String(e[0]).find(":") + 1)


static func flag_of(e: Array) -> Texture2D:
	var n := ""
	if e[1] == "peoples": n = _what(e)
	elif e[1] == "places": n = World.port_by_id(_what(e)).nation
	if n == "Portugal": return load("res://assets/textures/flags/royal_arms.png")
	return FLAGS.get(n)


## What the game says of it already, in its shops and ports.
static func lead(e: Array) -> String:
	var k := _what(e)
	match String(e[0]).get_slice(":", 0):
		"gun": return Guns.gun(k).blurb
		"shot": return Guns.shot(k).blurb
		"metal": return Guns.data().metals[k].blurb
		"good": return String(Economy.goods[k].blurb).get_slice(" (Stage", 0)
		"item": return Inventory.D.items[k].text
		"mat": return Shipwright.data().parts[k.get_slice(":", 0)].options[k.get_slice(":", 1)].blurb
		"port": return World.port_by_id(k).blurb
	return ""


## A few figures, as the game has them.
static func facts(e: Array) -> Array:
	var k := _what(e)
	match String(e[0]).get_slice(":", 0):
		"ship":
			var s: Dictionary = World.ships[k]
			var out: Array = ["From:  %s" % String(s.origin).trim_prefix("the ").left(1).to_upper() + String(s.origin).trim_prefix("the ").substr(1)] if s.get("origin", "any") != "any" else []
			out.append("In the game:  %s m long, %s m in the beam, %d tons" % [_n(s.length), _n(s.beam), int(s.tons)])
			out.append("%s ship,  %d to %d hands,  %s,  hold %d" % [World.ship_class_name(k), int(s.crew_min), int(s.crew_max), "%d guns" % int(s.cannons) if int(s.cannons) > 0 else "no guns", int(s.cargo)])
			return out
		"gun": return ["%s-loading" % String(Guns.gun(k).load).capitalize(), Guns.figures(k), "Fires %s" % Guns.takes(k)]
		"shot": return [Guns.shot_figures(k)]
		"metal": return [Guns.make_effects(({"bronze": "saker:", "iron": "bombard:", "castiron": "long12:"}[Guns.data().metals[k].family]) + k)] if int(Guns.data().metals[k].rank) != 1 else ["The ordinary metal of its kind"]
		"coin": return ["Worth:  about %s ducats" % str(snappedf(float(Money.coin(k).worth), 0.001)), "Passes in:  %s" % Money.passes(k)]          # Stage 2.86
		"port":
			var p := World.port_by_id(k)
			var out: Array = ["%s,  %s" % [{"capital": "Capital or chief town", "port": "Port", "village": "Village"}[p.kind], entry("people:" + String(p.nation))[2]]]
			if not (p.sells as Array).is_empty(): out.append("Known for:  %s" % ", ".join((p.sells as Array).map(func(g: String) -> String: return String(Economy.goods[g].name).to_lower())))
			return out
		"good":
			var from: Array = World.ports.filter(func(p: Dictionary) -> bool: return k in p.sells)
			return ["Local specialty of:  %s" % ", ".join(from.slice(0, 8).map(func(p: Dictionary) -> String: return p.name)) + (" and %d more" % (from.size() - 8) if from.size() > 8 else "")] if not from.is_empty() else []
	return []


static func _n(x: Variant) -> String:
	return str(snappedf(float(x), 0.1)).trim_suffix(".0")


## What belongs with it.
static func related(e: Array) -> Array:
	var k := _what(e)
	var out: Array = []
	match String(e[0]).get_slice(":", 0):
		"port":
			var p := World.port_by_id(k)
			out = ["people:" + String(p.nation)] + ([] if Money.barters(k) else ["coin:" + Money.of(k)]) + (p.sells as Array).map(func(g: String) -> String: return "good:" + g)
			var near: Array = World.ports.filter(func(q: Dictionary) -> bool: return q.nation == p.nation and q.id != k)
			out += near.slice(0, 5).map(func(q: Dictionary) -> String: return "port:" + String(q.id))
		"people":
			out = World.ports.filter(func(q: Dictionary) -> bool: return q.nation == k).slice(0, 10).map(func(q: Dictionary) -> String: return "port:" + String(q.id))
			out.append("dress:" + Regions.of_nation(k))
		"coin": out = World.ports.filter(func(p: Dictionary) -> bool: return Money.of(p.id) == k).slice(0, 12).map(func(p: Dictionary) -> String: return "port:" + String(p.id))
		"dress": for n: String in Regions.NATIONS[k]: out.append("people:" + n)
		"good": out = World.ports.filter(func(p: Dictionary) -> bool: return k in p.sells).slice(0, 8).map(func(p: Dictionary) -> String: return "port:" + String(p.id))
		"gun":
			for s: String in Guns.gun(k).takes: out.append("shot:" + s)
			out.append("metal:" + Guns.plain(k))
		"shot": for g: String in Guns.data().guns: if k in Guns.gun(g).takes: out.append("gun:" + g)
		"ship": out = data().entries.filter(func(o: Array) -> bool: return o[1] == "ships" and o[3] == e[3] and o[0] != e[0]).slice(0, 6).map(func(o: Array) -> String: return o[0])
	return out.filter(func(r: String) -> bool: return not entry(r).is_empty()).slice(0, 14)
