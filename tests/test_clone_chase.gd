extends GutTest
# Clones que persiguen (2026-11-10, Kernel del Mundo 2; docs/propuesta-kernel.md §8.1): con chase_speed_px_s
# en la zona (lo pone world_object_rules del perfil de Kernel) sus clones van hacia Isak mientras sus pies
# esten en la zona, sin salir de sus columnas; fuera de la zona patrullan como en Caché. Caché: 0 (patrullan).

const IsakSim = preload("res://tests/support/isak_sim.gd")
const ZONE_SCENE: PackedScene = preload("res://scenes/levels/clone_zone.tscn")
const DT: float = 1.0 / 60.0
const T: float = 64.0

var _sim: IsakSim
var _isak: Isak
var _world: Node2D


func before_each() -> void:
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	DebugMode.input_enabled = false
	DebugMode.reset()
	_sim = IsakSim.new(DT)
	_world = _sim.build_flat_world()
	add_child_autofree(_world)
	_sim.take_manual_control()
	_isak = _sim.isak
	_isak.global_position = Vector2(-3000.0, 0.0)
	await wait_physics_frames(1)
	_sim.settle()


func after_each() -> void:
	DebugMode.reset()
	DebugMode.input_enabled = true
	GameState.sync_rate = GameState.SYNC_RATE_MAX


func _stand_at(col: int) -> void:
	_isak.global_position = Vector2((col + 0.5) * T, 0.0)
	_isak.velocity = Vector2.ZERO
	_sim.settle()


func _zone(chase: float) -> CloneZone:
	var z := ZONE_SCENE.instantiate() as CloneZone
	z.zone = [0, -4, 10, 4]
	z.chase_speed_px_s = chase
	_world.add_child(z)
	z.set_physics_process(false)
	z.target = _isak
	z.clone_spawned.connect(func(c: VideoClone) -> void:
		c.set_physics_process(false)
		c.free_on_pop = false)
	return z


## Un clon recien nacido en el borde derecho (Isak de pie en la columna `col`).
func _first_clone(z: CloneZone, col: int) -> VideoClone:
	_stand_at(col)
	for i: int in roundi(2.3 / DT):
		z.step(DT)
	assert_eq(z.get_clone_count(), 1, "Nace un clon")
	return z.get_clones()[0]


func test_kernel_clone_chases_isak_and_turns_with_him() -> void:
	var z: CloneZone = _zone(130.0)
	var clone: VideoClone = _first_clone(z, 2)
	assert_almost_eq(clone.chase_speed_px_s, 130.0, 0.01, "La zona le pasa la velocidad")
	assert_true(clone.is_chasing(), "Isak en la zona: persigue")
	# Isak se pasa al otro lado: el clon se gira hacia el en vez de seguir su patrulla.
	clone.global_position.x = 4.5 * T
	_isak.global_position.x = 7.5 * T
	clone.step(DT)
	assert_eq(clone.get_direction(), 1.0, "Se gira hacia Isak")
	var before: float = clone.global_position.x
	for i: int in 30:
		clone.step(DT)
	assert_almost_eq(clone.global_position.x - before, 130.0 * 30.0 * DT, 6.0, "Avanza a 130 px/s hacia el")


func test_kernel_clone_stops_at_the_zone_edge_without_turning() -> void:
	var z: CloneZone = _zone(130.0)
	var clone: VideoClone = _first_clone(z, 2)
	clone.global_position.x = 2.5 * T
	_isak.global_position.x = 0.5 * T
	for i: int in 240:
		clone.step(DT)
		if clone.get_state() != VideoClone.STATE_PATROL:
			break
		assert_true(clone.global_position.x >= 0.5 * T - 0.01, "No sale de la zona")


func test_kernel_clone_patrols_when_isak_leaves_the_zone() -> void:
	var z: CloneZone = _zone(130.0)
	var clone: VideoClone = _first_clone(z, 2)
	_stand_at(14)
	assert_false(clone.is_chasing(), "Fuera de la zona no persigue")
	var dir: float = clone.get_direction()
	clone.step(DT)
	assert_eq(clone.get_direction(), dir, "Sigue su patrulla")


func test_cache_clone_never_chases() -> void:
	var z: CloneZone = _zone(0.0)
	var clone: VideoClone = _first_clone(z, 2)
	assert_false(clone.is_chasing(), "Caché: patrulla")
	clone.global_position.x = 4.5 * T
	_isak.global_position.x = 7.5 * T
	var dir: float = clone.get_direction()
	clone.step(DT)
	assert_eq(clone.get_direction(), dir, "No se gira hacia Isak")
