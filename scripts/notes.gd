extends Node

const TouchCells := preload("res://mods/ring/scripts/touch_cells.gd")
const RingMap := preload("res://mods/ring/scripts/ring_map.gd")

# Of several notes on one place, the one that asks most of the hand.
const RANK := {"trace": 1, "swipe": 2, "tap": 3, "hold": 4}

@export var touch_cells: TouchCells

# Kind and type of the note on each cell.
var cell_kinds: Dictionary = {}
var _types: Dictionary = {}


func _ready() -> void:
	get_node("../GameNotes").changed.connect(_on_changed)


func _exit_tree() -> void:
	for cell in cell_kinds:
		XRCade.SetNote(touch_cells.area_of(cell), "")
	cell_kinds.clear()


func _on_changed(notes: Array[Dictionary]) -> void:
	var next: Dictionary = {}
	var types: Dictionary = {}
	for note in notes:
		var kind: String = note.get("kind", "")
		if not RANK.has(kind):
			continue
		for cell in RingMap.cells_of_lanes(note.get("place", 0), note.get("width", 0)):
			if RANK[kind] > RANK.get(next.get(cell, ""), 0):
				next[cell] = kind
				types[cell] = note.get("type", "")
	for cell in cell_kinds.keys():
		if not next.has(cell):
			_set_kind(cell, "", "")
	for cell in next:
		if cell_kinds.get(cell, "") != next[cell] or _types.get(cell, "") != types[cell]:
			_set_kind(cell, next[cell], types[cell])
	_types = types


func _set_kind(cell: int, kind: String, type: String) -> void:
	var area := touch_cells.area_of(cell)
	if area == null:
		return
	XRCade.SetTypedNote(area, kind, type)
	if kind.is_empty():
		cell_kinds.erase(cell)
	else:
		cell_kinds[cell] = kind
