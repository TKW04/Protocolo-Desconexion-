## Isak: personaje jugable. CharacterBody2D con maquina de estados propia
## (scripts/player/states/). La fisica sale de data/isak_physics.json y las
## habilidades de data/isak_abilities.json. El input llega por PlayerInput,
## asi que las pruebas pueden inyectar una entrada falsa y llamar a step().
class_name Isak
extends CharacterBody2D

## Cambio de estado (nombres de PlayerState).
signal state_changed(previous: StringName, current: StringName)
## El pulso se ha disparado; `area` es PulseArea, activa mientras dura.
signal pulse_fired(area: Area2D)
## Isak lleva quieto mas del umbral y empieza la animacion de terminal.
signal idle_terminal_started
## Isak ha recibido un golpe.
signal hurt
## Golpe de la tentacion de las Ofertas (Mundo 5; take_temptation_hit): la reaccion de
## `hurt` solo visual y sonora (sfx_isak_hurt), sin retroceso ni invulnerabilidad.
signal temptation_hurt
## Isak ha muerto.
signal died
## Sale un disparo del laser (tras la anticipacion).
signal laser_fired(projectile: LaserProjectile)
## Intento de laser sin energia suficiente: no sale el disparo.
signal laser_denied
## Isak ya se ve tras empezar una llegada oculta (begin_warp(true)): las lineas
## de Eco que esperaban a que apareciera ya pueden salir.
signal warp_revealed
## Empieza una llegada (`hidden`: Isak aun no se ve) o una salida (WarpVortex;
## EcoCompanion entra y sale con el).
signal warp_began(hidden: bool)
## Empieza un dash (gesto Deslizar) hacia `direction` (-1/1).
signal dash_started(direction: float)
## Termina el dash (recorrido completo, contra una pared o cortado).
signal dash_ended
## Intento de dash que no sale con chispa gris: `reason` DASH_DENIED_ENERGY o
## DASH_DENIED_DEBUG (los demas casos se ignoran sin aviso).
signal dash_denied(reason: StringName)
## Empieza un golpe al suelo (gesto Mantener presionado; `from_ground`: desde el
## suelo con la carga, si no, en el aire).
signal ground_pound_started(from_ground: bool)
## El golpe al suelo aterriza: nace la onda en `rect` (px globales).
signal ground_pound_landed(rect: Rect2)
## Isak toca el borde que dana del scroll forzado (Mundo 2): `damaged` = le
## quito Sync Rate (un segundo contacto dentro de la invulnerabilidad no cuenta).
signal scroll_edge_hit(damaged: bool)
## Comprimir (gesto `gesture_pinch`, antes «Pellizcar»; 2026-10-26): Isak se comprime (`compressed` true) o recupera el
## tamano (false). Tambien EventBus.compress_changed (sonidos).
signal compress_changed(compressed: bool)
## Agitar (2026-10-28): nace la onda (`center` global, el celular; `radius` px).
## Tambien EventBus.shockwave_fired (proyectiles de texto, sonidos).
signal shockwave_fired(center: Vector2, radius: float)
## Agitar pedido sin energia (SHOCKWAVE_DENIED_ENERGY): chispa gris, no sale.
signal shockwave_denied(reason: StringName)
## Empieza una congelacion (estado Frozen, 2026-10-28; docs/propuesta-mundo-4.md
## §3.3): `seconds` de tiempo del mundo y quien congela (FREEZE_SOURCE_*).
signal frozen_started(seconds: float, source: StringName)
## Termina la congelacion: `cut` = la corto algo (morir, un vortice, la pose de
## espaldas, reaparecer) y no hay golpe al liberarse; false = se acabo la cuenta
## (desde el 2026-10-28 nada la rompe antes: Agitar se retiro). Quien escucha debe
## ignorar `cut` (p. ej. al morir congelado; lo resuelve la reaparicion).
signal frozen_ended(cut: bool)
## Se libero sola (la cuenta llego a 0) y recibio el golpe al liberarse (2026-10-28,
## prueba del usuario: «que cuando te libere te haga dano como si fuera un ataque de
## enemigo»): `damaged` = el golpe entro (false si era invulnerable).
signal frozen_released(damaged: bool)
## Empieza un combo de la Combinacion (2026-10-29; `kind` = COMBO_*).
signal combo_started(kind: StringName)
## Aterriza una Embestida o un Sismo: nace su onda en `rect` (px globales).
signal combo_landed(kind: StringName, rect: Rect2)
## Combo pedido sin energia o con el Debug (COMBO_DENIED_ENERGY / _DEBUG):
## chispa gris, no sale.
signal combo_denied(reason: StringName)

## Nombres de animacion de scenes/player/isak_frames.tres (los fija
## tools/build_isak_frames.gd, con sus fps).
const ANIM_IDLE: StringName = &"idle"
const ANIM_TERMINAL_INTRO: StringName = &"terminal_intro"
const ANIM_TERMINAL_LOOP: StringName = &"terminal_loop"
const ANIM_TERMINAL_OUTRO: StringName = &"terminal_outro"
const ANIM_WALK: StringName = &"walk"
const ANIM_RUN: StringName = &"run"
const ANIM_JUMP_RISE: StringName = &"jump_rise"
const ANIM_JUMP_APEX: StringName = &"jump_apex"
const ANIM_JUMP_FALL: StringName = &"jump_fall"
const ANIM_JUMP_LAND: StringName = &"jump_land"
const ANIM_PULSE: StringName = &"pulse"
const ANIM_HURT: StringName = &"hurt"
const ANIM_DEATH: StringName = &"death"
## Pose del laser: cuadros del pulso en que sube el celular (6, 5 y 0, ver
## DERIVED en tools/build_isak_frames.gd). Isak elige el cuadro.
const ANIM_LASER: StringName = &"laser"
## Pose estatica de espaldas (un cuadro, isak_back_idle_00.png): Isak mira al
## fondo (p. ej. al monitor de la terminal de salida). La ponen face_back() y
## face_side().
const ANIM_BACK_IDLE: StringName = &"back_idle"
## Pose del gesto Deslizar (dash; hoja de AutoSprite, tools/build_isak_frames.gd).
const ANIM_DASH: StringName = &"dash"
const ANIM_GROUND_POUND_AIR: StringName = &"ground_pound_air"
const ANIM_GROUND_POUND_LAND: StringName = &"ground_pound_land"
## Pose de Agitar con AutoSprite (2026-10-28): sacudida (por el progreso de la
## anticipacion) y brazo extendido (la exposicion).
const ANIM_SHOCKWAVE_SHAKE: StringName = &"shockwave_shake"
const ANIM_SHOCKWAVE_HOLD: StringName = &"shockwave_hold"
## Pose de Comprimir (AutoSprite, 2026-10-27): comprimido quieto / andando.
const ANIM_COMPRESS_IDLE: StringName = &"compress_idle"
const ANIM_COMPRESS_WALK: StringName = &"compress_walk"
## Poses de la Combinacion (AutoSprite, 2026-10-30; Isak.update_combo_pose).
const ANIM_COMBO_RAM: StringName = &"combo_ram"
const ANIM_COMBO_EDGE: StringName = &"combo_edge"
const ANIM_COMBO_QUAKE_AIR: StringName = &"combo_quake_air"
const ANIM_COMBO_QUAKE_LAND: StringName = &"combo_quake_land"
const COMBO_ART_ANIMS: Array[StringName] = [ANIM_COMBO_RAM, ANIM_COMBO_EDGE, ANIM_COMBO_QUAKE_AIR,
	ANIM_COMBO_QUAKE_LAND]
## Animaciones del estado que la pose comprimida sustituye (el resto, p. ej. la
## muerte, se ve con los cuadros normales).
const COMPRESS_ART_MAP: Dictionary = {
	&"idle": &"compress_idle", &"jump_land": &"compress_idle", &"hurt": &"compress_idle",
	&"jump_rise": &"compress_idle", &"jump_apex": &"compress_idle", &"jump_fall": &"compress_idle",
	&"walk": &"compress_walk", &"run": &"compress_walk",
}
## Estados en los que la pose del laser se corta (tienen animacion propia).
const LASER_POSE_BREAKING_STATES: Array[StringName] = [PlayerState.PULSE, PlayerState.HURT, PlayerState.DEAD,
	PlayerState.FROZEN]
## Margen al pasar del tiempo de anticipacion al cuadro de la pose.
const LASER_POSE_EPS: float = 0.0001
## Cuadro de la animacion de pulso en el que nace la onda (celular al frente).
const PULSE_WAVE_FRAME: int = 0
## Velocidad vertical (px/s, valor absoluto) por debajo de la cual se muestra el
## apogeo del salto; por encima, subida o caida. Solo visual.
const AIR_APEX_SPEED: float = 240.0
## Parpadeo durante la invulnerabilidad: periodo (s) y opacidad del medio ciclo apagado.
const BLINK_PERIOD_S: float = 0.12
const BLINK_ALPHA: float = 0.35

## Evita bucles si dos estados se devolvieran el control en el mismo paso.
const MAX_TRANSITIONS_PER_STEP: int = 4

const PULSE_EFFECT_SCENE: PackedScene = preload("res://scenes/player/pulse_effect.tscn")
const LASER_PROJECTILE_SCENE: PackedScene = preload("res://scenes/player/laser_projectile.tscn")
## Tolerancia al comparar la energia con el coste del laser.
const LASER_ENERGY_EPS: float = 0.0001
## Dash (2026-10-19): motivos por los que no sale. Solo los dos primeros dan
## chispa gris y dash_denied; el resto se ignora sin aviso (como el pulso en el aire).
const DASH_DENIED_ENERGY: StringName = &"energy"
const DASH_DENIED_DEBUG: StringName = &"debug"
const DASH_DENIED_LOCKED: StringName = &"locked"
const DASH_DENIED_BUSY: StringName = &"busy"
const DASH_DENIED_COOLDOWN: StringName = &"cooldown"
const DASH_DENIED_AIR: StringName = &"air"
## Golpe al suelo (2026-10-22): motivos por los que no sale (todos sin aviso).
const POUND_DENIED_LOCKED: StringName = &"locked"
const POUND_DENIED_BUSY: StringName = &"busy"
const POUND_DENIED_COOLDOWN: StringName = &"cooldown"
const POUND_DENIED_LATCHED: StringName = &"latched"
const POUND_DENIED_ENERGY: StringName = &"energy"
## Comprimir (2026-10-26): motivos por los que no se comprime (todos sin aviso).
const COMPRESS_DENIED_LOCKED: StringName = &"locked"
const COMPRESS_DENIED_BUSY: StringName = &"busy"
const COMPRESS_DENIED_ENERGY: StringName = &"energy"
## Motivos por los que Agitar no sale (shockwave_denial()).
const SHOCKWAVE_DENIED_LOCKED: StringName = &"locked"
const SHOCKWAVE_DENIED_BUSY: StringName = &"busy"
const SHOCKWAVE_DENIED_COOLDOWN: StringName = &"cooldown"
const SHOCKWAVE_DENIED_AIR: StringName = &"air"
const SHOCKWAVE_DENIED_ENERGY: StringName = &"energy"
## Quien congela (Isak.freeze): zona «Visto» (la unica a la que afecta la
## inmunidad de frozen.seen_immunity_s), ola de «Visto» y mensaje de El Visto.
const FREEZE_SOURCE_ZONE: StringName = &"seen_zone"
const FREEZE_SOURCE_WAVE: StringName = &"seen_wave"
const FREEZE_SOURCE_BOSS: StringName = &"seen_boss"
## Combinacion (2026-10-29, docs/propuesta-mundo-5.md §3.2): tipos de combo (los
## nombres de sus estados) y motivos por los que no sale. Solo DEBUG y ENERGY dan
## chispa gris y combo_denied; el resto, el gesto se niega como sin la Combinacion.
const COMBO_RAM: StringName = PlayerState.COMBO_RAM
const COMBO_EDGE: StringName = PlayerState.COMBO_EDGE
const COMBO_QUAKE: StringName = PlayerState.COMBO_QUAKE
const COMBO_STATES: Array[StringName] = [PlayerState.COMBO_RAM, PlayerState.COMBO_EDGE, PlayerState.COMBO_QUAKE]
const COMBO_DENIED_LOCKED: StringName = &"locked"
const COMBO_DENIED_BUSY: StringName = &"busy"
const COMBO_DENIED_GROUND: StringName = &"ground"
const COMBO_DENIED_AIR: StringName = &"air"
const COMBO_DENIED_DEBUG: StringName = &"debug"
const COMBO_DENIED_ENERGY: StringName = &"energy"
## Estados en los que tira la tentacion de las Ofertas (Mundo 5, §3.3): los que
## mueven a Isak con apply_horizontal por su cuenta. El dash, los combos, el golpe al
## suelo, el dano, la muerte y el congelado la ignoran.
const TEMPTATION_STATES: Array[StringName] = [PlayerState.IDLE, PlayerState.RUN, PlayerState.JUMP,
	PlayerState.FALL, PlayerState.PULSE]
## Estados en los que el golpe de la tentacion pone la pose hurt encima de la suya
## (take_temptation_hit; sin cambiar de estado). El pulso conserva su pose.
const TEMPTATION_HURT_POSE_STATES: Array[StringName] = [PlayerState.IDLE, PlayerState.RUN,
	PlayerState.JUMP, PlayerState.FALL]
const CAMERA_SIMPLE: StringName = &"simple"
const CAMERA_TOWER: StringName = &"tower"
## Scroll forzado del Mundo 2 (2026-10-22; ScrollCamera, data/camera_scroll.json).
const CAMERA_AUTOSCROLL: StringName = &"autoscroll"
## Camara por secciones del Mundo 6 (2026-11-03; SectionCamera,
## data/camera_sections.json): torre con scroll forzado en una banda.
const CAMERA_SECTIONS: StringName = &"sections"

