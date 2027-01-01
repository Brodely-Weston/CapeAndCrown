extends Node3D
## Draws the NPC fleets (merchants and pirates) simulated by the Merchants autoload: a ship model for every ship of each fleet near
## the camera, riding the waves, sails set and braced to the wind (furled at anchor), flying its nation's colours,
## when the camera is near enough. (Who they are: scripts/inspect_panel.gd.)

var DRAW_DIST := 2600.0       # from the view-distance setting (Settings.view("ships"))
const ROPE_DIST := 350.0
const WAKE_DIST := 900.0         # ships under way leave a wake this near
const CREW_DIST := 220.0         # crews are put aboard ships this close to the camera (and taken off beyond +60 m)


## What the crew script needs to know of an NPC ship (the player's Ship has the same properties).
class Hull extends RefCounted:
	var type_id := ""
	var tiller: Node3D
	var whipstaff: Node3D
	var wheel: Node3D
	var beam := 4.0
	var rowing := false
	var stamina := 1.0
const FLAGS := {
	"Castile": preload("res://assets/textures/flags/castile.png"),
	"Aragon": preload("res://assets/textures/flags/aragon.png"),
	"Morocco": preload("res://assets/textures/flags/maghreb.png"),
	"Tlemcen": preload("res://assets/textures/flags/maghreb.png"),
	"Corsairs": preload("res://assets/textures/flags/pirate.png"),
	"England": preload("res://assets/textures/flags/england.png"),
	"Scotland": preload("res://assets/textures/flags/scotland.png"),
	"Netherlands": preload("res://assets/textures/flags/burgundy.png"),
	"France": preload("res://assets/textures/flags/france.png"),
	"Hanse": preload("res://assets/textures/flags/hanse.png"),
	"Denmark": preload("res://assets/textures/flags/denmark.png"),
	"Muscovy": preload("res://assets/textures/flags/muscovy.png"),
	"Poland": preload("res://assets/textures/flags/poland.png"),
	"Lithuania": preload("res://assets/textures/flags/lithuania.png"),
	"Teutonic Order": preload("res://assets/textures/flags/teutonic.png"),
	"Livonia": preload("res://assets/textures/flags/livonia.png"),
	"Pomerania": preload("res://assets/textures/flags/pomerania.png"),
	"Hungary": preload("res://assets/textures/flags/hungary.png"),
	"Crimea": preload("res://assets/textures/flags/crimea.png"),
	"Sweden": preload("res://assets/textures/flags/sweden.png"),
	"Norway": preload("res://assets/textures/flags/norway.png"),
	# Stage 1.50: Oceania -- stand-in banners (no Pacific people flew flags; see tools/flags/build_flags.py oceania())
	"Tonga": preload("res://assets/textures/flags/tonga.png"), "Fiji": preload("res://assets/textures/flags/fiji.png"),
	"Samoa": preload("res://assets/textures/flags/samoa.png"), "Society Islands": preload("res://assets/textures/flags/society_islands.png"),
	"Hawaii": preload("res://assets/textures/flags/hawaii.png"), "Maui": preload("res://assets/textures/flags/maui.png"),
	"Oahu": preload("res://assets/textures/flags/oahu.png"), "Maori": preload("res://assets/textures/flags/maori.png"),
	"Pohnpei": preload("res://assets/textures/flags/pohnpei.png"), "Kosrae": preload("res://assets/textures/flags/kosrae.png"),
	"Chamorro": preload("res://assets/textures/flags/chamorro.png"), "Motu": preload("res://assets/textures/flags/motu.png"),
	# Stage 1.51: Melanesia and the Ainu (stand-ins), and the Kakizaki's crest
	"Kiriwina": preload("res://assets/textures/flags/kiriwina.png"), "Dobu": preload("res://assets/textures/flags/dobu.png"),
	"New Georgia": preload("res://assets/textures/flags/new_georgia.png"), "Malaita": preload("res://assets/textures/flags/malaita.png"),
	"Efate": preload("res://assets/textures/flags/efate.png"), "Kanak": preload("res://assets/textures/flags/kanak.png"),
	"Ainu": preload("res://assets/textures/flags/ainu.png"), "Kakizaki": preload("res://assets/textures/flags/kakizaki.png"),
	# Stage 1.52: the eastern Pacific (all stand-ins)
	"Rarotonga": preload("res://assets/textures/flags/rarotonga.png"), "Marquesas": preload("res://assets/textures/flags/marquesas.png"),
	"Tuamotu": preload("res://assets/textures/flags/tuamotu.png"), "Mangareva": preload("res://assets/textures/flags/mangareva.png"),
	"Rapa Nui": preload("res://assets/textures/flags/rapa_nui.png"), "Haida": preload("res://assets/textures/flags/haida.png"),
	"Makah": preload("res://assets/textures/flags/makah.png"), "Chumash": preload("res://assets/textures/flags/chumash.png"),
	"Zapotec": preload("res://assets/textures/flags/zapotec.png"), "Aztec": preload("res://assets/textures/flags/aztec.png"),
	"Cueva": preload("res://assets/textures/flags/cueva.png"), "Manteno": preload("res://assets/textures/flags/manteno.png"),
	"Inca": preload("res://assets/textures/flags/inca.png"),
	# Stage 1.53: the Caribbean (stand-ins)
	"Xaragua": preload("res://assets/textures/flags/xaragua.png"), "Higuey": preload("res://assets/textures/flags/higuey.png"),
	"Boriken": preload("res://assets/textures/flags/boriken.png"), "Cuba": preload("res://assets/textures/flags/cuba_taino.png"),
	"Jamaica": preload("res://assets/textures/flags/jamaica_taino.png"), "Lucayans": preload("res://assets/textures/flags/lucayans.png"),
	"Kalinago": preload("res://assets/textures/flags/kalinago.png"),
	# Stage 1.56: the Gulf, Yucatan and Central America (stand-ins)
	"Ecab": preload("res://assets/textures/flags/ecab.png"), "Cozumel": preload("res://assets/textures/flags/cozumel.png"),
	"Chetumal": preload("res://assets/textures/flags/chetumal.png"), "Champoton": preload("res://assets/textures/flags/champoton.png"),
	"Campeche": preload("res://assets/textures/flags/campeche.png"), "Chontal": preload("res://assets/textures/flags/chontal.png"),
	"Coatzacualco": preload("res://assets/textures/flags/coatzacualco.png"), "Totonac": preload("res://assets/textures/flags/totonac.png"),
	"Huastec": preload("res://assets/textures/flags/huastec.png"), "Calusa": preload("res://assets/textures/flags/calusa.png"),
	"Tocobaga": preload("res://assets/textures/flags/tocobaga.png"), "Pech": preload("res://assets/textures/flags/pech.png"),
	"Veragua": preload("res://assets/textures/flags/veragua.png"),
	# Stage 1.58: North America's Atlantic coast (stand-ins)
	"Beothuk": preload("res://assets/textures/flags/beothuk.png"),
	"Mikmaq": preload("res://assets/textures/flags/mikmaq.png"),
	"Innu": preload("res://assets/textures/flags/innu.png"),
	"Stadacona": preload("res://assets/textures/flags/stadacona.png"),
	"Hochelaga": preload("res://assets/textures/flags/hochelaga.png"),
	"Wabanaki": preload("res://assets/textures/flags/wabanaki.png"),
	"Wampanoag": preload("res://assets/textures/flags/wampanoag.png"),
	"Lenape": preload("res://assets/textures/flags/lenape.png"),
	"Chesapeake": preload("res://assets/textures/flags/chesapeake.png"),
	"Roanoke": preload("res://assets/textures/flags/roanoke.png"),
	"Guale": preload("res://assets/textures/flags/guale.png"),
	"Timucua": preload("res://assets/textures/flags/timucua.png"),
	"Tequesta": preload("res://assets/textures/flags/tequesta.png"),
	# Stage 1.68: the far south of South America (stand-ins)
	"Charrua": preload("res://assets/textures/flags/charrua.png"),
	"Guarani": preload("res://assets/textures/flags/guarani.png"),
	"Querandi": preload("res://assets/textures/flags/querandi.png"),
	"Tehuelche": preload("res://assets/textures/flags/tehuelche.png"),
	"Selknam": preload("res://assets/textures/flags/selknam.png"),
	"Yaghan": preload("res://assets/textures/flags/yaghan.png"),
	"Kawesqar": preload("res://assets/textures/flags/kawesqar.png"),
	"Chono": preload("res://assets/textures/flags/chono.png"),
	"Huilliche": preload("res://assets/textures/flags/huilliche.png"),
	"Mapuche": preload("res://assets/textures/flags/mapuche.png"),
	"Chango": preload("res://assets/textures/flags/chango.png"),
	# Stage 1.57: Brazil and Tierra Firme (stand-ins)
	"Potiguara": preload("res://assets/textures/flags/potiguara.png"),
	"Caete": preload("res://assets/textures/flags/caete.png"),
	"Tupinamba": preload("res://assets/textures/flags/tupinamba.png"),
	"Tupiniquim": preload("res://assets/textures/flags/tupiniquim.png"),
	"Carijo": preload("res://assets/textures/flags/carijo.png"),
	"Arua": preload("res://assets/textures/flags/arua.png"),
	"Guaiqueri": preload("res://assets/textures/flags/guaiqueri.png"),
	"Cumanagoto": preload("res://assets/textures/flags/cumanagoto.png"),
	"Iere": preload("res://assets/textures/flags/iere.png"),
	"Caquetio": preload("res://assets/textures/flags/caquetio.png"),
	"Anu": preload("res://assets/textures/flags/anu.png"),
	"Tairona": preload("res://assets/textures/flags/tairona.png"),
	"Kalamari": preload("res://assets/textures/flags/kalamari.png"),
	# the Mediterranean (Stage 1.32)
	"Venice": preload("res://assets/textures/flags/venice.png"),
	"Genoa": preload("res://assets/textures/flags/genoa.png"),
	"Florence": preload("res://assets/textures/flags/florence.png"),
	"Papal States": preload("res://assets/textures/flags/papacy.png"),
	"Ragusa": preload("res://assets/textures/flags/ragusa.png"),
	"Ottoman": preload("res://assets/textures/flags/ottoman.png"),
	"Hospitallers": preload("res://assets/textures/flags/hospitallers.png"),
	"Mamluk": preload("res://assets/textures/flags/mamluk.png"),
	"Hafsid": preload("res://assets/textures/flags/hafsid.png"),
	# Africa and the Red Sea (Stage 1.34): placeholder banners of our own, not the states' historical flags
	"Kilwa": preload("res://assets/textures/flags/kilwa.png"),
	"Mombasa": preload("res://assets/textures/flags/mombasa.png"),
	"Malindi": preload("res://assets/textures/flags/malindi.png"),
	"Swahili": preload("res://assets/textures/flags/swahili.png"),
	"Mogadishu": preload("res://assets/textures/flags/mogadishu.png"),
	"Adal": preload("res://assets/textures/flags/adal.png"),
	"Tahirid": preload("res://assets/textures/flags/tahirid.png"),
	"Ethiopia": preload("res://assets/textures/flags/ethiopia.png"),
	# Stage 1.36: the Indian Ocean (placeholders)
	"Hormuz": preload("res://assets/textures/flags/hormuz.png"),
	"Kathiri": preload("res://assets/textures/flags/kathiri.png"),
	"Samma": preload("res://assets/textures/flags/samma.png"),
	"Gujarat": preload("res://assets/textures/flags/gujarat.png"),
	"Ahmadnagar": preload("res://assets/textures/flags/ahmadnagar.png"),
	"Bijapur": preload("res://assets/textures/flags/bijapur.png"),
	"Vijayanagara": preload("res://assets/textures/flags/vijayanagara.png"),
	"Kolathiri": preload("res://assets/textures/flags/kolathiri.png"),
	"Calicut": preload("res://assets/textures/flags/calicut.png"),
	"Cochin": preload("res://assets/textures/flags/cochin.png"),
	"Venad": preload("res://assets/textures/flags/venad.png"),
	"Kotte": preload("res://assets/textures/flags/kotte.png"),
	"Maldives": preload("res://assets/textures/flags/maldives.png"),
	"Bengal": preload("res://assets/textures/flags/bengal.png"),
	# Stage 1.37: Jaffna's Nandi flag, and Malacca's swallowtail (cut out by the flag shader)
	"Jaffna": preload("res://assets/textures/flags/jaffna.png"),
	"Malacca": preload("res://assets/textures/flags/malacca.png"),
	# Stage 1.41: the Gulf's head, the Bay of Bengal and Sumatra
	"Pegu": preload("res://assets/textures/flags/pegu.png"),
	"Ayutthaya": preload("res://assets/textures/flags/ayutthaya.png"),
	"Mushasha": preload("res://assets/textures/flags/mushasha.png"),
	"Jabrid": preload("res://assets/textures/flags/jabrid.png"),
	"Gajapati": preload("res://assets/textures/flags/gajapati.png"),
	"Arakan": preload("res://assets/textures/flags/arakan.png"),
	"Aceh": preload("res://assets/textures/flags/aceh.png"),
	"Pedir": preload("res://assets/textures/flags/pedir.png"),
	"Pasai": preload("res://assets/textures/flags/pasai.png"),
	"Aru": preload("res://assets/textures/flags/aru.png"),
	"Barus": preload("res://assets/textures/flags/barus.png"),
	# Stage 1.42: the mainland of South-East Asia
	"Patani": preload("res://assets/textures/flags/patani.png"),
	"Cambodia": preload("res://assets/textures/flags/cambodia.png"),
	"Champa": preload("res://assets/textures/flags/champa.png"),
	"DaiViet": preload("res://assets/textures/flags/daiviet.png"),
	# Stage 1.43: the archipelago
	"Demak": preload("res://assets/textures/flags/demak.png"),
	"Tuban": preload("res://assets/textures/flags/tuban.png"),
	"Gresik": preload("res://assets/textures/flags/gresik.png"),
	"Majapahit": preload("res://assets/textures/flags/majapahit.png"),
	"Sunda": preload("res://assets/textures/flags/sunda.png"),
	"Palembang": preload("res://assets/textures/flags/palembang.png"),
	"Bali": preload("res://assets/textures/flags/bali.png"),
	"Brunei": preload("res://assets/textures/flags/brunei.png"),
	"Sulu": preload("res://assets/textures/flags/sulu.png"),
	"Cebu": preload("res://assets/textures/flags/cebu.png"),
	"Butuan": preload("res://assets/textures/flags/butuan.png"),
	"Ternate": preload("res://assets/textures/flags/ternate.png"),
	"Tidore": preload("res://assets/textures/flags/tidore.png"),
	"Banda": preload("res://assets/textures/flags/banda.png"),
	"Hitu": preload("res://assets/textures/flags/hitu.png"),
	# Stage 1.46: East Asia
	"Ming": preload("res://assets/textures/flags/ming.png"),
	"Joseon": preload("res://assets/textures/flags/joseon.png"),
	"Ashikaga": preload("res://assets/textures/flags/ashikaga.png"),
	"Hosokawa": preload("res://assets/textures/flags/hosokawa.png"),
	"Ouchi": preload("res://assets/textures/flags/ouchi.png"),
	"Shimazu": preload("res://assets/textures/flags/shimazu.png"),
	"So": preload("res://assets/textures/flags/so.png"),
	"Matsura": preload("res://assets/textures/flags/matsura.png"),
	"Hojo": preload("res://assets/textures/flags/hojo.png"),
	"Ryukyu": preload("res://assets/textures/flags/ryukyu.png"),
}

