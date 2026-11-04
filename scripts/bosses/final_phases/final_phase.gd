## Fase del jefe final (paso 20 de docs/propuesta-mundo-6.md §7.9: «fases como
## modulos»). IsakOptimized instancia cada fase de laps.<vuelta>.phases desde su
## registro (IsakOptimized.PHASE_SCRIPTS: id -> script) y le delega la fase en
## curso; una fase nueva de Kernel o Raíz es UN SCRIPT y UNA ENTRADA en los datos.
## Contrato: enter() al empezar (y al reaparecer Isak: la fase vuelve a empezar),
## advance(dt) cada paso del mundo, exit() al terminar, y los ganchos de lo que hace
## Isak (pulso, laser a la copia, golpe al suelo) y del ciclo de la copia
## (series_finished). Los aciertos de la fase llaman a boss.take_core_hit(1) (la
## vida del jefe son los golpes de hits_per_phase). La copia, sus series y el dano
## son de IsakOptimized; la fase decide QUE hace y CUANDO.
class_name FinalPhase
extends RefCounted

var boss: IsakOptimized
## Id del registro (duel, cables, airplane).
var phase_id: StringName = &""
## Indice de la fase (1..n).
var index: int = 0


func enter() -> void:
	pass


func exit() -> void:
	pass


func advance(_dt: float) -> void:
	pass


## La copia termino una serie (`series_id`; `was_void`: serie al vacio de la fase 3).
func on_series_finished(_series_id: String, _was_void: bool) -> void:
	pass


## Pulso de Isak (EventBus.pulse_fired). Verdadero si la fase lo uso.
func on_pulse(_area: Area2D) -> bool:
	return false


## Laser de Isak contra la copia. Verdadero si fue un acierto.
func on_copy_laser(_damage: float) -> bool:
	return false


## Laser de Isak contra la ventana del cuarto (rebote; fase 2).
func on_window_laser() -> bool:
	return false


## Golpe al suelo de Isak (EventBus.ground_pound_landed).
func on_ground_pound(_rect: Rect2) -> void:
	pass


## Isak recibio un golpe de la copia.
func on_isak_hurt() -> void:
	pass


## Lo que la fase quiere que haga la copia ahora: &"" (lo de siempre: series
## contra Isak) o &"hold" (quieta: recalculando, aturdida, sin rastro).
func copy_mode() -> StringName:
	return &""


## Clave de la llave de la fase (legibility.<n>.key).
func get_key() -> StringName:
	return StringName(String(boss.get_legibility(index).get("key", ""))) if boss != null else &""