@export_file("*.json") var physics_path: String = PlayerPhysics.DEFAULT_PATH
@export_file("*.json") var abilities_path: String = PlayerAbilities.DEFAULT_PATH
## Segundos quieto antes de la animacion de terminal (propuesta, ajustar jugando).
@export var terminal_idle_threshold_s: float = 4.0
## Tamano de la capsula de colision (ancho, alto) en px a 1280x720. Los pies
## estan en el origen.
@export var hitbox_size: Vector2 = Vector2(32.0, 80.0)
## Posicion del celular en el cuadro de pulso, mirando a la derecha (px desde
## los pies). La onda visual y PulseArea nacen aqui (ver get_pulse_origin()).
## Medido en isak_pulse_00.png (brazo extendido): celular en (36, -56).
@export var pulse_effect_origin: Vector2 = Vector2(36.0, -56.0)
## Celular en cada cuadro de la pose del laser (ANIM_LASER), mirando a la
## derecha, en px desde los pies. Medido en isak_pulse_06/05/00.png (frente
## del celular). El ultimo es pulse_effect_origin: el disparo sale con el brazo
## extendido, en el mismo punto que la onda del pulso. El destello de la
## anticipacion y el proyectil nacen aqui (ver get_laser_origin()).
@export var laser_pose_phone_offsets: Array[Vector2] = [Vector2(22.0, -61.0), Vector2(25.0, -60.0), Vector2(36.0, -56.0)]
## Segundos que Isak mantiene el brazo extendido tras disparar (menor que
## laser_cooldown_s). Con abilities.laser_locks_movement, Isak no se mueve en
## horizontal mientras dura la pose (ver is_laser_locking_movement()).
@export var laser_pose_hold_s: float = 0.25
## Limites de la camara en px. Sin area = sin limites.
@export var camera_limits: Rect2i = Rect2i()
## Modo de camara del nivel (camera.vertical del JSON, 2026-10-16): &"simple" =
## la Camera2D hija con su suavizado (1-1); &"tower" = camara de torre
## (TowerCamera, data/camera_tower.json): la Camera2D pasa a top_level y Isak la
## coloca en cada step().
@export var camera_mode: StringName = CAMERA_SIMPLE
## Camara de torre: bandas de los pisos en px (x = borde de arriba, y = de abajo),
## de los tramos con y_from/y_to del nivel (las pone tools/build_level.py).
@export var camera_bands: PackedVector2Array = PackedVector2Array()
## Scroll forzado (camera_mode autoscroll): la seccion scroll del nivel tal cual
## (filas y tiles/s; la pone tools/build_level.py).
@export var scroll_config: Dictionary = {}
## Isak esta en un nivel (no en el hub): solo aqui funcionan la regeneracion
## pasiva de Sync 5 y Energia 5 (PassiveRegen) y el Ocultarte (Pulso 4). HubRoom
## lo apaga (el hub ya llena las barras y tiene cargador). Tanda M2.
@export var level_mode: bool = true
## Gestos en el hub (2026-10-27, paso 3 de docs/propuesta-hub-mundos-4-6.md
## §2.3): con level_mode falso, el dash, el golpe al suelo y Comprimir
## obtenidos funcionan igual si esta bandera es verdadera. La pone
## HubUpdatePuzzle mientras el acertijo del hub esta activo (y no inerte); la
## regeneracion pasiva y el Ocultarte siguen solo en los niveles.
@export var hub_gestures: bool = false

var physics: PlayerPhysics
var abilities: PlayerAbilities
## Fuente de intenciones. Si es null al entrar en el arbol se usa el Input Map.
var input: PlayerInput
## 1.0 = mira a la derecha, -1.0 = izquierda.
var facing: float = 1.0

var _states: Dictionary[StringName, PlayerState] = {}
var _state: PlayerState
var _state_name: StringName = PlayerState.NONE
var _jump_buffer_left: float = 0.0
var _coyote_left: float = 0.0
var _invulnerable_left: float = 0.0
## Duracion del proximo estado Hurt si es >= 0 (take_stun; la consume HurtState).
var _hurt_duration_override: float = -1.0
## Golpe de la tentacion (take_temptation_hit): pose hurt y parpadeo que quedan (s).
var _temptation_hurt_pose_left: float = 0.0
var _temptation_hurt_blink_left: float = 0.0
var _idle_time: float = 0.0
var _terminal_playing: bool = false
var _knockback_direction: float = 0.0
## El ultimo cambio de estado fue un aterrizaje (Fall -> Idle).
var _landed: bool = false
var _ready_ok: bool = false
var _pulse_effect: PulseEffect
## Laser: enfriamiento restante y anticipacion pendiente (< 0 = sin disparo en
## camino). Tiempo real, como el resto de Isak.
var _laser_cooldown_left: float = 0.0
var _laser_windup_left: float = -1.0
var _laser_muzzle: LaserMuzzle
## Pose del laser: tiempo restante con el brazo extendido tras el disparo
## (< 0 = sin pose) y cuadro mostrado de ANIM_LASER (-1 = sin pose).
var _laser_pose_hold_left: float = -1.0
var _laser_pose_frame: int = -1
## Llegada o salida en curso (begin_warp/end_warp): control bloqueado (entrada
## neutra) y sin recibir golpes. _warp_hidden: aun no se ha mostrado.
var _warping: bool = false
var _warp_hidden: bool = false
## Entrada quieta que ven los estados mientras dura la llegada o la salida.
var _warp_input := PlayerInput.new()
## De espaldas (face_back/face_side): pose ANIM_BACK_IDLE, control bloqueado
## (entrada quieta, como en el vortice) y sin recibir golpes.
var _facing_back: bool = false
## Camara de torre (camera_mode tower); null en el resto.
var _tower_camera: TowerCamera
## Camara de scroll forzado (camera_mode autoscroll) y su aviso; null en el resto.
var _scroll_camera: ScrollCamera
var _scroll_overlay: ScrollEdgeOverlay
## Camara por secciones (camera_mode sections); null en el resto. Su aviso del
## borde es _scroll_overlay (solo visible con el scroll en marcha).
var _section_camera: SectionCamera
## Regeneracion pasiva de las mejoras Sync 5 y Energia 5 (tanda M2).
var _regen: PassiveRegen
## Ocultarte (Pulso 4 de las mejoras de Calc, tanda M2; accion hide).
var _hide: HideMode
## Dash (gesto Deslizar, 2026-10-19; DashState, seccion dash de
## data/isak_abilities.json). Tiempo real. _dash_requested: pulsacion valida en
## este paso (la consumen los estados). Enfriamiento desde el final, invulnerable
## desde el inicio, dashes aereos que quedan en esta estancia en el aire.
var _dash_requested: bool = false
var _dash_cooldown_left: float = 0.0
var _dash_invulnerable_left: float = 0.0
var _air_dashes_left: int = 0
var _dash_started_on_floor: bool = false
var _dash_flash_time: float = 0.0
var _dash_effect: DashEffect
## Golpe al suelo (gesto Mantener presionado, 2026-10-22; GroundPoundState,
## seccion ground_pound de data/isak_abilities.json). Tiempo real. Segundos
## mantenidos en el aire y en el suelo, peticion valida en este paso, hay que
## soltar antes de otro (latch), enfriamiento desde el final.
var _pound_air_hold: float = 0.0
var _pound_ground_hold: float = 0.0
var _pound_requested: bool = false
var _pound_latched: bool = false
var _pound_cooldown_left: float = 0.0
var _pound_effect: GroundPoundEffect
## Comprimir (gesto `gesture_pinch`, antes «Pellizcar», 2026-10-26; seccion compress de
## data/isak_abilities.json, docs/propuesta-mundo-3.md §3.3.1). Tiempo real.
## Comprimido (caja compress_width_px x compress_height_px), vuelta al tamano
## pedida que espera a que haya sitio, aplastado visible del sprite (0-1) y si la
## pose provisional esta aplicada al sprite.
var _compressed: bool = false
var _uncompress_pending: bool = false
var _compress_amount: float = 0.0
var _compress_pose_applied: bool = false
var _compress_effect: CompressEffect
var _normal_shape: CapsuleShape2D
var _compressed_shape: CapsuleShape2D
## Agitar (gesto Agitar, 2026-10-28; seccion shockwave de
## data/isak_abilities.json): pulsacion valida en este paso, enfriamiento (desde
## el final de la pose) y efecto provisional.
var _shockwave_requested: bool = false
var _shockwave_cooldown_left: float = 0.0
var _shockwave_effect: ShockwaveEffect
## La siguiente entrada en Shockwave viene del congelado: onda al instante.
var _shockwave_instant: bool = false

## Combinacion (2026-10-29; seccion combo de data/isak_abilities.json). Tiempo
## real. Combo pedido en este paso (COMBO_* o &""), segundos mantenido abajo en el
## aire, hay que soltar abajo antes de otro combo de abajo (latch) e invulnerable
## mientras dura la Embestida antes de aterrizar o el Filo.
var _combo_requested: StringName = &""
var _combo_hold: float = 0.0
var _combo_latched: bool = false
var _combo_invulnerable: bool = false
## Margen de entrada (2026-10-30, combo.input_buffer_s; arreglo tras la prueba del
## usuario con teclado y mando: la Embestida pedia abajo en los primeros 0,12 s del
## dash y el Filo no salia pulsando Deslizar a la vez que saltar). Tiempo que queda
## tras acabar un dash aereo para que abajo aun arme la Embestida, abajo armado
## para la Embestida (pulsado durante el dash aereo o en ese margen) y tiempo que
## queda de un Deslizar comprimido pulsado en el suelo (vale al despegar: Filo).
var _ram_grace_left: float = 0.0
var _ram_armed: bool = false
var _edge_buffer_left: float = 0.0

## Congelado (estado Frozen, 2026-10-28; docs/propuesta-mundo-4.md §3.3).
var _frozen_left: float = 0.0
var _frozen_total: float = 0.0
var _frozen_source: StringName = &""
var _frozen_velocity := Vector2.ZERO
## Hacia donde empuja el golpe al liberarse (-1/1; 0 = hacia atras), lo da quien congela.
var _frozen_release_dir: float = 0.0
## Golpe al liberarse pendiente: se aplica tras las transiciones del paso (fuera de
## FrozenState.exit, para no cambiar de estado dentro de otro cambio).
var _release_hit_pending: bool = false
## Inmunidad frente a otra zona «Visto» tras descongelarse (tiempo del mundo).
var _seen_immunity_left: float = 0.0
var _frozen_effect: FrozenEffect
## Posicion y escala del sprite sin la pose del golpe (aplastado provisional).
## Tentacion de las Ofertas (TemptationField, Mundo 5): la suma de este paso.
var _temptation: TemptationField
var _sprite_base_position := Vector2.ZERO
var _sprite_base_scale := Vector2.ONE

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _hitbox: CollisionShape2D = $Hitbox
@onready var _pulse_area: Area2D = $PulseArea
@onready var _pulse_shape: CollisionShape2D = $PulseArea/CollisionShape2D
@onready var _camera: Camera2D = $Camera2D


func _ready() -> void:
	physics = PlayerPhysics.load_from_file(physics_path)
	abilities = PlayerAbilities.load_from_file(abilities_path)
	if physics == null or abilities == null:
		push_error("Isak: no se pudieron cargar los datos; Isak queda desactivado.")
		set_physics_process(false)
		return
	# Mejoras permanentes compradas (p. ej. "Pulso amplio"): cambian el valor
	# efectivo; data/isak_abilities.json no se toca.
	GameState.apply_upgrades(abilities, "isak_abilities")
	if input == null:
		input = ActionPlayerInput.new()
	_setup_shapes()
	_setup_camera()
	_laser_muzzle = LaserMuzzle.new()
	_laser_muzzle.name = "LaserMuzzle"
	_laser_muzzle.configure(abilities.laser_visual)
	add_child(_laser_muzzle)
	_states = {
		PlayerState.IDLE: IdleState.new(self),
		PlayerState.RUN: RunState.new(self),
		PlayerState.JUMP: JumpState.new(self),
		PlayerState.FALL: FallState.new(self),
		PlayerState.PULSE: PulseState.new(self),
		PlayerState.HURT: HurtState.new(self),
		PlayerState.DEAD: DeadState.new(self),
		PlayerState.DASH: DashState.new(self),
		PlayerState.GROUND_POUND: GroundPoundState.new(self),
		PlayerState.SHOCKWAVE: ShockwaveState.new(self),
		PlayerState.FROZEN: FrozenState.new(self),
		PlayerState.COMBO_RAM: ComboRamState.new(self),
		PlayerState.COMBO_EDGE: ComboEdgeState.new(self),
		PlayerState.COMBO_QUAKE: ComboQuakeState.new(self),
	}
	_sprite_base_position = _sprite.position
	_sprite_base_scale = _sprite.scale
	_pound_effect = GroundPoundEffect.new()
	_pound_effect.name = "GroundPoundEffect"
	_pound_effect.configure(abilities.pound_visual)
	add_child(_pound_effect)
	_compress_effect = CompressEffect.new()
	_compress_effect.name = "CompressEffect"
	_compress_effect.configure(abilities.compress_visual)
	add_child(_compress_effect)
	_shockwave_effect = ShockwaveEffect.new()
	_shockwave_effect.name = "ShockwaveEffect"
	_shockwave_effect.configure(abilities.shockwave_visual)
	add_child(_shockwave_effect)
	_frozen_effect = FrozenEffect.new()
	_frozen_effect.name = "FrozenEffect"
	_frozen_effect.configure(abilities.frozen_visual)
	add_child(_frozen_effect)
	_air_dashes_left = abilities.dash_air_dashes
	_dash_effect = DashEffect.new()
	_dash_effect.name = "DashEffect"
	_dash_effect.configure(abilities.dash_visual)
	add_child(_dash_effect)
	# La estela va detras del sprite.
	move_child(_dash_effect, 0)
	EventBus.sync_rate_changed.connect(_on_sync_rate_changed)
	_sprite.animation_finished.connect(_on_animation_finished)
	_regen = PassiveRegen.new()
	_temptation = TemptationField.load_default()
	_hide = HideMode.new()
	_ready_ok = true
	change_state(PlayerState.IDLE)


func _physics_process(delta: float) -> void:
	step(delta)


## Un paso de simulacion completo. Publico para poder avanzar con delta fijo en pruebas.
func step(delta: float) -> void:
	if not _ready_ok:
		return
	input.poll()
	# Durante la llegada o la salida los estados ven una entrada quieta; la del
	# jugador (o la falsa de las pruebas) se sigue leyendo y se repone al final.
	var source: PlayerInput = input
	if _warping or _facing_back:
		input = _warp_input
	_update_timers(delta)
	# Antes que el dash: comprimirse en este paso deja el dash ocupado.
	_update_compress_request()
	_update_dash_request()
	_update_pound_request(delta)
	_update_shockwave_request()
	_update_combo_request(delta)
	for i: int in MAX_TRANSITIONS_PER_STEP:
		var next: StringName = _state.get_transition()
		if next == PlayerState.NONE:
			break
		change_state(next)
	if _release_hit_pending:
		_apply_release_hit()
	_state.physics_update(delta)
	move_and_slide()
	_update_coyote(delta)
	_update_dash(delta)
	_update_pound_effect(delta)
	_update_compress(delta)
	_update_shockwave(delta)
	_update_freeze(delta)
	_update_laser(delta)
	_update_hide(delta)
	if _temptation != null and not is_tempted():
		_temptation.clear()
	_update_regen(delta)
	_update_blink()
	_dash_requested = false
	_pound_requested = false
	_shockwave_requested = false
	_combo_requested = &""
	if _tower_camera != null:
		_camera.global_position = _tower_camera.update(global_position, is_on_floor(), delta)
	if _scroll_camera != null:
		_update_scroll(delta)
	if _section_camera != null:
		_update_sections(delta)
	if input == _warp_input:
		input = source


