extends Node
## The WACVR page of the settings panel: its rows, and what they do to the cabinet.

const TouchCells := preload("res://mods/ring/scripts/touch_cells.gd")
const RingLights := preload("res://mods/ring/scripts/lights.gd")
const Mirror := preload("res://mods/ring/scripts/mirror.gd")
const PanelLight := preload("res://mods/ring/scripts/panel_light.gd")

@export var page: CabinetSettings
@export var touch_cells: TouchCells
@export var lights: RingLights
@export var panel_light: PanelLight
@export var mirror: Mirror
@export var cabinet_light: Light3D
@export var idle_screen: Node
## Materials with parts that glow on their own.
@export var glowing: Array[ShaderMaterial]
@export var circle_fit: Node
@export var banner: Node
@export var depth: Node
@export var depth_screen: Node
@export var layers: Node

@onready var _cabinet_light_energy := cabinet_light.light_energy


func _ready() -> void:
	_add_rows()
	page.setting_changed.connect(func(_name: String, _value: Variant) -> void: _apply())
	GameStates.phase_changed.connect(_on_phase_changed)
	_apply()


## The lights are on while the game runs, here or on the PC of the player who shares it.
func _has_power() -> bool:
	return GameStates.GetPhase(XRCade.GetCabinetId(self)) != GamePhase.NotRunning


func _on_phase_changed(cabinet_id: String, old: int, new: int) -> void:
	if cabinet_id != XRCade.GetCabinetId(self):
		return
	if (old == GamePhase.NotRunning) != (new == GamePhase.NotRunning):
		_apply()
	else:
		_apply_depth()


func _add_rows() -> void:
	page.AddTab("Play")
	page.AddRows("play")
	page.AddButton("key_enter", "Enter", "RETURN", "")
	page.AddButton("key_coin", "Coin", "F3", "Coin")
	page.AddButton("key_service", "Service", "F2", "Service")
	page.AddButton("key_test", "Test", "F1", "Test")
	page.AddButton("key_volume_down", "Volume down", "F5", "VolumeDown")
	page.AddButton("key_volume_up", "Volume up", "F4", "VolumeUp")
	page.AddRows("hold_keys")
	page.AddRows("buttons")

	page.AddTab("Look")
	page.AddRows("picture")
	page.AddNumberedChoice("statistics", "Statistics banner", ["Off", "While playing", "Always"], 1)
	page.AddBool("effect_3d", "3D effect (experimental)", false)
	page.SetHint("effect_3d", "The picture goes back behind the glass.")
	page.AddNumber("effect_3d_depth", "Depth", 100, 20, 150, 10, "%")
	page.SetNeeds("effect_3d_depth", "effect_3d")
	page.AddBool("lights", "Cabinet lights", true)
	page.SetHint("lights", "They light up when the game runs and go dark when it stops.")
	page.AddNumber("led_brightness", "Ring LED brightness", 2, 0.1, 8, 0.1, "x")
	page.AddFold("More lights")
	page.AddBool("leds", "Ring LEDs", true)
	page.SetNeeds("leds", "lights")
	page.SetNeeds("led_brightness", "leds")
	page.AddBool("use_game_leds", "LED colours from the game", true)
	page.SetHint("use_game_leds", "When off, touched cells light up white.")
	page.AddNumber("panel_light", "Panel light brightness", 1.5, 0, 4, 0.1, "x")
	page.SetNeeds("panel_light", "lights")
	page.AddBool("panel_light_from_game", "Panel light colour from the game", true)
	page.AddNumber("cabinet_light_brightness", "Cabinet brightness", 1, 0, 4, 0.1, "x")
	page.SetNeeds("cabinet_light_brightness", "lights")
	page.AddFold("Screen")
	page.AddBool("fit_picture", "Fit play field to the opening", true)
	page.SetHint("fit_picture", "Corrects the picture when the game does not use its usual layout. When off, the picture keeps its fixed place.")
	page.AddNumber("idle_timeout", "Idle screen after", 5, 0, 60, 1, "s")
	page.SetMinText("idle_timeout", "Never")
	page.SetHint("idle_timeout", "How long the last picture stays when the game sends no frames.")
	page.AddNumber("reflections", "Reflections", 1, 0, 2, 0.1, "x")
	page.SetMinText("reflections", "Off")

	page.AddTab("Touch")
	page.AddNumber("touch_size", "Touch cell size", 100, 50, 200, 5, "%")
	page.AddNumber("touch_offset_mm", "Touch height", 0, -20, 40, 1, "mm")
	page.SetHint("touch_offset_mm", "Higher reacts before the hand reaches the ring.")
	page.AddBool("show_hitboxes", "Show touch cells", false)
	page.AddRows("hands")
	page.AddFold("Vibration")
	page.AddVibration("glass", "Touching the ring")
	page.AddVibration("tap", "Tap")
	page.AddVibration("hold", "Hold")
	page.AddVibration("slide", "Slide")
	page.AddVibration("snap", "Snap")
	page.AddVibration("chain", "Chain")

	page.AddTab("Setup")
	page.AddRows("program")
	page.AddRows("card_reader")
	page.AddFold("Button keys")
	page.AddRows("button_keys")
	page.AddRows("io_board")
	page.AddRows("advanced")


func _apply() -> void:
	touch_cells.set_hitbox_adjust(page.GetValue("touch_size") / 100.0, page.GetValue("touch_offset_mm") / 1000.0)
	touch_cells.set_hitboxes_visible(page.GetValue("show_hitboxes"))
	var lights_on: bool = page.GetValue("lights") and _has_power()
	lights.use_game_leds = page.GetValue("use_game_leds")
	lights.brightness = page.GetValue("led_brightness") if lights_on and page.GetValue("leds") else 0.0
	panel_light.use_game_color = page.GetValue("panel_light_from_game")
	panel_light.brightness = page.GetValue("panel_light") if lights_on else 0.0
	mirror.strength = page.GetValue("reflections")
	mirror.set_tint(page.GetPictureColor())
	page.ApplyPicture(idle_screen.DisplayMaterial)
	idle_screen.SetTint(page.GetPictureColor())
	idle_screen.IdleTimeout = page.GetValue("idle_timeout")
	cabinet_light.visible = lights_on
	cabinet_light.light_energy = _cabinet_light_energy * page.GetValue("cabinet_light_brightness")
	_show_glow(lights_on)
	circle_fit.Enabled = page.GetValue("fit_picture")
	banner.Mode = page.GetValue("statistics")
	_apply_depth()


# A song gets the estimated tunnel, the flat picture's layers in every other screen of the game.
func _apply_depth() -> void:
	var percent: float = page.GetValue("effect_3d_depth")
	layers.TotalDepth = 0.30 * percent / 100.0
	depth_screen.Strength = percent / 100.0
	if not page.GetValue("effect_3d"):
		depth.Mode = 0
		return
	var phase: int = GameStates.GetPhase(XRCade.GetCabinetId(self))
	depth.Mode = 1 if phase in [GamePhase.Playing, GamePhase.Unknown] else 3


# The materials are shared with the next instance of the scene.
func _exit_tree() -> void:
	_show_glow(false)


func _show_glow(on: bool) -> void:
	for material in glowing:
		material.set_shader_parameter(&"light_master", 1.0 if on else 0.0)
