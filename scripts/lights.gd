extends Node
## Lights the 240 cells of the ring (Lights/Light_001 to Light_240 in the model), two LEDs per cell. They show
## the colours that the game sends to its own LED board, as long as they arrive. Without them a touched cell
## lights up white and fades out when it is let go.
## At the start the 240 meshes become one, coloured by a small texture: one draw call.

const RingMap := preload("res://mods/ring/scripts/ring_map.gd")

const CELL_COUNT := RingMap.CELL_COUNT
## Without a new frame for this long the game counts as silent.
const SILENT_SECONDS := 1.0

@export var model: Node3D
@export var led_shader: Shader
@export var game_leds: GameLeds
@export_range(0.05, 4, 0.05, "suffix:s") var fade_duration := 0.5
@export var touch_color := Color.WHITE

## Show the game's colours when there are any.
var use_game_leds := true
## Glow of the LEDs, 0 turns them off.
var brightness := 2.0:
	set(value):
		brightness = value
		_material.set_shader_parameter(&"brightness", value)
## The LEDs as they lie on the ring, see ring_map.gd.
var ring_texture: Texture2D

var _material := ShaderMaterial.new()
var _by_cell := LedTexture.new()
var _on_ring := LedTexture.new()
var _first_led := PackedInt32Array()
# What touches light up, one colour per LED.
var _touched := PackedColorArray()
var _touched_changed := false
# Cell to the seconds that are left. Only cells that fade are in it.
var _fades: Dictionary[int, float] = {}
var _game_driving := false
var _was_active := false
var _warned_count := 0
var _silent_for := 0.0


func _ready() -> void:
	_material.shader = led_shader
	_material.set_shader_parameter(&"brightness", brightness)
	_material.set_shader_parameter(&"led_colors", _by_cell.Setup(CELL_COUNT, 2, RingMap.by_cell()))
	ring_texture = _on_ring.Setup(RingMap.COLUMNS, RingMap.ROWS, RingMap.on_ring())
	_first_led.resize(CELL_COUNT)
	_touched.resize(RingMap.LED_COUNT)
	var order := RingMap.cells()
	for pair in order.size():
		_first_led[order[pair]] = pair * 2
	game_leds.frame.connect(_on_game_frame)
	set_process(false)
	var lights := model.find_child("Lights", true, false) as Node3D
	if lights == null:
		XRCade.Warn(self, "Lights are not in the model, the ring LEDs are off")
		return
	_merge(lights)


## Touch feedback for cell 1 to 240 while the game does not drive the LEDs.
func on_touch(cell: int, pressed: bool) -> void:
	if _game_driving or cell < 1 or cell > CELL_COUNT:
		return
	if pressed:
		_fades.erase(cell - 1)
	else:
		_fades[cell - 1] = fade_duration
	_set_cell(cell - 1, touch_color)


func _on_game_frame(colors: PackedColorArray) -> void:
	if not use_game_leds:
		return
	if colors.size() != RingMap.LED_COUNT:
		if colors.size() != _warned_count:
			_warned_count = colors.size()
			XRCade.Warn(self, "the game's profile has %d LEDs, the ring needs %d" % [colors.size(), RingMap.LED_COUNT])
		return
	_silent_for = 0.0
	_was_active = game_leds.IsActive
	if not _game_driving:
		_game_driving = true
		_fades.clear()
		_touched.fill(Color.BLACK)
		_touched_changed = false
		set_process(true)
	_by_cell.SetColors(colors)
	_on_ring.SetColors(colors)


func _process(delta: float) -> void:
	if _game_driving:
		_silent_for += delta
		var ended: bool = _was_active and not game_leds.IsActive
		if use_game_leds and not ended and _silent_for < SILENT_SECONDS:
			return
		# Its last picture must not stay on the ring.
		_game_driving = false
		_touched_changed = true
	for cell: int in _fades.keys():
		var left := maxf(0.0, _fades[cell] - delta)
		_set_cell(cell, touch_color * (left / fade_duration))
		if left > 0.0:
			_fades[cell] = left
		else:
			_fades.erase(cell)
	if _touched_changed:
		_touched_changed = false
		_by_cell.SetColors(_touched)
		_on_ring.SetColors(_touched)
	if _fades.is_empty():
		set_process(false)


func _set_cell(cell: int, color: Color) -> void:
	var led := _first_led[cell]
	_touched[led] = color
	_touched[led + 1] = color
	if not _touched_changed:
		_touched_changed = true
		set_process(true)


func _merge(lights: Node3D) -> void:
	var cells := PackedInt32Array()
	var parts: Array[Array] = []
	for child in lights.get_children():
		var cell := RingMap.cell_number(child, "Light_")
		if cell == 0:
			continue
		var part: MeshInstance3D = child
		var normals := Transform3D(part.transform.basis.inverse().transposed(), Vector3.ZERO)
		for surface in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(surface)
			arrays[Mesh.ARRAY_VERTEX] = part.transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			arrays[Mesh.ARRAY_NORMAL] = normals * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			cells.append(cell - 1)
			parts.append(arrays)
		part.visible = false
	if parts.size() != CELL_COUNT:
		XRCade.Warn(self, "%d of %d ring LEDs were found" % [parts.size(), CELL_COUNT])
	if parts.is_empty():
		return

	# The axis of the ring is the Z axis of its root. Cells 0 to 29 lie next to the screen.
	var inward := -1.0 if _mean_z(cells, parts, 0) < _mean_z(cells, parts, 90) else 1.0
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in parts.size():
		var points: PackedVector3Array = parts[i][Mesh.ARRAY_VERTEX]
		var lowest := INF
		var highest := -INF
		for point in points:
			lowest = minf(lowest, point.z * inward)
			highest = maxf(highest, point.z * inward)
		var depth := maxf(highest - lowest, 1e-6)
		for index: int in parts[i][Mesh.ARRAY_INDEX]:
			indices.append(vertices.size() + index)
		for point in points:
			uv.append(Vector2((point.z * inward - lowest) / depth, 0))
			uv2.append(Vector2(cells[i], 0))
		for normal: Vector3 in parts[i][Mesh.ARRAY_NORMAL]:
			normals.append(normal.normalized())
		vertices.append_array(points)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = uv2
	data[Mesh.ARRAY_INDEX] = indices
	var merged := ArrayMesh.new()
	merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	merged.surface_set_material(0, _material)
	var shown := MeshInstance3D.new()
	shown.name = "MergedLights"
	shown.mesh = merged
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lights.add_child(shown)


func _mean_z(cells: PackedInt32Array, parts: Array[Array], first_cell: int) -> float:
	var sum := 0.0
	var count := 0
	for i in parts.size():
		if cells[i] < first_cell or cells[i] >= first_cell + RingMap.CELLS_PER_ROW:
			continue
		var points: PackedVector3Array = parts[i][Mesh.ARRAY_VERTEX]
		for point in points:
			sum += point.z
		count += points.size()
	return sum / maxi(count, 1)
