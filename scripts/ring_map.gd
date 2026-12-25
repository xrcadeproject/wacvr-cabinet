extends RefCounted
## The 240 cells of the ring in the model, and where its 480 LEDs are: two per cell, in the order in which the
## game sends them.

const CELL_COUNT := 240
const LED_COUNT := 2 * CELL_COUNT
const CELLS_PER_ROW := 30
const CELL_ROWS := 4
## The LEDs as they lie on the ring: columns clockwise from the top, rows from the screen outwards.
const COLUMNS := 60
const ROWS := 8


## Cell 0 to 239 of every pair of LEDs.
static func cells() -> PackedInt32Array:
	var left := PackedInt32Array()
	var right := PackedInt32Array()
	for column in CELLS_PER_ROW:
		for row in CELL_ROWS:
			left.append(119 - column - row * CELLS_PER_ROW)
			right.append(210 + column - row * CELLS_PER_ROW)
	return left + right


## For a picture with a column per cell. Row 0 has the outer LED of the cells, row 1 the inner one.
static func by_cell() -> PackedInt32Array:
	var leds := PackedInt32Array()
	leds.resize(LED_COUNT)
	var order := cells()
	for led in LED_COUNT:
		leds[led % 2 * CELL_COUNT + order[led / 2]] = led
	return leds


## For a picture of COLUMNS x ROWS. Cells 0 to 119 go down the left half, 120 to 239 down the right one, the
## first 30 of each next to the screen.
static func on_ring() -> PackedInt32Array:
	var leds := PackedInt32Array()
	leds.resize(LED_COUNT)
	var order := cells()
	var half := CELL_COUNT / 2
	for led in LED_COUNT:
		var cell := order[led / 2]
		var from_top := cell % CELLS_PER_ROW
		var column := COLUMNS - 1 - from_top if cell < half else from_top
		var row := cell % half / CELLS_PER_ROW * 2 + 1 - led % 2
		leds[row * COLUMNS + column] = led
	return leds


static func cells_of_lanes(place: int, width: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for offset in clampi(width, 0, COLUMNS):
		var lane := posmod(place + offset, COLUMNS)
		var column := posmod(14 - lane, COLUMNS)
		for row in CELL_ROWS:
			var cell := 121 + column + row * CELLS_PER_ROW if column < CELLS_PER_ROW else 1 + (59 - column) + row * CELLS_PER_ROW
			found.append(cell)
	return found


## 1 to 240 for a mesh that is named with the prefix and a number, 0 for anything else.
static func cell_number(node: Node, prefix: String) -> int:
	var mesh := node as MeshInstance3D
	if mesh == null or mesh.mesh == null or not mesh.name.begins_with(prefix):
		return 0
	var number := mesh.name.trim_prefix(prefix)
	var cell := number.to_int() if number.is_valid_int() else 0
	return cell if cell >= 1 and cell <= CELL_COUNT else 0
