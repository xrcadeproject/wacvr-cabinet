extends Node3D
## Gives the materials of the cabinet a small picture of the room to reflect (the "room" cubemap of
## ring_room.gdshaderinc). It is taken once from the place of this node, and again after the room or the place
## changed, so it costs nothing per frame. A ReflectionProbe would do the same but reserves about 260 MB.

## Materials with a "room" parameter.
@export var materials: Array[ShaderMaterial] = []
@export var face_size := 128

const SETTLE_SECONDS := 0.5
## Directions in the order of a cubemap, +X -X +Y -Y +Z -Z, and which way is up for the camera. The pictures of a
## cubemap are mirrored compared with those of a camera: these and a vertical flip make up for it.
const LOOKS: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
const UPS: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD, Vector3.DOWN, Vector3.DOWN]

var _capture_in := SETTLE_SECONDS
var _capturing := false


func _ready() -> void:
	set_notify_transform(true)
	XRCade.room_changed.connect(_capture_soon)


# The cabinet was put into another place of the room.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_capture_soon()


func _capture_soon(_room_id := "") -> void:
	_capture_in = SETTLE_SECONDS
	set_process(true)


func _process(delta: float) -> void:
	_capture_in -= delta
	if _capture_in > 0.0 or _capturing:
		return
	set_process(false)
	_capture()


func _capture() -> void:
	# Without a graphics card there is no picture to take.
	if RenderingServer.get_video_adapter_name() == "":
		return
	_capturing = true
	var views: Array[SubViewport] = []
	for i in LOOKS.size():
		var view := SubViewport.new()
		view.size = Vector2i(face_size, face_size)
		view.world_3d = get_world_3d()
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		view.positional_shadow_atlas_size = 0
		var camera := Camera3D.new()
		camera.fov = 90
		camera.near = 0.05
		camera.far = 30
		view.add_child(camera)
		add_child(view)
		camera.look_at_from_position(global_position, global_position + LOOKS[i], UPS[i])
		camera.current = true
		views.append(view)
	await RenderingServer.frame_post_draw
	_capturing = false
	if not is_inside_tree():
		return

	var images: Array[Image] = []
	for view in views:
		var image := view.get_texture().get_image()
		image.flip_y()
		image.convert(Image.FORMAT_RGB8)
		image.generate_mipmaps()
		images.append(image)
		view.queue_free()
	var room := Cubemap.new()
	if room.create_from_images(images) != OK:
		XRCade.Warn(self, "the reflections of the room could not be made")
		return
	for material in materials:
		material.set_shader_parameter(&"room", room)
