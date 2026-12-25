extends SceneTree
## The real chain over the named pipes: a stand-in game plays the touch setup while this main thread stays
## blocked. Only an answer on the port's own thread can arrive within the game's patience.
## From the folder of the XRCade project:
##   godot --headless --xr-mode off --audio-driver Dummy --path . --script res://mods/ring/tests/touch_late_test.gd

const PROGRAM := "touch-late-test.exe"
const RESULT := "user://touch_late_result.txt"
const WAIT_STEPS := 150

var failures := 0


func _initialize() -> void:
	run()


func check(ok: bool, what: String) -> void:
	print("%s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		failures += 1


func run() -> void:
	await process_frame
	var result := ProjectSettings.globalize_path(RESULT)
	DirAccess.remove_absolute(result)

	var serial: Node = load("res://mods/ring/scripts/touch_serial.gd").new()
	serial.name = "TouchSerial"
	var right := _port("RightPort", "COM3")
	var left := _port("LeftPort", "COM4")
	serial.add_child(right)
	serial.add_child(left)
	serial.right_port = right
	serial.left_port = left
	get_root().add_child(serial)
	check(right.Responder.is_valid() and left.Responder.is_valid(), "responders are set before the ports open")
	OS.delay_msec(200)

	var client := ProjectSettings.globalize_path("res://mods/ring/tests/touch_late_client.ps1")
	var pid := OS.create_process("pwsh", PackedStringArray([
		"-NoProfile", "-NonInteractive", "-File", client, "-Exe", PROGRAM, "-Result", result,
	]))
	check(pid > 0, "the stand-in game starts")

	var waited := 0
	while pid > 0 and OS.is_process_running(pid) and waited < WAIT_STEPS:
		OS.delay_msec(400)
		waited += 1
	if pid > 0 and OS.is_process_running(pid):
		OS.kill(pid)
		check(false, "the stand-in game ends")

	var report := FileAccess.get_file_as_string(result)
	var lines := report.split("\n", false)
	check(lines.size() > 0 and lines[0] == "OK", "the stand-in game gets every answer within 100 ms")
	for line in lines:
		if line != "OK":
			print("  ", line)

	DirAccess.remove_absolute(result)
	print("Late test passed." if failures == 0 else "%d late test(s) failed." % failures)
	quit(1 if failures > 0 else 0)


func _port(name: String, port_name: String) -> GameSerialPort:
	var port := GameSerialPort.new()
	port.name = name
	port.PortName = port_name
	port.BaudRate = 115200
	port.GameProgramOverride = PROGRAM
	return port
