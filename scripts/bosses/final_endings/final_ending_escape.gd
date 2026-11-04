## Final de Caché del jefe final: EL ESCAPE (paso 22 de docs/propuesta-mundo-6.md
## §7.7; ending «escape_rollback» de laps.1 en data/bosses/isak_optimized.json). Lo
## crea IsakOptimized tras el ultimo acierto (el celular en Modo Avion):
## 1. KNEEL: la copia cae de rodillas, pixelandose (kneel_s). Sin momento de
##    decision (solo en Raíz).
## 2. REWARD: BossReward.grant(6, vuelta): la capa Caché boss_w6_l1 «Sin cobertura»
##    (y las inferiores que falten), SIN GUARDAR, con su panel y la linea del sistema
##    (texts.final_system). Antes del rollback (decision del 2026-10-18). El mensaje
##    sellado msg_6_boss sigue sin abrir.
## 3. WALK: la copia se levanta, perfecta otra vez, y camina hasta el espejo de la
##    pared (walk_s); dice texts.escape (importante).
## 4. BREAK: entra al espejo, que se rompe (break_s).
## 5. LINE: Eco (importante): texts.eco_restore («Restaurando copia de seguridad…»).
## 6. DONE: EventBus.final_boss_escaped(vuelta): LevelRunner hace el rollback de fin
##    de vuelta y vuelve al hub (Kernel, con la Papelera llena; las vidas se conservan).
## Procesa siempre (el panel de la recompensa pausa el arbol). advance(dt) en pruebas.
class_name FinalEndingEscape
extends Node

enum Stage { KNEEL, REWARD, WALK, LINE_ESCAPE, BREAK, LINE_ECO, DONE }

signal stage_changed(stage: Stage)

var boss: IsakOptimized
var auto_process: bool = true

var _cfg: Dictionary = {}
var _stage: Stage = Stage.KNEEL
var _t: float = 0.0
var _granted: Array[StringName] = []
var _reward: BossReward
var _walk_from: Vector2 = Vector2.ZERO
var _line_done: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(PauseMenu.BLOCKER_GROUP)
	_cfg = boss.get_config().get("ending", {}) if boss != null else {}
	_enter(Stage.KNEEL)


func _process(delta: float) -> void:
	if auto_process:
		advance(delta)


func get_stage() -> Stage:
	return _stage


func get_granted() -> Array[StringName]:
	return _granted


func get_reward() -> BossReward:
	return _reward if _reward != null and is_instance_valid(_reward) else null


func is_done() -> bool:
	return _stage == Stage.DONE


func blocks_pause_menu() -> bool:
	return _stage != Stage.DONE


## Progreso de la etapa en curso (0-1; el dibujo de la copia lo lee).
func get_progress() -> float:
	var total: float = 1.0
	match _stage:
		Stage.KNEEL:
			total = float(_cfg.get("kneel_s", 1.4))
		Stage.WALK:
			total = float(_cfg.get("walk_s", 1.6))
		Stage.BREAK:
			total = float(_cfg.get("break_s", 0.8))
	return clampf(_t / maxf(total, 0.01), 0.0, 1.0)


func advance(dt: float) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	_t += dt
	match _stage:
		Stage.KNEEL:
			boss.glitch(0.1)
			if _t >= float(_cfg.get("kneel_s", 1.4)):
				_enter(Stage.REWARD)
		Stage.REWARD:
			if get_reward() == null:
				_enter(Stage.WALK)
		Stage.WALK:
			var p: float = get_progress()
			boss.set_copy_position(_walk_from.lerp(boss.get_mirror_point(), p), 1.0)
			if p >= 1.0:
				_enter(Stage.LINE_ESCAPE)
		Stage.LINE_ESCAPE, Stage.LINE_ECO:
			if _line_done:
				_enter(Stage.BREAK if _stage == Stage.LINE_ESCAPE else Stage.DONE)
		Stage.BREAK:
			if _t >= float(_cfg.get("break_s", 0.8)):
				_enter(Stage.LINE_ECO)
	boss.queue_ending_redraw()


func _enter(stage: Stage) -> void:
	_stage = stage
	_t = 0.0
	var texts: Dictionary = boss.get_config().get("texts", {})
	match stage:
		Stage.KNEEL:
			boss.set_kneeling(true)
			boss.kneeled.emit()
		Stage.REWARD:
			var world: int = int(_cfg.get("memory_world", 6))
			var lap: int = boss.get_lap()
			_granted = BossReward.grant(world, lap)
			if not _granted.is_empty():
				_reward = BossReward.show_for(BossReward.layer_id(world, lap), get_parent(),
					String(texts.get("final_system", "")))
		Stage.WALK:
			boss.set_kneeling(false)
			_walk_from = boss.get_copy_position()
		Stage.LINE_ESCAPE:
			_line_done = false
			boss.say_and_wait(String(texts.get("escape", "")), IsakOptimized.SPEAKER_OPTIMIZED,
				func() -> void: _line_done = true)
		Stage.BREAK:
			boss.set_copy_hidden(true)
			boss.set_mirror_broken(true)
		Stage.LINE_ECO:
			_line_done = false
			boss.say_and_wait(String(texts.get("eco_restore", "")), IsakOptimized.SPEAKER_ECO,
				func() -> void: _line_done = true)
		Stage.DONE:
			boss.escaped.emit()
			EventBus.final_boss_escaped.emit(boss.get_lap())
	stage_changed.emit(stage)
