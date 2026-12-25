extends Node
## Tells the glossy materials of the cabinet (ring_mirror.gdshaderinc) what there is to mirror: a small soft copy
## of the picture in the round opening, the colours of the cells and where the ring stands.

const RingLights := preload("res://mods/ring/scripts/lights.gd")

const PICTURE_SIZE := 16
## RING_INNER in the shader.
const OPENING := 0.2965

@export var model: Node3D
@export var lights: RingLights
## The ProcessCapture node.
@export var capture: Node
@export var picture_shader: Shader
@export var materials: Array[ShaderMaterial] = []

## How much the surfaces mirror. 1 is like the real ones.
var strength := 1.0:
	set(value):
		strength = value
		_set_all(&"reflection_strength", value)

var _ring: Node3D
var _screen: MeshInstance3D
var _viewport: SubViewport
var _copy: ShaderMaterial
var _place := Transform3D(Basis.IDENTITY, Vector3.INF)
var _shown: Texture2D
var _placing := Vector4.ZERO
var _energy := -1.0
# In the plane of the ring.
var _screen_area: Rect2
var _new_frame := false


func _ready() -> void:
	_ring = model.find_child("ButtonCovers", true, false) as Node3D
	_screen = model.find_child("Screen", true, false) as MeshInstance3D
	if _ring == null or _screen == null:
		XRCade.Warn(self, "ring or screen are not in the model, the cabinet mirrors only the room")
		set_process(false)
		return
	var box := _ring.global_transform.affine_inverse() * _screen.global_transform * _screen.mesh.get_aabb()
	_screen_area = Rect2(box.position.x, box.position.y, box.size.x, box.size.y)

	_copy = ShaderMaterial.new()
	_copy.shader = picture_shader
	_viewport = SubViewport.new()
	_viewport.disable_3d = true
	_viewport.size = Vector2i(PICTURE_SIZE, PICTURE_SIZE)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var picture := TextureRect.new()
	picture.size = _viewport.size
	# An empty texture gives the shader its pixel size.
	picture.texture = ImageTexture.create_from_image(Image.create_empty(PICTURE_SIZE, PICTURE_SIZE, false, Image.FORMAT_L8))
	picture.material = _copy
	_viewport.add_child(picture)
	add_child(_viewport)
	_set_all(&"ring_picture", _viewport.get_texture())
	capture.connect(&"frame_received", func() -> void: _new_frame = true)


## Colours the mirrored picture like the one on the screen.
func set_tint(tint: Color) -> void:
	if _copy != null:
		_copy.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
		_new_frame = true


func _process(_delta: float) -> void:
	var place := _ring.global_transform
	if place != _place:
		_place = place
		_set_all(&"ring_from_world", place.affine_inverse())
		_set_all(&"ring_cells", lights.ring_texture)
	if lights.brightness != _energy:
		_energy = lights.brightness
		_set_all(&"cell_energy", _energy)
	var material := _screen.get_active_material(0) as BaseMaterial3D
	if material == null:
		return
	var texture := material.emission_texture if material.emission_enabled else material.albedo_texture
	var placing := _placing_of(material)
	if texture != _shown or placing != _placing:
		_shown = texture
		_placing = placing
		_new_frame = true
		_copy.set_shader_parameter(&"picture", texture)
		_copy.set_shader_parameter(&"placing", placing)
	if _new_frame:
		_new_frame = false
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


# The materials are shared with the next instance of the scene.
func _exit_tree() -> void:
	_set_all(&"ring_picture", null)
	_set_all(&"ring_cells", null)


# From a position in the opening, -1 to 1 with y down, to the place in the screen's texture.
func _placing_of(material: BaseMaterial3D) -> Vector4:
	var stretch := Vector2(material.uv1_scale.x, material.uv1_scale.y)
	var offset := Vector2(material.uv1_offset.x, material.uv1_offset.y)
	# The screen's own coordinates run right and up.
	var to := Vector2(OPENING, -OPENING) / _screen_area.size * stretch
	var at := -_screen_area.position / _screen_area.size * stretch + offset
	return Vector4(to.x, to.y, at.x, at.y)


func _set_all(parameter: StringName, value: Variant) -> void:
	for material in materials:
		material.set_shader_parameter(parameter, value)
