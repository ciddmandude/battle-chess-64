class_name Tv extends SubViewportContainer
# Shows the finished picture in the window, through the CRT filter if that is on, and passes the mouse on to it.
const BEND := Vector2(0.03, 0.045) # how far the curved glass pulls in the sides, and the top and bottom
var crt := 0 # 0 off, 1 light, 2 full (curved)
func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR
	material = ShaderMaterial.new(); material.shader = load("res://shaders/screen.gdshader")
	material.set_shader_parameter("bend", BEND)
func tune(level: int) -> void: crt = level; material.set_shader_parameter("crt", level)
func dots() -> Vector2: return (get_child(0) as SubViewport).size # not our own size: that lags behind when the picture gets smaller
func bend(at: Vector2) -> Vector2: # a place on the glass -> the place in the picture seen there, both 0 to 1. The shader does the same.
	if crt < 2: return at
	var p := at * 2 - Vector2.ONE
	return (p * (Vector2.ONE + Vector2(p.y * p.y, p.x * p.x) * BEND) + Vector2.ONE) / 2
func to_window(dot: Vector2) -> Vector2: # where a dot of the picture is seen in the window
	var want := dot / dots()
	var at := want
	for i in 12: at += want - bend(at)
	return get_global_transform() * (at * dots())
func _propagate_input_event(e: InputEvent) -> bool: # clicks land on what is seen, also on curved glass
	if crt < 2 or not e is InputEventMouse: return true
	var b: InputEventMouse = e.duplicate()
	b.position = bend(e.position / dots()) * dots(); b.global_position = b.position
	(get_child(0) as SubViewport).push_input(b)
	return false
