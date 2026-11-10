## Flujo de juego del vertical slice (paso 16). Raiz de scenes/main.tscn (la
## escena principal del proyecto). Valores en data/flow.json.
##
## - ARRANQUE (2026-10-16): con start_level_id (o, en builds de depuracion,
##   `-- --start-level=<id|hub>`) se fuerza el nivel o el hub (START_HUB). Si no,
##   con una partida guardada cargada al arrancar (GameState.started_from_save:
##   save.json o su .bak) se arranca en el HUB (start_in_hub: fundido, llegada
##   por el vortice, energia y Sync Rate llenos, como tras completar un nivel);
##   sin ella, partida nueva en el nivel actual (GameState.current_level) o
##   default_level (el 1-1, con el encuentro con Eco).
## - Carga el nivel actual (GameState.current_level o default_level) como hijo
##   instanciando scenes/levels/<id>.tscn (escena generada: no se toca) y deja
##   el estado de Isak como al empezar: Sync Rate y energia segun start_state
##   (porcentaje del maximo efectivo, que las mejoras pueden subir), sin ultimo
##   punto de sincronizacion y Debug apagado. Los puntos de atencion NO se
##   reinician: son el total acumulado y persistente (decision 2026-10-14); los
##   ya capturados en el nivel no reaparecen (AttentionPoint).
##   Las habilidades las aplica el propio nivel (abilities_available).
## - Muerte (Isak.died, al llegar el Sync Rate a 0): espera a que acabe la
##   animacion death y death_pause_s, funde a negro, reaparece en el ultimo
##   punto de sincronizacion del nivel (o en P) con el Sync Rate al 100 % (V2),
##   respawn_invulnerability_s de invulnerabilidad y el Debug apagado, y vuelve
##   a abrir el fundido. Los objetos del nivel conservan su estado (PROPUESTA:
##   cero castigo); la Burbuja viva vuelve a su sitio patrullando.
## - Red de seguridad: si Isak cae por debajo del nivel (fall_limit_margin_px)
##   reaparece igual, quitando fall_sync_penalty (PROPUESTA 0).
##   Desde el 2026-10-30 (peticion del usuario; docs/propuesta-mundo-5.md §8.1) con
##   fall_costs_life la caida por un barranco CUESTA UNA VIDA en todos los mapas (con la
##   ultima, game over como cualquier muerte) y reaparece en el checkpoint con el Sync
##   Rate lleno; con fall_respawns_enemies los enemigos derrotados del nivel se recrean
##   (EnemyRespawn; no en las arenas de jefe) y lo recogido (secretos, puntos, recuerdos,
##   vidas extra, power banks) y los objetos del mapa siguen como estaban.
##   Desde el 2026-10-30 (decision del usuario; cambio 5 de §8.1) con
##   death_respawns_enemies lo mismo vale al perder una vida por dano (Sync a 0,
##   aplastamiento...): al reaparecer en el checkpoint se recrean los enemigos
##   derrotados y lo demas se conserva. Las arenas de jefe no recrean nada y el game
##   over (ultima vida) no cambia.
## - Jefe (2026-10-21, paso 10 de docs/propuesta-jefe-alerta-mayor.md): la arena
##   no tiene terminal; su BossDefeat emite level_completed tras la recompensa y
##   el vortice. Si con ello la carpeta del mundo queda completada por primera
##   vez, el hub enciende la pieza del fondo al llegar (light_piece_on_arrival).
## - Final: EventBus.level_completed -> registra el nivel como completado y
##   desbloquea sus `unlocks` (GameState), funde y carga el hub real
##   (hub_scene de data/flow.json, HubRoom; paso 9 de
##   docs/propuesta-hub-y-guardado.md) como hija: Isak llega por el vortice al
##   terminar el fundido de entrada, con energia y Sync Rate llenos. Desde la
##   carpeta del mundo se elige un subnivel: Isak se va por el vortice de salida
##   y el LevelRunner funde y carga ese nivel (enter_level).
## - Teclas de prueba (dev_keys de data/flow.json): restart_level (R / Select)
##   reinicia el mapa actual desde el inicio como start_level (el guardado se
##   conserva). Vale jugando, en el hub (vuelve a empezar el ultimo nivel
##   jugado; al arrancar en el hub sin haber jugado ninguno, resume_level_id:
##   el subnivel mas avanzado al que se puede entrar o default_level) y durante
##   la animacion de muerte (la sustituye); se ignora durante un fundido.
##   Mantener debug_wipe_save (F9) wipe_hold_s borra el guardado
##   (GameState.save_path) y empieza una partida nueva en default_level (el 1-1);
##   solo en builds de depuracion, con un aviso en pantalla mientras se mantiene.
## - Avisos de control de las habilidades (AbilityNotices, hijo
##   AbilityNotices; data/ability_notices.json): se arman al empezar cada nivel
##   y se desarman en el hub.
## - Llegada por un vortice y pausa de inicio (2026-10-15): al empezar o
##   reiniciar el nivel y al reaparecer, Isak llega oculto y sin control por un
##   vortice (WarpVortex.arrive, data/warp.json) que espera a que el fundido de
##   entrada deje ver el nivel (present_isak lo suelta). Isak se muestra al
##   empezar a cerrarse el vortice; entonces salen las lineas de Eco de zona que
##   esperaban (EcoLine), p. ej. la bienvenida importante del 1-1, que pausa el
##   juego con el nivel y el vortice ya en pantalla. El control vuelve al
##   cerrarse el vortice.
## - Eco companero (EcoCompanion, data/eco_companion.json): en cada nivel, si Eco
##   es conocido, sigue a Isak y entra y sale con el por los vortices.
## - Linterna companera (FlashlightCompanion, Mundo 4, paso 4): en cada nivel, si la
##   Linterna es conocida, una lucecita bajo Eco que se enciende en las zonas oscuras.
## - Vidas (intentos; docs/propuesta-asistentes-y-vidas.md §5.1, 2026-10-16):
##   se conservan entre niveles y hub (2026-10-31): start_level y la tecla R no
##   las reponen (GameState.keep_lives_for_attempt) ni guardar en Notas; el
##   game over las deja en las 3 iniciales (2026-11-04) y una partida nueva
##   tambien; los puntos de sincronizacion no. Cada
##   muerte resta una (GameState.lose_life; antes de la primera llegada al hub
##   no cuentan) y reaparece como siempre. Con la ultima: GAME OVER: tras la
##   animacion de muerte funde, aplica el rollback a la ultima copia
##   (GameState.apply_rollback) y carga el hub con el informe
##   (HubRoom.rollback_report: Eco lo cuenta y la papelera parpadea).
## - Menu de pausa (PauseMenu, hijo "PauseMenu"; 2026-10-16): accion pause
##   (Esc / Start) en los niveles y en el hub cargado como hija. No se abre
##   (blocks_pause_menu) durante un fundido, la muerte, el game over ni con Isak
##   en un vortice (llegada, salida).
## - «Salir al hub» (2026-10-16, decision del usuario): el menu de pausa lo
##   ofrece (hub_exit = este nodo) solo en un nivel ya completado en la partida
##   actual (GameState.completed_levels). Tras confirmar, funde y carga el hub
##   con la llegada normal (vortice; energia y Sync Rate llenos al entrar). Se
##   pierde el intento igual que con la tecla R: posicion, checkpoint, enemigos
##   y objetos del mapa; lo recogido en el intento (puntos de atencion, objetos,
##   habilidades) se queda en memoria como al reiniciar con R, pendiente de la
##   proxima copia en Notas. No gasta vidas ni provoca game over, no escribe el
##   guardado ni marca «sin guardar» por si mismo.
## El fundido es un CanvasLayer propio (transition_layer) sobre el HUD.
## Todo avanza con advance(delta) (tiempo real); las pruebas pueden desactivar
## auto_advance y llamarlo a mano.
class_name LevelRunner
extends Node

