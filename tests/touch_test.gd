extends SceneTree
## The touch board and the LED order of the ring, without a game. From the folder of the XRCade project:
##   godot --headless --xr-mode off --audio-driver Dummy --path . --script res://mods/ring/tests/touch_test.gd
## The expected bytes are those of the real board.

const TouchProtocol := preload("res://mods/ring/scripts/touch_protocol.gd")
const RingMap := preload("res://mods/ring/scripts/ring_map.gd")

var failures := 0


## A board and the bytes it answers with.
class Side:
	var board: TouchProtocol

	func _init(letter: String) -> void:
		board = TouchProtocol.new(letter)

	## What the board answers to one write of the game.
	func ask(bytes: Array) -> PackedByteArray:
		return board.receive(PackedByteArray(bytes))


func _initialize() -> void:
	run()


func check(ok: bool, what: String) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		failures += 1


func run() -> void:
	await process_frame
	set_up()
	touch()
	restart()
	closed_ports()
	leds()
	print("All tests passed." if failures == 0 else "%d test(s) failed." % failures)
	quit(1 if failures > 0 else 0)


func set_up() -> void:
	var right := Side.new("R")
	check(right.ask([0xA0, 0, 0, 0xA0]) == PackedByteArray([160, 49, 57, 48, 53, 50, 51, 44]), "sync board version")
	var unit := PackedByteArray([0xA8]) + "190523R190514190514190514190514190514190514".to_ascii_buffer() + PackedByteArray([118])
	check(right.ask([0xA8, 0, 0, 0xA8]) == unit, "unit board version side R, checksum 118")
	var left := Side.new("L").ask([0xA8, 0, 0, 0xA8])
	check(left[-1] == 104 and left[7] == 76, "unit board version side L, checksum 104")
	check(right.ask([0xA2, 0, 0, 0xA2]) == PackedByteArray([162, 63, 29]), "unknown request 1")
	check(right.ask([0x94, 0, 0, 0x94]) == PackedByteArray([148, 0, 20]), "unknown request 2")

	var block := "    0    0    1    2    3    4    5   15   15   15   15   15   15   11   11   11".to_ascii_buffer()
	var sum := 0
	for byte in block:
		sum ^= byte
	block.append(sum)
	check(right.ask([0x72, 0, 0, 0x30]) == block, "next read 0x30: block 1 and its checksum")
	var second := right.ask([0x72, 0, 0, 0x31]).duplicate()
	check(second.size() == 81 and second[3] == 49, "next read 0x31: block 2")
	var third := right.ask([0x72, 0, 0, 0x33]).duplicate()
	check(third.size() == 81 and third[2] == 49 and third[3] == 48, "next read 0x33: block 3")

	check(right.ask([0x72, 0]).is_empty(), "next read waits for a late block byte")
	check(right.ask([0, 0x31]) == second, "and answers when it is there")
	var clock := {"now": 0.0}
	right.board.clock = func() -> float: return clock.now
	right.ask([0x72, 0])
	clock.now = 1.0
	check(right.ask([0xA2, 0, 0, 0xA2]) == PackedByteArray([162, 63, 29]), "a request that stays incomplete does not swallow the next one")


func touch() -> void:
	var right := Side.new("R")
	right.board.opened("")
	check(not right.board.scanning, "no touch packets before START_AUTO_SCAN")
	check(right.ask([0xC9, 0, 0, 0, 0, 0, 0, 0, 0, 0]) == PackedByteArray([201, 0, 73]), "start auto scan")
	check(right.board.scanning, "scanning after START_AUTO_SCAN")
	var packet := TouchProtocol.empty_packet()
	var idle := TouchProtocol.touch_packet(packet)
	check(idle.size() == 36 and idle[0] == 0x81 and idle[35] == 0x01, "idle packet: 0x81 first, checksum 0x01")

	var random := RandomNumberGenerator.new()
	random.seed = 1
	var expected := PackedByteArray()
	expected.resize(36)
	expected[0] = 129
	var same := true
	for step in 500:
		var cell := random.randi_range(0, 119)
		var on := random.randi_range(0, 1) == 0
		TouchProtocol.set_cell(packet, cell, on)
		var bit := cell + cell / 5 * 3 + 8
		expected[bit / 8] = (expected[bit / 8] | 1 << bit % 8) if on else (expected[bit / 8] & ~(1 << bit % 8))
		expected[35] = 128
		var sum := 0
		for byte in expected:
			sum ^= byte
		expected[35] = sum
		same = same and TouchProtocol.touch_packet(packet) == expected
	check(same, "500 random changes match the bits and the checksum of the board")

	right.ask([0x9A])
	check(not right.board.scanning, "bad packet (0x9A) stops scanning")


func restart() -> void:
	var before := Side.new("R")
	before.ask([0xC9])
	check(before.board.scanning, "scanning is remembered")
	var note := TouchProtocol.SCANNING_NOTE if before.board.scanning else ""
	var after := Side.new("R")
	after.board.opened(note)
	check(after.board.scanning, "a restarted board sends touch to a game that is already scanning")
	after.ask([0xA0])
	check(not after.board.scanning, "a new set-up by the game stops and forgets scanning")
	after.ask([0x72, 0])
	after.board.opened("")
	check(after.ask([0xA2, 0, 0, 0xA2]).size() == 3, "half a request does not outlive the connection")
	var fresh := Side.new("R")
	fresh.board.opened("")
	check(not fresh.board.scanning, "a new game gets no touch before it asks")


func closed_ports() -> void:
	# Loaded here: it needs the autoload XRCade.
	var serial: Node = load("res://mods/ring/scripts/touch_serial.gd").new()
	serial.right_port = GameSerialPort.new()
	serial.left_port = GameSerialPort.new()
	serial._enter_tree()
	for cell in [0, 1, 120, 121, 240, 241]:
		serial.set_cell(cell, true)
	serial._process(2.0)
	check(not serial.right_port.Repeating and not serial.left_port.Repeating, "closed ports: nothing is sent")
	var left: PackedByteArray = TouchProtocol.touch_packet(serial._left_packet)
	var right: PackedByteArray = TouchProtocol.touch_packet(serial._right_packet)
	check(left[1] == 1 and left[24] == 16 and right[1] == 1 and right[24] == 16, "cells 1 and 120 are the ends of the left half, 121 and 240 of the right one")
	serial.right_port.free()
	serial.left_port.free()
	serial.free()


func leds() -> void:
	var cells := RingMap.cells()
	check(cells[0] == 119 and cells[1] == 89 and cells[120] == 210, "both LEDs of a pair land on the right cell")
	var pairs := {}
	for cell in cells:
		pairs[cell] = true
	check(pairs.size() == RingMap.CELL_COUNT, "every cell has one pair of LEDs")
	var by_cell := RingMap.by_cell()
	check(by_cell[119] == 0 and by_cell[RingMap.CELL_COUNT + 119] == 1 and by_cell[210] == 240 and by_cell[89] == 2, "outer LEDs in row 0, inner ones in row 1")
	var on_ring := RingMap.on_ring()
	var used := {}
	for led in on_ring:
		used[led] = true
	check(used.size() == RingMap.LED_COUNT, "every LED is on the ring once")
	# Cell 119 is the last of the outermost row of the left half, 29 cells from the top.
	check(on_ring[7 * RingMap.COLUMNS + 30] == 0 and on_ring[6 * RingMap.COLUMNS + 30] == 1, "the first pair is at the bottom, outside")
