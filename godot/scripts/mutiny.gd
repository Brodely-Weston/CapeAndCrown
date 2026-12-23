extends CanvasLayer
## Stage 1.90: a crew that has not been paid. Wages mount up at sea and fall due in port (Economy.pay_wages); if the captain can't pay
## them then, he owes them, and the men who stay count the days. From the third they mutter; from the fifth, on any day at sea, they may
## come aft together. Then he can pay them, put them off with a promise (once), or face them down -- and if that goes wrong the ship is
## theirs. Slaves draw no wages and have no part in it; without two paid hands aboard there is no mutiny.

const MUTTER := 3
const PATIENCE := 5
const CHANCE := 0.12             # the day after that, and as much more each day...
const MOST := 0.7                # ...up to this
const PROMISE := 1.5

var main: Node3D
var ship: Ship
var _asking := false
var _text: Label
var _buttons: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 9
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	UIKit.dim(self, 0.35)
	var p := UIKit.panel(740.0)
	add_child(p)
	var v := UIKit.vbox(p, 10)
	UIKit.label(v, "The crew has come aft", 28, Color(0.62, 0.16, 0.1))
	_text = UIKit.label(v, "", 17)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(660, 0)
	for i in 3:
		var b := UIKit.button(v, "", answer.bind(i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 17)
		_buttons.append(b)
	Game.day_changed.connect(_new_day)


## How likely they are to rise today.
func chance() -> float:
	if Game.unpaid <= 0.0 or Economy.paid_hands(ship.crew_mix) < 2: return 0.0
	return clampf((Game.day - Game.unpaid_since - PATIENCE + 1) * CHANCE, 0.0, MOST)


func _new_day(_d: int) -> void:
	if ship.docked or ship.wrecked or main.cine_focus != null or main.boarding.active or _asking: return
	if Game.unpaid > 0.0 and Game.day - Game.unpaid_since == MUTTER and Economy.paid_hands(ship.crew_mix) >= 2:
		main.hud.message("The men are muttering about their pay. They stop when you come on deck.")
	if _rng.randf() < chance(): rise.call_deferred()


## How likely he is to face them down: worse the longer they have waited and the worse he looks; better with some veterans, who have seen
## what comes after a mutiny.
func nerve() -> float:
	var n := maxi(1, Economy.paid_hands(ship.crew_mix))
	return clampf(0.62 - 0.04 * (Game.day - Game.unpaid_since - PATIENCE) + 0.3 * float(ship.crew_mix.get("veteran", 0)) / n - 0.3 * (1.0 - Captain.health / Captain.max_health), 0.15, 0.85)


func rise() -> void:
	if _asking or Game.unpaid <= 0.0: return
	_asking = true
	var due := int(ceil(Game.arrears))
	var all := Economy.paid_hands(ship.crew_mix)
	_text.text = "%s of them, and nobody at the sheets. The boatswain has his cap on.\n\n“It's %d days since you should have paid us, Captain, and it's %d ducats now. We've been patient men. We're done with it.”" % [
		"All %d" % all, Game.day - Game.unpaid_since, due]
	_buttons[0].text = "1   Pay them what they are owed.   (%d ducats)" % due
	_buttons[0].disabled = Game.gold < due
	_buttons[1].text = "2   Promise them half as much again at the next port." if not Game.promised else "2   (They have had one promise. They won't take another.)"
	_buttons[1].disabled = Game.promised
	_buttons[2].text = "3   Face them down.   (%s)" % ["they might just throw you over the side", "it could go either way", "most of them won't meet your eye"][0 if nerve() < 0.4 else (1 if nerve() < 0.6 else 2)]
	visible = true
	get_tree().paused = true


func _input(event: InputEvent) -> void:
	if not _asking or not (event is InputEventKey): return
	get_viewport().set_input_as_handled()
	if event.pressed and not event.echo and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_3: answer(event.physical_keycode - KEY_1)


func answer(i: int) -> void:
	if not _asking or _buttons[i].disabled: return
	_asking = false
	visible = false
	get_tree().paused = false
	match i:
		0:
			Economy.pay_wages()
			main.hud.message("Coin counted out on the hatch cover. By the last man they are laughing again.")
		1:
			Game.promised = true
			Game.arrears = ceilf(Game.arrears * PROMISE)
			Game.unpaid = Game.arrears
			Game.unpaid_since = Game.day
			main.hud.message("They take your word for it: %d ducats, at the next port. They won't take it twice." % int(Game.arrears))
		2:
			if _rng.randf() < nerve(): _held()
			else: main.lose_ship("Too many hands, and none of them yours.\nThey put you over the side in the boat.\nYou row for two days, and fetch up at %s.")


## They back down. The ringleaders are put ashore; the rest are still owed.
func _held() -> void:
	var n := Economy.paid_hands(ship.crew_mix)
	var gone := clampi(int(ceil(n * _rng.randf_range(0.12, 0.25))), 1, n - 1)
	ship.set_crew_mix(Economy._remove_paid_hands(ship.crew_mix, gone))
	Game.arrears = floorf(Game.arrears * (1.0 - float(gone) / n))
	Game.unpaid = Game.arrears
	Game.unpaid_since = Game.day
	if _rng.randf() < 0.4: Captain.hurt(_rng.randf_range(6.0, 16.0), 0.4, "It cost you a split lip and a cracked rib.")
	main.hud.message("They look at each other, and then at their feet. %d ringleader%s put off in the boat; the rest go back to work, and are still owed %d." % [gone, " is" if gone == 1 else "s are", int(Game.arrears)])
