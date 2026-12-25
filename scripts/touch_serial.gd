extends Node
## Tells the game over its two touch ports which of the 240 cells are touched. Cells 1 to 120 are the left
## half of the ring (COM4), 121 to 240 the right one (COM3), numbered like the hitboxes of the model.
##
## The ports answer the game's setup on their own threads through Responder, so a stalled main thread
## does not delay them. The cells stay on the main thread and go out through SetRepeated.

const TouchProtocol := preload("res://mods/ring/scripts/touch_protocol.gd")

const CELL_COUNT := 2 * TouchProtocol.CELLS_PER_SIDE

@export var right_port: GameSerialPort
@export var left_port: GameSerialPort
## Send the touch state at least this often while the game is scanning.
@export_range(0.01, 5, 0.01, "suffix:s") var keep_alive_seconds := 1.0

var _left := TouchProtocol.new("L")
var _right := TouchProtocol.new("R")
var _left_packet := TouchProtocol.empty_packet()
var _right_packet := TouchProtocol.empty_packet()
var _left_changed := false
var _right_changed := false


## Before the ports enter the tree themselves: their channel opens there, and the game may connect at once.
func _enter_tree() -> void:
	_connect_side(_right, right_port, true)
	_connect_side(_left, left_port, false)


func _connect_side(side: TouchProtocol, port: GameSerialPort, right: bool) -> void:
	if not is_instance_valid(port):
		return
	port.Responder = _answer_right if right else _answer_left
	port.SetRepeated(TouchProtocol.touch_packet(_right_packet if right else _left_packet), int(keep_alive_seconds * 1000))
	if side.logged.has_connections():
		return
	side.logged.connect(func(message: String) -> void: port.Post(message))
	port.posted.connect(func(message: String) -> void: XRCade.Log(self, "Touch %s: %s" % [port.PortName, message]))


## Cell 1 to 240.
func set_cell(cell: int, pressed: bool) -> void:
	if cell < 1 or cell > CELL_COUNT:
		return
	if cell <= TouchProtocol.CELLS_PER_SIDE:
		TouchProtocol.set_cell(_left_packet, cell - 1, pressed)
		_left_changed = true
	else:
		TouchProtocol.set_cell(_right_packet, cell - 1 - TouchProtocol.CELLS_PER_SIDE, pressed)
		_right_changed = true


func _process(_delta: float) -> void:
	if _right_changed:
		_right_changed = false
		_send_touch(right_port, _right_packet)
	if _left_changed:
		_left_changed = false
		_send_touch(left_port, _left_packet)


func _send_touch(port: GameSerialPort, packet: PackedByteArray) -> void:
	if not is_instance_valid(port):
		return
	port.SetRepeated(TouchProtocol.touch_packet(packet), int(keep_alive_seconds * 1000))


# Runs on the port's thread.
func _answer_right(data: PackedByteArray) -> PackedByteArray:
	return _answer(_right, right_port, data)


# Runs on the port's thread.
func _answer_left(data: PackedByteArray) -> PackedByteArray:
	return _answer(_left, left_port, data)


func _answer(side: TouchProtocol, port: GameSerialPort, data: PackedByteArray) -> PackedByteArray:
	if data.is_empty():
		side.opened(port.SessionNote)
		port.Repeating = side.scanning
		return data
	var before := side.scanning
	var reply := side.receive(data)
	if side.scanning != before:
		port.SessionNote = TouchProtocol.SCANNING_NOTE if side.scanning else ""
		port.Repeating = side.scanning
	return reply
