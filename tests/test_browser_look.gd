extends GutTest
## Browser-only rendering fallbacks (issue #34) stay out of the PC build.

const LIGHTING := preload("res://art_kit/environment/temples_lighting.tscn")
const PC_ENV := preload("res://art_kit/environment/temples_environment.tres")


func test_pc_lighting_is_untouched() -> void:
	assert_false(BrowserLook.active(), "tests run with the PC renderer setting")
	var lighting := LIGHTING.instantiate()
	add_child_autofree(lighting)
	assert_same(lighting.get_node("WorldEnvironment").environment, PC_ENV)
	await wait_process_frames(2)
	assert_null(lighting.get_node_or_null("BrowserLook"), "removes itself on PC")


func test_browser_environment_drops_unsupported_effects() -> void:
	var env := BrowserLook.environment_for_browser(PC_ENV)
	assert_false(env.ssr_enabled or env.ssao_enabled or env.ssil_enabled or env.volumetric_fog_enabled)
	assert_true(PC_ENV.volumetric_fog_enabled and PC_ENV.ssao_enabled, "the PC environment is a separate copy")