func change_state(state_name: StringName) -> void:
	if not _states.has(state_name):
		push_error("Isak: estado desconocido '%s'." % state_name)
		return
	var previous: StringName = _state_name
	if state_name in LASER_POSE_BREAKING_STATES:
		_end_laser_pose(false)
	# Atacar con el pulso o morir apaga el Ocultarte (al empezar la pose).
	if _hide != null and state_name == PlayerState.PULSE:
		_hide.end(HideMode.REASON_PULSE)
	elif _hide != null and state_name == PlayerState.DEAD:
		_hide.end(HideMode.REASON_DEAD)
	elif _hide != null and state_name == PlayerState.DASH:
		# El dash apaga el Ocultarte (como el pulso y el laser).
		_hide.end(HideMode.REASON_DASH)
	elif _hide != null and state_name == PlayerState.GROUND_POUND:
		# El golpe al suelo apaga el Ocultarte (como el pulso y el laser).
		_hide.end(HideMode.REASON_POUND)
	elif _hide != null and state_name == PlayerState.SHOCKWAVE:
		# Agitar apaga el Ocultarte (es lo contrario de esconderse).
		_hide.end(HideMode.REASON_SHOCKWAVE)
	elif _hide != null and state_name in COMBO_STATES:
		_hide.end(HideMode.REASON_COMBO)
	if state_name == PlayerState.DASH:
		_dash_requested = false
	if _state != null:
		_state.exit()
	_state = _states[state_name]
	_state_name = state_name
	_landed = previous == PlayerState.FALL and state_name == PlayerState.IDLE
	_state.enter()
	state_changed.emit(previous, state_name)


func get_state_name() -> StringName:
	return _state_name


# --- Consultas que usan los estados ---

func has_move_input() -> bool:
	return not is_zero_approx(input.move_axis)


func wants_jump() -> bool:
	return _jump_buffer_left > 0.0


## Durante la pose del laser (si bloquea el movimiento) no se salta, igual que
## durante el pulso (2026-10-15; antes se podia saltar durante la pose).
func can_jump() -> bool:
	return (is_on_floor() or _coyote_left > 0.0) and not is_laser_locking_movement()


func can_pulse() -> bool:
	return is_on_floor() and GameState.is_ability_unlocked(GameState.ABILITY_PULSE) and not _compressed \
			and not is_frozen()


## El laser se puede usar: desbloqueado (GameState.ABILITY_LASER), vivo y sin
## estar recibiendo un golpe. Para empezar un disparo ademas hay que estar en el
## suelo (can_start_laser()).
func can_laser() -> bool:
	return _ready_ok and GameState.is_ability_unlocked(GameState.ABILITY_LASER) \
			and not is_dead() and _state_name != PlayerState.HURT and _state_name != PlayerState.FROZEN


## Se puede empezar un disparo: como el pulso, solo en el suelo (2026-10-15;
## antes tambien en el aire). En el aire la accion se ignora sin aviso, igual
## que el pulso (ni chispa ni enfriamiento).
func can_start_laser() -> bool:
	return is_on_floor() and can_laser() and _state_name != PlayerState.DASH \
			and _state_name != PlayerState.GROUND_POUND and _state_name != PlayerState.SHOCKWAVE and not _compressed \
			and not is_comboing()


func get_laser_cooldown_left() -> float:
	return _laser_cooldown_left


## Verdadero mientras la anticipacion del laser esta en curso.
func is_laser_charging() -> bool:
	return _laser_windup_left >= 0.0


func get_laser_muzzle() -> LaserMuzzle:
	return _laser_muzzle


## Verdadero mientras Isak muestra la pose del laser (sube el celular o lo
## mantiene extendido tras el disparo).
func is_laser_posing() -> bool:
	return _laser_pose_frame >= 0


## Verdadero mientras la pose del laser bloquea el movimiento horizontal
## (abilities.laser_locks_movement; misma regla que el pulso).
func is_laser_locking_movement() -> bool:
	return abilities != null and abilities.laser_locks_movement and is_laser_posing()


## Celular de la pose del laser (cuadro actual) relativo a los pies, segun
## hacia donde mira Isak. Sin pose: el del brazo extendido (ultimo cuadro).
func get_laser_origin() -> Vector2:
	var offsets: Array[Vector2] = laser_pose_phone_offsets
	if offsets.is_empty():
		return get_pulse_origin()
	var index: int = clampi(_laser_pose_frame, 0, offsets.size() - 1) if is_laser_posing() else offsets.size() - 1
	return Vector2(offsets[index].x * facing, offsets[index].y)


func is_dead() -> bool:
	return _state_name == PlayerState.DEAD


## Invulnerable tras un golpe, durante el dash (dash_invulnerable_s desde su
## inicio), durante el Filo y durante la Embestida hasta aterrizar.
func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0 or _dash_invulnerable_left > 0.0 or _combo_invulnerable


## Verdadero si se acaba de entrar en Idle aterrizando (lo usa IdleState).
func just_landed() -> bool:
	return _landed


# --- Fisica comun ---

## Acelera hacia axis * velocidad (caminar o correr). Con axis 0 aplica friccion.
## En el aire usa air_acceleration en ambos casos. Durante la pose del laser
## (si bloquea el movimiento) la direccion se ignora, como en el pulso.
func apply_horizontal(axis: float, delta: float) -> void:
	if is_laser_locking_movement():
		axis = 0.0
	if not is_zero_approx(axis):
		facing = signf(axis)
		_sprite.flip_h = facing < 0.0
	var speed: float = physics.run_speed if is_running() else physics.walk_speed
	if _compressed:
		speed = abilities.compress_walk_speed_px_s
	var rate: float = physics.air_acceleration
	if is_on_floor():
		rate = physics.ground_friction if is_zero_approx(axis) else physics.ground_acceleration
	var goal: float = axis * speed
	# Tentacion (Mundo 5, §3.3): deriva hacia las Ofertas y andar mas pesado al alejarse.
	if _temptation != null:
		if is_tempted():
			_temptation.sample(get_tree(), LevelLookup.isak_body_rect(self).get_center())
			goal = _temptation.target_speed(axis, speed)
		else:
			_temptation.clear()
	velocity.x = move_toward(velocity.x, goal, rate * delta)


## Tira de Isak la tentacion de las Ofertas ahora: en un nivel, en Idle, Run, Jump,
## Fall o Pulse (TEMPTATION_STATES), sin estar de espaldas ni en un vortice.
func is_tempted() -> bool:
	return level_mode and not _facing_back and not _warping and _state_name in TEMPTATION_STATES


## Tentacion de este paso (peso, deriva y multiplicador; TemptationField).
func get_temptation() -> TemptationField:
	return _temptation


## Gravedad normal al subir y multiplicada al caer.
func apply_gravity(delta: float) -> void:
	var g: float = physics.gravity
	if velocity.y >= 0.0:
		g *= physics.fall_gravity_multiplier
	velocity.y += g * delta


func start_jump() -> void:
	velocity.y = get_compressed_jump_velocity() if _compressed else physics.jump_velocity
	_jump_buffer_left = 0.0
	_coyote_left = 0.0


func apply_knockback() -> void:
	velocity = Vector2(_knockback_direction * abilities.hurt_knockback_x, abilities.hurt_knockback_y)


# --- Dano y muerte ---

## Recibe un golpe. `direction` es hacia donde sale despedido (-1/1); 0 = hacia atras.
## Devuelve false si se ignora (muerto o invulnerable).
func take_hit(direction: float = 0.0) -> bool:
	if is_dead() or is_invulnerable() or _warping or _facing_back or not _ready_ok:
		return false
	_knockback_direction = signf(direction) if not is_zero_approx(direction) else -facing
	_invulnerable_left = abilities.hurt_invulnerability_s
	# Recibir dano revela (el golpe y la invulnerabilidad se aplican igual).
	if _hide != null:
		_hide.end(HideMode.REASON_HURT)
	# Congelado (2026-10-28, paso 2 del Mundo 4): el golpe cuenta (invulnerabilidad,
	# aviso; el Sync lo resta quien golpea) pero no descongela ni empuja.
	if not is_frozen():
		change_state(PlayerState.HURT)
	if _regen != null:
		_regen.note_combat()
	hurt.emit()
	return true


## Aturdido `seconds` sin dano (2026-10-26, paso 6 de docs/propuesta-mundo-3.md
## §3.6: el pulso devuelto por el espejo cazador): el mismo golpe que take_hit
## (estado Hurt con retroceso e invulnerabilidad, sin tocar el Sync Rate) pero
## con Hurt durante `seconds`. Devuelve false si se ignora (como take_hit).
func take_stun(seconds: float, direction: float = 0.0) -> bool:
	_hurt_duration_override = maxf(seconds, 0.0)
	var taken: bool = take_hit(direction)
	_hurt_duration_override = -1.0
	return taken


## Golpe de la tentacion de las Ofertas (2026-10-30, docs/propuesta-mundo-5.md §8.1,
## cambio 6; lo llama TemptationField.tick_damage, uno por golpe): la reaccion de take_hit
## SOLO visual y sonora: pose hurt durante hurt_pose_s sin cambiar de estado (no en el
## pulso), parpadeo del sprite durante hurt_blink_s y la senal temptation_hurt
## (sfx_isak_hurt). Sin retroceso, sin estado Hurt, sin invulnerabilidad y sin cortar el
## Ocultarte, el dash ni los combos. El Sync lo resta quien llama. Devuelve false si se ignora.
func take_temptation_hit() -> bool:
	if is_dead() or _warping or _facing_back or not _ready_ok:
		return false
	_temptation_hurt_pose_left = TemptationField.field_value("hurt_pose_s", abilities.hurt_duration_s)
	_temptation_hurt_blink_left = TemptationField.field_value("hurt_blink_s", 0.5)
	if _state_name in TEMPTATION_HURT_POSE_STATES and not is_laser_posing():
		restart_animation(_compress_art_anim(ANIM_HURT))
	if _regen != null:
		_regen.note_combat()
	temptation_hurt.emit()
	return true


## Verdadero mientras dura la pose hurt de un golpe de la tentacion.
func is_temptation_hurt_posing() -> bool:
	return _temptation_hurt_pose_left > 0.0 and _state_name in TEMPTATION_HURT_POSE_STATES


## Verdadero mientras dura el parpadeo de un golpe de la tentacion.
func is_temptation_hurt_blinking() -> bool:
	return _temptation_hurt_blink_left > 0.0 and not is_dead()


## Duracion del estado Hurt que empieza (la de take_stun o hurt_duration_s).
func get_hurt_duration_s() -> float:
	return _hurt_duration_override if _hurt_duration_override >= 0.0 else abilities.hurt_duration_s


func die() -> void:
	if is_dead() or not _ready_ok:
		return
	_clear_back_pose()
	# Morir pide el tamano normal (vuelve al reaparecer, o antes si cabe).
	if _compressed:
		_uncompress_pending = true
	change_state(PlayerState.DEAD)


## Reaparece en `at` (pies) tras morir o caer fuera del nivel (lo llama
## LevelRunner): quieto, vivo y con `invulnerable_s` de invulnerabilidad (con
## el mismo parpadeo que tras un golpe). No toca el Sync Rate (GameState).
func respawn(at: Vector2, invulnerable_s: float = 0.0) -> void:
	if not _ready_ok:
		return
	global_position = at
	velocity = Vector2.ZERO
	_jump_buffer_left = 0.0
	_coyote_left = 0.0
	_knockback_direction = 0.0
	_invulnerable_left = maxf(invulnerable_s, 0.0)
	_temptation_hurt_pose_left = 0.0
	_temptation_hurt_blink_left = 0.0
	modulate.a = 1.0
	stop_pulse_effect()
	set_pulse_area_active(false)
	_cancel_laser()
	_end_laser_pose(false)
	_laser_cooldown_left = 0.0
	_clear_back_pose()
	reset_idle_time()
	if _regen != null:
		_regen.reset()
	if _hide != null:
		_hide.reset()
	change_state(PlayerState.IDLE)
	_reset_dash()
	_reset_pound()
	_reset_compress()
	_reset_shockwave()
	_reset_combo()
	_reset_freeze()
	play_animation(ANIM_IDLE)
	if _scroll_camera != null:
		# Muerte: el scroll de la seccion vuelve a su parada.
		_scroll_camera.reset_for(at)
	if _section_camera != null:
		_section_camera.reset_for(at)
	_camera.reset_smoothing()
	snap_camera()
	_update_blink()


# --- Llegada y salida (fundido de LevelRunner, vortice WarpVortex) ---

## Empieza una llegada o salida: el control queda bloqueado (los estados ven una
## entrada quieta; la fisica sigue) y los golpes no le hacen nada. `hidden`:
## Isak aun no se ha mostrado al jugador (llegada); las lineas de Eco de zona
## esperan a warp_revealed.
func begin_warp(hidden: bool = true) -> void:
	if _hide != null:
		_hide.end(HideMode.REASON_WARP)
	# Un vortice pide el tamano normal (vuelve en cuanto cabe).
	if _compressed:
		_uncompress_pending = true
	_warping = true
	_warp_hidden = hidden
	warp_began.emit(hidden)


## Isak ya se ve: emite warp_revealed (una vez por llegada). El control sigue
## bloqueado hasta end_warp().
func reveal_warp() -> void:
	if not _warp_hidden:
		return
	_warp_hidden = false
	warp_revealed.emit()


## Termina la llegada o salida: devuelve el control (y revela si faltaba).
func end_warp() -> void:
	_warping = false
	reveal_warp()


## Llegada o salida en curso (control bloqueado).
func is_warping() -> bool:
	return _warping


## Llegada en curso en la que Isak aun no se ha mostrado.
func is_warp_hidden() -> bool:
	return _warp_hidden