var camera: Camera3D
var _ships := {}         # ship uid -> visual {node, model, sails, ropes, ...}
var _t := 0.0


func _ready() -> void:
	Merchants.visual_reset.connect(forget)


## Draw a ship afresh next frame (she changed hands: new colours, new crew).
func forget(uid: int) -> void:
	if _ships.has(uid):
		if _ships[uid].get("fled") and is_instance_valid(_ships[uid].fled): (_ships[uid].fled as Abandon).leave_ship()
		(_ships[uid].node as Node3D).queue_free()
		if _ships[uid].get("wake"): (_ships[uid].wake as Node3D).queue_free()
		_ships.erase(uid)


## Stage 2.68: this ship has gone down as far as she will: whoever asks has her from now on, as she lies ({}: she is not drawn). Her people stay in the water.
func hand_over(uid: int) -> Dictionary:
	if not _ships.has(uid): return {}
	var v: Dictionary = _ships[uid]
	_ships.erase(uid)
	if v.get("fled"): (v.fled as Abandon).leave_ship()
	elif v.get("crew"): (v.crew as Node3D).queue_free()
	if v.get("wake"): (v.wake as Node3D).queue_free()
	(v.ropes as Node3D).set_process(false)
	return v


## The drawn ship for a Merchants ship uid: {node, model, crew, ...} or {}.
func visual(uid: int) -> Dictionary:
	return _ships.get(uid, {})