enum Phase { PLAYING, DYING, FADE_OUT, FADE_IN }

const DATA_PATH: String = "res://data/flow.json"
## start_level_id / --start-level= que arranca en el hub en vez de un nivel.
const START_HUB: String = "hub"
## Argumento de usuario (`-- --start-level=<id|hub>`, solo builds de depuracion)
## que fuerza el arranque si start_level_id esta vacio.
const DEBUG_START_ARG: String = "--start-level="

## Cambia de fase (para pruebas y depuracion).
signal phase_changed(phase: Phase)
## Nivel cargado y listo (tras el reinicio de estado).
signal level_started(level_id: String)
## Isak ha reaparecido (`after_death`: por muerte; si no, por caida).
signal respawned(position: Vector2, after_death: bool)
## Se muestra el hub (tras completar o dejar `level_id`; vacio al arrancar en el
## hub con una partida guardada).
signal hub_shown(level_id: String, attention_points: int)
## Se ha reiniciado el mapa con la tecla restart_level o tras borrar el guardado.
signal level_restarted(level_id: String)
## Se ha salido al hub desde el menu de pausa (perdiendo el intento).
signal hub_exited(level_id: String)
## Se ha borrado el guardado con debug_wipe_save.
signal save_wiped(path: String)
## Game over: se aplico el rollback (`report` de GameState.apply_rollback) y se
## carga el hub.
signal game_over(report: Dictionary)
## Rollback de fin de vuelta (el jefe final escapo; paso 22 de
## docs/propuesta-mundo-6.md §7.7): `report` de GameState.apply_rollback.
signal final_rollback(report: Dictionary)

## Si es false, _process no avanza el flujo (las pruebas llaman a advance()).
@export var auto_advance: bool = true
## Nivel a cargar al entrar (START_HUB = el hub); vacio = arranque normal: el
## hub si se cargo una partida al arrancar (GameState.started_from_save), si no
## GameState.current_level o default_level (ver start_target).
@export var start_level_id: String = ""
## Si es false, mantener debug_wipe_save no hace nada (fuera de builds de
## depuracion siempre es false).
@export var wipe_enabled: bool = OS.is_debug_build()

