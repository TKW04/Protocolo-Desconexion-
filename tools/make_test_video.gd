## Genera el video de prueba del gancho de rollback (paso 6 de docs/propuesta-kernel.md):
## tests/fixtures/rollback_test.ogv, 1 s de franjas de color a 10 fps en 64 x 36.
## $GODOT --path . --fixed-fps 10 --resolution 64x36 --write-movie tests/fixtures/rollback_test.ogv -s tools/make_test_video.gd
extends SceneTree

const FRAMES: int = 10
var _frame: int = 0
var _rect: ColorRect


func _initialize() -> void:
	_rect = ColorRect.new()
	_rect.size = Vector2(64, 36)
	root.add_child(_rect)


func _process(_delta: float) -> bool:
	_rect.color = Color.from_hsv(float(_frame) / float(FRAMES), 0.8, 0.9)
	_frame += 1
	return _frame > FRAMES