# --- Pose de espaldas (terminal de salida; pensada tambien para el hub) ---

## Pone a Isak de espaldas (ANIM_BACK_IDLE, sin voltear): queda quieto (los
## estados ven una entrada quieta; la gravedad sigue) y no recibe golpes hasta
## face_side(). Corta el laser y la terminal holografica. Falso si no se puede
## (muerto, sin datos o ya de espaldas).
func face_back() -> bool:
	if not _ready_ok or is_dead() or _facing_back:
		return false
	_cancel_laser()
	_end_laser_pose(false)
	reset_idle_time()
	if _hide != null:
		_hide.end(HideMode.REASON_WARP)
	_facing_back = true
	velocity.x = 0.0
	_sprite.flip_h = false
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames != null and frames.has_animation(ANIM_BACK_IDLE):
		_sprite.play(ANIM_BACK_IDLE)
		_sprite.set_frame_and_progress(0, 0.0)
	return true


## Vuelve de perfil (hacia `facing`) con la animacion del estado actual y
## devuelve el control (salvo que siga una llegada o salida). Falso si no
## estaba de espaldas.
func face_side() -> bool:
	if not _facing_back:
		return false
	_clear_back_pose()
	reset_idle_time()
	_restore_state_animation()
	return true


## Isak esta de espaldas (face_back).
func is_facing_back() -> bool:
	return _facing_back


func _clear_back_pose() -> void:
	_facing_back = false
	if _sprite != null:
		_sprite.flip_h = facing < 0.0


## Lo llama DeadState al entrar.
func notify_died() -> void:
	died.emit()
	EventBus.player_died.emit()


# --- Tiempo quieto (Idle) ---

## Segundos que Isak lleva quieto en Idle sin input. Lo leen otros sistemas.
func get_idle_time() -> float:
	return _idle_time


func add_idle_time(delta: float) -> void:
	# De espaldas no cuenta: la terminal holografica no se ve en esa pose.
	if _facing_back:
		return
	_idle_time += delta
	if not _terminal_playing and _idle_time >= terminal_idle_threshold_s:
		_terminal_playing = true
		play_animation(ANIM_TERMINAL_INTRO)
		idle_terminal_started.emit()


func reset_idle_time() -> void:
	_idle_time = 0.0
	_terminal_playing = false


func is_terminal_playing() -> bool:
	return _terminal_playing


## Corta la terminal por input sin cambiar de estado: si el holograma estaba a
## la vista, reproduce la salida y luego vuelve a idle. Reinicia el tiempo quieto.
func cut_terminal() -> void:
	if _terminal_playing:
		var anim: StringName = _sprite.animation
		if anim == ANIM_TERMINAL_INTRO or anim == ANIM_TERMINAL_LOOP:
			play_animation(ANIM_TERMINAL_OUTRO)
		else:
			play_animation(ANIM_IDLE)
	reset_idle_time()


# --- Pulso ---

## Centro del pulso (celular) relativo a los pies, segun hacia donde mira Isak.
## Lo comparten PulseArea (zona de golpe) y la onda visual.
func get_pulse_origin() -> Vector2:
	return Vector2(pulse_effect_origin.x * facing, pulse_effect_origin.y)


func set_pulse_area_active(active: bool) -> void:
	_pulse_shape.set_deferred(&"disabled", not active)
	if active:
		_pulse_area.position = get_pulse_origin()
		if _regen != null:
			_regen.note_combat()
		pulse_fired.emit(_pulse_area)
		EventBus.pulse_fired.emit(_pulse_area)


## Crea la onda visual del pulso en el celular. Lo llama PulseState al entrar.
func start_pulse_effect() -> void:
	stop_pulse_effect()
	_pulse_effect = PULSE_EFFECT_SCENE.instantiate() as PulseEffect
	_pulse_effect.setup(abilities.pulse_radius_px, abilities.pulse_duration_s)
	_pulse_effect.position = get_pulse_origin()
	add_child(_pulse_effect)


func advance_pulse_effect(delta: float) -> void:
	if _pulse_effect != null:
		_pulse_effect.advance(delta)


## Libera la onda. Lo llama PulseState al salir (tambien si un golpe lo corta).
func stop_pulse_effect() -> void:
	if _pulse_effect != null and is_instance_valid(_pulse_effect):
		_pulse_effect.queue_free()
	_pulse_effect = null


## Onda activa o null.
func get_pulse_effect() -> PulseEffect:
	return _pulse_effect


# --- Laser (2026-10-15, data/isak_abilities.json laser_*) ---

## Pulsar laser: si hay energia suficiente empieza la anticipacion
## (laser_windup_s) y despues sale el disparo; si no, chispa y laser_denied.
## Cualquiera de los dos inicia el enfriamiento (laser_cooldown_s).
func _update_laser(delta: float) -> void:
	_laser_cooldown_left = maxf(_laser_cooldown_left - delta, 0.0)
	_update_laser_pose_hold(delta)
	if is_laser_charging():
		if not can_laser():
			_cancel_laser()
			_end_laser_pose(true)
		else:
			_laser_windup_left -= delta
			if _laser_windup_left <= 0.0:
				_laser_windup_left = -1.0
				_fire_laser()
			else:
				_show_laser_pose_frame(_windup_pose_frame())
	elif input.laser_pressed and _laser_cooldown_left <= 0.0 and can_start_laser():
		_laser_cooldown_left = abilities.laser_cooldown_s
		if _has_laser_energy() and _hide != null:
			# Atacar con el laser apaga el Ocultarte al empezar la pose.
			_hide.end(HideMode.REASON_LASER)
		if not _has_laser_energy():
			_deny_laser()
		elif abilities.laser_windup_s <= 0.0:
			_fire_laser()
		else:
			_laser_windup_left = abilities.laser_windup_s
			# Si el brazo ya estaba extendido (disparos seguidos) no vuelve a subir.
			_show_laser_pose_frame(_windup_pose_frame())
			_laser_muzzle.show_charge(abilities.laser_windup_s, facing)
	if _laser_muzzle != null:
		_laser_muzzle.position = get_laser_origin()
		_laser_muzzle.advance(delta)


## Cuadro de la pose durante la anticipacion: sube el celular a lo largo de
## laser_windup_s y llega al ultimo cuadro (brazo extendido) al disparar.
func _windup_pose_frame() -> int:
	var count: int = laser_pose_phone_offsets.size()
	if is_laser_posing() and _laser_pose_frame >= count - 1:
		return count - 1
	var done: float = 1.0 - clampf(_laser_windup_left / maxf(abilities.laser_windup_s, LASER_POSE_EPS), 0.0, 1.0)
	return clampi(floori(done * count + LASER_POSE_EPS), 0, count - 1)


## Muestra el cuadro `index` de ANIM_LASER (sin reproducir: Isak lo elige).
func _show_laser_pose_frame(index: int) -> void:
	_laser_pose_frame = index
	_laser_pose_hold_left = -1.0
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames == null or not frames.has_animation(ANIM_LASER):
		return
	if _sprite.animation != ANIM_LASER:
		_sprite.animation = ANIM_LASER
	_sprite.pause()
	_sprite.frame = clampi(index, 0, frames.get_frame_count(ANIM_LASER) - 1)


## Tras el disparo: brazo extendido durante laser_pose_hold_s.
func _hold_laser_pose() -> void:
	_show_laser_pose_frame(laser_pose_phone_offsets.size() - 1)
	_laser_pose_hold_left = laser_pose_hold_s


func _update_laser_pose_hold(delta: float) -> void:
	if _laser_pose_hold_left < 0.0:
		return
	_laser_pose_hold_left -= delta
	if _laser_pose_hold_left <= 0.0:
		_end_laser_pose(true)


## Quita la pose. Con `restore`, vuelve a la animacion del estado actual
## (los estados que tienen la suya propia la ponen ellos al entrar).
func _end_laser_pose(restore: bool) -> void:
	if not is_laser_posing():
		return
	_laser_pose_frame = -1
	_laser_pose_hold_left = -1.0
	if restore:
		_restore_state_animation()


func _restore_state_animation() -> void:
	match _state_name:
		PlayerState.IDLE:
			play_animation(ANIM_TERMINAL_INTRO if _terminal_playing else ANIM_IDLE)
		PlayerState.RUN:
			play_animation(ANIM_RUN if is_running() else ANIM_WALK)
		PlayerState.JUMP, PlayerState.FALL:
			update_air_animation()


func _has_laser_energy() -> bool:
	return GameState.debug_energy + LASER_ENERGY_EPS >= abilities.laser_energy_cost


## Cobra la energia y crea el proyectil en el celular, hacia donde mira Isak,
## como hermano de Isak (no se mueve con el). Null si ya no hay energia.
func _fire_laser() -> LaserProjectile:
	_laser_muzzle.clear()
	if not _has_laser_energy():
		_deny_laser()
		_end_laser_pose(true)
		return null
	GameState.debug_energy -= abilities.laser_energy_cost
	if _regen != null:
		_regen.note_combat()
	# Brazo extendido: el proyectil sale del celular de ese cuadro.
	_hold_laser_pose()
	var projectile := LASER_PROJECTILE_SCENE.instantiate() as LaserProjectile
	projectile.setup(abilities, facing, self)
	var holder: Node = get_parent() if get_parent() != null else self
	holder.add_child(projectile)
	projectile.global_position = global_position + get_laser_origin()
	laser_fired.emit(projectile)
	EventBus.laser_fired.emit(projectile)
	return projectile


func _deny_laser() -> void:
	_laser_muzzle.show_fizzle(facing)
	laser_denied.emit()
	EventBus.laser_denied.emit()


func _cancel_laser() -> void:
	_laser_windup_left = -1.0
	if _laser_muzzle != null:
		_laser_muzzle.clear()


# --- Dash (gesto Deslizar, 2026-10-19; docs/propuesta-1-3.md §2) ---

## Un estado ha pedido el dash en este paso (pulsacion de gesture_swipe que
## cumple dash_denial()). Lo consumen los estados (suelo y aire).
func wants_dash() -> bool:
	return _dash_requested


## Motivo por el que un dash no saldria ahora (&"" = sale). Ver DASH_DENIED_*.
## Orden: sin la habilidad o en el hub, ocupado (muerto, golpe, pulso, laser,
## dash, vortice, de espaldas), enfriamiento, sin dash aereo, Debug activo o
## cargando y energia insuficiente.
func dash_denial() -> StringName:
	if not _ready_ok or not (level_mode or hub_gestures) or not GameState.is_ability_unlocked(GameState.ABILITY_DASH):
		return DASH_DENIED_LOCKED
	if _compressed or is_dead() or _warping or _facing_back or is_laser_posing() or is_laser_charging() \
			or _state_name in [PlayerState.HURT, PlayerState.PULSE, PlayerState.DASH, PlayerState.GROUND_POUND,
				PlayerState.SHOCKWAVE, PlayerState.FROZEN] or is_comboing():
		return DASH_DENIED_BUSY
	if _dash_cooldown_left > 0.0:
		return DASH_DENIED_COOLDOWN
	if not is_on_floor() and _air_dashes_left <= 0:
		return DASH_DENIED_AIR
	if DebugMode.is_engaged():
		return DASH_DENIED_DEBUG
	if GameState.debug_energy + LASER_ENERGY_EPS < abilities.dash_energy_cost:
		return DASH_DENIED_ENERGY
	return &""


func is_dashing() -> bool:
	return _state_name == PlayerState.DASH


func get_dash_cooldown_left() -> float:
	return _dash_cooldown_left


func get_air_dashes_left() -> int:
	return _air_dashes_left


## Efecto del dash (estela y anillo de enfriamiento; pruebas y capturas).
func get_dash_effect() -> DashEffect:
	return _dash_effect


## Lo llama DashState al entrar: elige la direccion (la mantenida o hacia donde
## mira), cobra la energia, gasta el dash aereo si no esta en el suelo y empieza
## la invulnerabilidad. Devuelve la direccion (-1/1).
func begin_dash() -> float:
	var direction: float = signf(input.move_axis) if not is_zero_approx(input.move_axis) else facing
	if is_zero_approx(direction):
		direction = 1.0
	facing = direction
	_sprite.flip_h = facing < 0.0
	_dash_started_on_floor = is_on_floor()
	if not _dash_started_on_floor:
		_air_dashes_left = maxi(_air_dashes_left - 1, 0)
	GameState.debug_energy -= abilities.dash_energy_cost
	_dash_invulnerable_left = abilities.dash_invulnerable_s
	_dash_flash_time = 0.0
	_jump_buffer_left = 0.0
	reset_idle_time()
	if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(ANIM_DASH):
		restart_animation(ANIM_DASH)
	update_dash_pose()
	_dash_effect.begin(direction)
	dash_started.emit(direction)
	EventBus.dash_started.emit(direction)
	return direction


## Lo llama DashState al salir: con `keep_speed` conserva dash_end_speed_px_s en
## su direccion; contra una pared o cortado, se para en horizontal. Empieza el
## enfriamiento. Un dash que empezo en el suelo y sale de un borde da el coyote.
func end_dash(direction: float, keep_speed: bool, _blocked: bool) -> void:
	velocity.x = direction * abilities.dash_end_speed_px_s if keep_speed else 0.0
	velocity.y = 0.0
	_dash_cooldown_left = abilities.dash_cooldown_s
	if _dash_started_on_floor and not is_on_floor() and not is_dead():
		_coyote_left = physics.coyote_time_s
	# Margen de la Embestida: abajo poco despues de un dash aereo aun cuenta.
	if not _dash_started_on_floor and not is_on_floor() and not is_dead():
		_ram_grace_left = abilities.combo_input_buffer_s
	_sprite.rotation = 0.0
	_dash_effect.end()
	dash_ended.emit()


## Pose del dash: la animacion `dash` (2026-10-20: hoja de AutoSprite, Isak
## bajo e inclinado hacia delante; tools/build_isak_frames.gd) desde su
## cuadro 0, sin rotar. Sin ella (hoja sin `dash`), el cuadro run_frame de
## correr inclinado lean_deg hacia delante. La llama DashState en cada paso.
func update_dash_pose() -> void:
	var frames: SpriteFrames = _sprite.sprite_frames
	var visual: Dictionary = abilities.dash_visual
	if frames != null and frames.has_animation(ANIM_DASH):
		_sprite.rotation = 0.0
		if _sprite.animation != ANIM_DASH:
			_sprite.play(ANIM_DASH)
		return
	if frames != null and frames.has_animation(ANIM_RUN):
		if _sprite.animation != ANIM_RUN:
			_sprite.animation = ANIM_RUN
		_sprite.pause()
		_sprite.frame = clampi(int(visual.get("run_frame", 2)), 0, frames.get_frame_count(ANIM_RUN) - 1)
	_sprite.rotation = deg_to_rad(float(visual.get("lean_deg", 8.0))) * facing


