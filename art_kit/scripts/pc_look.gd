class_name PcLook
extends Node
## Keeps the PC build smooth on a map with heavy lighting: while frames come slower than a 60 Hz screen
## shows them, it lowers quality one step, first edge smoothing, then the 3D render resolution with AMD's
## FSR upscaler sharpening the result. Text and buttons always stay full size. Put it in a map's lighting
## scene. In the browser BrowserLook does this job, so it removes itself.

const MIN_FPS := 57.0
## [3D render resolution as a fraction of the window's, edge smoothing] per step.
const STEPS := [
	[1.0, Viewport.MSAA_4X],
	[1.0, Viewport.MSAA_2X],
	[0.85, Viewport.MSAA_2X],
	[0.75, Viewport.MSAA_2X],
]
## Seconds ignored after a load (shaders compile then), and the length of each measurement.
const WARMUP_S := 4.0
const SAMPLE_S := 2.0

## Kept across match restarts, so the game doesn't have to step down again.
static var step := 0

var _skip := WARMUP_S
var _time := 0.0
var _frames := 0
var _last_us := 0
var _msaa_before: Viewport.MSAA


func _ready() -> void:
	if BrowserLook.active():
		queue_free()
		return
	_msaa_before = get_viewport().msaa_3d
	_last_us = Time.get_ticks_usec()
	apply(get_viewport(), step)


func _exit_tree() -> void:
	if not BrowserLook.active():
		get_viewport().scaling_3d_scale = 1.0
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		get_viewport().msaa_3d = _msaa_before


static func apply(view: Viewport, at_step: int) -> void:
	var size: float = STEPS[at_step][0]
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if size < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = size
	view.msaa_3d = STEPS[at_step][1]


func _process(_delta: float) -> void:
	# Real time: `_delta` slows down with the game.
	var now := Time.get_ticks_usec()
	var took := (now - _last_us) / 1e6
	_last_us = now
	if measure(took, get_window().has_focus()):
		step += 1
		apply(get_viewport(), step)


## Counts one frame that took `took` seconds. True when it is time to step down.
func measure(took: float, in_front: bool) -> bool:
	if step >= STEPS.size() - 1:
		return false
	if not in_front or took > 0.5:  # behind another window or loading, not a slow frame
		_skip = maxf(_skip, 1.0)
		_time = 0.0
		_frames = 0
		return false
	if _skip > 0.0:
		_skip -= took
		return false
	_time += took
	_frames += 1
	if _time < SAMPLE_S:
		return false
	var slow := _frames / _time < MIN_FPS
	if slow:
		_skip = 1.0
	_time = 0.0
	_frames = 0
	return slow
