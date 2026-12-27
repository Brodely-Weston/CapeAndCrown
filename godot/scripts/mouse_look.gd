class_name MouseLook
extends Node
## Stage 2.38: looking about through somebody's eyes, ashore or on deck: the mouse turns his head without a button held, so it is taken for as long as nothing else wants it (a menu, a
## conversation, the game paused, another window), and given back the moment something does. `wanted` says whether his eyes are being used just now.

var wanted: Callable
var _mine := false


static func on(owner_: Node, asks: Callable) -> MouseLook:
	var n := MouseLook.new()
	n.name = "MouseLook"
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	n.wanted = asks
	owner_.add_child(n)
	return n


func _process(_delta: float) -> void:
	var take: bool = not get_tree().paused and get_window().has_focus() and not UIKit.modal_open(get_tree()) and bool(wanted.call())
	if take:
		_mine = true
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif _mine:                                    # (only what it has taken itself: laying the guns has a claim of its own)
		_mine = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _exit_tree() -> void:
	if _mine: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