## Pulsacion del dash en este paso: valida -> _dash_requested; sin energia o con
## el Debug, chispa gris (la del laser) y dash_denied; el resto, sin aviso.
func _update_dash_request() -> void:
	_dash_requested = false
	if input == null or not input.dash_pressed:
		return
	var denial: StringName = dash_denial()
	if denial == &"":
		_dash_requested = true
	elif denial == DASH_DENIED_ENERGY or denial == DASH_DENIED_DEBUG:
		_laser_muzzle.show_fizzle(facing)
		dash_denied.emit(denial)
		EventBus.dash_denied.emit(denial)


## Enfriamiento, dash aereo repuesto en el suelo y efecto (tiempo real).
func _update_dash(delta: float) -> void:
	if not is_dashing():
		_dash_cooldown_left = maxf(_dash_cooldown_left - delta, 0.0)
	if is_on_floor():
		_air_dashes_left = abilities.dash_air_dashes
	if _dash_effect != null:
		_dash_effect.advance(delta, self)


## Reaparecer: sin dash, sin enfriamiento ni invulnerabilidad del dash y con el
## dash aereo repuesto.
func _reset_dash() -> void:
	_dash_requested = false
	_dash_cooldown_left = 0.0
	_dash_invulnerable_left = 0.0
	_air_dashes_left = abilities.dash_air_dashes
	_sprite.rotation = 0.0
	_sprite.self_modulate = Color.WHITE
	if _dash_effect != null:
		_dash_effect.clear()


# --- Golpe al suelo (gesto Mantener presionado, 2026-10-22; docs/propuesta-mundo-2.md §3.3) ---

## Un estado ha pedido el golpe en este paso (gesto mantenido lo bastante y
## ground_pound_denial() vacio). Lo consumen los estados (suelo y aire).
func wants_ground_pound() -> bool:
	return _pound_requested


## Motivo por el que un golpe no saldria ahora (&"" = sale). Ver POUND_DENIED_*.
## Orden: sin la habilidad o en el hub, ocupado (muerto, golpe, pulso, laser,
## dash, otro golpe, vortice, de espaldas), enfriamiento, sin soltar desde el
## anterior y energia (el golpe es gratis: energy_cost 0).
func ground_pound_denial() -> StringName:
	if not _ready_ok or not (level_mode or hub_gestures) or not GameState.is_ability_unlocked(GameState.ABILITY_GROUND_POUND):
		return POUND_DENIED_LOCKED
	if _compressed or is_dead() or _warping or _facing_back or is_laser_posing() or is_laser_charging() \
			or _state_name in [PlayerState.HURT, PlayerState.PULSE, PlayerState.DASH, PlayerState.GROUND_POUND,
				PlayerState.SHOCKWAVE, PlayerState.FROZEN] or is_comboing():
		return POUND_DENIED_BUSY
	if _pound_cooldown_left > 0.0:
		return POUND_DENIED_COOLDOWN
	if _pound_latched:
		return POUND_DENIED_LATCHED
	if abilities.pound_energy_cost > 0.0 and GameState.debug_energy + LASER_ENERGY_EPS < abilities.pound_energy_cost:
		return POUND_DENIED_ENERGY
	return &""


func is_ground_pounding() -> bool:
	return _state_name == PlayerState.GROUND_POUND


## Fase del golpe en curso (GroundPoundState.Phase) o -1 si no hay golpe.
func get_ground_pound_phase() -> int:
	if not is_ground_pounding():
		return -1
	return int((_state as GroundPoundState).get_phase())


func get_ground_pound_cooldown_left() -> float:
	return _pound_cooldown_left


## Segundos que lleva mantenido el gesto en el suelo (carga; 0 si no).
func get_ground_pound_charge_s() -> float:
	return _pound_ground_hold


func get_ground_pound_effect() -> GroundPoundEffect:
	return _pound_effect


## Lo llama GroundPoundState al entrar: hay que soltar antes de otro golpe,
## cobra la energia (si costara) y quita la carga.
func begin_ground_pound(from_ground: bool) -> void:
	_pound_latched = true
	_pound_requested = false
	_pound_air_hold = 0.0
	_pound_ground_hold = 0.0
	if abilities.pound_energy_cost > 0.0:
		GameState.debug_energy -= abilities.pound_energy_cost
	reset_idle_time()
	_pound_effect.set_charge(0.0, get_pulse_origin())
	ground_pound_started.emit(from_ground)


## Empieza la caida vertical (estela).
func begin_ground_pound_drop() -> void:
	update_ground_pound_pose(false)
	_pound_effect.begin_drop(global_position)


## Aterriza el golpe: nace la onda (EventBus.ground_pound_landed: tarjetas y
## muros; GroundPoundWave: enemigos). Verdadero si lo que pisa se rompio con
## ella (Isak sigue cayendo).
func land_ground_pound() -> bool:
	var rect: Rect2 = GroundPoundWave.rect_at(global_position, abilities)
	_pound_effect.end_drop()
	_pound_effect.show_wave(global_position, abilities.pound_wave_half_width_px)
	if _regen != null:
		_regen.note_combat()
	ground_pound_landed.emit(rect)
	EventBus.ground_pound_landed.emit(rect, self)
	GroundPoundWave.apply_to_enemies(get_tree(), rect, abilities.pound_damage)
	for i: int in get_slide_collision_count():
		var collision: KinematicCollision2D = get_slide_collision(i)
		if collision.get_normal().y < -0.5 and GroundPoundWave.is_broken(collision.get_collider()):
			_pound_effect.begin_drop(global_position)
			return true
	return false


## Lo llama GroundPoundState al salir: enfriamiento y sprite sin la pose.
func end_ground_pound() -> void:
	_pound_cooldown_left = abilities.pound_cooldown_s
	_pound_effect.end_drop()
	_restore_sprite_shape()


## Pose del golpe: con la hoja de AutoSprite (ground_pound_air / _land de
## isak_frames.tres, 2026-10-26) se reproduce su animacion sin escalar. Sin
## ella, la PROVISIONAL: en el aire, el ultimo cuadro de caida estirado
## (drop_scale); al aterrizar, el primer cuadro de aterrizaje aplastado
## (land_scale). Los pies no se mueven.
func update_ground_pound_pose(landed: bool) -> void:
	var frames: SpriteFrames = _sprite.sprite_frames
	var art: StringName = ANIM_GROUND_POUND_LAND if landed else ANIM_GROUND_POUND_AIR
	if frames != null and frames.has_animation(art):
		_restore_sprite_shape()
		if _sprite.animation != art:
			_sprite.play(art)
		return
	var anim: StringName = ANIM_JUMP_LAND if landed else ANIM_JUMP_FALL
	if frames != null and frames.has_animation(anim):
		_sprite.animation = anim
		_sprite.pause()
		_sprite.frame = 0 if landed else frames.get_frame_count(anim) - 1
	var raw: Variant = abilities.pound_visual.get("land_scale" if landed else "drop_scale", [1.0, 1.0])
	var squash := Vector2.ONE
	if raw is Array and (raw as Array).size() == 2:
		squash = Vector2(float(raw[0]), float(raw[1]))
	_sprite.scale = _sprite_base_scale * squash
	_sprite.position = Vector2(_sprite_base_position.x, _sprite_base_position.y * squash.y)


func _restore_sprite_shape() -> void:
	_sprite.scale = _sprite_base_scale
	_sprite.position = _sprite_base_position


## Gesto mantenido: cuenta en el aire (air_hold_s) o en el suelo (ground_hold_s,
## con la carga visible) y pide el golpe. Soltar quita la carga y el latch.
func _update_pound_request(delta: float) -> void:
	_pound_requested = false
	if not is_ground_pounding():
		_pound_cooldown_left = maxf(_pound_cooldown_left - delta, 0.0)
	var held: bool = input != null and input.hold_held
	if not held:
		_pound_latched = false
	if not held or ground_pound_denial() != &"":
		_pound_air_hold = 0.0
		_pound_ground_hold = 0.0
		if _pound_effect != null:
			_pound_effect.set_charge(0.0, get_pulse_origin())
		return
	if is_on_floor():
		_pound_air_hold = 0.0
		_pound_ground_hold += delta
		_pound_effect.set_charge(_pound_ground_hold / maxf(abilities.pound_ground_hold_s, 0.001), get_pulse_origin())
		if _pound_ground_hold + 0.0001 >= abilities.pound_ground_hold_s:
			_pound_requested = true
	else:
		_pound_ground_hold = 0.0
		_pound_effect.set_charge(0.0, get_pulse_origin())
		_pound_air_hold += delta
		if _pound_air_hold + 0.0001 >= abilities.pound_air_hold_s:
			_pound_requested = true


func _update_pound_effect(delta: float) -> void:
	if _pound_effect != null:
		_pound_effect.advance(delta, self)


## Reaparecer: sin golpe, carga, latch ni enfriamiento.
func _reset_pound() -> void:
	_pound_requested = false
	_pound_latched = false
	_pound_air_hold = 0.0
	_pound_ground_hold = 0.0
	_pound_cooldown_left = 0.0
	_restore_sprite_shape()
	if _pound_effect != null:
		_pound_effect.clear()


# --- Combinacion (2026-10-29; docs/propuesta-mundo-5.md §3.2) ---

## Combo pedido en este paso (COMBO_* o &""). Lo consumen Dash (Embestida) y los
## estados del aire (Filo y Sismo).
func wants_combo() -> StringName:
	return _combo_requested


func is_comboing() -> bool:
	return _state_name in COMBO_STATES


## La Embestida cabe ahora: en un dash aereo, o en el aire justo despues de uno
## con abajo armado a tiempo (combo.input_buffer_s; Fall o Jump).
func _ram_in_window() -> bool:
	if _state_name == PlayerState.DASH:
		return not _dash_started_on_floor
	return _ram_armed and _state_name in [PlayerState.FALL, PlayerState.JUMP]


## Motivo por el que el combo `kind` no saldria ahora (&"" = sale). Ver COMBO_DENIED_*.
## Orden: sin la Combinacion o sin los gestos que combina, o en el hub; ocupado
## (muerto, vortice, de espaldas, laser, golpe, pulso, golpe al suelo, congelado,
## otro combo; la Embestida pide un dash aereo en curso y el Filo y el Sismo,
## estar comprimido); en el suelo; sin dash aereo (Filo); Debug activo o cargando
## y energia.
func combo_denial(kind: StringName) -> StringName:
	if not _ready_ok or not (level_mode or hub_gestures) or not GameState.is_ability_unlocked(GameState.ABILITY_COMBO):
		return COMBO_DENIED_LOCKED
	var needs: Array[StringName] = []
	match kind:
		COMBO_RAM:
			needs = [GameState.ABILITY_DASH, GameState.ABILITY_GROUND_POUND]
		COMBO_EDGE:
			needs = [GameState.ABILITY_COMPRESS, GameState.ABILITY_DASH]
		COMBO_QUAKE:
			needs = [GameState.ABILITY_COMPRESS, GameState.ABILITY_GROUND_POUND]
		_:
			return COMBO_DENIED_LOCKED
	for ability: StringName in needs:
		if not GameState.is_ability_unlocked(ability):
			return COMBO_DENIED_LOCKED
	if is_dead() or _warping or _facing_back or is_laser_posing() or is_laser_charging() or is_comboing() \
			or _state_name in [PlayerState.HURT, PlayerState.PULSE, PlayerState.GROUND_POUND, PlayerState.SHOCKWAVE,
				PlayerState.FROZEN]:
		return COMBO_DENIED_BUSY
	if kind == COMBO_RAM and not _ram_in_window():
		return COMBO_DENIED_BUSY
	if kind != COMBO_RAM and (not _compressed or _state_name == PlayerState.DASH):
		return COMBO_DENIED_BUSY
	if is_on_floor():
		return COMBO_DENIED_GROUND
	if kind == COMBO_EDGE and _air_dashes_left <= 0:
		return COMBO_DENIED_AIR
	if DebugMode.is_engaged():
		return COMBO_DENIED_DEBUG
	if GameState.debug_energy + LASER_ENERGY_EPS < abilities.combo_energy_cost:
		return COMBO_DENIED_ENERGY
	return &""


## Lo llama el estado del combo al entrar: cobra la energia, gasta el dash aereo
## (Filo), pide soltar abajo antes de otro golpe o combo de abajo, elige la
## direccion (Embestida: la del dash; Filo: la mantenida o hacia donde mira) y
## empieza la invulnerabilidad (Embestida y Filo). Devuelve la direccion (-1/1).
func begin_combo(kind: StringName) -> float:
	var direction: float = facing
	if kind == COMBO_EDGE and not is_zero_approx(input.move_axis):
		direction = signf(input.move_axis)
	if is_zero_approx(direction):
		direction = 1.0
	facing = direction
	_sprite.flip_h = facing < 0.0
	_combo_requested = &""
	_combo_hold = 0.0
	_ram_armed = false
	_ram_grace_left = 0.0
	_edge_buffer_left = 0.0
	if kind != COMBO_EDGE:
		_combo_latched = true
		_pound_latched = true
	else:
		_air_dashes_left = maxi(_air_dashes_left - 1, 0)
	_combo_invulnerable = kind != COMBO_QUAKE
	GameState.debug_energy -= abilities.combo_energy_cost
	_jump_buffer_left = 0.0
	reset_idle_time()
	if _regen != null:
		_regen.note_combat()
	if kind != COMBO_QUAKE:
		_dash_effect.begin(direction)
	combo_started.emit(kind)
	EventBus.combo_started.emit(kind)
	return direction


