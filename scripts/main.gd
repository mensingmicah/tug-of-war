extends Node3D
## Main scene: the test map under the tactical camera. Until the hero exists the camera holds on
## the map center.


func _ready() -> void:
	$Camera.focus = $TestMap.center()
	$Camera.snap_to($Camera.focus)