var min_draw := 0.0              # Stage 1.70: the prologue draws ships further off than the setting (its sweeps over ports)
## Stage 1.70: hull models are loaded in the background. A model read from disk on the frame a ship came into view
## (0.15-0.3 s for one hull, more with its textures sent to the card) froze the game: a pirate closing, a fleet coming
## round a headland in the middle of a fight. Now the ship is drawn a few frames later, once her model is in; the
## models of hulls seen lately are kept (KEEP_MODELS seconds after the last of them went out of sight) so a type that
## comes and goes is not read again each time. The prologue loads at once (sync_load): its shots open on their ships.
var try_gently := false                   # (tests)
var sync_load := false
const KEEP_MODELS := 180.0
var _models := {}                # model path -> PackedScene
var _model_used := {}            # model path -> time last drawn (_t)
var _loading := {}               # model path -> true while a background load is under way
var _evict_t := 0.0


## The model for a hull, or null while it is still loading in the background (asked for now if not yet).
func _model(type_id: String, wait := false) -> PackedScene:
	var path := Ship.model_path(type_id)
	_model_used[path] = _t
	if _models.has(path):
		return _models[path]
	if wait or sync_load:
		var sc: PackedScene = load(path)
		_models[path] = sc
		_loading.erase(path)
		return sc
	if not _loading.has(path):
		if ResourceLoader.load_threaded_request(path) == OK:
			_loading[path] = true
		else:
			_models[path] = load(path)
			return _models[path]
	var st := ResourceLoader.load_threaded_get_status(path)
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		_models[path] = ResourceLoader.load_threaded_get(path)
		_loading.erase(path)
		return _models[path]
	if st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_loading.erase(path)
		_models[path] = load(path)
		return _models[path]
	return null