var _data: Dictionary = {}
var _phase: Phase = Phase.PLAYING
var _timer: float = 0.0
var _alpha: float = 0.0
var _after_fade: Callable = Callable()
var _cinematic: RollbackCinematic = null
var _cinematic_paused: bool = false
var _level: GeneratedLevel
var _level_id: String = ""
var _isak: Isak
var _spawn_position: Vector2 = Vector2.ZERO
var _hub: HubRoom
var _holder: Node
var _transition: CanvasLayer
var _fade: ColorRect
var _deaths: int = 0
var _falls: int = 0
## Enemigos del nivel tal como empiezan (EnemyRespawn.capture), para recrearlos tras una caida.
var _enemy_templates: Array[Dictionary] = []
var _game_overs: int = 0
## La muerte en curso fue la ultima vida: al fundir, game over en lugar de reaparecer.
var _game_over_pending: bool = false
var _restarts: int = 0
var _hub_exits: int = 0
var _wipe_held_s: float = 0.0
## Tras borrar, hay que soltar la tecla antes de poder borrar otra vez.
var _wipe_latched: bool = false
var _prompt_layer: CanvasLayer
var _prompt_label: Label
var _prompt_bar: ColorRect
var _notices: AbilityNotices
var _arrival: WarpVortex
var _companion: EcoCompanion
var _flashlight: FlashlightCompanion
var _pause_menu: PauseMenu
## El hub siguiente enciende la pieza del fondo al llegar (carpeta recien completada).
var _light_piece_next: bool = false
## Mundo de esa pieza (HubRoom.light_piece_world; 2026-10-23, pieza ambar).
var _light_piece_world_next: int = 0


func _ready() -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	add_to_group(PauseMenu.BLOCKER_GROUP)
	_pause_menu = PauseMenu.new()
	_pause_menu.hub_exit = self
	add_child(_pause_menu)
	_build_transition()
	_build_wipe_prompt()
	_notices = AbilityNotices.new()
	_notices.name = "AbilityNotices"
	add_child(_notices)
	EventBus.level_completed.connect(_on_level_completed)
	EventBus.final_boss_escaped.connect(_on_final_boss_escaped)
	var forced: String = start_level_id
	if forced.is_empty() and OS.is_debug_build():
		forced = debug_start_arg(OS.get_cmdline_user_args())
	var id: String = start_target(forced, GameState.started_from_save)
	if id == START_HUB:
		start_in_hub()
	else:
		start_level(id)
	_set_alpha(1.0)
	_set_phase(Phase.FADE_IN)


func _process(delta: float) -> void:
	if auto_advance:
		advance(delta)
	if wipe_enabled:
		update_wipe_hold(delta, Input.is_action_pressed(_dev_action("wipe_action", "debug_wipe_save")))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(_dev_action("restart_action", "restart_level"), false):
		if request_restart():
			get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	check_fall()


# --- Consultas ---

## Donde arranca el flujo: `forced` si no esta vacio (un id de nivel o
## START_HUB); si no, el hub con una partida cargada (`from_save`) y, sin ella,
## GameState.current_level o default_level.
func start_target(forced: String, from_save: bool) -> String:
	if not forced.is_empty():
		return forced
	if from_save:
		return START_HUB
	if not String(GameState.current_level).is_empty():
		return String(GameState.current_level)
	return get_default_level()


## Valor de `--start-level=<id|hub>` en `args` (vacio si no esta).
static func debug_start_arg(args: PackedStringArray) -> String:
	for arg: String in args:
		if arg.begins_with(DEBUG_START_ARG):
			return arg.trim_prefix(DEBUG_START_ARG).strip_edges()
	return ""


## Nivel de una partida nueva (default_level de data/flow.json, el 1-1).
func get_default_level() -> String:
	return String(_data.get("default_level", "1-1"))


## «Ultimo nivel jugado» si aun no se jugo ninguno en esta sesion (arranque en
## el hub): GameState.current_level si tiene escena; si no, el subnivel mas
## avanzado al que se puede entrar (HubWorlds.most_advanced_level); si no,
## default_level.
func resume_level_id() -> String:
	for candidate: String in [String(GameState.current_level), String(HubWorlds.most_advanced_level())]:
		if not candidate.is_empty() and _level_scene_exists(candidate):
			return candidate
	return get_default_level()


func get_phase() -> Phase:
	return _phase


func get_level() -> GeneratedLevel:
	return _level


func get_level_id() -> String:
	return _level_id


func get_ability_notices() -> AbilityNotices:
	return _notices


func get_isak() -> Isak:
	return _isak


## Menu de pausa del flujo (niveles y hub).
func get_pause_menu() -> PauseMenu:
	return _pause_menu


## El menu de pausa no se abre ahora (PauseMenu.BLOCKER_GROUP): fundido, muerte
## o game over en curso, o Isak sin control en un nivel (vortice, muerto). En el
## hub decide HubRoom (tambien es un bloqueador).
func blocks_pause_menu() -> bool:
	if _phase != Phase.PLAYING or _game_over_pending:
		return true
	if _hub != null:
		return false
	return _isak == null or not is_instance_valid(_isak) or _isak.is_dead() or _isak.is_warping()


