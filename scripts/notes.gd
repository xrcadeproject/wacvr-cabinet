extends Node

const TouchCells := preload("res://mods/ring/scripts/touch_cells.gd")
const RingMap := preload("res://mods/ring/scripts/ring_map.gd")

@export var touch_cells: TouchCells

var cell_kinds: Dictionary = {}


func _ready() -> void:
	get_node("../GameNotes").changed.connect(_on_changed)


func _exit_tree() -> void:
	for cell in cell_kinds:
		XRCade.SetNote(touch_cells.area_of(cell), "")
	cell_kinds.clear()


func _on_changed(notes: Array[Dictionary]) -> void:
	var next: Dictionary = {}
	for note in notes:
		var kind: String = note.get("kind", "")
		if kind != "tap" and kind != "hold":
			continue
		for cell in RingMap.cells_of_lanes(note.get("place", 0), note.get("width", 0)):
			if kind == "hold" or not next.has(cell):
				next[cell] = kind
	for cell in cell_kinds.keys():
		if not next.has(cell):
			_set_kind(cell, "")
	for cell in next:
		if cell_kinds.get(cell, "") != next[cell]:
			_set_kind(cell, next[cell])


func _set_kind(cell: int, kind: String) -> void:
	var area := touch_cells.area_of(cell)
	if area == null:
		return
	XRCade.SetNote(area, kind)
	if kind.is_empty():
		cell_kinds.erase(cell)
	else:
		cell_kinds[cell] = kind