## Stage 1.71: every ship in range drawn at once, waiting for any model still loading (a boarding needs its ship).
func draw_now() -> void:
	var was := sync_load
	sync_load = true
	_process(0.0)
	sync_load = was


## Stage 1.71: have these hulls' models read in the background (for the loading screen); the share that is in. They are
## kept ten minutes even if no such ship is met.
func preload_models(types: Array) -> float:
	if types.is_empty():
		return 1.0                       # (a quiet port: no ship about for miles)
	var got := 0
	for t: String in types:
		if _model(t) != null:
			got += 1
			_model_used[Ship.model_path(t)] = _t + 600.0
	return float(got) / maxf(1.0, types.size())


func _evict_models() -> void:
	var in_use := {}
	for uid in _ships:
		in_use[String(_ships[uid].get("path", ""))] = true
	for path in _models.keys():
		if not in_use.has(path) and _t - float(_model_used.get(path, 0.0)) > KEEP_MODELS:
			_models.erase(path)
			_model_used.erase(path)


func _process(delta: float) -> void:
	DRAW_DIST = maxf(Settings.view("ships"), min_draw)
	if camera == null or not Merchants.ready_done:
		return
	_t += delta
	var cam := camera.global_position
	var cam2 := Vector2(cam.x, cam.z)
	var seen := {}
	for f in Merchants.fleets:
		var lead: Vector2 = Merchants.lead_pos(f)
		if lead.distance_to(cam2) > DRAW_DIST + 300.0:
			continue
		var w := World.wind_at(lead.x, lead.y)
		for pose in Merchants.ship_poses(f):
			var p: Vector2 = pose[0]
			if p.distance_to(cam2) > DRAW_DIST:
				continue
			var uid: int = pose[3]
			if float(pose[2]) >= 1.0: continue                       # (gone, or a wreck now: wreck_view.gd)
			if not _ships.has(uid):
				if _model(pose[4]) == null:
					continue                     # (her model is still loading: drawn in a frame or two)
				_ships[uid] = _make_ship(pose[4], f.nation)
				for s: Dictionary in f.ships:
					if int(s.uid) == uid:
						_ships[uid].s = s
						Shipwright.dress(_ships[uid].model, s.type, s.get("build", {}))
						ShipGear.show(_ships[uid].model, s.type, s.get("build", {}), s.get("fittings", {}))
						if not ShipGear.sails(_ships[uid].model).is_empty(): _ships[uid].ropes = ShipRopes.lie(_ships[uid].model, s.type, "", false)
						ShipGuns.arm(_ships[uid].model, Guns.fit_out(s), uid)
			seen[uid] = true
			_pose_ship(_ships[uid], p, pose[1], pose[5], float(pose[2]), w, delta, cam)
			_man(_ships[uid], f, uid, p.distance_to(cam2))
			var her: Dictionary = _ships[uid].get("s", {})
			if her.has("max_hp"): ShipGuns.wear(_ships[uid].model, float(her.hp) / maxf(1.0, float(her.max_hp)), float(her.get("rig", 1.0)))
	for uid in _ships.keys():
		if not seen.has(uid): forget(uid)
	_evict_t -= delta
	if _evict_t <= 0.0:
		_evict_t = 10.0
		_evict_models()