## «Salir al hub» disponible: en un nivel (no en el hub) ya completado en la
## partida actual, jugando (sin fundido, muerte ni game over pendiente).
func can_exit_to_hub() -> bool:
	if _hub != null or _level == null or _level_id.is_empty() or _phase != Phase.PLAYING or _game_over_pending:
		return false
	return GameState.is_level_completed(StringName(_level_id))


## Sale del nivel al hub (tras confirmar en el menu de pausa): funde y carga el
## hub con la llegada normal. Falso si no esta disponible (can_exit_to_hub).
func request_exit_to_hub() -> bool:
	if not can_exit_to_hub():
		return false
	_fade_out_then(_exit_to_hub_now)
	return true


## Veces que se salio al hub desde el menu de pausa (pruebas).
func get_hub_exit_count() -> int:
	return _hub_exits


## Hub real cargado (null si se esta en un nivel).
func get_hub() -> HubRoom:
	return _hub


func is_in_hub() -> bool:
	return _hub != null


## Opacidad del fundido (0 = transparente, 1 = negro).
func get_fade_alpha() -> float:
	return _alpha


func get_transition_layer() -> CanvasLayer:
	return _transition


## Posicion de P (donde aparece Isak al empezar el nivel).
func get_start_position() -> Vector2:
	return _spawn_position


func get_death_count() -> int:
	return _deaths


func get_fall_count() -> int:
	return _falls


## Game over desde que se cargo el LevelRunner.
func get_game_over_count() -> int:
	return _game_overs


## La muerte en curso lleva al game over (era la ultima vida).
func is_game_over_pending() -> bool:
	return _game_over_pending


## Reinicios hechos con restart_level o tras borrar el guardado.
func get_restart_count() -> int:
	return _restarts


## Segundos que lleva mantenida debug_wipe_save (0 si no).
func get_wipe_hold_s() -> float:
	return _wipe_held_s


## Segundos que hay que mantener debug_wipe_save para borrar el guardado.
func get_wipe_hold_required_s() -> float:
	return float(_dev_keys().get("wipe_hold_s", 2.0))


## Aviso "Mantén F9: borrar guardado" (null si wipe_enabled era false al entrar).
func get_wipe_prompt() -> Label:
	return _prompt_label


## Donde reapareceria Isak ahora: el ultimo punto de sincronizacion o P.
func get_respawn_position() -> Vector2:
	var checkpoint: Checkpoint = _find_checkpoint(GameState.get_last_checkpoint(StringName(_level_id)))
	return checkpoint.get_spawn_position() if checkpoint != null else _spawn_position


## Y global por debajo de la cual salta la red de seguridad.
func get_fall_limit_y() -> float:
	if _level == null:
		return INF
	return float(_level.get_size_px().y) + float(_data.get("fall_limit_margin_px", 64.0))


## Segundos desde la muerte hasta el fundido (animacion death + pausa).
func get_death_wait_s() -> float:
	var anim_s: float = _isak.get_animation_length(Isak.ANIM_DEATH) if _isak != null else 0.0
	return anim_s + float(_data.get("death_pause_s", 0.5))


# --- Acciones ---

## Carga `level_id` desde cero (quita el nivel o el hub anterior) y reinicia el
## estado de Isak. No funde: lo hace quien llama. Falso si no existe la escena.
func start_level(level_id: String) -> bool:
	var path: String = String(_data.get("level_scene_pattern", "res://scenes/levels/%s.tscn")) % level_id
	if not ResourceLoader.exists(path):
		push_error("LevelRunner: no existe la escena del nivel '%s' (%s)" % [level_id, path])
		return false
	_notices.begin_level()
	_clear_hub()
	_clear_level()
	_reset_player_state(level_id)
	_game_over_pending = false
	GameState.keep_lives_for_attempt()
	# Intento nuevo: el Pulso de retorno vuelve a dar energia una vez por enemigo.
	GameState.begin_attempt()
	var packed := load(path) as PackedScene
	_enemy_templates = EnemyRespawn.capture(packed)
	_level = packed.instantiate() as GeneratedLevel
	_level_id = level_id
	_holder.add_child(_level)
	_isak = _level.get_isak()
	_spawn_position = _isak.global_position
	_isak.died.connect(_on_isak_died)
	_companion = EcoCompanion.attach(_isak, _level)
	# Linterna companera (Mundo 4, paso 4): aparece si la Linterna es conocida.
	_flashlight = FlashlightCompanion.attach(_isak, _level)
	_start_arrival()
	_deaths = 0
	_falls = 0
	level_started.emit(level_id)
	return true


