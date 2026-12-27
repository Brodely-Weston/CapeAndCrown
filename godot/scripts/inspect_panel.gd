extends CanvasLayer
## Stage 1.90: what is known of another ship. Click on her (or T for the nearest, and T again for the next) and a card says who she is,
## who commands her, what she is about, where bound and with what, and how she would measure up to ours. The names that used to hang
## over every fleet are gone; a gold mark stands over the ship looked at, and a red one over any that is after us.

const REACH := 1500.0            # metres: nobody makes out more than that
const CLICK := 8.0               # pixels: more, and it was a drag of the camera
const NAMES := {
	"iberia": ["João Pedro Afonso Diogo Duarte Fernão Lopo Martim Nuno Vasco", "Pires Eanes Lopes Dias Vaz Correia Barbosa Coelho Nunes Pacheco"],
	"italy": ["Marco Giovanni Lorenzo Andrea Pietro Nicolò Antonio Luca Battista Zuan", "Contarini Doria Spinola Morosini Grimaldi Loredan Fieschi Barbaro Bembo Lomellini"],
	"north": ["Jan Pieter Willem Hans Cornelis Klaas Hendrik Joost Jacques Guillaume", "Janszoon Claes de Witte van Hove Bakker Lefèvre Moreau Mertens Vos Coster"],
	"isles": ["John William Thomas Robert Richard Hugh Walter Alan Andrew Patrick", "Hawley Barton Fletcher Wood Harte Cooke Rede Lynch Morgan Kerr"],
	"baltic": ["Hinrik Johan Klaus Lars Nils Erik Peder Olaf Jürgen Anders", "Wulf Behr Brahe Lund Krog Holst Friis Bonde Rode Vinter"],
	"russia": ["Ivan Vasily Fyodor Mikhail Semyon Grigory Yakov Timofey Danilo Stepan", "Belov Morozov Pomorets Kargin Lodygin Zuev Dvinsky Rybak Savin Kholmov"],
	"levant": ["Kemal Piri Hasan Mustafa Murad Yusuf Ilyas Süleyman Hızır Ömer", "Reis Reis Reis Bey Kaptan Reis Çelebi Reis Ağa Reis"],
	"maghreb": ["Ahmad Yusuf Ali Hasan Musa Ibrahim Salih Umar Idris Abdallah", "al-Tunisi al-Wahrani Rais al-Jaziri al-Fasi Rais al-Tarabulsi Rais al-Andalusi al-Sabti"],
	"arabia": ["Ahmad Sulayman Salim Khalid Said Hamad Rashid Nasir Umar Majid", "al-Mahri al-Hadrami al-Umani al-Adani bin_Salim al-Hurmuzi al-Yamani bin_Said al-Qalhati al-Shihri"],
	"swahili": ["Hasan Ali Bakari Juma Omari Sulaiman Musa Athumani Mwinyi Fumo", "bin_Ali wa_Kilwa bin_Omar wa_Pate bin_Hasan al-Shirazi wa_Malindi bin_Juma wa_Mombasa bin_Musa"],
	"gujarat": ["Kanji Malik Ravji Ibrahim Govind Shams Devji Yusuf Lakshman Ismail", "Shah Kothari Marakkar Desai Malam Bhatia Nakhuda Vora Malik Mehta"],
	"india": ["Kunjali Mamale Kannan Raman Pokkar Vira Kutti Chandran Timoja Govinda", "Marakkar Nayak Chetti Nair Marakkar Pillai Mudaliar Koya Setti Marakkar"],
	"china": ["Zheng Wang Lin Chen Huang Xu Li Wu Cai Zhou", "Zhi Hua Jing Wen Cheng Hai Yong An Bao Shun"],
	"japan": ["Murakami Matsura Kono Yamamoto Kuki Shimazu Ouchi Tada Mori Sakai", "Tarō Jirō Saburō Shirō Gorō Rokurō Hikosuke Magoemon Yasuke Shinzō"],
	"korea": ["Kim Yi Pak Choe Chong Kang Cho Yun Chang Im", "Su-dong Man-bok Kye-dong Chong-su Tae-il Mun-gu Sun-san In-su Hae-won Pil"],
	"java": ["Raden Ki Mpu Patih Wira Jaka Surya Arya Panji Kebo", "Jaya Wirya Kusuma Sagara Anom Tirta Laut Wangsa Yuda Segara"],
}
const KIN := {"siam": "", "guinea": "", "kongo": ""}

