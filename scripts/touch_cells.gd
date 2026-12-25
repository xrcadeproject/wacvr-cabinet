extends Node
## Turns the 240 hitbox meshes of the model (TouchHitbox/Touch_001 to Touch_240) into touch cells. A hand that
## enters a cell presses it. The cell is released when the last hand has left.

const TouchSerial := preload("res://mods/ring/scripts/touch_serial.gd")
const RingLights := preload("res://mods/ring/scripts/lights.gd")
const RingMap := preload("res://mods/ring/scripts/ring_map.gd")

const CELL_COUNT := TouchSerial.CELL_COUNT

@export var model: Node3D
@export var touch_serial: TouchSerial
@export var lights: RingLights

## A cell, 1 to 240, was pressed or released.
signal cell_changed(cell: int, pressed: bool)

var cells_built := 0

var _inside := PackedInt32Array()
var _hitboxes: Node3D
var _areas: Array[Area3D] = []
var _meshes: Array[MeshInstance3D] = []
# As the model has them, before size and height are adjusted.
var _rest: Array[Transform3D] = []
var _centroids := PackedVector3Array()
var _size_scale := 1.0
var _inward := 0.0


func _ready() -> void:
	_inside.resize(CELL_COUNT + 1)
	_areas.resize(CELL_COUNT + 1)
	_hitboxes = model.find_child("TouchHitbox", true, false)
	if _hitboxes == null:
		XRCade.Warn(self, "TouchHitbox is not in the model, touch is off")
		return
	for child in _hitboxes.get_children():
		var cell := RingMap.cell_number(child, "Touch_")
		if cell == 0:
			continue
		_build(cell, child)
	if cells_built != CELL_COUNT:
		XRCade.Warn(self, "%d of %d touch cells were built" % [cells_built, CELL_COUNT])


func _build(cell: int, mesh: MeshInstance3D) -> void:
	var shape := mesh.mesh.create_convex_shape(true, false)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	var area := Area3D.new()
	area.name = "Cell%03d" % cell
	area.monitorable = false
	area.collision_mask |= XRCade.HandSpotMask
	area.add_child(collision)
	mesh.add_child(area)
	mesh.visible = false
	area.area_entered.connect(_on_entered.bind(cell))
	area.area_exited.connect(_on_exited.bind(cell))
	_areas[cell] = area
	_meshes.append(mesh)
	_rest.append(mesh.transform)
	_centroids.append(_middle(shape.points))
	cells_built += 1


func area_of(cell: int) -> Area3D:
	return _areas[cell] if cell >= 1 and cell < _areas.size() else null


func set_hitboxes_visible(on: bool) -> void:
	for mesh in _meshes:
		mesh.visible = on


## Resizes every cell around its own middle and moves it towards the axis of the ring, in metres. More makes a
## touch count before the hand reaches the surface.
func set_hitbox_adjust(size_scale: float, inward: float) -> void:
	if _meshes.is_empty() or (size_scale == _size_scale and inward == _inward):
		return
	_size_scale = size_scale
	_inward = inward
	var place: Transform3D = _hitboxes.global_transform
	var back := place.affine_inverse()
	var middles := PackedVector3Array()
	for i in _meshes.size():
		middles.append(place * _rest[i] * _centroids[i])
	var center := _middle(middles)
	var axis := _axis(middles, center)
	for i in _meshes.size():
		var radial := middles[i] - center
		radial -= axis * radial.dot(axis)
		var moved := Transform3D(Basis.from_scale(Vector3.ONE * size_scale), middles[i] - radial.normalized() * inward)
		_meshes[i].transform = back * moved * Transform3D(Basis.IDENTITY, -middles[i]) * place * _rest[i]


# Normal of the plane through the first cell and the one that spans the widest area with it.
func _axis(middles: PackedVector3Array, center: Vector3) -> Vector3:
	var first := middles[0] - center
	var axis := Vector3.ZERO
	for middle in middles:
		var cross := first.cross(middle - center)
		if cross.length_squared() > axis.length_squared():
			axis = cross
	return axis.normalized() if axis.length_squared() > 1e-8 else Vector3.FORWARD


static func _middle(points: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for point in points:
		sum += point
	return sum / maxi(points.size(), 1)


## Presses or releases a cell as if a hand did.
func set_cell(cell: int, pressed: bool) -> void:
	touch_serial.set_cell(cell, pressed)
	lights.on_touch(cell, pressed)
	cell_changed.emit(cell, pressed)


func _on_entered(hand: Area3D, cell: int) -> void:
	_inside[cell] += 1
	if _inside[cell] == 1:
		set_cell(cell, true)
	XRCade.HandTouched(hand, _areas[cell], "glass")


func _on_exited(hand: Area3D, cell: int) -> void:
	if _inside[cell] == 0:
		return
	_inside[cell] -= 1
	if _inside[cell] == 0:
		set_cell(cell, false)
	XRCade.HandLeft(hand, _areas[cell], "glass")
