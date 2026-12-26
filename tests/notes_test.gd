extends SceneTree

const RingMap := preload("res://mods/ring/scripts/ring_map.gd")

var failures := 0


func _initialize() -> void:
	run()


func check(ok: bool, what: String) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		failures += 1


func run() -> void:
	create_timer(40.0).timeout.connect(func() -> void: print("FAIL  timed out"); quit(1))
	await process_frame
	lanes()
	await notes()
	print("All tests passed." if failures == 0 else "%d test(s) failed." % failures)
	quit(1 if failures > 0 else 0)


func lanes() -> void:
	check(RingMap.cells_of_lanes(0, 1) == PackedInt32Array([135, 165, 195, 225]), "lane 0 starts at 3 o'clock")
	check(RingMap.cells_of_lanes(15, 1) == PackedInt32Array([1, 31, 61, 91]), "lane 15 is the top of the left half")
	check(RingMap.cells_of_lanes(14, 1) == PackedInt32Array([121, 151, 181, 211]), "lane 14 is the top of the right half")
	check(RingMap.cells_of_lanes(59, 2) == PackedInt32Array([136, 166, 196, 226, 135, 165, 195, 225]), "width wraps from lane 59 to lane 0")
	check(RingMap.cells_of_lanes(0, 0).is_empty() and RingMap.cells_of_lanes(0, -1).is_empty(), "width clamps to zero")
	var all := RingMap.cells_of_lanes(0, 60)
	var unique := {}
	for cell in all:
		unique[cell] = true
	check(all.size() == 240 and unique.size() == 240, "width 60 gives every cell once")
	check(RingMap.cells_of_lanes(0, 61) == all, "width clamps to 60")


func notes() -> void:
	var cabinet: Node = load("res://mods/ring/ring_cab.tscn").instantiate()
	root.add_child(cabinet)
	await process_frame
	var touch_cells: Node = cabinet.get_node("TouchRing")
	var notes: Node = cabinet.get_node("Notes")
	var game_notes: Node = cabinet.get_node("GameNotes")
	var api: Node = root.get_node("XRCade")
	check(touch_cells.cells_built == 240 and touch_cells.area_of(1) != null and touch_cells.area_of(240) != null, "the real scene builds every cell area")
	check(touch_cells.area_of(0) == null and touch_cells.area_of(241) == null, "area_of refuses cells that do not exist")
	check((touch_cells.area_of(1).collision_mask & api.HandSpotMask) != 0, "cell areas accept the hand spot")

	var initial: Array[Dictionary] = [
		{"id": 1, "player": 1, "kind": "tap", "area": "", "place": 0, "width": 2},
		{"id": 2, "player": 1, "kind": "hold", "area": "", "place": 0, "width": 1},
	]
	game_notes.ShowNotes(initial)
	check(notes.cell_kinds == {135: "hold", 165: "hold", 195: "hold", 225: "hold", 134: "tap", 164: "tap", 194: "tap", 224: "tap"}, "hold wins over tap on one cell")

	var mixed: Array[Dictionary] = [
		{"id": 3, "player": 1, "kind": "trace", "type": "chain", "area": "", "place": 0, "width": 2},
		{"id": 4, "player": 1, "kind": "swipe", "type": "slide", "area": "", "place": 0, "width": 1},
	]
	game_notes.ShowNotes(mixed)
	check(notes.cell_kinds.get(135) == "swipe" and notes._types.get(135) == "slide", "a slide wins over a chain on one cell")
	check(notes.cell_kinds.get(134) == "trace" and notes._types.get(134) == "chain", "the chain stays beside it")
	mixed[1]["type"] = "snap"
	game_notes.ShowNotes(mixed)
	check(notes._types.get(135) == "snap", "another type of the same kind is passed on")
	var page: Node = cabinet.find_children("*", "CabinetSettings", true, false)[0]
	for type: String in ["tap", "hold", "slide", "snap", "chain", "glass"]:
		check(page.GetValue("vibration_" + type) == 1.0, "strength of %s starts at 100 %%" % type)

	var moved: Array[Dictionary] = [
		{"id": 2, "player": 1, "kind": "hold", "area": "", "place": 15, "width": 1},
	]
	game_notes.ShowNotes(moved)
	check(notes.cell_kinds == {1: "hold", 31: "hold", 61: "hold", 91: "hold"}, "a moved hold clears old cells and sets new ones")

	var empty: Array[Dictionary] = []
	game_notes.ShowNotes(empty)
	check(notes.cell_kinds.is_empty(), "an empty list clears every cell")

	game_notes.ShowNotes(moved)
	cabinet.remove_child(notes)
	check(notes.cell_kinds.is_empty(), "leaving the tree clears every set cell")
	notes.free()
	cabinet.queue_free()
	await process_frame