## Arranca en el hub (partida guardada al abrir el juego): como tras completar
## un nivel, sin pasar por ninguno; el hub llena energia y Sync Rate, Isak llega
## por el vortice al terminar el fundido de entrada (present_isak) y, si Notas
## aun no es conocida (guardado v1/v2 migrado), sale su presentacion. Vidas las
## del guardado (2026-10-31; sin guardado, llenas) y el «ultimo nivel jugado»
## (tecla R) es resume_level_id(). No funde
## ni marca «sin guardar». hub_shown se emite con level_id vacio.
func start_in_hub() -> bool:
	_clear_hub()
	_clear_level()
	_level_id = resume_level_id()
	_game_over_pending = false
	DebugMode.reset()
	Engine.time_scale = 1.0
	GameState.world_time_scale = GameState.WORLD_TIME_SCALE_NORMAL
	GameState.keep_lives_for_attempt()
	_deaths = 0
	_falls = 0
	_show_hub("", GameState.attention_points)
	return true


## Reinicia el mapa actual desde el inicio (funde a negro y llama a
## start_level). El guardado se conserva. Falso si no se acepta ahora: sin
## nivel o durante un fundido. Durante la animacion de muerte sustituye a la
## reaparicion.
func request_restart() -> bool:
	if _level_id.is_empty() or _phase == Phase.FADE_OUT or _phase == Phase.FADE_IN:
		return false
	# Con la papelera llena no se vuelve a ningun nivel (como las carpetas).
	if is_in_hub() and GameState.has_trash_pending():
		return false
	_fade_out_then(_restart_now)
	return true


## Borra el guardado actual (GameState.save_path y sus restos) y el progreso en
## memoria, y empieza una partida nueva en default_level (el 1-1, con el
## encuentro con Eco), tambien desde el hub. Funciona en cualquier fase: si
## habia un fundido en curso, al acabar se reinicia en vez de lo pendiente.
## Solo con wipe_enabled (builds de depuracion). Verdadero si borro.
func wipe_save_and_restart() -> bool:
	if not wipe_enabled:
		return false
	var path: String = GameState.save_path
	SaveFile.delete(path)
	GameState.reset_progress()
	GameState.last_checkpoint.clear()
	save_wiped.emit(path)
	_level_id = get_default_level()
	_fade_out_then(_restart_now)
	return true


## Lleva la cuenta de debug_wipe_save mantenida (`held`) y borra al llegar a
## wipe_hold_s. Hay que soltarla para volver a empezar. Verdadero si borro.
func update_wipe_hold(delta: float, held: bool) -> bool:
	if not wipe_enabled or not held:
		_wipe_held_s = 0.0
		_wipe_latched = false
		_update_wipe_prompt()
		return false
	if _wipe_latched:
		return false
	_wipe_held_s += maxf(delta, 0.0)
	var wiped: bool = false
	if _wipe_held_s >= get_wipe_hold_required_s():
		_wipe_held_s = 0.0
		_wipe_latched = true
		wiped = wipe_save_and_restart()
	_update_wipe_prompt()
	return wiped


## Avanza el flujo `delta` segundos reales.
func advance(delta: float) -> void:
	match _phase:
		Phase.DYING:
			_timer -= delta
			if _timer <= 0.0:
				_fade_out_then(_game_over_now if _game_over_pending else _respawn.bind(true))
		Phase.FADE_OUT:
			_set_alpha(_alpha + _rate("fade_out_s", delta))
			if _alpha >= 1.0:
				var action: Callable = _after_fade
				_after_fade = Callable()
				_set_phase(Phase.FADE_IN)
				if action.is_valid():
					action.call()
		Phase.FADE_IN:
			_set_alpha(_alpha - _rate("fade_in_s", delta))
			if _alpha <= 0.0:
				_set_phase(Phase.PLAYING)
				present_isak()


## El nivel (o el hub) ya se ve: suelta el vortice de llegada de Isak, que lo
## materializa y le devuelve el control. Falso si no habia llegada pendiente.
func present_isak() -> bool:
	if _hub != null and is_instance_valid(_hub):
		return _hub.release_arrival()
	if _arrival == null or not is_instance_valid(_arrival):
		return false
	return _arrival.release()


## Eco companero del nivel (null en el hub: lo crea HubRoom).
func get_eco_companion() -> EcoCompanion:
	return _companion if _level != null and _companion != null and is_instance_valid(_companion) else null


## Linterna companera del nivel actual (Mundo 4, paso 4; null sin nivel).
func get_flashlight_companion() -> FlashlightCompanion:
	return _flashlight


## Vortice de llegada en curso o esperando al fundido (null si no hay).
func get_arrival_vortex() -> WarpVortex:
	return _arrival if _arrival != null and is_instance_valid(_arrival) else null


## Red de seguridad: Isak por debajo del nivel -> reaparece. Verdadero si salta.
func check_fall() -> bool:
	if _phase != Phase.PLAYING or _hub != null or _isak == null or not is_instance_valid(_isak):
		return false
	if _isak.is_dead() or _isak.global_position.y <= get_fall_limit_y():
		return false
	_falls += 1
	if fall_costs_life():
		_game_over_pending = GameState.lose_life()
	_fade_out_then(_game_over_now if _game_over_pending else _respawn.bind(false))
	return true


## Caer por un barranco cuesta una vida (fall_costs_life de data/flow.json; 2026-10-30).
func fall_costs_life() -> bool:
	return bool(_data.get("fall_costs_life", true))


