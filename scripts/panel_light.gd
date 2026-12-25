extends Node
## The light lines of the control panel around the headphone socket. The game dims them through its I/O board as
## red, green and blue. Until it has sent a colour they glow white.

@export var material: ShaderMaterial
@export var board: GameIoBoard
## Which outputs of the board carry the colour, and where the red byte is.
@export_enum("General", "Pwm", "Unique") var output := "Unique"
@export var first_byte := 4

## Follow the game. Otherwise the lines stay white.
var use_game_color := true
var brightness := 1.0

var _game_driving := false
var _shown := -Vector3.ONE


func _process(_delta: float) -> void:
	var color := Color.WHITE
	if use_game_color and board.IsConnected:
		var sent: Color = board.GetOutputColor(output, first_byte)
		_game_driving = _game_driving or sent != Color.BLACK
		if _game_driving:
			color = sent
	else:
		_game_driving = false
	_show(Vector3(color.r, color.g, color.b) * brightness)


# The material is shared with the next instance of the scene.
func _exit_tree() -> void:
	_show(Vector3.ONE)


func _show(light: Vector3) -> void:
	if light == _shown:
		return
	_shown = light
	material.set_shader_parameter(&"panel_light", light)
