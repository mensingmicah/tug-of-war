extends GutTest
## The PC build lowers its 3D resolution only while frames are slow.

var look: PcLook


func before_each() -> void:
	PcLook.step = 0
	look = autofree(PcLook.new())


func after_all() -> void:
	PcLook.step = 0


func _run(fps: float, seconds: float, in_front := true) -> bool:
	var down := false
	for i in int(fps * seconds):
		down = look.measure(1.0 / fps, in_front) or down
	return down


func test_steps_down_when_slow_and_not_when_smooth() -> void:
	assert_false(_run(60.0, 12.0), "smooth")
	assert_true(_run(45.0, 4.0), "slow")


func test_loading_and_other_windows_do_not_count() -> void:
	assert_false(_run(20.0, 3.9), "just loaded")
	assert_false(_run(20.0, 12.0, false), "behind another window")


func test_the_last_step_renders_smaller_and_upscales() -> void:
	var view: SubViewport = autofree(SubViewport.new())
	PcLook.apply(view, PcLook.STEPS.size() - 1)
	assert_lt(view.scaling_3d_scale, 1.0)
	assert_eq(view.scaling_3d_mode, Viewport.SCALING_3D_MODE_FSR)
	PcLook.apply(view, 0)
	assert_eq(view.scaling_3d_scale, 1.0)