## Aterriza la Embestida o el Sismo: nace la onda (ComboWave a los enemigos,
## combo_landed y EventBus.combo_landed a los objetos). Devuelve su zona.
func land_combo(kind: StringName) -> Rect2:
	_combo_invulnerable = false
	var rect: Rect2
	var damage: float
	var stun_s: float
	var half: float
	if kind == COMBO_RAM:
		half = abilities.combo_ram_wave_half_width_px
		rect = ComboWave.floor_rect(global_position, global_position.x - half, global_position.x + half,
				abilities.combo_ram_wave_height_px, abilities.combo_ram_wave_below_px)
		damage = abilities.combo_ram_damage
		stun_s = abilities.combo_ram_stun_s
		_dash_effect.end()
	else:
		var span: Vector2 = get_quake_span()
		rect = ComboWave.floor_rect(global_position, span.x, span.y, abilities.combo_quake_wave_height_px,
				abilities.combo_quake_wave_below_px)
		half = maxf(global_position.x - span.x, span.y - global_position.x)
		damage = abilities.combo_quake_damage
		stun_s = abilities.combo_quake_stun_s
		_pound_effect.end_drop()
	_pound_effect.show_wave(global_position, half)
	if _regen != null:
		_regen.note_combat()
	ComboWave.apply_to_enemies(get_tree(), kind, rect, damage, stun_s)
	combo_landed.emit(kind, rect)
	EventBus.combo_landed.emit(kind, rect, self)
	return rect


## Ancho (x globales de izquierda a derecha) del Sismo: lo visible de la pantalla
## con la camara de Isak; sin ella, wave_speed_px_s x wave_s a cada lado.
func get_quake_span() -> Vector2:
	var reach: float = abilities.combo_quake_wave_speed_px_s * abilities.combo_quake_wave_s
	var span := Vector2(global_position.x - reach, global_position.x + reach)
	if is_inside_tree() and _camera != null and _camera.is_current():
		var visible: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
		span = Vector2(visible.position.x, visible.end.x)
	return span


## Lo llama el Filo en cada paso: derrota a los enemigos pequenos que toca.
func edge_sweep(done: Dictionary) -> int:
	var size: Vector2 = get_hitbox_size()
	var rect := Rect2(global_position + Vector2(-size.x * 0.5, -size.y), size)
	return ComboWave.defeat_small(get_tree(), rect, abilities.combo_edge_defeat_max_health, done)


## Lo llama el estado del combo al salir. El Filo con `keep_speed` conserva
## end_speed_px_s en su direccion; si no, se para en horizontal.
func end_combo(kind: StringName, direction: float = 0.0, keep_speed: bool = false) -> void:
	_combo_invulnerable = false
	if kind == COMBO_EDGE:
		velocity.x = direction * abilities.combo_edge_end_speed_px_s if keep_speed else 0.0
		velocity.y = 0.0
	_sprite.rotation = 0.0
	_dash_effect.end()
	_pound_effect.end_drop()
	_restore_sprite_shape()


## Pose del combo. Con los cuadros de AutoSprite (2026-10-30; combo_ram,
## combo_edge, combo_quake_air / _land de isak_frames.tres) se reproducen sin
## rotar ni escalar, una vez y quietos en el ultimo cuadro; la Embestida al
## aterrizar usa la del golpe al suelo. Las estelas (dash y caida) siguen por
## codigo. Sin los cuadros, la pose PROVISIONAL: Embestida = la del dash girada
## combo.visual.ram_tilt_deg hacia delante (al aterrizar, la del golpe al suelo);
## Filo = la comprimida con la estela del dash; Sismo = la comprimida de caida
## con la estela de la caida (al aterrizar, la onda a ras de suelo).
func update_combo_pose(kind: StringName, landed: bool) -> void:
	var art: StringName = &""
	match kind:
		COMBO_RAM:
			art = &"" if landed else ANIM_COMBO_RAM
		COMBO_EDGE:
			art = ANIM_COMBO_EDGE
		COMBO_QUAKE:
			art = ANIM_COMBO_QUAKE_LAND if landed else ANIM_COMBO_QUAKE_AIR
	var frames: SpriteFrames = _sprite.sprite_frames
	if art != &"" and frames != null and frames.has_animation(art):
		_sprite.rotation = 0.0
		_restore_sprite_shape()
		if _sprite.animation != art:
			_sprite.play(art)
		if kind == COMBO_QUAKE and not landed:
			_pound_effect.begin_drop(global_position)
		return
	match kind:
		COMBO_RAM:
			if landed:
				_sprite.rotation = 0.0
				update_ground_pound_pose(true)
			else:
				update_dash_pose()
				_sprite.rotation = deg_to_rad(float(abilities.combo_visual.get("ram_tilt_deg", 30.0))) * facing
		COMBO_EDGE:
			play_animation(ANIM_JUMP_FALL)
		COMBO_QUAKE:
			play_animation(ANIM_JUMP_LAND if landed else ANIM_JUMP_FALL)
			if not landed:
				_pound_effect.begin_drop(global_position)


## Pulsaciones del paso: Filo (Deslizar comprimido en el aire), Embestida (abajo
## durante un dash aereo) y Sismo (abajo comprimido en el aire). Validas ->
## _combo_requested; con el Debug (y energia para el combo), apaga el Debug y
## sale (2026-10-31); sin energia, chispa gris y combo_denied (una
## vez por pulsacion); el resto, sin aviso.
func _update_combo_request(delta: float) -> void:
	_combo_requested = &""
	_ram_grace_left = maxf(_ram_grace_left - delta, 0.0)
	_edge_buffer_left = maxf(_edge_buffer_left - delta, 0.0)
	if input == null:
		return
	var held: bool = input.hold_held
	var airborne: bool = not is_on_floor()
	if not held:
		_combo_latched = false
		_ram_armed = false
	if held and airborne:
		_combo_hold += delta
	else:
		_combo_hold = 0.0
	if not airborne:
		_ram_armed = false
		_ram_grace_left = 0.0
	elif held and not _combo_latched and ((_state_name == PlayerState.DASH and not _dash_started_on_floor) \
			or _ram_grace_left > 0.0):
		_ram_armed = true
	# Deslizar comprimido en el suelo (p. ej. a la vez que saltar): vale al despegar.
	if input.dash_pressed and _compressed and not airborne:
		_edge_buffer_left = abilities.combo_input_buffer_s
	var kind: StringName = &""
	if (input.dash_pressed or _edge_buffer_left > 0.0) and _compressed and airborne:
		kind = COMBO_EDGE
		_edge_buffer_left = 0.0
	elif held and not _combo_latched and _combo_hold + 0.0001 >= abilities.combo_hold_s:
		if _state_name == PlayerState.DASH and _ram_armed:
			kind = COMBO_RAM
		elif _compressed:
			kind = COMBO_QUAKE
		elif _ram_armed:
			kind = COMBO_RAM
	if kind == &"":
		return
	var denial: StringName = combo_denial(kind)
	# El Debug no se combina con los combos (2026-10-31): si solo lo impide el
	# Debug (y hay energia para el combo), se apaga y el combo sale ahora.
	if denial == COMBO_DENIED_DEBUG and GameState.debug_energy + LASER_ENERGY_EPS >= abilities.combo_energy_cost:
		_turn_off_debug_for_combo()
		denial = combo_denial(kind)
	if denial == &"":
		_combo_requested = kind
	elif denial == COMBO_DENIED_ENERGY or denial == COMBO_DENIED_DEBUG:
		if kind != COMBO_EDGE:
			_combo_latched = true
		_laser_muzzle.show_fizzle(facing)
		combo_denied.emit(denial)
		EventBus.combo_denied.emit(denial)


## Apaga el Debug (activo o cargando) para que salga un combo. La primera vez por
## partida guardada, el cuadro de Eco lo explica (combo.debug_off_notice; linea
## no importante). El sonido es el de apagar el Debug (debug_mode_changed).
func _turn_off_debug_for_combo() -> void:
	DebugMode.cancel()
	var notice: Dictionary = abilities.combo_debug_off_notice
	var id := StringName(String(notice.get("id", "")))
	var text: String = String(notice.get("text", ""))
	if id == &"" or text.is_empty() or GameState.is_notice_seen(id):
		return
	GameState.mark_notice_seen(id)
	EventBus.eco_line_requested.emit(text, -1.0, false)


## Reaparecer: sin combo pedido, sin abajo mantenido ni invulnerabilidad.
func _reset_combo() -> void:
	_combo_requested = &""
	_combo_hold = 0.0
	_ram_armed = false
	_ram_grace_left = 0.0
	_edge_buffer_left = 0.0
	_combo_latched = false
	_combo_invulnerable = false


# --- Agitar (gesto Agitar, 2026-10-28; docs/propuesta-mundo-4.md §3.2) ---

## Un estado ha pedido Agitar en este paso (pulsacion de gesture_shake que
## cumple shockwave_denial()). Lo consumen los estados del suelo.
func wants_shockwave() -> bool:
	return _shockwave_requested


## Motivo por el que Agitar no saldria ahora (&"" = sale). Ver SHOCKWAVE_DENIED_*.
## Orden: sin la habilidad o en el hub; ocupado (comprimido, muerto, vortice, de
## espaldas, laser, golpe, pulso, dash, golpe al suelo u otro Agitar);
## enfriamiento; en el aire (salvo congelado: rompe la congelacion tambien en el
## aire, paso 2) y energia. Con el Debug si sale.
func shockwave_denial() -> StringName:
	# Agitar retirado (2026-10-28): con shockwave.enabled false no sale nunca.
	if not _ready_ok or not abilities.shockwave_enabled or not (level_mode or hub_gestures) \
			or not GameState.is_ability_unlocked(GameState.ABILITY_SHOCKWAVE):
		return SHOCKWAVE_DENIED_LOCKED
	if _compressed or is_dead() or _warping or _facing_back or is_laser_posing() or is_laser_charging() \
			or _state_name in [PlayerState.HURT, PlayerState.PULSE, PlayerState.DASH, PlayerState.GROUND_POUND,
				PlayerState.SHOCKWAVE] or is_comboing():
		return SHOCKWAVE_DENIED_BUSY
	if _shockwave_cooldown_left > 0.0:
		return SHOCKWAVE_DENIED_COOLDOWN
	if not is_on_floor() and not is_frozen():
		return SHOCKWAVE_DENIED_AIR
	if GameState.debug_energy + LASER_ENERGY_EPS < abilities.shockwave_energy_cost:
		return SHOCKWAVE_DENIED_ENERGY
	return &""


func is_shockwaving() -> bool:
	return _state_name == PlayerState.SHOCKWAVE


## Fase de Agitar en curso (ShockwaveState.Phase) o -1 si no hay.
func get_shockwave_phase() -> int:
	if not is_shockwaving():
		return -1
	return int((_state as ShockwaveState).get_phase())


func get_shockwave_cooldown_left() -> float:
	return _shockwave_cooldown_left


func get_shockwave_effect() -> ShockwaveEffect:
	return _shockwave_effect


## Centro de la onda (global): el celular, como el pulso.
func get_shockwave_center() -> Vector2:
	return global_position + get_pulse_origin()


## Lo llama ShockwaveState al entrar: cobra la energia y empieza la pose (con la
## hoja de AutoSprite, shockwave_shake; sin ella, la PROVISIONAL: la del pulso,
## que sube el celular, con la sacudida del sprite).
func begin_shockwave() -> void:
	_shockwave_requested = false
	_jump_buffer_left = 0.0
	GameState.debug_energy -= abilities.shockwave_energy_cost
	reset_idle_time()
	if not has_shockwave_art():
		restart_animation(ANIM_PULSE)
	update_shockwave_pose(0.0)


## Hay cuadros de AutoSprite para la pose de Agitar.
func has_shockwave_art() -> bool:
	var frames: SpriteFrames = _sprite.sprite_frames
	return frames != null and frames.has_animation(ANIM_SHOCKWAVE_SHAKE) and frames.has_animation(ANIM_SHOCKWAVE_HOLD)


## Pose durante la anticipacion (`t` s desde el inicio): el cuadro de la sacudida
## por el progreso de windup_s, sin mover el sprite; sin la hoja, la sacudida
## provisional del sprite (ShockwaveEffect.shake_offset).
func update_shockwave_pose(t: float) -> void:
	if has_shockwave_art():
		_restore_sprite_shape()
		var n: int = _sprite.sprite_frames.get_frame_count(ANIM_SHOCKWAVE_SHAKE)
		var k: float = t / maxf(abilities.shockwave_windup_s, 0.001)
		_sprite.animation = ANIM_SHOCKWAVE_SHAKE
		_sprite.pause()
		_sprite.frame = clampi(floori(k * float(n)), 0, n - 1)
		return
	if _shockwave_effect == null:
		return
	_sprite.position = Vector2(_sprite_base_position.x + _shockwave_effect.shake_offset(t), _sprite_base_position.y)


## Nace la onda: aturde a los enemigos que alcanza (ShockwaveWave) y avisa
## (shockwave_fired y EventBus.shockwave_fired: proyectiles de texto, sonidos).
## Devuelve cuantos enemigos alcanzo.
func fire_shockwave() -> int:
	_restore_sprite_shape()
	if has_shockwave_art():
		# Exposicion: brazo extendido con el celular (de donde nace la onda).
		restart_animation(ANIM_SHOCKWAVE_HOLD)
	var center: Vector2 = get_shockwave_center()
	var radius: float = abilities.shockwave_radius_px
	_shockwave_effect.show_wave(center, radius)
	if _regen != null:
		_regen.note_combat()
	var hits: int = ShockwaveWave.apply_to_enemies(get_tree(), center, radius, abilities.shockwave_stun_s)
	shockwave_fired.emit(center, radius)
	EventBus.shockwave_fired.emit(center, radius, self)
	return hits


## Lo llama ShockwaveState al salir: enfriamiento y sprite sin la sacudida.
func end_shockwave() -> void:
	_shockwave_cooldown_left = abilities.shockwave_cooldown_s
	_restore_sprite_shape()


## Pulsacion de Agitar en este paso: valida -> _shockwave_requested; sin energia,
## chispa gris (la del laser) y shockwave_denied; el resto, sin aviso.
func _update_shockwave_request() -> void:
	_shockwave_requested = false
	if input == null or not input.shake_pressed:
		return
	var denial: StringName = shockwave_denial()
	if denial == &"":
		_shockwave_requested = true
	elif denial == SHOCKWAVE_DENIED_ENERGY:
		_laser_muzzle.show_fizzle(facing)
		shockwave_denied.emit(denial)
		EventBus.shockwave_denied.emit(denial)


## Enfriamiento (fuera de la pose) y efecto (tiempo real).
func _update_shockwave(delta: float) -> void:
	if not is_shockwaving():
		_shockwave_cooldown_left = maxf(_shockwave_cooldown_left - delta, 0.0)
	if _shockwave_effect != null:
		_shockwave_effect.advance(delta)