## Stage 1.83: where a fleet's people are from (scripts/regions.gd): her nation's part of the world; corsairs, their lair's.
static func region_of(f: Dictionary) -> String:
	var n: String = f.get("nation", "")
	var here := Regions.of_nation(n)
	if Clothing.data().regions.has(here): return here
	if f.has("lair"):
		var r := Regions.at_place(f.lair)
		if Clothing.data().regions.has(r) and not r in Regions.CHRISTIAN + ["levant"]: return r
	return "maghreb" if n == "Corsairs" else "iberia"


## Put a crew aboard a ship near the camera, or take it off one that has drawn away: merchant masters in plain
## coats with sailors, patrols like the player's own, and corsairs (the fleet's flagship carrying their captain
## with his parrot).
func _man(v: Dictionary, f: Dictionary, uid: int, dist: float) -> void:
	if v.has("fled"): return                                      # (Stage 2.68: they have taken to the water)
	var crew: Node3D = v.get("crew")
	if crew and String(v.get("s", {}).get("state", "")) == "sinking" and int(v.s.get("crew", 1)) > 0:
		var a := Abandon.begin(crew, self, float(v.beam), float(v.length))
		v.fled = a
		v.crew = null
		if a == null: crew.queue_free()
		return
	if crew and dist > CREW_DIST + 60.0:
		crew.queue_free()
		v.crew = null
		return
	if crew:
		# Stage 2.14: all hands on deck while she is in a fight, as many as are left of them
		var fighting: bool = f.get("mode", "") in ["fight", "flee"] or not (f.get("foes", {}) as Dictionary).is_empty() or (f.get("role", "") == "escort" and Combat.in_fight)
		if f.get("mode", "") == "hunt" and f.get("target") is String and f.target == "player" and Combat.in_fight: fighting = true
		crew.quarters(fighting)
		var s: Dictionary = v.get("s", {})
		if crew.manning > 0.0 and s.has("crew") and int(s.crew) != crew.hands: crew.set_manning(float(s.crew) / maxf(1.0, float(World.ships[v.type].crew_max)))
		return
	if dist > CREW_DIST or v.get("manning", false):
		return
	var role: String = f.get("role", "trade")
	var flagship: bool = not (f.ships as Array).is_empty() and int(f.ships[0].uid) == uid
	var o := {"rowers": false, "seed": uid, "region": region_of(f)}
	var europe: bool = o.region in Regions.CHRISTIAN
	match role:
		"pirate":
			o.captain = "corsair_captain" if flagship else "sailor"
			o.parrot = flagship
		"trade": o.captain = "shipmaster" if europe else "rich"
		_: o.captain = "captain" if europe else "rich"
	var h := Hull.new()
	h.type_id = v.type
	h.tiller = (v.model as Node3D).find_child("Tiller", true, false)
	h.whipstaff = (v.model as Node3D).find_child("Whipstaff", true, false)
	h.wheel = (v.model as Node3D).find_child("Wheel", true, false)
	h.beam = float(v.beam)
	crew = preload("res://scripts/crew.gd").new()
	(v.model as Node3D).add_child(crew)
	if sync_load or DisplayServer.get_name() == "headless" and not try_gently: crew.setup(h, o)
	else:
		v.manning = true
		await crew.setup(h, o, true)
		v.manning = false
	v.crew = crew
	# as many hands on deck as she has aboard
	var st: Dictionary = World.ships[v.type]
	for s in f.ships:
		if int(s.uid) == uid:
			crew.set_manning(float(s.get("crew", st.crew_max)) / maxf(1.0, float(st.crew_max)))


