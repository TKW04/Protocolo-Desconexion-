# Aspecto Kernel de los niveles (paso 5 de docs/propuesta-kernel.md §2.1, 2026-11-04):
# KernelGlitch (lap_look "kernel"; la pone tools/build_level.py) lanza cada
# interval_s una rafaga de franjas de 1 px durante flash_s, en un gris azulado
# (nunca rojo: rojo = dano) y por debajo de los tiles. Con «Reducir efectos» las
# franjas son mas tenues y menos frecuentes. Solo estetico (sin colision).
extends GutTest

var _saved_reduce: bool


func before_each() -> void:
	_saved_reduce = GameState.reduce_low_sync_effects
	GameState.reduce_low_sync_effects = false


func after_each() -> void:
	GameState.reduce_low_sync_effects = _saved_reduce


func _glitch() -> KernelGlitch:
	var glitch := KernelGlitch.new()
	add_child_autofree(glitch)
	return glitch


func test_reads_its_look_from_the_profile() -> void:
	var cfg: Dictionary = KernelGlitch.look_config()
	assert_false(cfg.is_empty(), "kernel_look en data/lap_profiles.json")
	var glitch: KernelGlitch = _glitch()
	assert_eq(glitch.interval_s, Vector2(3.0, 6.0))
	assert_almost_eq(glitch.flash_s, 0.12, 0.001)
	assert_eq(glitch.z_index, KernelGlitch.DEFAULT_Z, "Encima del fondo (-100) y debajo de los tiles")
	assert_eq(glitch.get_child_count(), 0, "Sin colision ni hijos")


func test_bursts_come_and_go() -> void:
	var glitch: KernelGlitch = _glitch()
	glitch.set_process(false)
	assert_false(glitch.is_flashing(), "Empieza en calma")
	var t: float = 0.0
	while not glitch.is_flashing() and t < 7.0:
		glitch.step(0.05)
		t += 0.05
	assert_true(glitch.is_flashing(), "Una rafaga antes de 6 s")
	assert_between(t, 2.9, 6.1, "Tras interval_s")
	var rows: PackedFloat32Array = glitch.get_rows()
	assert_between(rows.size(), 1, 3, "1-3 franjas")
	glitch.step(0.2)
	assert_false(glitch.is_flashing(), "Dura flash_s")


func test_never_red_and_softer_with_reduced_effects() -> void:
	var glitch: KernelGlitch = _glitch()
	var c: Color = glitch.get_draw_color()
	assert_true(c.b >= c.r and c.g >= c.r, "Gris azulado, nunca rojo (%s)" % c)
	assert_lte(c.a, 0.4, "Tenue")
	GameState.reduce_low_sync_effects = true
	assert_lt(glitch.get_draw_color().a, c.a, "Mas tenue con «Reducir efectos»")