## Reaparecer: sin Agitar pedido, sin enfriamiento ni onda.
func _reset_shockwave() -> void:
	_shockwave_requested = false
	_shockwave_cooldown_left = 0.0
	if _shockwave_effect != null:
		_shockwave_effect.clear()


## Lo llama FrozenState al pedir Agitar: la proxima entrada en Shockwave saca la
## onda al instante (rompe la congelacion).
func mark_shockwave_instant() -> void:
	_shockwave_instant = true


## Lo llama ShockwaveState al entrar: verdadero (una vez) si viene del congelado.
func consume_shockwave_instant() -> bool:
	var instant: bool = _shockwave_instant
	_shockwave_instant = false
	return instant


# --- Congelado (estado Frozen, 2026-10-28; docs/propuesta-mundo-4.md §3.3) ---

## Congela a Isak `seconds` de tiempo del mundo (zona «Visto» 1,5 s, ola 2,0 s,
## mensaje de El Visto 2,5 s; FREEZE_SOURCE_*). Congelarse no hace dano; LIBERARSE
## si (2026-10-28): al acabarse la cuenta, un golpe de enemigo hacia `release_dir`
## (-1/1; 0 = hacia atras) que resta frozen.release_damage sin matar. Devuelve
## false si no se congela: muerto, sin datos, en un vortice, de espaldas, ya
## congelado (solo alarga la cuenta si `seconds` es mayor) o, para una zona, en la
## inmunidad de frozen.seen_immunity_s tras descongelarse.
func freeze(seconds: float, source: StringName = FREEZE_SOURCE_ZONE, release_dir: float = 0.0) -> bool:
	if not _ready_ok or is_dead() or _warping or _facing_back or seconds <= 0.0:
		return false
	if is_frozen():
		if seconds > _frozen_left:
			_frozen_left = seconds
			_frozen_total = seconds
			_frozen_release_dir = release_dir
		return false
	if source == FREEZE_SOURCE_ZONE and _seen_immunity_left > 0.0:
		return false
	_frozen_release_dir = release_dir
	_frozen_left = seconds
	_frozen_total = seconds
	_frozen_source = source
	change_state(PlayerState.FROZEN)
	frozen_started.emit(seconds, source)
	return true


func is_frozen() -> bool:
	return _state_name == PlayerState.FROZEN


## Segundos (tiempo del mundo) que quedan de congelacion (0 si no lo esta).
func get_frozen_left() -> float:
	return _frozen_left if is_frozen() else 0.0


## Duracion de la congelacion en curso (0 si no lo esta).
func get_frozen_total() -> float:
	return _frozen_total if is_frozen() else 0.0


## Quien congelo (FREEZE_SOURCE_*; &"" si no esta congelado).
func get_frozen_source() -> StringName:
	return _frozen_source if is_frozen() else &""


## Velocidad guardada al congelarse (la que se devuelve al salir).
func get_frozen_velocity() -> Vector2:
	return _frozen_velocity


## Inmunidad que queda frente a otra zona «Visto» (tiempo del mundo).
func get_seen_immunity_left() -> float:
	return _seen_immunity_left


func get_frozen_effect() -> FrozenEffect:
	return _frozen_effect


## Lo llama FrozenState al entrar: guarda la velocidad y corta el laser.
func begin_freeze() -> void:
	_frozen_velocity = velocity
	velocity = Vector2.ZERO
	_cancel_laser()
	_end_laser_pose(false)
	_restore_sprite_shape()
	reset_idle_time()
	_shockwave_instant = false
	_show_frozen_effect()


## Lo llama FrozenState al salir: devuelve la velocidad, empieza la inmunidad
## frente a otra zona y avisa (cortada = morir, vortice, espaldas o reaparecer). Si
## la cuenta se acabo sola, deja pendiente el golpe al liberarse.
func end_freeze() -> void:
	var cut: bool = is_dead() or _warping or _facing_back or _frozen_left > 0.0
	velocity = _frozen_velocity
	_frozen_velocity = Vector2.ZERO
	_frozen_left = 0.0
	_seen_immunity_left = abilities.frozen_seen_immunity_s
	if _frozen_effect != null:
		_frozen_effect.clear()
	_release_hit_pending = not cut
	frozen_ended.emit(cut)


## Golpe al liberarse (2026-10-28): el de un enemigo (take_hit: Hurt con retroceso e
## invulnerabilidad) con frozen.release_damage de Sync SIN MATAR (nunca baja de 1:
## congelarse nunca mata, como el borde del scroll). Invulnerable, no entra.
func _apply_release_hit() -> void:
	_release_hit_pending = false
	if is_dead() or not _ready_ok:
		return
	var damaged: bool = take_hit(_frozen_release_dir)
	if damaged:
		GameState.apply_sync_damage(minf(abilities.frozen_release_damage, maxf(GameState.sync_rate - 1.0, 0.0)))
	frozen_released.emit(damaged)


## Lo llama FrozenState con el delta del mundo.
func advance_freeze(world_dt: float) -> void:
	_frozen_left = maxf(_frozen_left - world_dt, 0.0)


func _show_frozen_effect() -> void:
	if _frozen_effect == null:
		return
	var left: float = _frozen_left / _frozen_total if _frozen_total > 0.0 else 0.0
	_frozen_effect.show_frozen(global_position - Vector2(0.0, get_hitbox_size().y), left,
		_frozen_left <= abilities.frozen_release_warn_s)


## Inmunidad (tiempo del mundo) y efecto que sigue a Isak.
func _update_freeze(delta: float) -> void:
	if not is_frozen():
		_seen_immunity_left = maxf(_seen_immunity_left - WorldTime.scaled_delta(delta), 0.0)
		return
	_show_frozen_effect()


## Reaparecer: sin congelacion, sin velocidad guardada ni inmunidad.
func _reset_freeze() -> void:
	_frozen_left = 0.0
	_frozen_total = 0.0
	_frozen_source = &""
	_frozen_velocity = Vector2.ZERO
	_frozen_release_dir = 0.0
	_release_hit_pending = false
	_seen_immunity_left = 0.0
	_shockwave_instant = false
	velocity = Vector2.ZERO
	if _frozen_effect != null:
		_frozen_effect.clear()


# --- Comprimir (gesto `gesture_pinch`, antes «Pellizcar», 2026-10-26; docs/propuesta-mundo-3.md §3.3) ---

## Isak esta comprimido (caja compress_width_px x compress_height_px).
func is_compressed() -> bool:
	return _compressed


## La vuelta al tamano esta pedida y espera a que haya sitio.
func is_uncompress_pending() -> bool:
	return _uncompress_pending


## Caja de colision actual (ancho, alto) con los pies en el origen: hitbox_size
## o la comprimida. La usan los enemigos y objetos que miden el cuerpo de Isak.
func get_hitbox_size() -> Vector2:
	if _compressed and abilities != null:
		return Vector2(abilities.compress_width_px, abilities.compress_height_px)
	return hitbox_size


## Velocidad del salto comprimido: raiz(2 x gravedad x compress_jump_height_px),
## con la gravedad de subida de isak_physics (igual que la normal).
func get_compressed_jump_velocity() -> float:
	return -sqrt(2.0 * physics.gravity * maxf(abilities.compress_jump_height_px, 0.0))


## Aplastado visible del sprite (0 = normal, 1 = comprimido del todo).
func get_compress_amount() -> float:
	return _compress_amount


func get_compress_effect() -> CompressEffect:
	return _compress_effect


## Motivo por el que no se comprimiria ahora (&"" = sale). Ver COMPRESS_DENIED_*.
## Sin la habilidad o en el hub; ocupado (muerto, golpe, pulso, laser, dash, golpe
## al suelo, vortice, de espaldas); energia (si costara; hoy es gratis). Con el
## Debug si sale.
func compress_denial() -> StringName:
	if not _ready_ok or not (level_mode or hub_gestures) or not GameState.is_ability_unlocked(GameState.ABILITY_COMPRESS):
		return COMPRESS_DENIED_LOCKED
	if is_dead() or _warping or _facing_back or is_laser_posing() or is_laser_charging() \
			or _state_name in [PlayerState.HURT, PlayerState.PULSE, PlayerState.DASH, PlayerState.GROUND_POUND,
				PlayerState.SHOCKWAVE, PlayerState.FROZEN] or is_comboing():
		return COMPRESS_DENIED_BUSY
	if abilities.compress_energy_cost > 0.0 and GameState.debug_energy + LASER_ENERGY_EPS < abilities.compress_energy_cost:
		return COMPRESS_DENIED_ENERGY
	return &""


## Hay sitio para recuperar el tamano: la caja comprimida, movida hacia arriba
## lo que crece, no choca (las plataformas de una via no cuentan al subir).
func has_room_to_uncompress() -> bool:
	if not _compressed:
		return true
	var grow: float = hitbox_size.y - abilities.compress_height_px
	if grow <= 0.0 or not is_inside_tree():
		return true
	return not test_move(global_transform, Vector2(0.0, -grow))


## Comprime a Isak si compress_denial() lo permite. Verdadero si se comprimio.
func compress() -> bool:
	if _compressed or compress_denial() != &"":
		return false
	if abilities.compress_energy_cost > 0.0:
		GameState.debug_energy -= abilities.compress_energy_cost
	# Comprimirse apaga el Ocultarte (como el dash) y corta la terminal.
	if _hide != null:
		_hide.end(HideMode.REASON_COMPRESS)
	reset_idle_time()
	_compressed = true
	_uncompress_pending = false
	_apply_hitbox_shape()
	if _state_name == PlayerState.IDLE:
		play_animation(ANIM_IDLE)
	compress_changed.emit(true)
	EventBus.compress_changed.emit(true)
	return true


## Pide recuperar el tamano: vuelve ya si cabe; si no, queda pedido y vuelve solo
## en cuanto haya sitio (icono «sin espacio» mientras tanto). Verdadero si volvio.
func request_uncompress() -> bool:
	if not _compressed:
		return false
	_uncompress_pending = true
	return _try_uncompress()


## Pulsacion de gesture_pinch: comprimido, pide el tamano (otra pulsacion con la
## vuelta pedida la cancela); si no, intenta comprimirse.
func _update_compress_request() -> void:
	if input == null or not input.pinch_pressed:
		return
	if not _compressed:
		compress()
	elif _uncompress_pending:
		_uncompress_pending = false
	else:
		request_uncompress()


func _try_uncompress() -> bool:
	if not _compressed or not _uncompress_pending or is_dead() or is_comboing() or not has_room_to_uncompress():
		return false
	_compressed = false
	_uncompress_pending = false
	_apply_hitbox_shape()
	compress_changed.emit(false)
	EventBus.compress_changed.emit(false)
	return true


## Vuelta pedida (si ya cabe), aplastado del sprite e icono «sin espacio».
func _update_compress(delta: float) -> void:
	if _uncompress_pending:
		_try_uncompress()
	var target: float = 1.0 if _compressed else 0.0
	_compress_amount = move_toward(_compress_amount, target, delta / maxf(abilities.compress_squash_s, 0.001))
	_update_compress_pose()
	if _compress_effect != null:
		_compress_effect.set_blocked(_compressed and _uncompress_pending and not is_dead())
		_compress_effect.advance(delta, get_hitbox_size().y)


## Pose comprimida: con los cuadros de AutoSprite (compress_idle / compress_walk,
## sin escalar) desde la mitad del aplastado; antes, y si faltan los cuadros
## (pose PROVISIONAL), el sprite se aplasta (compress.visual.squash_scale) con
## los pies quietos sobre los cuadros del estado. La pose del golpe al suelo
## tiene preferencia (no coinciden: comprimido no hay golpe).
func _update_compress_pose() -> void:
	if is_ground_pounding():
		_compress_pose_applied = false
		return
	# Las poses de AutoSprite del Filo y del Sismo ya van comprimidas: sin aplastar.
	if is_comboing() and _sprite.animation in COMBO_ART_ANIMS:
		if _compress_pose_applied:
			_restore_sprite_shape()
			_compress_pose_applied = false
		return
	if has_compress_art():
		var art_now: bool = _sprite.animation in [ANIM_COMPRESS_IDLE, ANIM_COMPRESS_WALK]
		if is_compress_art_active():
			_restore_sprite_shape()
			_compress_pose_applied = true
			if not art_now and _sprite.animation in COMPRESS_ART_MAP and not is_laser_posing() and not _facing_back:
				_sprite.play(_compress_art_anim(_sprite.animation))
			return
		if art_now:
			var moving: bool = is_on_floor() and absf(velocity.x) > 8.0
			_sprite.play(ANIM_WALK if moving else ANIM_IDLE)
	if _compress_amount <= 0.0:
		if _compress_pose_applied:
			_restore_sprite_shape()
			_compress_pose_applied = false
		return
	var raw: Variant = abilities.compress_visual.get("squash_scale", [1.15, 0.5])
	var squash := Vector2(1.15, 0.5)
	if raw is Array and (raw as Array).size() == 2:
		squash = Vector2(float(raw[0]), float(raw[1]))
	var k: Vector2 = Vector2.ONE.lerp(squash, _compress_amount)
	_sprite.scale = _sprite_base_scale * k
	_sprite.position = Vector2(_sprite_base_position.x, _sprite_base_position.y * k.y)
	_compress_pose_applied = true


## Hay cuadros de la pose comprimida (compress_idle y compress_walk).
func has_compress_art() -> bool:
	var frames: SpriteFrames = _sprite.sprite_frames if _sprite != null else null
	return frames != null and frames.has_animation(ANIM_COMPRESS_IDLE) and frames.has_animation(ANIM_COMPRESS_WALK)


## Se ve la pose comprimida de AutoSprite (desde la mitad del aplastado).
func is_compress_art_active() -> bool:
	return _compress_amount >= 0.5 and not is_ground_pounding() and has_compress_art()


## La animacion del estado `anim` con la pose comprimida si toca (COMPRESS_ART_MAP).
func _compress_art_anim(anim: StringName) -> StringName:
	if not is_compress_art_active() or not COMPRESS_ART_MAP.has(anim):
		return anim
	return COMPRESS_ART_MAP[anim]


func _apply_hitbox_shape() -> void:
	var shape: CapsuleShape2D = _compressed_shape if _compressed else _normal_shape
	if shape == null:
		return
	_hitbox.shape = shape
	_hitbox.position = Vector2(0.0, -shape.height * 0.5)


