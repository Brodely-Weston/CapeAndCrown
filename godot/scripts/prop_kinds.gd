class_name PropKinds
## Stage 2.53: what stands about a town, by what sort of thing it is; and what may be walked through. One table for the town kits' pieces, the open world's decor and the things of each culture
## (data/town_things/<culture>.json: those go by what they are for). To let the captain through another sort of thing, or keep him out of one, change "through" here; for a single
## thing, name it in ALWAYS or NEVER. What may be walked through still has no path laid over it (people go round a flower bed, unless they are pushed), and it holds one up a little (slow).

const KINDS := {
	"greenery": {"through": true, "slow": 0.72, "for": ["garden", "pots"], "names": ["hedge", "flowerbed", "kitchen_garden", "flower_pots", "grass_tuft", "plot", "Bush", "bush"]},
	"cloth": {"through": true, "slow": 1.0, "for": ["banner"], "names": ["laundry", "door_awning"]},
	"small beasts": {"through": true, "slow": 0.9, "for": [], "names": ["chickens"]},
	"trees": {"through": false, "for": ["tree", "grove"], "names": ["orange_tree", "pergola", "tree_bed"]},          # (by the trunk: under the crown one walks)
	"beasts": {"through": false, "for": ["animal"], "names": []},
	"furniture": {"through": false, "for": ["sit", "table", "bed", "shelf", "bench", "store", "music", "play"], "names": ["bench_stone", "bench_wood"]},
	"goods": {"through": false, "for": ["goods", "food", "drink", "mat_goods", "fish_baskets", "arms"], "names": ["barrel_one", "barrels_group", "barrels_pyramid", "bales_group", "crates_group", "jars_group", "sacks_group", "fish_baskets", "jars", "barrels"]},
	"stalls": {"through": false, "for": ["stall"], "names": ["stall_bread", "stall_cloth", "stall_fish", "stall_fruit", "stall_pots", "stall_red", "stall_ochre", "stall_blue"]},
	"timber": {"through": false, "for": ["timber", "planks", "firewood"], "names": ["timber_stack", "plank_stack", "staves", "sawpit", "woodpile"]},
	"carts and boats": {"through": false, "for": ["cart", "boat"], "names": ["handcart", "oxcart", "boat_upturned", "ship_on_stocks", "cart"]},
	"harbour gear": {"through": false, "for": ["quay", "net_rack", "fish_rack", "pitch_pot"], "names": ["anchor_pile", "bollard", "net_rack", "fish_rack", "pitch_fire", "quay_crane", "ropewalk"]},
	"water": {"through": false, "for": ["well", "fountain", "water"], "names": ["wellhead", "well", "trough", "fountain_big", "fountain_small", "fountain_wall", "lavadouro"]},
	"workshops": {"through": false, "for": ["yard", "hearth", "cook", "fire"], "names": ["forge_yard", "kiln", "beehives", "haystack", "haystack_small", "mounting_block"]},          # (and every craft:...)
	"walls": {"through": false, "for": ["fence", "wall"], "names": ["infill", "infill_gate", "fence", "wall_white", "wall_stone", "street_arch"]},
	"monuments": {"through": false, "for": ["square", "shrine", "worship", "altar", "honour", "grave"], "names": ["pelourinho", "pelourinho_stone", "cruzeiro", "cross"]},
	"lamps and signs": {"through": false, "for": ["light", "lamp_post", "sign"], "names": []},
}
const ALWAYS := []
const NEVER := ["coral_garden_wall", "gopuram_flowers", "zen_garden_stones", "rock_garden", "laurel_pots", "potted_pines", "lotus_jars", "rug"]

static var _by_name := {}
static var _by_use := {}


## Its kind ("": none of these). name: "hedge", "t:<culture>:<thing>", "decor:<name>", "kit_<kit>:<name>"
static func of(name: String) -> String:
	if _by_name.is_empty():
		for k: String in KINDS:
			for n: String in KINDS[k].names: _by_name[n] = k
			for u: String in KINDS[k]["for"]: _by_use[u] = k
	var own := bare(name)
	if TownThings.is_thing(name):
		var f: Variant = TownThings.info(name)["for"]
		var use: String = f[0] if f is Array else f
		return "workshops" if use.begins_with("craft:") else _by_use.get(use, "")
	return _by_name.get(own, "lamps and signs" if own.begins_with("sign_") or own.begins_with("mark_") else "trees" if own.begins_with("Tree") else "")


static func bare(name: String) -> String:
	return name.get_slice(":", name.get_slice_count(":") - 1)


static func through(name: String) -> bool:
	var own := bare(name)
	if own in NEVER: return false
	return own in ALWAYS or KINDS.get(of(name), {}).get("through", false)


## How fast one goes through it (of his ordinary pace).
static func slow(name: String) -> float:
	return KINDS.get(of(name), {}).get("slow", 1.0)
