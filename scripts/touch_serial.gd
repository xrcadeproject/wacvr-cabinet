extends Node
## Tells the game over its two touch ports which of the 240 cells are touched. Cells 1 to 120 are the left
## half of the ring (COM4), 121 to 240 the right one (COM3), numbered like the hitboxes of the model.

const TouchProtocol := preload("res://mods/ring/scripts/touch_protocol.gd")

const CELL_COUNT := 2 * TouchProtocol.CELLS_PER_SIDE

@export var right_port: GameSerialPort
@export var left_port: GameSerialPort
## Send the touch state at least this often while the game is scanning.
@export_range(0.01, 5, 0.01, "suffix:s") var keep_alive_seconds := 1.0

var _left := TouchProtocol.new("L")
var _right := TouchProtocol.new("R")
var _changed := false
var _since_sent := 0.0


func _ready() -> void:
	_connect_side(_right, right_port)
	_connect_side(_left, left_port)


func _connect_side(side: TouchProtocol, port: GameSerialPort) -> void:
	port.data_received.connect(side.receive)
	side.reply.connect(port.Send)
	side.note_changed.connect(func(note: String) -> void: port.SessionNote = note)
	side.logged.connect(func(message: String) -> void: XRCade.Log(self, "Touch %s: %s" % [port.PortName, message]))


## Cell 1 to 240.
func set_cell(cell: int, pressed: bool) -> void:
	if cell < 1 or cell > CELL_COUNT:
		return
	if cell <= TouchProtocol.CELLS_PER_SIDE:
		_left.set_cell(cell - 1, pressed)
	else:
		_right.set_cell(cell - 1 - TouchProtocol.CELLS_PER_SIDE, pressed)
	_changed = true


func _process(delta: float) -> void:
	_left.advance(delta)
	_right.advance(delta)
	_since_sent += delta
	if not _changed and _since_sent < keep_alive_seconds:
		return
	_changed = false
	_since_sent = 0.0
	_send_touch(_right, right_port)
	_send_touch(_left, left_port)


func _send_touch(side: TouchProtocol, port: GameSerialPort) -> void:
	if not port.IsOpen:
		return
	side.carry_on(port.SessionNote)
	if side.scanning:
		port.Send(side.touch_packet())