var main: Node3D
var _ref = null                 # the ship looked at: a dictionary of Merchants' (its fleet is found again each time)
var _fleet_id := -1
var _down := Vector2(-1, -1)
var _t := 0.0
var _gone := 0.0
var _title: Label
var _who: Label
var _rows: GridContainer
var _word: Label
var _hull: ProgressBar
var _mark: Label3D
var _reds: Array = []


func _ready() -> void:
	layer = 4
	visible = false
	var p := UIKit.panel(330.0)
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_left = 16.0
	p.offset_right = 346.0
	p.offset_top = -138.0
	p.offset_bottom = -138.0
	var sb: StyleBoxFlat = p.get_theme_stylebox("panel")
	sb.set_content_margin_all(14)
	add_child(p)
	var v := UIKit.vbox(p, 5)
	var head := HBoxContainer.new()
	v.add_child(head)
	_title = UIKit.label(head, "", 21, UIKit.NAVY)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var x := UIKit.button(head, "×", close, 28.0)
	x.focus_mode = Control.FOCUS_NONE
	_who = UIKit.label(v, "", 14, UIKit.GOLD)
	_word = UIKit.label(v, "", 16, UIKit.INK)
	for l: Label in [_who, _word]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(300, 0)
	_rows = GridContainer.new()
	_rows.columns = 2
	_rows.add_theme_constant_override("h_separation", 12)
	v.add_child(_rows)
	_hull = ProgressBar.new()
	_hull.custom_minimum_size = Vector2(300, 9)
	_hull.show_percentage = false
	v.add_child(_hull)
	UIKit.label(v, "T  the next ship   ·   Esc  close", 12, Color(UIKit.INK, 0.6))
	_mark = _arrow(Color(1.0, 0.8, 0.25))
	_mark.visible = false