## Tras una caida se recrean los enemigos derrotados (fall_respawns_enemies; no en las
## arenas de jefe).
func fall_respawns_enemies() -> bool:
	return bool(_data.get("fall_respawns_enemies", true)) and not _level_has_boss()


## Tras perder una vida por dano (muerte con vidas restantes) tambien se recrean los
## enemigos derrotados (death_respawns_enemies; 2026-10-30; no en las arenas de jefe).
func death_respawns_enemies() -> bool:
	return bool(_data.get("death_respawns_enemies", true)) and not _level_has_boss()


func _level_has_boss() -> bool:
	if _level == null:
		return false
	for node: Node in get_tree().get_nodes_in_group(BossBase.GROUP):
		if _level.is_ancestor_of(node):
			return true
	return false


# --- Interno ---

func _reset_player_state(level_id: String) -> void:
	var start: Dictionary = _data.get("start_state", {})
	DebugMode.reset()
	Engine.time_scale = 1.0
	GameState.world_time_scale = GameState.WORLD_TIME_SCALE_NORMAL
	var sync_percent: float = float(start.get("sync_rate", GameState.SYNC_RATE_MAX))
	var energy_percent: float = float(start.get("debug_energy", GameState.DEBUG_ENERGY_MAX))
	GameState.sync_rate = GameState.get_sync_rate_max() * sync_percent / GameState.SYNC_RATE_MAX
	GameState.debug_energy = GameState.get_debug_energy_max() * energy_percent / GameState.DEBUG_ENERGY_MAX
	GameState.clear_last_checkpoint(StringName(level_id))


func _respawn(after_death: bool) -> void:
	if _isak == null or not is_instance_valid(_isak):
		return
	var at: Vector2 = get_respawn_position()
	DebugMode.reset()
	Engine.time_scale = 1.0
	if after_death or fall_costs_life():
		GameState.sync_rate = GameState.get_sync_rate_max()
		if not after_death and _level != null and is_instance_valid(_level) and _level.fall_sync_damage > 0.0:
			# Kernel (2026-11-10): la caida cuesta la vida y ademas fall_sync_damage de Sync al reaparecer
			# (nunca mata: deja al menos 1).
			GameState.sync_rate = maxf(GameState.sync_rate - _level.fall_sync_damage, 1.0)
	else:
		GameState.apply_sync_damage(float(_data.get("fall_sync_penalty", 0.0)))
	_isak.respawn(at, float(_data.get("respawn_invulnerability_s", 1.0)))
	_start_arrival()
	if death_respawns_enemies() if after_death else fall_respawns_enemies():
		EnemyRespawn.restore(_level, _enemy_templates)
	for enemy: Node in get_tree().get_nodes_in_group(AlertBubble.GROUP):
		if _level.is_ancestor_of(enemy) and enemy.has_method(&"reset_patrol"):
			enemy.call(&"reset_patrol")
	respawned.emit(at, after_death)
	EventBus.player_respawned.emit(at, after_death)


## Isak llega por un vortice que espera al fundido de entrada (present_isak).
func _start_arrival() -> void:
	if _arrival != null and is_instance_valid(_arrival):
		_arrival.queue_free()
	_arrival = WarpVortex.arrive(_isak, _level, true)


## Entra al subnivel `level_id` desde el hub: funde y lo carga desde cero.
## Falso si no se esta en el hub, si hay un fundido en curso o si no existe.
func enter_level(level_id: String) -> bool:
	if _hub == null or _phase != Phase.PLAYING:
		return false
	if not _level_scene_exists(level_id):
		return false
	_fade_out_then(start_level.bind(level_id))
	return true


## Las vidas NO se reponen al volver al hub (2026-10-31): llegan las que quedan
## tras el nivel (completar o «Salir al hub») y el HUD del hub las muestra. Solo
## las reponen el game over (apply_rollback) y una partida nueva; tampoco
## guardar en Notas (2026-11-03), start_level ni la tecla R.
func _show_hub(level_id: String, attention_points: int, rollback_report: Dictionary = {}) -> void:
	_notices.stop()
	_clear_level()
	# En el hub el Debug gasta lo normal (debug_drain_scale es de cada nivel).
	DebugMode.set_level_drain_scale(1.0)
	DebugMode.set_level_world_scale(DebugMode.LEVEL_WORLD_SCALE_NONE)
	_hub = (load(String(_data.get("hub_scene", "res://scenes/hub/hub.tscn"))) as PackedScene).instantiate() as HubRoom
	_hub.hold_arrival = true
	_hub.rollback_report = rollback_report
	_hub.light_piece_on_arrival = _light_piece_next
	_hub.light_piece_world = _light_piece_world_next if _light_piece_next else 0
	_hub.arrived_from_level = level_id
	_light_piece_next = false
	_light_piece_world_next = 0
	_hub.level_handler = _on_hub_level_requested
	_holder.add_child(_hub)
	hub_shown.emit(level_id, attention_points)