## [[model, type]] of those as near as that. (Stage 2.76: the rain falls on their decks as well.)
func near(at: Vector3, far: float) -> Array:
	return _ships.values().filter(func(s: Dictionary) -> bool: return (s.node as Node3D).position.distance_squared_to(at) < far * far).map(func(s: Dictionary) -> Array: return [s.model, s.type])


func _make_ship(type_id: String, nation: String) -> Dictionary:
	var node := Node3D.new()
	add_child(node)
	var model := _model(type_id, true).instantiate() as Node3D
	node.add_child(model)
	ToonMaterials.apply(model)
	var sails: Array = []
	for piv: Node3D in model.find_children("Pivot_*", "", true, false):
		var n := String(piv.name).substr(6)
		var sm := piv.find_child("Sail_" + n, false, false) as MeshInstance3D
		if sm == null:
			continue
		var square := n.begins_with("Sq")
		var mat := sm.get_surface_override_material(0)
		if mat:
			sm.set_meta("own_sail", true)
			mat = mat.duplicate()
			sm.set_surface_override_material(0, mat)
			mat.set_shader_parameter("billow_axis", Vector3(0, 0, -1) if square else Vector3(1, 0, 0))
			if not _shows_mark(type_id, nation):
				# plain canvas: the Cross of the Order of Christ is for Portuguese sails only (English-built ships
				# under English colours keep their cross of St George)
				mat.set_shader_parameter("use_texture", false)
				mat.set_shader_parameter("albedo", Color(0.93, 0.89, 0.80))
		var off_node := piv.find_child("SideOffset_" + n, false, false) as Node3D
		var lim_node := piv.find_child("BraceLimit_" + n, false, false) as Node3D
		sails.append({"pivot": piv, "sail": sm, "yard": piv.find_child("Yard_" + n, false, false), "square": square, "name": n, "aabb": sm.get_aabb(), "limit": lim_node.position.x if lim_node else (0.55 if square else 1.05),
			"shrouds": [model.find_child("Shrouds_%s_L" % n, true, false), model.find_child("Shrouds_%s_R" % n, true, false)],
			"sprit": n == "SqSprit", "mat": mat, "offset": off_node.position.x if off_node else 0.0, "side": 1.0, "fill": 1.0})
	# colours
	if not FLAGS.has(nation) and nation != "Portugal":
		# (Stage 1.34) a nation with no flag drawn yet flies none, rather than the Portuguese flag the models carry
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name)
			if nm == "Flag" or nm == "Ensign" or nm.begins_with("Pennant"):
				mi.visible = false
	if FLAGS.has(nation):
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name)
			if nm == "Flag" or nm == "Ensign":
				var m := mi.get_surface_override_material(0).duplicate() as ShaderMaterial
				m.set_shader_parameter("albedo_texture", FLAGS[nation])
				mi.set_surface_override_material(0, m)
			elif nm.begins_with("Pennant"):
				mi.visible = false
	# oars run in alongside, as at the quay
	for oar: Node3D in model.find_children("Oar_*", "", true, false):
		if oar.find_child("Paddle_*", false, false):        # (nobody sits in her at this distance: her paddles are put away)
			oar.visible = false
			continue
		var g := oar.find_child("OarGrip_*", false, false) as Node3D
		var sd := -1.0 if String(oar.name).begins_with("Oar_L") else 1.0
		oar.rotation = Vector3(0.0, oar.rotation.y - sd * PI * 0.5, (atan2(g.position.y, -g.position.x) if g else 0.3))
	OarBank.gather(model)                                 # (Stage 2.20: drawn together)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var nm := String(mi.name)
		if nm.begins_with("Sail") or nm.begins_with("Flag") or nm.begins_with("Pennant") or nm.begins_with("Ensign"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var ropes := ShipRopes.new()
	model.add_child(ropes)
	ropes.setup(model, true)
	ropes.visible = false
	return {"node": node, "model": model, "type": type_id, "path": Ship.model_path(type_id), "sails": sails, "ropes": ropes, "phase": randf() * TAU,
		"length": float(World.ships[type_id].length), "beam": float(World.ships[type_id].beam), "reef": 0.12,
		"gun": Ship.gunwale(type_id, model)}


## The hulls nearest the camera, for the ocean's hull mask (see Ship.hull_masks): up to `n` pairs.
func hull_masks(cam: Vector3, n: int) -> Array:
	var near: Array = []
	for s: Dictionary in _ships.values():
		var node: Node3D = s.node
		if not node.visible or float(s.get("sink", 0.0)) > 0.0:
			continue
		var d := Vector2(node.position.x - cam.x, node.position.z - cam.z).length() - float(s.length)
		if d < 260.0:
			near.append([d, s])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = []
	for i in mini(n, near.size()):
		var s: Dictionary = near[i][1]
		var node: Node3D = s.node
		var h: float = node.rotation.y
		out.append_array(Ship.masks(s.type, s.model, node, Vector3(-sin(h), 0.0, -cos(h)), float(s.length), float(s.beam), float(s.gun)))
		if out.size() >= n: break
	return out.slice(0, n)


func _pose_ship(s: Dictionary, p: Vector2, heading: float, sailing: bool, sink: float, w: Vector2, delta: float, cam: Vector3) -> void:
	var node: Node3D = s.node
	var L: float = s.length
	var B: float = s.beam
	var fwd := Vector2(-sin(heading), -cos(heading))
	var lft := Vector2(-cos(heading), sin(heading))
	# Stage 2.27: the sea under a ship far off is looked up every few frames (she sways on by her springs meanwhile)
	var away := Vector2(p.x - cam.x, p.y - cam.z).length()
	var every := 1 if away < 500.0 else (2 if away < 1200.0 else 4)
	s.tick = int(s.get("tick", randi() % 4)) + 1
	if not s.has("sea") or int(s.tick) % every == 0: s.sea = World.hull_heights(p.x, p.y, fwd.x, fwd.y, L * 0.4, B)
	var sea: PackedFloat32Array = s.sea
	var wh := sea[0]
	var hf := sea[1]
	var hb := sea[2]
	var hl := sea[3]
	var hr := sea[4]
	# a ship that is going down settles by the stern and heels over before she goes
	# (Stage 2.68: .. down to her deck, and there she stays, awash: she is the wreck that lies there afterwards. Only close in by a harbour does she go to the bottom)
	var floats: bool = s.get("s", {}).get("floats", false)
	var settle := sink * sink * (3.0 - 2.0 * sink) if floats else sink * sink
	var lurch := sin(sink * PI) * 0.16 if floats else 0.0
	s.sink = sink
	# Stage 1.33: rolling, pitching and heaving as damped springs, like the player's ship (scripts/ship.gd):
	# she heels to leeward under sail and outward in a turn, and sways on after the waves pass
	var d := minf(delta, 0.05)
	var yaw_rate := angle_difference(float(s.get("last_h", heading)), heading) / maxf(d, 0.001)
	s.last_h = heading
	var push := Vector2(-sin(w.x), -cos(w.x)).dot(lft)
	var rig: String = World.ships[s.type].get("rig", "square")
	var target_roll := atan2(hr - hl, B * 2.0) * 0.9 + clampf(-yaw_rate * 3.0, -0.1, 0.1) \
		+ push * float(s.reef) * (1.0 if float(s.reef) > 0.5 else 0.0) * clampf(w.y, 0.0, 1.6) * (0.11 if rig == "lateen" else 0.08) * (1.0 - settle) + (settle * 0.20 + lurch if floats else settle * 0.6)
	var wr := TAU / (4.0 + L * 0.07)
	var zr := 0.1 + 0.15 * float(s.reef)
	s.roll_v = float(s.get("roll_v", 0.0)) + (wr * wr * (target_roll - float(s.get("roll", 0.0))) - 2.0 * zr * wr * float(s.get("roll_v", 0.0))) * d
	s.roll = clampf(float(s.get("roll", 0.0)) + s.roll_v * d, -0.32 - settle, 0.32 + settle)
	var wp := TAU / (2.6 + L * 0.045)
	var target_pitch := atan2(hf - hb, L * 0.8) * 0.85 * (1.0 - settle * 0.8) - (settle * 0.07 + lurch * 0.5 if floats else settle * 0.35)
	s.pitch_v = float(s.get("pitch_v", 0.0)) + (wp * wp * (target_pitch - float(s.get("pitch", 0.0))) - 2.0 * 0.32 * wp * float(s.get("pitch_v", 0.0))) * d
	s.pitch = clampf(float(s.get("pitch", 0.0)) + s.pitch_v * d, -0.2 - settle, 0.2)
	var big := clampf((L - 5.0) / 30.0, 0.0, 1.0)
	var wh_ := TAU / (1.3 + L * 0.05)
	var y_target := (wh * 2.0 + hf + hb + hl + hr) / 6.0 * lerpf(1.0, 0.86, big) - 0.3 * lerpf(0.35, 1.0, big) * (1.0 - 0.6 * settle if floats else 1.0) - settle * (WreckView.depth(s.type, true) if floats else L * 0.45 + 6.0)
	if not s.has("y") or absf(float(s.y) - y_target) > 8.0 and sink <= 0.0:
		s.y = y_target                    # (a ship just drawn, or one that has jumped: no spring from far off)
		s.y_v = 0.0
	s.y_v = float(s.get("y_v", 0.0)) + (wh_ * wh_ * (y_target - float(s.y)) - 2.0 * 0.55 * wh_ * float(s.y_v)) * d
	s.y = float(s.y) + s.y_v * d
	node.position = Vector3(p.x, s.y, p.y)
	node.rotation = Vector3(s.pitch, heading + clampf(-float(s.roll_v) * 0.12, -0.035, 0.035), s.roll)
	node.visible = sink < 0.999 or floats
	if away < BowSpray.SEEN and sink <= 0.0:                          # (Stage 2.84)
		if not s.has("slam"): s.slam = {}
		var hard := BowSpray.slam(s.slam, hf - (float(s.y) + sin(float(s.pitch)) * L * 0.4), float(s.get("way", 0.0)), delta)
		if hard > 0.0: BowSpray.burst(Vector3(p.x + fwd.x * L * Ship.STEM, hf, p.y + fwd.y * L * Ship.STEM), Vector3(fwd.x, 0.0, fwd.y), B * 0.45, float(s.get("way", 0.0)), hard)
	if sink > 0.55 and not s.get("struck", false):                   # (her colours are gone, and her oars adrift)
		s.struck = true
		for n: Node3D in s.model.find_children("*", "Node3D", true, false):
			var nm := String(n.name)
			if nm.begins_with("Flag") or nm.begins_with("Ensign") or nm.begins_with("Pennant") or nm.begins_with("Oar"): n.visible = false
	# sails: set while under way, furled at anchor; braced and filled by the wind like the player's ship
	s.reef = move_toward(float(s.reef), 1.0 if sailing else 0.12, delta * 0.3)
	var rel := angle_difference(w.x, heading)
	var belly := signf(sin(rel)) if absf(sin(rel)) > 0.1 else 1.0
	var ar := absf(rel)
	for sl in s.sails:
		var sm: MeshInstance3D = sl.sail
		var piv: Node3D = sl.pivot
		if absf(sm.scale.y - float(s.reef)) > 0.0005: sm.scale = Vector3(1.0, s.reef, 1.0)
		var target := 1.0
		if sl.square:
			target = 1.0 - smoothstep(1.85, 2.55, ar) * 1.7
			if sl.sprit: target = maxf(target, 0.06)
			piv.rotation.y = lerp_angle(piv.rotation.y, clampf(rel * 0.55, -float(sl.limit), float(sl.limit)), minf(1.0, delta * 1.2))
		else:
			target = belly * lerpf(0.9, 0.15, smoothstep(2.45, 2.9, ar))
			piv.rotation.y = lerp_angle(piv.rotation.y, belly * lerpf(0.12, minf(float(sl.limit), 1.05), 1.0 - ar / PI), minf(1.0, delta * 1.5))
		if not sailing:
			target *= 0.3
		sl.fill = move_toward(float(sl.fill), target, delta * 0.9)
		if sl.mat:
			Ship._tell(sl, "fill", sl.fill)
			Ship._tell(sl, "wind", clampf(w.y, 0.3, 2.0) * float(s.reef))
		if not sl.square and float(sl.offset) > 0.0:
			sl.side = move_toward(float(sl.side), signf(sl.fill) if absf(sl.fill) > 0.08 else float(sl.side), delta * 1.4)
			sm.position.x = float(sl.offset) * float(sl.side)
			if sl.yard:
				(sl.yard as Node3D).position.x = float(sl.offset) * float(sl.side)
	if away < ROPE_DIST and sailing:                                      # (Stage 2.59: her canvas and her rigging clear of each other, as on the player's ship)
		var gone := {}
		for sl in s.sails:
			if sl.square or sl.shrouds[0] == null or sl.shrouds[1] == null: continue
			sl.shrouds[0].visible = float(sl.side) > -0.3
			sl.shrouds[1].visible = float(sl.side) < 0.3
			for e: Array in [[0, "L"], [1, "R"]]: if not sl.shrouds[e[0]].visible: gone[String(sl.name) + e[1]] = true
		var all := SailClear.lines(s.model, s.path)
		for sl in s.sails: SailClear.mind(sl, s.model, all, gone)
	# her wake (Stage 2.27)
	var foam: Wake = s.get("wake")
	if foam or (away < WAKE_DIST and sailing and settle <= 0.0):
		if foam == null:
			foam = Wake.new()
			add_child(foam)
			s.wake = foam
		var gone := p.distance_to(s.get("last_p", p))
		s.way = lerpf(float(s.get("way", 0.0)), gone / maxf(delta, 0.001) if delta > 0.0 and gone < 30.0 else 0.0, minf(1.0, delta * 2.0))
		foam.trail(p, Vector3(fwd.x, 0.0, fwd.y), float(s.way) if away < WAKE_DIST + 100.0 and sailing and settle <= 0.0 else 0.0, L, B, delta)
	s.last_p = p
	var ropes: ShipRopes = s.ropes
	ropes.visible = node.global_position.distance_to(cam) < ROPE_DIST
	ropes.set_process(ropes.visible)


## Whether a ship's sails keep their painted mark under these colours (Stage 1.25): the Cross of the Order of Christ
## only under Portugal's, St George's only under England's; plain and striped canvas show anywhere.
func _shows_mark(type_id: String, nation: String) -> bool:
	match String(World.ships[type_id].get("sail_mark", "christ")):
		"christ": return nation == "Portugal"
		"george": return nation == "England"
	return true