func _arrow(col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = "▼"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true                          # (as big on the screen however far she is)
	l.pixel_size = 0.0009
	l.font_size = 40
	l.outline_size = 12
	l.modulate = col
	l.outline_modulate = Color(0.1, 0.06, 0.03)
	l.no_depth_test = true
	add_child(l)
	return l


# ------------------------------------------------------------------ picking her out
## A click, or T. True if it was for us.
func input(event: InputEvent) -> bool:
	if main.cine_focus != null: return false
	if event.is_action_pressed("inspect"):
		next()
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: _down = event.position
		elif _down.x >= 0.0 and event.position.distance_to(_down) < CLICK:
			_down = Vector2(-1, -1)
			var s := at_point(event.position)
			if not s.is_empty(): look_at_ship(s)
			elif visible: close()
			return not s.is_empty()
	return false


## The ship drawn under this point of the screen ({} if none).
func at_point(q: Vector2) -> Dictionary:
	var cam: Camera3D = main.rig.cam
	var best := {}
	var bd := INF
	for e: Array in _in_reach():
		var s: Dictionary = e[1]
		var L := float(World.ships[s.type].length)
		var at := Vector3(s.pos.x, L * 0.28, s.pos.y)
		if cam.is_position_behind(at): continue
		var c := cam.unproject_position(at)
		var r := maxf(20.0, c.distance_to(cam.unproject_position(at + cam.global_basis.x * L * 0.55)))
		var d := c.distance_to(q) / r
		if d < 1.0 and d < bd:
			bd = d
			best = s
	return best


## Ships near enough to be made out: [[distance, ship]], nearest first.
func _in_reach() -> Array:
	var me := Vector2(main.ship.position.x, main.ship.position.z)
	var out: Array = []
	for f: Dictionary in Merchants.fleets:
		if (Merchants.lead_pos(f) as Vector2).distance_to(me) > REACH + 400.0: continue
		for s: Dictionary in f.ships:
			var d := (s.pos as Vector2).distance_to(me)
			if d < REACH and f.state != "port" and float(s.get("sink", 0.0)) < 0.95: out.append([d, s])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


func next() -> void:
	var l := _in_reach()
	if l.is_empty():
		main.hud.message("No sail in sight.")
		close()
		return
	var i := 0
	if visible and _ref != null:
		for k in l.size():
			if is_same(l[k][1], _ref): i = (k + 1) % l.size()
	look_at_ship(l[i][1])


func look_at_ship(s: Dictionary) -> void:
	_ref = s
	_gone = 0.0
	visible = true
	refresh()


func close() -> void:
	visible = false
	_ref = null
	_mark.visible = false


func _fleet() -> Dictionary:
	for f: Dictionary in Merchants.fleets:
		for s: Dictionary in f.ships:
			if is_same(s, _ref): return f
	return {}


# ------------------------------------------------------------------ what is known of her
## Who commands her: the same man whenever one looks.
static func captain_of(f: Dictionary, s: Dictionary) -> String:
	var region: String = preload("res://scripts/npc_ships.gd").region_of(f)
	if not NAMES.has(region): return ""
	var h := absi(hash("%d %s" % [int(s.uid), region]))
	var a := String(NAMES[region][0]).split(" ")
	var b := String(NAMES[region][1]).split(" ")
	return ("%s %s" % [a[h % a.size()], b[(h / 16) % b.size()]]).replace("_", " ")


## What she is about, in a word or two. Her own state goes before her fleet's: a ship going down is not running from anybody.
static func doing(f: Dictionary, s: Dictionary) -> String:
	if s.state == "sinking": return "Sunk" if float(s.get("sink", 0.0)) > 0.75 else "Sinking"
	if f.is_empty(): return ""
	if s.get("held", false): return "Being boarded"
	if f.has("venture") and s.has("away"): return Captains.doing(s).left(1).to_upper() + Captains.doing(s).substr(1)          # Stage 2.39
	if f.has("word") and f.has("haven"): return "Making for %s, to tell what they saw" % World.port_by_id(f.haven).name
	match String(f.role):
		"pirate":
			if f.get("errand", "") == "home" and not f.mode in ["hunt", "fight", "flee"]: return "Going home with what they have"
			if f.get("errand", "") == "loot" and not f.mode in ["hunt", "fight", "flee"]: return "After goods in the water"
			if float(f.get("linger", 0.0)) > 0.0: return "Lying at anchor off their lair"
			match String(f.mode):
				"hunt": return "Giving chase to %s" % Merchants._target_name(f.target)
				"fight": return "Attacking %s" % Merchants._target_name(f.target)
				"flee": return "Running for it"
			return "Looking for prey"
		"patrol":
			match String(f.mode):
				"hunt": return "Giving chase to %s" % Merchants._target_name(f.target)
				"fight": return "Fighting %s" % Merchants._target_name(f.target)
				"flee": return "Running for %s" % World.port_by_id(f.from).name
				"return": return "Going home to %s" % World.port_by_id(f.from).name
			return "On patrol off %s" % World.port_by_id(f.from).name
		"escort": return "In your company"
	var dest: String = World.port_by_id(f.to).name
	return "Bound for %s" % dest if f.state == "sail" else "At anchor off %s" % dest


func refresh() -> void:
	if _ref == null: return
	var s: Dictionary = _ref
	var f := _fleet()
	var st: Dictionary = World.ships[s.type]
	_title.text = st.name
	var kind: String = {"pirate": "Pirate galleon" if f.get("bounty", false) else "Corsair", "patrol": "%s patrol" % Merchants.NATION_ADJ.get(f.get("nation", ""), f.get("nation", "")), "escort": "Of your own fleet"}.get(f.get("role", ""), "")
	if kind == "" and not f.is_empty(): kind = "%s %s" % [Merchants.NATION_ADJ.get(f.nation, f.nation), "escort" if s.get("escort", false) else "merchantman"]
	if f.has("venture"): kind = "Yours, on a voyage of her own"
	if f.has("smuggler") and f.get("known", false): kind = "Smuggler"
	if s.has("captain"): kind += "   ·   %s" % s.captain.name
	var cap := captain_of(f, s) if not f.is_empty() and f.role != "escort" and not s.has("captain") else ""
	_who.text = kind + ("   ·   master %s" % cap if cap != "" else "")
	var now := doing(f, s)
	var odd := Lairs.suspicion(f, (s.pos as Vector2).distance_to(Vector2(main.ship.position.x, main.ship.position.z))) if not f.is_empty() and s.state != "sinking" else ""
	_word.text = now + ("\n" + odd if odd != "" else "")
	_word.add_theme_color_override("font_color", Color(0.62, 0.16, 0.1) if now in ["Sinking", "Sunk"] or f.get("role", "") == "pirate" and f.get("target") is String and f.mode in ["hunt", "fight"] else UIKit.INK)
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var me := Vector2(main.ship.position.x, main.ship.position.z)
	var to := (s.pos as Vector2) - me
	_row("Away", "%d m to the %s" % [int(snappedf(to.length(), 10.0)), Quests._bearing(me, s.pos)])
	if s.state != "sinking":
		_row("Making", "%.1f knots" % (absf(float(s.speed)) * 0.5))
		if not f.is_empty() and (f.ships as Array).size() > 1: _row("In company", "%d ships" % f.ships.filter(func(o: Dictionary) -> bool: return o.state != "sinking").size())
		if f.get("role", "") == "trade" and not s.get("escort", false): _row("Cargo", Merchants.cargo_text(f).trim_prefix("laden with ") if not f.has("smuggler") else "they won't say")
		if f.get("role", "") == "pirate" and Lairs.units(f.get("booty", {})) >= 1.0: _row("Plunder", "about %d units" % int(Lairs.units(f.booty)))
		_row("Burden", "%d tons,  %s" % [int(st.tons), ("%d guns" % Guns.count(Guns.fit_out(s)) + (", %s" % Guns.state_of(s.fittings).to_lower() if Guns.state_of(s.fittings) != "" else "")) if int(st.cannons) > 0 else "no guns"])
		_row("Hands", "about %d" % maxi(1, roundi(float(s.get("crew", st.crew_max)) / 5.0) * 5 if float(s.get("crew", st.crew_max)) > 12 else int(s.get("crew", st.crew_max))))
		if not f.is_empty() and f.role != "escort": _row("In a fight", _odds(f))
	_hull.max_value = float(s.max_hp)
	_hull.value = maxf(0.0, float(s.hp)) if s.state != "sinking" else 0.0
	_hull.tooltip_text = "Hull %d of %d" % [int(maxf(0.0, s.hp)), int(s.max_hp)]


func _row(a: String, b: String) -> void:
	UIKit.label(_rows, a, 13, UIKit.GOLD)
	var l := UIKit.label(_rows, b, 14, UIKit.INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(205, 0)


func _odds(f: Dictionary) -> String:
	var us := Merchants._player_units()
	if us.is_empty(): return "—"
	var r := Merchants.pirate_odds(f, us)
	return "far too strong for us" if r > 2.5 else ("stronger than we are" if r > 1.25 else ("about our match" if r > 0.8 else ("weaker than we are" if r > 0.35 else "no match for us")))


func _process(delta: float) -> void:
	_warn()
	if not visible: return
	if main.port_screen.visible or main.boarding.active or main.cine_focus != null or main.prologue != null or main.ship.wrecked:
		close()
		return
	_t -= delta
	var s: Dictionary = _ref
	var lost := _fleet().is_empty() or float(s.get("sink", 0.0)) > 0.98 or (s.pos as Vector2).distance_to(Vector2(main.ship.position.x, main.ship.position.z)) > REACH + 300.0
	_gone = _gone + delta if lost else 0.0
	if _gone > 4.0:
		close()
		return
	_mark.visible = not lost
	_mark.position = Vector3(s.pos.x, float(World.ships[s.type].length) * 0.95 + 3.0 - 10.0 * float(s.get("sink", 0.0)), s.pos.y)
	if _t <= 0.0:
		_t = 0.25
		refresh()


## A red mark over whoever is after us.
func _warn() -> void:
	var n := 0
	if main.cine_focus == null and main.prologue == null and not main.ship.docked:
		for f: Dictionary in Merchants.fleets:
			if f.role == "trade" or f.role == "escort" or not (f.get("target") is String) or not f.mode in ["hunt", "fight"]: continue
			for s: Dictionary in f.ships:
				if s.state == "sinking" or is_same(s, _ref): continue
				if n >= _reds.size(): _reds.append(_arrow(Color(0.95, 0.22, 0.16)))
				_reds[n].visible = true
				_reds[n].position = Vector3(s.pos.x, float(World.ships[s.type].length) * 0.95 + 3.0, s.pos.y)
				n += 1
	for i in range(n, _reds.size()): _reds[i].visible = false