func _record_completion(level_id: String) -> void:
	GameState.mark_level_completed(StringName(level_id))
	var path: String = String(_data.get("level_data_pattern", "res://data/levels/%s.json")) % level_id
	if not FileAccess.file_exists(path):
		return
	var level: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not level is Dictionary:
		return
	for unlock: Variant in level.get("unlocks", []):
		if unlock is Dictionary and String(unlock.get("type", "")) == "level":
			GameState.unlock_level(StringName(String(unlock.get("id", ""))))


## Game over (0 vidas; propuesta §5.2): el nivel sale del arbol (restaura sus
## habilidades), Eco aplica el rollback a la ultima copia y se carga el hub con
## el informe: Isak llega por el vortice, Eco lo cuenta y la papelera parpadea.
func _game_over_now() -> void:
	_game_over_pending = false
	var level_id: String = _level_id
	_notices.stop()
	_clear_level()
	var report: Dictionary = GameState.apply_rollback(GameState.ROLLBACK_GAME_OVER)
	# Isak llega al hub entero (el Isak del hub moriria con el Sync Rate a 0).
	DebugMode.reset()
	Engine.time_scale = 1.0
	GameState.sync_rate = GameState.get_sync_rate_max()
	GameState.refill_debug_energy()
	_game_overs += 1
	_show_hub(level_id, GameState.attention_points, report)
	game_over.emit(report)


## El jefe final escapo por el espejo (FinalEndingEscape): funde, reproduce el video
## de rollback si lo hay (RollbackCinematic, paso 6 de docs/propuesta-kernel.md) y
## hace el rollback de fin de vuelta.
func _on_final_boss_escaped(_lap: int) -> void:
	if _level == null or _hub != null:
		return
	_fade_out_then(_play_rollback_cinematic)


## Video de rollback (final_boss.cinematic.by_lap de data/hub.json) con la pantalla
## en negro y el arbol en pausa; al terminar, el rollback y el fundido al hub. Sin
## video, el rollback directo (como antes).
func _play_rollback_cinematic() -> void:
	var lap: int = GameState.lap
	if not RollbackCinematic.can_play(lap):
		_final_rollback_now()
		return
	_cinematic = RollbackCinematic.new()
	_cinematic.name = "RollbackCinematic"
	add_child(_cinematic)
	_cinematic_paused = not get_tree().paused
	if _cinematic_paused:
		get_tree().paused = true
	_cinematic.finished.connect(_on_rollback_cinematic_finished, CONNECT_ONE_SHOT)
	_cinematic.play(lap)


func _on_rollback_cinematic_finished() -> void:
	if _cinematic_paused:
		get_tree().paused = false
	_cinematic_paused = false
	if _cinematic != null and is_instance_valid(_cinematic):
		_cinematic.queue_free()
	_cinematic = null
	_set_alpha(1.0)
	_final_rollback_now()


## Video de rollback en curso (pruebas).
func get_rollback_cinematic() -> RollbackCinematic:
	return _cinematic


## Rollback de fin de vuelta (§7.7): GameState.apply_rollback(ROLLBACK_FINAL_BOSS)
## (lap + 1, mapas restaurados, Papelera llena, vidas conservadas, el mensaje sellado
## perdido) y llegada al hub por la pagina 1 con el informe (Eco lo cuenta; los
## trozos del espejo se desvanecen). El «ultimo nivel» (tecla R) deja de ser la arena.
func _final_rollback_now() -> void:
	_notices.stop()
	_clear_level()
	var report: Dictionary = GameState.apply_rollback(GameState.ROLLBACK_FINAL_BOSS)
	DebugMode.reset()
	Engine.time_scale = 1.0
	GameState.world_time_scale = GameState.WORLD_TIME_SCALE_NORMAL
	GameState.sync_rate = GameState.get_sync_rate_max()
	GameState.refill_debug_energy()
	_level_id = resume_level_id()
	_show_hub("", GameState.attention_points, report)
	final_rollback.emit(report)


## Sale al hub perdiendo el intento (como la tecla R, sin vidas ni rollback).
func _exit_to_hub_now() -> void:
	var level_id: String = _level_id
	_notices.stop()
	_clear_level()
	DebugMode.reset()
	Engine.time_scale = 1.0
	GameState.world_time_scale = GameState.WORLD_TIME_SCALE_NORMAL
	GameState.clear_last_checkpoint(StringName(level_id))
	_hub_exits += 1
	_show_hub(level_id, GameState.attention_points)
	hub_exited.emit(level_id)


func _restart_now() -> void:
	if start_level(_level_id):
		_restarts += 1
		level_restarted.emit(_level_id)


func _level_scene_exists(level_id: String) -> bool:
	return ResourceLoader.exists(String(_data.get("level_scene_pattern", "res://scenes/levels/%s.tscn")) % level_id)


func _dev_keys() -> Dictionary:
	return _data.get("dev_keys", {})


func _dev_action(key: String, fallback: String) -> StringName:
	return StringName(String(_dev_keys().get(key, fallback)))