## Reaparecer: tamano normal de golpe, sin vuelta pedida ni icono.
func _reset_compress() -> void:
	var was: bool = _compressed
	_compressed = false
	_uncompress_pending = false
	_compress_amount = 0.0
	_apply_hitbox_shape()
	if _compress_pose_applied:
		_restore_sprite_shape()
		_compress_pose_applied = false
	if _compress_effect != null:
		_compress_effect.clear()
	if was:
		compress_changed.emit(false)
		EventBus.compress_changed.emit(false)


# --- Ocultarte (Pulso 4, tanda M2; HideMode, data/hide_mode.json) ---

## Corre de verdad: run mantenido y sin el Ocultarte (oculto solo camina).
func is_running() -> bool:
	return input != null and input.run_held and not is_hidden() and not _compressed


## El Ocultarte esta activo en este Isak.
func is_hidden() -> bool:
	return _hide != null and _hide.is_active()


## Ocultarte de este Isak (pruebas, HUD y capturas).
func get_hide_mode() -> HideMode:
	return _hide


## Sprite de Isak (el Ocultarte le pone su shader).
func get_sprite() -> AnimatedSprite2D:
	return _sprite


func _update_hide(delta: float) -> void:
	if _hide == null:
		return
	if is_dead():
		_hide.end(HideMode.REASON_DEAD)
	_hide.step(delta, self)


# --- Regeneracion pasiva (Sync 5 y Energia 5, tanda M2) ---

## Avanza PassiveRegen en los niveles con Isak vivo y con control (sin vortice ni
## pose de espaldas). Con el arbol en pausa Isak no avanza: tampoco regenera.
func _update_regen(delta: float) -> void:
	if _regen == null or not level_mode or is_dead() or _warping or _facing_back:
		return
	_regen.step(delta, self)


## Regeneracion pasiva de este Isak (pruebas).
func get_passive_regen() -> PassiveRegen:
	return _regen


# --- Presentacion ---

## Mientras dura la pose del laser o la de espaldas los estados no cambian la
## animacion (al acabar, _end_laser_pose o face_side ponen la del estado).
func play_animation(anim: StringName) -> void:
	# Golpe de la tentacion: la pose hurt tapa la del estado mientras dura.
	if is_temptation_hurt_posing():
		anim = ANIM_HURT
		if _sprite.animation == _compress_art_anim(anim):
			return
	anim = _compress_art_anim(anim)
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames == null or not frames.has_animation(anim) or is_laser_posing() or _facing_back:
		return
	if _sprite.animation != anim or not _sprite.is_playing():
		_sprite.play(anim)


## Reproduce `anim` desde el cuadro 0 aunque ya fuera la animacion actual
## (acciones de un solo uso: pulso, golpe, muerte).
func restart_animation(anim: StringName) -> void:
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames == null or not frames.has_animation(anim):
		return
	_sprite.play(anim)
	_sprite.set_frame_and_progress(0, 0.0)


## Animacion actual del sprite (para pruebas y depuracion).
func get_animation() -> StringName:
	return _sprite.animation


## Duracion en segundos de `anim` a velocidad normal (0 si no existe o hace
## bucle). La usa LevelRunner para esperar a que acabe la animacion de muerte.
func get_animation_length(anim: StringName) -> float:
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames == null or not frames.has_animation(anim) or frames.get_animation_loop(anim):
		return 0.0
	var fps: float = frames.get_animation_speed(anim)
	if fps <= 0.0:
		return 0.0
	var total: float = 0.0
	for i: int in frames.get_frame_count(anim):
		total += frames.get_frame_duration(anim, i)
	return total / fps


## Cuadro actual de la animacion del sprite.
func get_animation_frame() -> int:
	return _sprite.frame


## En el aire: subida, apogeo o caida segun velocity.y, y el cuadro dentro de
## cada fase segun la velocidad (no por tiempo). Lo llaman JumpState y FallState.
func update_air_animation() -> void:
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames == null or is_laser_posing() or _facing_back:
		return
	if is_temptation_hurt_posing() and not is_compress_art_active():
		play_animation(ANIM_HURT)
		return
	if is_compress_art_active():
		if _sprite.animation != ANIM_COMPRESS_IDLE:
			_sprite.play(ANIM_COMPRESS_IDLE)
		return
	var vy: float = velocity.y
	var anim: StringName = ANIM_JUMP_APEX
	var t: float = (vy + AIR_APEX_SPEED) / (2.0 * AIR_APEX_SPEED)
	if vy < -AIR_APEX_SPEED:
		anim = ANIM_JUMP_RISE
		t = inverse_lerp(physics.jump_velocity, -AIR_APEX_SPEED, vy)
	elif vy > AIR_APEX_SPEED:
		anim = ANIM_JUMP_FALL
		t = inverse_lerp(AIR_APEX_SPEED, -physics.jump_velocity, vy)
	if not frames.has_animation(anim):
		return
	var count: int = frames.get_frame_count(anim)
	var index: int = clampi(floori(clampf(t, 0.0, 1.0) * count), 0, count - 1)
	if _sprite.animation != anim:
		_sprite.animation = anim
	_sprite.pause()
	_sprite.frame = index


func _setup_shapes() -> void:
	_normal_shape = CapsuleShape2D.new()
	_normal_shape.radius = hitbox_size.x * 0.5
	_normal_shape.height = hitbox_size.y
	_compressed_shape = CapsuleShape2D.new()
	_compressed_shape.radius = minf(abilities.compress_width_px, abilities.compress_height_px) * 0.5
	_compressed_shape.height = abilities.compress_height_px
	_apply_hitbox_shape()
	var circle := CircleShape2D.new()
	circle.radius = abilities.pulse_radius_px
	_pulse_shape.shape = circle
	_pulse_shape.disabled = true
	_pulse_area.position = get_pulse_origin()


func _setup_camera() -> void:
	if camera_limits.has_area():
		_camera.limit_left = camera_limits.position.x
		_camera.limit_top = camera_limits.position.y
		_camera.limit_right = camera_limits.end.x
		_camera.limit_bottom = camera_limits.end.y
	if camera_mode == CAMERA_AUTOSCROLL:
		_setup_scroll_camera()
		return
	if camera_mode == CAMERA_SECTIONS:
		_setup_section_camera()
		return
	if camera_mode != CAMERA_TOWER:
		return
	_tower_camera = TowerCamera.load_from_file()
	var view := Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width", 1280)),
			float(ProjectSettings.get_setting("display/window/size/viewport_height", 720)))
	_tower_camera.configure(view / _camera.zoom, Rect2(camera_limits), camera_bands)
	_camera.top_level = true
	_camera.position_smoothing_enabled = false
	snap_camera()


## Camara de Isak (Camera2D hija).
func get_camera() -> Camera2D:
	return _camera


## Camara de torre (null si el nivel usa la camara simple).
func get_tower_camera() -> TowerCamera:
	return _tower_camera


## Camara de scroll forzado (null si el nivel no la usa).
func get_scroll_camera() -> ScrollCamera:
	return _scroll_camera


func get_scroll_overlay() -> ScrollEdgeOverlay:
	return _scroll_overlay


## Camara por secciones (null si el nivel no la usa).
func get_section_camera() -> SectionCamera:
	return _section_camera


func _setup_section_camera() -> void:
	_section_camera = SectionCamera.load_from_file()
	var view := Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width", 1280)),
			float(ProjectSettings.get_setting("display/window/size/viewport_height", 720)))
	_section_camera.configure(view / _camera.zoom, Rect2(camera_limits), camera_bands, scroll_config,
			physics.tile_size)
	_camera.top_level = true
	_camera.position_smoothing_enabled = false
	_scroll_overlay = ScrollEdgeOverlay.new()
	_scroll_overlay.name = "ScrollEdgeOverlay"
	_scroll_overlay.configure(_section_camera.scroll, Rect2(camera_limits))
	add_child(_scroll_overlay)
	snap_camera()


## Camara por secciones: torre o scroll; con el scroll en marcha, el techo de
## carga, el borde que dana y su aviso, como en el Mundo 2.
func _update_sections(delta: float) -> void:
	_camera.global_position = _section_camera.update(global_position, is_on_floor(), delta,
			WorldTime.scaled_delta(delta))
	_scroll_overlay.visible = _section_camera.edge_active()
	if not _section_camera.edge_active():
		return
	_apply_scroll_limits(_section_camera.scroll)
	_scroll_overlay.advance(delta, global_position, global_position.y - get_hitbox_size().y)


func _setup_scroll_camera() -> void:
	_scroll_camera = ScrollCamera.load_from_file()
	var view := Vector2(float(ProjectSettings.get_setting("display/window/size/viewport_width", 1280)),
			float(ProjectSettings.get_setting("display/window/size/viewport_height", 720)))
	_scroll_camera.configure(view / _camera.zoom, Rect2(camera_limits), scroll_config, physics.tile_size)
	_camera.top_level = true
	_camera.position_smoothing_enabled = false
	_scroll_overlay = ScrollEdgeOverlay.new()
	_scroll_overlay.name = "ScrollEdgeOverlay"
	_scroll_overlay.configure(_scroll_camera, Rect2(camera_limits))
	add_child(_scroll_overlay)
	snap_camera()


## Scroll forzado: avanza la camara (tiempo del mundo), aplica el techo de carga
## y el borde que dana, y el aviso.
func _update_scroll(delta: float) -> void:
	_camera.global_position = _scroll_camera.update(global_position, WorldTime.scaled_delta(delta))
	_apply_scroll_limits(_scroll_camera)
	_scroll_overlay.advance(delta, global_position, global_position.y - get_hitbox_size().y)


## Techo de carga y borde que dana del scroll `cam` (Mundo 2 y la banda de la
## camara por secciones).
func _apply_scroll_limits(cam: ScrollCamera) -> void:
	if _warping:
		return
	var head: float = global_position.y - get_hitbox_size().y
	var ceiling: float = cam.ceiling_y()
	if head < ceiling:
		global_position.y += ceiling - head
		velocity.y = maxf(velocity.y, 0.0)
		head = ceiling
	if not is_dead() and not _facing_back and cam.touches_edge(global_position, head):
		_hit_scroll_edge(cam)


## Borde que dana (docs/propuesta-mundo-2.md §3.2): -edge_damage de Sync Rate
## (si no esta en la invulnerabilidad de un golpe), sin retroceso; reaparece en la
## tarjeta segura mas baja a la vista con edge_invulnerability_s. Si el golpe lo
## mata, muere como siempre (LevelRunner reaparece con el scroll de la seccion).
func _hit_scroll_edge(cam: ScrollCamera) -> void:
	var damaged: bool = _invulnerable_left <= 0.0
	if damaged:
		# x hazard_damage_scale del nivel (Kernel 1,5; 2026-11-10).
		GameState.apply_hazard_damage(cam.edge_damage)
		if is_dead():
			scroll_edge_hit.emit(true)
			EventBus.scroll_edge_hit.emit(true)
			return
	var at: Vector2 = cam.safe_point(global_position)
	global_position = at
	velocity = Vector2.ZERO
	_jump_buffer_left = 0.0
	_coyote_left = 0.0
	_cancel_laser()
	_end_laser_pose(false)
	stop_pulse_effect()
	set_pulse_area_active(false)
	if _state_name in [PlayerState.DASH, PlayerState.GROUND_POUND, PlayerState.PULSE, PlayerState.HURT]:
		change_state(PlayerState.IDLE)
	_invulnerable_left = maxf(_invulnerable_left, cam.edge_invulnerability_s)
	reset_idle_time()
	scroll_edge_hit.emit(damaged)
	EventBus.scroll_edge_hit.emit(damaged)


## Con la camara de torre, la coloca sin suavizado sobre Isak (al aparecer o
## tras moverlo a mano). Con la simple no hace nada (reset_smoothing basta).
func snap_camera() -> void:
	if _scroll_camera != null:
		_camera.global_position = _scroll_camera.snap(global_position)
		_camera.reset_smoothing()
		return
	if _section_camera != null:
		_camera.global_position = _section_camera.snap(global_position)
		_camera.reset_smoothing()
		return
	if _tower_camera == null:
		return
	_camera.global_position = _tower_camera.snap(global_position)
	_camera.reset_smoothing()


func _update_timers(delta: float) -> void:
	if input.jump_pressed:
		_jump_buffer_left = physics.jump_buffer_s
	else:
		_jump_buffer_left = maxf(_jump_buffer_left - delta, 0.0)
	_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	_dash_invulnerable_left = maxf(_dash_invulnerable_left - delta, 0.0)
	_temptation_hurt_pose_left = maxf(_temptation_hurt_pose_left - delta, 0.0)
	_temptation_hurt_blink_left = maxf(_temptation_hurt_blink_left - delta, 0.0)
	_dash_flash_time += delta


## Parpadeo mientras dura la invulnerabilidad tras un golpe (no al morir).
## Durante la invulnerabilidad del dash, parpadeo blanco suave (se aclara).
func _update_blink() -> void:
	var dim: bool = _invulnerable_left > 0.0 and not is_dead() \
			and fmod(_invulnerable_left, BLINK_PERIOD_S) < BLINK_PERIOD_S * 0.5
	# Golpe de la tentacion: el mismo parpadeo, sin la invulnerabilidad.
	if is_temptation_hurt_blinking() and fmod(_temptation_hurt_blink_left, BLINK_PERIOD_S) < BLINK_PERIOD_S * 0.5:
		dim = true
	_sprite.modulate.a = BLINK_ALPHA if dim else 1.0
	var flash: bool = _dash_invulnerable_left > 0.0 and not is_dead() \
			and fmod(_dash_flash_time * float(abilities.dash_visual.get("flash_hz", 16.0)), 1.0) < 0.5
	var gain: float = 1.0 + float(abilities.dash_visual.get("flash_gain", 0.35))
	_sprite.self_modulate = Color(gain, gain, gain) if flash else Color.WHITE


func _on_animation_finished() -> void:
	if _state_name != PlayerState.IDLE:
		return
	match _sprite.animation:
		ANIM_TERMINAL_INTRO:
			if _terminal_playing:
				play_animation(ANIM_TERMINAL_LOOP)
		ANIM_TERMINAL_OUTRO, ANIM_JUMP_LAND:
			if not _terminal_playing:
				play_animation(ANIM_IDLE)


func _update_coyote(delta: float) -> void:
	if is_on_floor():
		_coyote_left = physics.coyote_time_s
	else:
		_coyote_left = maxf(_coyote_left - delta, 0.0)


func _on_sync_rate_changed(new_value: float, _max_value: float) -> void:
	if new_value <= GameState.SYNC_RATE_MIN:
		die()
