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
##
## This runs on the port's thread. The packet of the cells belongs to the main thread and is built with
## the static functions below, so the two threads share no mutable state.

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

signal logged(message: String)

## The game asked for touch packets.
var scanning := false
## Seconds, for the moment a NEXT_READ waits. The test replaces it; the empty Callable uses the clock.
var clock := Callable()

var _side: String
var _unfinished := PackedByteArray()
var _unfinished_at := 0.0


## Side "R" is the right half (port COM3), "L" the left one (COM4).
func _init(side: String) -> void:
	_side = side


## A packet of one half, for the main thread.
static func empty_packet() -> PackedByteArray:
	var packet := PackedByteArray()
	packet.resize(PACKET_LENGTH)
	packet[0] = TOUCH_HEADER
	return packet


## Cell 0 to 119 of this half, in the packet of the main thread.
static func set_cell(packet: PackedByteArray, index: int, pressed: bool) -> void:
	var at := 1 + index / 5
	var bit := 1 << (index % 5)
	packet[at] = (packet[at] | bit) if pressed else (packet[at] & ~bit)


static func touch_packet(packet: PackedByteArray) -> PackedByteArray:
	var complete := packet.duplicate()
	complete[PACKET_LENGTH - 1] = checksum(packet.slice(0, PACKET_LENGTH - 1))
	return complete


## The game opened the port. It asks for touch data once, when it starts. If it did so before XRCade was
## restarted, nothing more will come: go on sending. The note is what was remembered for the running game.
func opened(note: String) -> void:
	_unfinished = PackedByteArray()
	scanning = note == SCANNING_NOTE
	if scanning:
		logged.emit("the game is already scanning")


## One write of the game: a command byte and its payload. Returns the bytes to send back.
func receive(data: PackedByteArray) -> PackedByteArray:
	var reply := PackedByteArray()
	if data.is_empty():
		return reply
	# A NEXT_READ that waited too long for its block byte is answered without it, and the bytes that
	# arrived now are a command of their own.
	if not _unfinished.is_empty() and _now() - _unfinished_at >= LATE_SECONDS:
		var late := _unfinished
		_unfinished = PackedByteArray()
		reply = _answer(late[0], late.slice(1))
	if not _unfinished.is_empty():
		data = _unfinished + data
		_unfinished = PackedByteArray()
	if data[0] == NEXT_READ and data.size() <= 1 + BLOCK_BYTE:
		_unfinished = data
		_unfinished_at = _now()
		return reply
	reply.append_array(_answer(data[0], data.slice(1)))
	return reply


static func checksum(data: PackedByteArray) -> int:
	var sum := 0
	for byte in data:
		sum ^= byte
	return sum & 0x7F


func _now() -> float:
	return clock.call() if clock.is_valid() else Time.get_ticks_msec() / 1000.0


func _answer(command: int, payload: PackedByteArray) -> PackedByteArray:
	match command:
		GET_SYNC_BOARD_VERSION:
			scanning = false
			logged.emit("get sync board version")
			return _send(command, SYNC_BOARD_VERSION.to_ascii_buffer())
		NEXT_READ:
			scanning = false
			var block := payload[BLOCK_BYTE] if payload.size() > BLOCK_BYTE else 0
			if BLOCKS.has(block):
				var text := BLOCKS[block].to_ascii_buffer()
				text.append(checksum(text))
				logged.emit("next read 0x%02X" % block)
				return text
			logged.emit("next read 0x%02X" % block)
		GET_UNIT_BOARD_VERSION:
			scanning = false
			logged.emit("get unit board version")
			return _send(command, (SYNC_BOARD_VERSION + _side + UNIT_BOARD_VERSION.repeat(UNIT_BOARDS)).to_ascii_buffer())
		UNKNOWN_1:
			scanning = false
			return _send(command, PackedByteArray([0x3F]))
		UNKNOWN_2:
			scanning = false
			return _send(command, PackedByteArray([0x00]))
		START_AUTO_SCAN:
			logged.emit("start auto scan")
			var reply := _send(command, PackedByteArray([0x00]))
			scanning = true
			return reply
		BEGIN_WRITE, NEXT_WRITE:
			pass
		BAD_PACKET:
			scanning = false
			logged.emit("the game reported a bad packet")
	return PackedByteArray()


func _send(command: int, payload: PackedByteArray) -> PackedByteArray:
	var message := PackedByteArray([command])
	message.append_array(payload)
	message.append(checksum(message))
	return message
