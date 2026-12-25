extends RefCounted
## One half of the ring (120 cells) speaking the serial protocol of the touch board. Knows no nodes, so
## tests/touch_test.gd can run it without a game.
##
## The game opens two ports, one per half. Each half answers the game's setup commands and, once the game
## sends START_AUTO_SCAN, sends touch packets of 36 bytes:
##   [0]      0x81
##   [1..24]  touch bits, 5 cells per byte in bits 0 to 4 (cell i: byte 1 + i / 5, bit i % 5)
##   [25..33] unused, 0
##   [34]     loop counter, always 0, which the game accepts
##   [35]     checksum
## Every checksum is the XOR of all bytes before it with bit 7 cleared.

const CELLS_PER_SIDE := 120
const PACKET_LENGTH := 36
const TOUCH_HEADER := 0x81

const GET_SYNC_BOARD_VERSION := 0xA0
const NEXT_READ := 0x72
const GET_UNIT_BOARD_VERSION := 0xA8
const UNKNOWN_1 := 0xA2
const UNKNOWN_2 := 0x94
const START_AUTO_SCAN := 0xC9
const BEGIN_WRITE := 0x77
const NEXT_WRITE := 0x20
const BAD_PACKET := 0x9A

const SYNC_BOARD_VERSION := "190523"
const UNIT_BOARD_VERSION := "190514"
const UNIT_BOARDS := 6
## Calibration blocks that the game asks for with NEXT_READ, by the third byte of the request.
const BLOCKS: Dictionary[int, String] = {
	0x30: "    0    0    1    2    3    4    5   15   15   15   15   15   15   11   11   11",
	0x31: "   11   11   11  128  103  103  115  138  127  103  105  111  126  113   95  100",
	0x33: "  101  115   98   86   76   67   68   48  117    0   82  154    0    6   35    4",
}
const BLOCK_BYTE := 2
## How long a request may wait for its block byte.
const LATE_SECONDS := 0.05

const SCANNING_NOTE := "scanning"

## Bytes for the game.
signal reply(data: PackedByteArray)
signal logged(message: String)
## What the running game has to be remembered by, "" for nothing.
signal note_changed(note: String)

## The game asked for touch packets.
var scanning := false

var _side: String
var _touch := PackedByteArray()
# Had a command of the game, or carried on with a running one.
var _started := false
var _unfinished := PackedByteArray()
var _unfinished_for := 0.0


## Side "R" is the right half (port COM3), "L" the left one (COM4).
func _init(side: String) -> void:
	_side = side
	_touch.resize(PACKET_LENGTH)
	_touch[0] = TOUCH_HEADER


## Cell 0 to 119 of this half.
func set_cell(index: int, pressed: bool) -> void:
	var at := 1 + index / 5
	var bit := 1 << (index % 5)
	_touch[at] = (_touch[at] | bit) if pressed else (_touch[at] & ~bit)


func touch_packet() -> PackedByteArray:
	var packet := _touch.duplicate()
	packet[PACKET_LENGTH - 1] = checksum(_touch.slice(0, PACKET_LENGTH - 1))
	return packet


## The game asks for touch data once, when it starts. If it did so before XRCade was restarted, nothing
## more will come: go on sending. The note is what was remembered for the running game.
func carry_on(note: String) -> void:
	if _started:
		return
	_started = true
	if note == SCANNING_NOTE:
		scanning = true
		logged.emit("the game is already scanning")


## One write of the game: a command byte and its payload.
func receive(data: PackedByteArray) -> void:
	if data.is_empty():
		return
	if not _unfinished.is_empty():
		data = _unfinished + data
		_unfinished = PackedByteArray()
	if data[0] == NEXT_READ and data.size() <= 1 + BLOCK_BYTE:
		_unfinished = data
		_unfinished_for = 0.0
		return
	_answer(data[0], data.slice(1))


## Gives up waiting for the rest of a request.
func advance(delta: float) -> void:
	if _unfinished.is_empty():
		return
	_unfinished_for += delta
	if _unfinished_for < LATE_SECONDS:
		return
	var data := _unfinished
	_unfinished = PackedByteArray()
	_answer(data[0], data.slice(1))


static func checksum(data: PackedByteArray) -> int:
	var sum := 0
	for byte in data:
		sum ^= byte
	return sum & 0x7F


func _answer(command: int, payload: PackedByteArray) -> void:
	match command:
		GET_SYNC_BOARD_VERSION:
			_set_scanning(false)
			_send(command, SYNC_BOARD_VERSION.to_ascii_buffer())
			logged.emit("get sync board version")
		NEXT_READ:
			_set_scanning(false)
			var block := payload[BLOCK_BYTE] if payload.size() > BLOCK_BYTE else 0
			if BLOCKS.has(block):
				var text := BLOCKS[block].to_ascii_buffer()
				text.append(checksum(text))
				reply.emit(text)
			logged.emit("next read 0x%02X" % block)
		GET_UNIT_BOARD_VERSION:
			_set_scanning(false)
			_send(command, (SYNC_BOARD_VERSION + _side + UNIT_BOARD_VERSION.repeat(UNIT_BOARDS)).to_ascii_buffer())
			logged.emit("get unit board version")
		UNKNOWN_1:
			_set_scanning(false)
			_send(command, PackedByteArray([0x3F]))
		UNKNOWN_2:
			_set_scanning(false)
			_send(command, PackedByteArray([0x00]))
		START_AUTO_SCAN:
			_send(command, PackedByteArray([0x00]))
			_set_scanning(true)
			logged.emit("start auto scan")
		BEGIN_WRITE, NEXT_WRITE:
			pass
		BAD_PACKET:
			_set_scanning(false)
			logged.emit("the game reported a bad packet")


func _set_scanning(on: bool) -> void:
	_started = true
	if on == scanning:
		return
	scanning = on
	note_changed.emit(SCANNING_NOTE if on else "")


func _send(command: int, payload: PackedByteArray) -> void:
	var message := PackedByteArray([command])
	message.append_array(payload)
	message.append(checksum(message))
	reply.emit(message)
