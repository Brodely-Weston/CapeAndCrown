extends CanvasLayer
## Stage 1.86: the journal (J): every errand in hand, how far along it is and the days left; and, ashore, the tavern's request
## board, read standing before it. Stage 1.87: and what he has about him, letters and papers (P). The papers are QuestView's.

var where := func() -> String: return ""      # the port we are in, "" at sea
var _title: Label
var _note: Label
var _view: QuestView


func _ready() -> void:
	add_to_group("modal_ui")
	layer = 8
	visible = false
	UIKit.dim(self, 0.45)
	var p := UIKit.panel(820.0)
	add_child(p)
	var v := UIKit.vbox(p, 8)
	var head := HBoxContainer.new()
	v.add_child(head)
	_title = UIKit.label(head, "", 26, UIKit.NAVY)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.button(head, "Journal  (J)", open, 36.0)
	UIKit.button(head, "Belongings  (P)", open_things, 36.0)
	UIKit.button(head, "Close  (Esc)", close, 36.0)
	_note = UIKit.label(v, "", 14, QuestView.RED)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 440)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_view = QuestView.new()
	_view.say.connect(func(t: String):
		_note.text = t
		_note.visible = true)
	sc.add_child(_view)


func toggle() -> void:
	if visible and _view.parts == ["journal"]: close()
	else: open()


func toggle_things() -> void:
	if visible and _view.parts == ["things"]: close()
	else: open_things()


func open_things() -> void:
	_title.text = "The captain's belongings"
	_show(["things"])


func open() -> void:
	_title.text = "The captain's journal"
	_show(["journal"])


func open_board() -> void:
	_title.text = "Requests"
	Quests.note("read_board", {"port": where.call()})
	_show(["board"])


func _show(parts: Array) -> void:
	_note.visible = false
	_view.parts = parts
	_view.port = String(where.call())
	visible = true
	_view.refresh()


func close() -> void:
	visible = false
