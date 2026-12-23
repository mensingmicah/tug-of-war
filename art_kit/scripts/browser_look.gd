class_name BrowserLook
extends Node
## Browser-only rendering fallbacks. Web builds use Godot's Compatibility renderer, which has no
## volumetric fog, SSAO, SSIL, SSR or decals. This swaps in an environment tuned for that renderer
## and lowers render resolution when the frame rate is poor. Under Forward+ (the PC build) it
## removes itself and changes nothing.

## Below this frame rate, drop one quality step.
const MIN_FPS := 40.0
## Render resolution steps, as a fraction of the window's.
const SCALES: Array[float] = [1.0, 0.8, 0.65, 0.5]
## Seconds ignored after a load (shaders compile then), and the length of each measurement.
const WARMUP_S := 4.0
const SAMPLE_S := 2.0

## Kept across match restarts, so a slow computer doesn't have to step down again.
static var step := 0

## This renderer shows the same lights brighter than the PC one, most of all on pale stone. How much of the
## lighting scene's sun and sky to keep.
@export var sun_scale := 1.0
@export var sky_scale := 1.0

var _skip := WARMUP_S
var _time := 0.0
var _frames := 0


static func active() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


func _ready() -> void:
	if not active():
		queue_free()
		return
	var world := get_node("../WorldEnvironment") as WorldEnvironment
	world.environment = environment_for_browser(world.environment)
	world.environment.ambient_light_energy *= sky_scale
	var sun := get_node("../Sun") as DirectionalLight3D
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.45
	sun.light_energy *= sun_scale
	_apply_step()


## A copy of `source` without the effects this renderer lacks. More ambient light, less contrast
## and nearer depth fog stand in for the bounce light and haze that lift the shadows on PC.
static func environment_for_browser(source: Environment) -> Environment:
	var env := source.duplicate() as Environment
	env.ssr_enabled = false
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.volumetric_fog_enabled = false
	env.ambient_light_energy = source.ambient_light_energy * 1.5
	env.fog_depth_begin = minf(source.fog_depth_begin, 30.0)
	return env


func _process(delta: float) -> void:
	if step >= SCALES.size() - 1:
		set_process(false)
		return
	if delta > 0.5:  # a load or a background tab, not a slow frame
		_skip = maxf(_skip, 1.0)
		_time = 0.0
		_frames = 0
		return
	if _skip > 0.0:
		_skip -= delta
		return
	_time += delta
	_frames += 1
	if _time < SAMPLE_S:
		return
	if _frames / _time < MIN_FPS:
		step += 1
		_apply_step()
		_skip = 1.0
	_time = 0.0
	_frames = 0


func _apply_step() -> void:
	get_viewport().scaling_3d_scale = SCALES[step]
	if step > 0:
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