func _build_wipe_prompt() -> void:
	if not wipe_enabled:
		return
	var cfg: Dictionary = _dev_keys()
	var scale: float = float(cfg.get("prompt_scale", 2))
	var color: Color = Color.html(String(cfg.get("prompt_color", "#ffffff")))
	_prompt_layer = CanvasLayer.new()
	_prompt_layer.name = "DevPrompt"
	_prompt_layer.layer = int(cfg.get("prompt_layer", int(_data.get("transition_layer", 50)) + 1))
	add_child(_prompt_layer)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.position.y = float(cfg.get("prompt_top_px", 24))
	box.scale = Vector2(scale, scale)
	_prompt_layer.add_child(box)
	_prompt_label = Label.new()
	_prompt_label.name = "WipePrompt"
	_prompt_label.text = String(cfg.get("wipe_prompt", "Mantén F9: borrar guardado"))
	var font_path: String = String(cfg.get("prompt_font", ""))
	if not font_path.is_empty() and ResourceLoader.exists(font_path):
		_prompt_label.add_theme_font_override(&"font", load(font_path) as Font)
	_prompt_label.add_theme_font_size_override(&"font_size", int(cfg.get("prompt_font_size", 12)))
	_prompt_label.add_theme_color_override(&"font_color", color)
	box.add_child(_prompt_label)
	_prompt_bar = ColorRect.new()
	_prompt_bar.name = "WipeBar"
	_prompt_bar.color = color
	_prompt_bar.custom_minimum_size = Vector2(0.0, 2.0)
	_prompt_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(_prompt_bar)
	# Centrado horizontal: el ancho escalado del texto.
	var width: float = _prompt_label.get_minimum_size().x
	box.position.x = -floorf(width * scale * 0.5)
	_prompt_layer.visible = false


func _update_wipe_prompt() -> void:
	if _prompt_layer == null:
		return
	var showing: bool = _wipe_held_s > 0.0
	_prompt_layer.visible = showing
	if showing:
		var ratio: float = clampf(_wipe_held_s / maxf(get_wipe_hold_required_s(), 0.001), 0.0, 1.0)
		_prompt_bar.custom_minimum_size.x = floorf(_prompt_label.get_minimum_size().x * ratio)


func _fade_out_then(action: Callable) -> void:
	_after_fade = action
	_set_phase(Phase.FADE_OUT)


func _rate(key: String, delta: float) -> float:
	var seconds: float = float(_data.get(key, 0.3))
	return 1.0 if seconds <= 0.0 else delta / seconds


func _set_phase(phase: Phase) -> void:
	if _phase == phase:
		return
	_phase = phase
	phase_changed.emit(phase)


func _set_alpha(alpha: float) -> void:
	_alpha = clampf(alpha, 0.0, 1.0)
	_fade.color.a = _alpha
	_fade.visible = _alpha > 0.0


func _clear_level() -> void:
	if _level != null and is_instance_valid(_level):
		_holder.remove_child(_level)
		_level.queue_free()
	_level = null
	_isak = null


func _clear_hub() -> void:
	if _hub != null and is_instance_valid(_hub):
		_holder.remove_child(_hub)
		_hub.queue_free()
	_hub = null


func _find_checkpoint(id: StringName) -> Checkpoint:
	if id == &"" or _level == null:
		return null
	for node: Node in get_tree().get_nodes_in_group(Checkpoint.GROUP):
		var checkpoint := node as Checkpoint
		if checkpoint != null and checkpoint.checkpoint_id == id and _level.is_ancestor_of(checkpoint):
			return checkpoint
	return null


func _build_transition() -> void:
	_holder = Node.new()
	_holder.name = "Holder"
	add_child(_holder)
	_transition = CanvasLayer.new()
	_transition.name = "Transition"
	_transition.layer = int(_data.get("transition_layer", 50))
	add_child(_transition)
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color.html(String(_data.get("fade_color", "#0b0e1a")))
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_transition.add_child(_fade)
	_set_alpha(0.0)


func _on_isak_died() -> void:
	_deaths += 1
	_game_over_pending = GameState.lose_life()
	_after_fade = Callable()
	_timer = get_death_wait_s()
	_set_phase(Phase.DYING)


func _on_level_completed(level_id: String) -> void:
	if _level == null or _hub != null or level_id != _level_id:
		return
	# Primera vez que se completa la carpeta de un mundo (el jefe): la pieza del
	# fondo del hub se enciende al llegar (HubRoom.light_piece_on_arrival).
	var world_entry: Dictionary = HubWorlds.world_of_level(StringName(level_id))
	var was_completed: bool = not world_entry.is_empty() \
			and HubWorlds.folder_state(world_entry) == HubWorlds.STATE_COMPLETED
	_record_completion(level_id)
	_light_piece_next = not world_entry.is_empty() and not was_completed \
			and HubWorlds.folder_state(world_entry) == HubWorlds.STATE_COMPLETED
	_light_piece_world_next = int(world_entry.get("world", 0)) if _light_piece_next else 0
	_fade_out_then(_show_hub.bind(level_id, GameState.attention_points))


func _on_hub_level_requested(level_id: StringName) -> void:
	enter_level(String(level_id))
