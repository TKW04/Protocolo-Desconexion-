# Lista de sonidos: SFX, ambientes, música, voces y UI

**Actualizada el 2026-11-10.** Generada por `tools/gen_sound_list.py` desde `data/audio.json` (la fuente de verdad) y `assets/audio/`: no editar a mano (cambiar el script y regenerar). Hoja de cálculo con las mismas filas: `docs/lista-sonidos.csv`.

**223 IDs** en el juego (226 archivos contando variantes): **170 provisionales por script**, **53 sin archivo** (hoy en silencio), **0 finales**. Además, §5 lista 122 sonidos planeados que todavía no tienen ID (no suenan aunque se entreguen).

## 1. Guía para quien hace el audio

**Qué es esto.** La lista de todos los sonidos que el juego reproduce hoy, por zona. Cada fila es un **ID**: el juego lo busca por su nombre de archivo, así que **el nombre del archivo es el ID**. La columna «Estado» dice qué hay ahora: «Provisional (script)» = un pitido sintetizado de relleno que hay que sustituir; «Sin archivo» = hoy no suena nada (hueco ya conectado: en cuanto exista el archivo, suena); «Final» = ya entregado e integrado. La hoja `lista-sonidos.csv` tiene las mismas filas y una columna «Entregado» para ir marcando.

### Estilo acordado (decisiones del 2026-10-20)

- **Chiptune como base** (pulsos y triángulos, poco ruido blanco), ataques cortos, sin agudos estridentes. Lo «molesto» del mundo (notificaciones, alarmas) se sugiere con el ritmo y el timbre, no con volumen ni frecuencias agresivas. Nada por encima de ~8 kHz con energía alta en los sonidos que se repiten mucho.
- **Capas cálidas** (pads, cuerdas suaves, caja de música) **solo** en los Recuerdos (`mus_memory`, `sfx_memory_pickup`), en el **hub** (que es **solo ambiente, sin música**: `amb_hub`) y en los finales (aún sin hacer).
- **Metrónomo del 1-3:** `sfx_metronome_tick` es un **tic propio**, independiente de la música. La música **no** va sincronizada al compás (así la lectura del ritmo es fiable).
- **Eco cambia por acceso:** su blip tiene tres versiones, `vox_eco_blip_cache` (vuelta 1, servicial), `vox_eco_blip_kernel` (vuelta 2, más insistente) y `vox_eco_blip_raiz` (vuelta 3, seca y grave). En el juego nunca se dice «vuelta»: son los accesos Caché / Kernel / Raíz.
- **Nadie habla con voz:** los personajes solo hablan con texto; los `vox_*` son **blips** cortísimos (0,03 s) que suenan cada 2 letras. Varias alturas al azar las pone el juego (`pitch_random`); basta un archivo por blip.
- **Señales sonoras de accesibilidad** (columna «Accesibilidad»): avisan de algo que también se ve (ritmo, cuentas atrás, ataques a punto de salir). El jugador puede apagarlas («Señales sonoras de ritmo», activadas por defecto). Deben ser claras, cortas y reconocibles a la primera.
- **Pasos de Isak audibles** (`sfx_isak_step`, 4 variantes): muy suaves, se oyen miles de veces.
- **Tiempo del mundo:** los sonidos marcados «del mundo» bajan de tono (hasta ×0,75) cuando el Debug ralentiza el mundo. Que sigan sonando bien un poco más graves.

### Formato que espera el juego

- **Música y ambientes en bucle:** `.ogg` (**Ogg Vorbis**; Opus no funciona), estéreo, 44,1 kHz. El juego vuelve a empezar el archivo al terminar: **el final debe enlazar sin corte con el principio**, sin silencio al inicio ni al final.
- **Efectos, UI y blips:** `.wav` PCM de 16 bits (o `.ogg`), **mono**, 44,1 kHz, sin silencio delante (el sonido debe empezar en el primer milisegundo).
- **Volumen:** normalizado a una sonoridad parecida entre todos; picos por debajo de −1 dBFS. El volumen final de cada uno se ajusta en el juego (`volume_db`), así que no hace falta afinarlo a mano.
- **Nombres:** exactamente el ID, en minúsculas, más la extensión: `sfx_isak_jump.wav`, `mus_w2_level.ogg`. Las variantes llevan su sufijo: `sfx_isak_step_1.wav` … `sfx_isak_step_4.wav` (si se entrega solo `sfx_isak_step.wav`, sustituye a las cuatro). Si hay dos formatos con el mismo nombre gana `.ogg`, después `.wav`, después `.mp3`.
- **Duraciones:** la columna «Duración orientativa» es una guía, no una regla.

### Cómo probarlos en el juego (sin reexportar)

1. Junto a `Isak Fix.exe` (Windows) hay una carpeta **`audio/`**. Suelta ahí los archivos con su nombre de ID. **No hace falta reimportar nada:** el juego los carga al arrancar y **ganan** al sonido provisional que lleva dentro.
2. Si el juego ya está abierto, guarda el archivo y **vuelve a la ventana del juego**: relee la carpeta si cambió. Los bucles (música, ambientes) cambian al salir y volver a entrar del nivel o del hub; si algo no cambia, reinicia el juego.
3. Un archivo con un nombre que no es ningún ID se ignora (sale un aviso en el log). Un archivo que no se puede leer también avisa y suena el provisional. Log: `%APPDATA%\Godot\app_userdata\Isak Fix\logs\godot.log` (Windows) o `~/Library/Application Support/Godot/app_userdata/Isak Fix/logs/godot.log` (macOS).
4. En macOS la carpeta va dentro de la app: `Isak Fix.app/Contents/MacOS/audio/`. En el editor de Godot: `user://audio_override/`. La variable de entorno `ISAK_AUDIO_DIR` sustituye a las dos.

**La carpeta `audio/` es solo para probar.** Para que los sonidos queden dentro del juego, **mándanos los archivos** (un zip con los nombres de ID) y los integramos nosotros: van a `assets/audio/` del proyecto, Godot los importa y se quita el provisional. Después se marca el ID como «Final» en esta lista.

## 2. Limitaciones conocidas (para no perder trabajo)

- **Un solo bucle de fondo a la vez.** El `AudioManager` reproduce un único bucle de fondo (música o ambiente): suena el de mayor prioridad (recuerdo 30 > jefe 20 > música del nivel 10 > ambiente 0) con un fundido de 0,8 s. Consecuencias: el ambiente de un nivel (`amb_w2_feed`, `amb_w3_gallery`…) **solo se oye si falta la música de ese nivel**; y las capas **`mus_w6_layer_w1`-`w5` no suenan todavía** (no están conectadas: haría falta mezclar dos bucles a la vez). Si se hacen, que tengan el mismo tempo y largo que `mus_w6_level` para poder superponerlas cuando se cambie el sistema.
- **Sin volumen por zona:** la «capa de silencio» de la música del Mundo 4 cerca de las burbujas de amigos y la megafonía del Mundo 5 que sube con la tentación aún no se pueden hacer; la música suena igual en todo el nivel.
- **Sin efectos de bus:** no hay paso bajo en la pausa, ducking con los stingers ni distorsión con Sync bajo. El Debug solo baja el tono de los sonidos «del mundo».
- **El Mundo 1 no tiene música ni ambiente de nivel** (no hay ID: ver §5). Hoy el 1-1, el 1-2 y el 1-3 suenan sin fondo.
- **Isak e Isak Optimizado hablan sin blip** (no tienen entrada de blip).
- **Agitar se retiró** (2026-10-28): `sfx_gesture_shake` sigue en el catálogo pero no suena nunca.
- **Sonidos posicionales** (marcados «posicional» en «Disparo»): suenan desde la posición del objeto en pantalla (paneo y distancia los pone el juego). Entregarlos en mono.
- El archivo externo de la carpeta `audio/` se carga **sin bucle propio**: el bucle lo hace el juego (no hace falta marcar puntos de bucle en el WAV; se ignoran).

## 3. Resumen por zona

| Zona | IDs | Provisional | Sin archivo | Final |
|---|---|---|---|---|
| Isak: movimiento, habilidades y combos (todos los mundos) | 18 | 14 | 4 | 0 |
| Daño, vidas y game over | 6 | 1 | 5 | 0 |
| Recogibles y objetos comunes | 7 | 3 | 4 | 0 |
| Eco, ayudas y voces (blips de texto) | 9 | 6 | 3 | 0 |
| UI y menús | 3 | 3 | 0 | 0 |
| Hub | 19 | 15 | 4 | 0 |
| Mundo 1 «Notificaciones» (1-1, 1-2, 1-3) | 12 | 8 | 4 | 0 |
| Jefe del Mundo 1: Alerta Mayor | 10 | 0 | 10 | 0 |
| Jefes: sonidos comunes | 6 | 0 | 6 | 0 |
| Mundo 2 «El Feed» (2-1, 2-2, 2-3) | 14 | 14 | 0 | 0 |
| Jefe del Mundo 2: Autoplay | 14 | 6 | 8 | 0 |
| Mundo 3 «La Vitrina» (3-1, 3-2, 3-3) | 16 | 16 | 0 | 0 |
| Jefe del Mundo 3: La Curadora | 4 | 4 | 0 | 0 |
| Mundo 4 «El Chat» (4-1, 4-2, 4-3) | 18 | 18 | 0 | 0 |
| Jefe del Mundo 4: El Visto | 6 | 6 | 0 | 0 |
| Mundo 5 «La Tienda» (5-1, 5-2, 5-3) | 18 | 18 | 0 | 0 |
| Jefe del Mundo 5: El Vendedor | 6 | 6 | 0 | 0 |
| Mundo 6 «La Nube» (6-1, 6-2, 6-3) y Modo Avión | 16 | 16 | 0 | 0 |
| Jefe del Mundo 6: Nodo Maestro | 9 | 9 | 0 | 0 |
| Jefe final: Isak Optimizado (Caché) | 7 | 7 | 0 | 0 |
| Música y stingers comunes (recuerdos, Eco, fin de nivel) | 5 | 0 | 5 | 0 |
| **Total** | **223** | **170** | **53** | **0** |

## 4. Lista por zona

Columnas: archivo esperado (nombre = ID), ruta en el proyecto (para probar: carpeta `audio/` junto al ejecutable), bus, tipo, dónde y cuándo suena, duración orientativa, estado, si es señal de accesibilidad, si sigue el tiempo del mundo y qué lo dispara en el código.

### Isak: movimiento, habilidades y combos (todos los mundos)

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `sfx_isak_step` | sfx_isak_step_1.wav, sfx_isak_step_2.wav, sfx_isak_step_3.wav, sfx_isak_step_4.wav (o .ogg) (4 variantes) | assets/audio/ | World | Efecto | Pasos de Isak al andar o correr (cuadros de contacto, solo en el suelo; también en el hub). 4 variantes; muy suaves: se oyen miles de veces | 0,05-0,1 s | Provisional (script) |  | del mundo (el Debug baja el tono) | pasos de Isak (run, walk) |
| `sfx_isak_jump` | sfx_isak_jump.wav (o .ogg) | assets/audio/ | World | Efecto | Isak salta | 0,1-0,15 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Isak.state_changed [1=jump] |
| `sfx_isak_land` | sfx_isak_land.wav (o .ogg) | assets/audio/ | World | Efecto | Isak aterriza tras un salto o una caída | 0,1 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Isak.state_changed [0=fall\|jump, 1=idle\|run] |
| `sfx_isak_pulse` | sfx_isak_pulse.wav (o .ogg) | assets/audio/ | World | Efecto | Pulso de datos (G / X), la acción más usada: cálido, nada agresivo | 0,25-0,35 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.pulse_fired |
| `sfx_isak_laser_fire` | sfx_isak_laser_fire.wav (o .ogg) | assets/audio/ | World | Efecto | Disparo del láser (F / gatillo izquierdo) | 0,2-0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.laser_fired |
| `sfx_laser_denied` | sfx_laser_denied.wav (o .ogg) | assets/audio/ | World | Efecto | Láser sin energía o en enfriamiento («clic» sordo); en el hub, también cuando una comprobación del acertijo «Actualización» se rechaza | 0,1 s | Sin archivo |  | del mundo (el Debug baja el tono) | EventBus.laser_denied; UpdateCheck.rejected (posicional) |
| `sfx_isak_dash` | sfx_isak_dash.wav (o .ogg) | assets/audio/ | World | Efecto | Deslizar (dash, L / B), desde el 1-3: barrido de datos rápido | 0,2-0,25 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.dash_started |
| `sfx_dash_denied` | sfx_dash_denied.wav (o .ogg) | assets/audio/ | World | Efecto | El dash no sale (sin energía, enfriamiento o con el Debug); familia de sfx_laser_denied | 0,1 s | Sin archivo |  | del mundo (el Debug baja el tono) | EventBus.dash_denied |
| `sfx_debug_on` | sfx_debug_on.wav (o .ogg) | assets/audio/ | World | Efecto | Se activa el Debug (mantener K), desde el 1-2: filtro que se abre | 0,4 s | Sin archivo |  | real | EventBus.debug_mode_changed [0=True] |
| `sfx_debug_off` | sfx_debug_off.wav (o .ogg) | assets/audio/ | World | Efecto | Se apaga el Debug (inverso del anterior) | 0,3 s | Sin archivo |  | real | EventBus.debug_mode_changed [0=False] |
| `sfx_gesture_ground_pound` | sfx_gesture_ground_pound.wav (o .ogg) | assets/audio/ | World | Efecto | Golpe al suelo (mantener abajo) al tocar el suelo: impacto + onda; se obtiene en el 2-2 | 0,3-0,4 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.ground_pound_landed |
| `sfx_gesture_pinch` | sfx_gesture_pinch.wav (o .ogg) | assets/audio/ | World | Efecto | Comprimir (I / RB): Isak se encoge; se obtiene en el 3-2 | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.compress_changed [0=True] |
| `sfx_gesture_unpinch` | sfx_gesture_unpinch.wav (o .ogg) | assets/audio/ | World | Efecto | Isak recupera su tamaño al dejar de comprimir | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.compress_changed [0=False] |
| `sfx_gesture_shake` | sfx_gesture_shake.wav (o .ogg) | assets/audio/ | World | Efecto | Agitar (onda que aturde). SIN USO: Agitar se retiró el 2026-10-28; no hace falta hacerlo | 0,35 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.shockwave_fired |
| `sfx_combo_ram` | sfx_combo_ram.wav (o .ogg) | assets/audio/ | World | Efecto | Combinación Embestida (Deslizar + abajo, en el aire): rompe persianas; desde el 5-2 | 0,35 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.combo_started [0=combo_ram] |
| `sfx_combo_edge` | sfx_combo_edge.wav (o .ogg) | assets/audio/ | World | Efecto | Combinación Filo (Comprimir + Deslizar): cruza ranuras de precios | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.combo_started [0=combo_edge] |
| `sfx_combo_quake` | sfx_combo_quake.wav (o .ogg) | assets/audio/ | World | Efecto | Combinación Sismo (Comprimir + abajo): onda por todo el suelo visible | 0,5 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.combo_started [0=combo_quake] |
| `sfx_combo_denied` | sfx_combo_denied.wav (o .ogg) | assets/audio/ | World | Efecto | Una Combinación que no sale (sin energía, en el suelo…) | 0,15 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.combo_denied |

### Daño, vidas y game over

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `sfx_isak_hurt` | sfx_isak_hurt.wav (o .ogg) | assets/audio/ | World | Efecto | Isak recibe daño (también el tirón con daño de la tentación del Mundo 5): glitch corto, nunca un grito | 0,25 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Isak.hurt; Isak.temptation_hurt |
| `sfx_isak_death` | sfx_isak_death.wav (o .ogg) | assets/audio/ | World | Efecto | Isak muere: se pixela y sube en líneas de código; triste, no dramático | 1,2-1,6 s | Sin archivo |  | real | EventBus.player_died |
| `sfx_life_lost` | sfx_life_lost.wav (o .ogg) | assets/audio/ | UI | Efecto | Se pierde una vida (un mini teléfono del HUD se apaga) | 0,4 s | Sin archivo |  | real | EventBus.life_lost |
| `sfx_respawn` | sfx_respawn.wav (o .ogg) | assets/audio/ | World | Efecto | Isak reaparece en el punto de sincronización | 0,5-1 s | Sin archivo |  | real | EventBus.player_respawned [1=True] |
| `sfx_low_sync_alarm` | sfx_low_sync_alarm.wav (o .ogg) | assets/audio/ | World | Efecto | El Sync Rate (vida) baja del 20 %: latido digital suave, una vez | 0,5-1 s | Sin archivo |  | real | EventBus.low_sync_changed [0=True] |
| `sfx_rollback` | sfx_rollback.wav (o .ogg) | assets/audio/ | World | Efecto | Game over: al llegar al hub Eco aplica el rollback (datos que se rebobinan) | 1-1,5 s | Sin archivo |  | real | EventBus.rollback_applied |

### Recogibles y objetos comunes

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `sfx_checkpoint` | sfx_checkpoint.wav (o .ogg) | assets/audio/ | World | Efecto | Punto de sincronización activado: acorde suave y reconocible | 0,5 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.checkpoint_activated |
| `sfx_attention_point` | sfx_attention_point.wav (o .ogg) | assets/audio/ | World | Efecto | Recoger un punto de atención (la moneda del juego) | 0,15 s | Provisional (script) |  | del mundo (el Debug baja el tono) | AttentionPoint.collected |
| `sfx_recharge_pickup` | sfx_recharge_pickup.wav (o .ogg) | assets/audio/ | World | Efecto | Recoger un drop de energía o de Sync | 0,2 s | Sin archivo |  | del mundo (el Debug baja el tono) | EventBus.recharge_collected |
| `sfx_ability_pickup` | sfx_ability_pickup.wav (o .ogg) | assets/audio/ | World | Efecto | Recoger el chip de una habilidad (láser en el 1-1, Debug en el 1-2) | 0,3 s | Sin archivo |  | real | AbilityPickup.collected |
| `sfx_extra_life_pickup` | sfx_extra_life_pickup.wav (o .ogg) | assets/audio/ | World | Efecto | Recoger una vida extra (secretos) | 0,6 s | Sin archivo |  | real | EventBus.extra_life_collected |
| `sfx_memory_pickup` | sfx_memory_pickup.wav (o .ogg) | assets/audio/ | World | Efecto | Recoger un mensaje de secreto (sobre de Mamá o del Abuelito) o el sobre sellado del Nodo Maestro: cálido, caja de música | 0,8 s | Provisional (script) |  | real | EventBus.memory_obtained |
| `sfx_exit_terminal` | sfx_exit_terminal.wav (o .ogg) | assets/audio/ | World | Efecto | Terminal de salida activada con el pulso (fin de cada nivel) | 0,6 s | Sin archivo |  | del mundo (el Debug baja el tono) | ExitTerminal.activated |

### Eco, ayudas y voces (blips de texto)

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `sfx_eco_line` | sfx_eco_line.wav (o .ogg) | assets/audio/ | Voice | Efecto | Llega una línea de Eco a su cuadro de texto: notificación amable, casi demasiado pulida | 0,3 s | Sin archivo |  | real | EventBus.eco_line_started |
| `sfx_help_learned` | sfx_help_learned.wav (o .ogg) | assets/audio/ | UI | Efecto | Ayuda con Q aprendida: ficha nueva del álbum («página» + nota) | 0,3 s | Sin archivo |  | real | EventBus.help_learned |
| `vox_eco_blip_cache` | vox_eco_blip_cache.wav (o .ogg) | assets/audio/ | Voice | Blip de texto | Blip de máquina de escribir de Eco en acceso Caché (vuelta 1): servicial, limpio. Uno cada 2 letras | 0,03 s | Provisional (script) |  | real | blip de eco (por defecto), acceso Caché; blip de eco, acceso Caché |
| `vox_eco_blip_kernel` | vox_eco_blip_kernel.wav (o .ogg) | assets/audio/ | Voice | Blip de texto | Blip de Eco en acceso Kernel (vuelta 2): más insistente | 0,03 s | Provisional (script) |  | real | blip de eco (por defecto), acceso Kernel; blip de eco, acceso Kernel |
| `vox_eco_blip_raiz` | vox_eco_blip_raiz.wav (o .ogg) | assets/audio/ | Voice | Blip de texto | Blip de Eco en acceso Raíz (vuelta 3): seco, más grave | 0,03 s | Provisional (script) |  | real | blip de eco (por defecto), acceso Raíz; blip de eco, acceso Raíz |
| `vox_calc_blip` | vox_calc_blip.wav (o .ogg) | assets/audio/ | Voice | Blip de texto | Blip de Calc (cuadro LCD): pitido de calculadora | 0,03 s | Provisional (script) |  | real | blip de calc |
| `vox_notas_blip` | vox_notas_blip.wav (o .ogg) | assets/audio/ | Voice | Blip de texto | Blip de Notas: lápiz o papel suave | 0,03 s | Provisional (script) |  | real | blip de notas |
| `vox_papelera_blip` | vox_papelera_blip.wav (o .ogg) | assets/audio/ | Voice | Blip de texto | Blip de la Papelera (hub y 4-2): grave, melancólica y cálida | 0,03-0,04 s | Provisional (script) |  | real | blip de papelera |
| `vox_boss_eco_filter` | vox_boss_eco_filter.wav (o .ogg) | assets/audio/ | Voice | Blip de texto | Blip de Eco cuando habla a través de un jefe (su blip con el filtro del jefe) | 0,03 s | Sin archivo |  | real | blip de eco_boss |

### UI y menús

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `ui_move` | ui_move.wav (o .ogg) | assets/audio/ | UI | Efecto de UI | Mover el cursor en el menú de pausa y en la tienda de Calc; no debe saturar al mantener | 0,05 s | Provisional (script) |  | real | PauseMenu.ui_feedback [0=move]; CalcPanel.ui_feedback [0=move] |
| `ui_confirm` | ui_confirm.wav (o .ogg) | assets/audio/ | UI | Efecto de UI | Aceptar en los menús; también al abrir el menú de pausa | 0,1 s | Provisional (script) |  | real | EventBus.pause_menu_opened; PauseMenu.ui_feedback [0=confirm]; CalcPanel.ui_feedback [0=confirm] |
| `ui_back` | ui_back.wav (o .ogg) | assets/audio/ | UI | Efecto de UI | Volver o cancelar; también al cerrar el menú de pausa | 0,1 s | Provisional (script) |  | real | EventBus.pause_menu_closed; PauseMenu.ui_feedback [0=back]; CalcPanel.ui_feedback [0=back] |

### Hub

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `amb_hub` | amb_hub.ogg | assets/audio/ | Ambience | Ambiente (bucle) | Ambiente del hub (el hub NO lleva música, por diseño): aire de cuarto y un zumbido mínimo; aquí sí caben capas cálidas | bucle 30-60 s | Provisional (script) |  | real | fondo de HubRoom (prioridad 0) |
| `sfx_save_game` | sfx_save_game.wav (o .ogg) | assets/audio/ | UI | Efecto | Guardar en Notas: tranquilizador y cálido | 0,6 s | Sin archivo |  | real | EventBus.game_saved |
| `sfx_calc_purchase` | sfx_calc_purchase.wav (o .ogg) | assets/audio/ | UI | Efecto | Comprar una mejora en la tienda de Calc: caja registradora honesta (contraste con la del Mundo 5) | 0,5 s | Sin archivo |  | real | EventBus.upgrade_purchased |
| `sfx_trash_recover` | sfx_trash_recover.wav (o .ogg) | assets/audio/ | UI | Efecto | Recuperar lo de la Papelera tras un game over: «restaurar» cálido | 0,8 s | Sin archivo |  | real | EventBus.trash_recovered |
| `sfx_hub_wallpaper_piece` | sfx_hub_wallpaper_piece.wav (o .ogg) | assets/audio/ | UI | Efecto | Se enciende una pieza de la foto del fondo del hub al volver tras vencer a un jefe | 1,5 s | Sin archivo |  | real | HubRoom.wallpaper_piece_lit |
| `sfx_hub_update_check` | sfx_hub_update_check.wav (o .ogg) | assets/audio/ | World | Efecto | Acertijo «Actualización del sistema» (página 2): una comprobación V1 / V2 / V3 superada | 0,25 s | Provisional (script) |  | del mundo (el Debug baja el tono) | UpdateCheck.completed (posicional) |
| `sfx_hub_install_bar` | sfx_hub_install_bar.wav (o .ogg) | assets/audio/ | UI | Efecto | Barra de instalación de la actualización del hub | 3 s | Provisional (script) |  | real | HubUpdateInstall.step_changed [0=1] |
| `sfx_hub_install` | sfx_hub_install.wav (o .ogg) | assets/audio/ | UI | Efecto | Instalación terminada (destello) | 0,7 s | Provisional (script) |  | real | HubUpdateInstall.step_changed [0=2] |
| `sfx_hub_page_slide` | sfx_hub_page_slide.wav (o .ogg) | assets/audio/ | UI | Efecto | Cambio de página del hub (la cámara se desliza) | 0,3 s | Provisional (script) |  | real | HubRoom.page_changed |
| `sfx_hub_folder_locked` | sfx_hub_folder_locked.wav (o .ogg) | assets/audio/ | UI | Efecto | Carpeta de mundo bloqueada («Sin descargar») | 0,15 s | Provisional (script) |  | real | FolderStation.locked_shown (posicional) |
| `sfx_hub_photo_complete` | sfx_hub_photo_complete.wav (o .ogg) | assets/audio/ | UI | Efecto | La foto del fondo del hub queda completa (tras vencer a El Vendedor) | 1 s | Provisional (script) |  | real | HubRoom.wallpaper_completed |
| `sfx_hub_lock_open` | sfx_hub_lock_open.wav (o .ogg) | assets/audio/ | UI | Efecto | Se abre el candado de la carpeta del Mundo 6 | 0,5 s | Provisional (script) |  | real | FolderStation.lock_opened |
| `sfx_hub_memory_blink_1` | sfx_hub_memory_blink_1.wav (o .ogg) | assets/audio/ | UI | Efecto | Revelación del jefe final: parpadea la pieza 1 (cian) de la foto; una nota del tema del Mundo 1 | 0,15-0,3 s | Provisional (script) |  | real | HubFinalReveal.piece_blinked [0=1] |
| `sfx_hub_memory_blink_2` | sfx_hub_memory_blink_2.wav (o .ogg) | assets/audio/ | UI | Efecto | Revelación del jefe final: pieza 2 (ámbar); una nota del tema del Mundo 2 | 0,15-0,3 s | Provisional (script) |  | real | HubFinalReveal.piece_blinked [0=2] |
| `sfx_hub_memory_blink_3` | sfx_hub_memory_blink_3.wav (o .ogg) | assets/audio/ | UI | Efecto | Revelación del jefe final: pieza 3 (verde ácido); una nota del tema del Mundo 3 | 0,15-0,3 s | Provisional (script) |  | real | HubFinalReveal.piece_blinked [0=3] |
| `sfx_hub_memory_blink_4` | sfx_hub_memory_blink_4.wav (o .ogg) | assets/audio/ | UI | Efecto | Revelación del jefe final: pieza 4 (coral); una nota del tema del Mundo 4 | 0,15-0,3 s | Provisional (script) |  | real | HubFinalReveal.piece_blinked [0=4] |
| `sfx_hub_memory_blink_5` | sfx_hub_memory_blink_5.wav (o .ogg) | assets/audio/ | UI | Efecto | Revelación del jefe final: pieza 5 (blanco); una nota del tema del Mundo 5 | 0,15-0,3 s | Provisional (script) |  | real | HubFinalReveal.piece_blinked [0=5] |
| `sfx_hub_mirror_rise` | sfx_hub_mirror_rise.wav (o .ogg) | assets/audio/ | UI | Efecto | Revelación del jefe final: sube el espejo en la página 1 | 1,2 s | Provisional (script) |  | real | HubFinalReveal.mirror_risen |
| `sfx_hub_mirror_enter` | sfx_hub_mirror_enter.wav (o .ogg) | assets/audio/ | UI | Efecto | Entrar por el espejo hacia el jefe final | 0,6 s | Provisional (script) |  | real | MirrorPanel.enter_chosen |

### Mundo 1 «Notificaciones» (1-1, 1-2, 1-3)

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `sfx_dnd_switch` | sfx_dnd_switch.wav (o .ogg) | assets/audio/ | World | Efecto | Interruptor «No molestar» del 1-3 (da Deslizar). Suena también con los que heredan de él: reproductor de pausa (2-2), «Recortar» (3-2), «¿Deshacer escritura?» (4-2) | 0,5 s | Provisional (script) |  | del mundo (el Debug baja el tono) | DndSwitch.switched_on [1=True] |
| `sfx_metronome_tick` | sfx_metronome_tick.wav (o .ogg) | assets/audio/ | World | Efecto | Tic del metrónomo (vibración del celular) en cada compás del Tramo 2 y del túnel de alarmas del 1-3 y de la fase 3 de Alerta Mayor. Tic propio: NO va sincronizado con la música | 0,08 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | RhythmZone.beat |
| `sfx_metronome_speedup` | sfx_metronome_speedup.wav (o .ogg) | assets/audio/ | World | Efecto | El compás del metrónomo se acelera (doble vibración) | 0,3 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | RhythmZone.tempo_changed |
| `sfx_blink_warn` | sfx_blink_warn.wav (o .ogg) | assets/audio/ | World | Efecto | Plataforma que parpadea a punto de apagarse (1-3 y Alerta Mayor): 3 pitidos descendentes suaves | 0,75 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | BlinkPlatform.warning_started |
| `sfx_pulse_hit_enemy` | sfx_pulse_hit_enemy.wav (o .ogg) | assets/audio/ | World | Efecto | El pulso aturde a una Burbuja de alerta o a un punto rojo (chispa + «tilín») | 0,2 s | Sin archivo |  | del mundo (el Debug baja el tono) | AlertBubble.stunned (posicional); NotificationBadge.stunned (posicional) |
| `sfx_enemy_popped` | sfx_enemy_popped.wav (o .ogg) | assets/audio/ | World | Efecto | Burbuja o punto rojo derrotado: notificación que se descarta («pop») | 0,3 s | Sin archivo |  | del mundo (el Debug baja el tono) | AlertBubble.popped (posicional); NotificationBadge.popped (posicional) |
| `sfx_banner_warn` | sfx_banner_warn.wav (o .ogg) | assets/audio/ | World | Efecto | Banner de spam a punto de barrer su pasillo (1-2, 1-3 y Alerta Mayor) | 0,4-0,6 s | Sin archivo |  | del mundo (el Debug baja el tono) | SpamBanner.state_changed [1=warn] (posicional) |
| `sfx_alarm_bell_warn` | sfx_alarm_bell_warn.wav (o .ogg) | assets/audio/ | World | Efecto | Campana de alarma del túnel del 1-3 a punto de sonar (temblor metálico suave) | 0,3 s | Sin archivo |  | del mundo (el Debug baja el tono) | AlarmBell.state_changed [1=warn] (posicional) |
| `sfx_alarm_bell_wave` | sfx_alarm_bell_wave.wav (o .ogg) | assets/audio/ | World | Efecto | Onda de la campana que baja hasta el suelo (campana amortiguada, no estridente) | 0,5 s | Provisional (script) |  | del mundo (el Debug baja el tono) | AlarmBell.state_changed [1=wave] (posicional) |
| `sfx_warning_aim` | sfx_warning_aim.wav (o .ogg) | assets/audio/ | World | Efecto | Aviso (Kernel): ve a Isak y su mira empieza a seguirlo (zumbido fino que sube) | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | WarningSign.aim_started (posicional) |
| `sfx_warning_lock` | sfx_warning_lock.wav (o .ogg) | assets/audio/ | World | Efecto | Aviso (Kernel): la mira se bloquea, va a disparar (pitido doble de alarma) | 0,35 s | Provisional (script) |  | del mundo (el Debug baja el tono) | WarningSign.aim_locked (posicional) |
| `sfx_warning_fire` | sfx_warning_fire.wav (o .ogg) | assets/audio/ | World | Efecto | Aviso (Kernel): dispara el rayo (chasquido eléctrico seco) | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | WarningSign.fired (posicional) |

### Jefe del Mundo 1: Alerta Mayor

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `sfx_boss1_intro` | sfx_boss1_intro.wav (o .ogg) | assets/audio/ | World | Efecto | Aparece Alerta Mayor (un «99+» que se infla) | 1,5 s | Sin archivo |  | del mundo (el Debug baja el tono) | EventBus.boss_started [0=alert_major] |
| `sfx_boss1_launch` | sfx_boss1_launch.wav (o .ogg) | assets/audio/ | World | Efecto | Alerta Mayor lanza Burbujas o hace un barrido (fase 1) | 0,4 s | Sin archivo |  | del mundo (el Debug baja el tono) | AlertMajor.attack_started [0=spit]; AlertMajor.attack_started [0=sweep] |
| `sfx_boss1_popup_storm` | sfx_boss1_popup_storm.wav (o .ogg) | assets/audio/ | World | Efecto | Lluvia de pop-ups (fase 2) | 0,6 s | Sin archivo |  | del mundo (el Debug baja el tono) | AlertMajor.attack_started [0=popup] |
| `sfx_boss1_clones` | sfx_boss1_clones.wav (o .ogg) | assets/audio/ | World | Efecto | Copias del jefe al compás (fase 3) | 0,6 s | Sin archivo |  | del mundo (el Debug baja el tono) | AlertMajor.attack_started [0=clones] |
| `sfx_boss1_kernel_mode` | sfx_boss1_kernel_mode.wav (o .ogg) | assets/audio/ | World | Efecto | Kernel: Alerta Mayor entra en «Modo Kernel» (cuarta fase; glitch con una alarma grave que se corta) | 1,0-1,5 s | Sin archivo |  | real | AlertMajor.attack_started [0=kernel_mode] |
| `sfx_boss1_summon` | sfx_boss1_summon.wav (o .ogg) | assets/audio/ | World | Efecto | Kernel: Alerta Mayor suelta un Aviso (fase 2; «pop» de notificación con un eco metálico) | 0,4 s | Sin archivo |  | del mundo (el Debug baja el tono) | AlertMajor.attack_started [0=summon] |
| `sfx_boss1_corrupt_tick` | sfx_boss1_corrupt_tick.wav (o .ogg) | assets/audio/ | World | Efecto | Kernel: cuenta atrás de la arena corrupta (3, 2, 1; tic seco, un poco más agudo en el 1) | 0,1 s | Sin archivo |  | del mundo (el Debug baja el tono) | AlertMajorKernel.countdown_tick |
| `sfx_boss1_corrupt` | sfx_boss1_corrupt.wav (o .ogg) | assets/audio/ | World | Efecto | Kernel: el suelo o la plataforma marcados se corrompen y dañan (chisporroteo de interferencia) | 0,5 s | Sin archivo |  | del mundo (el Debug baja el tono) | AlertMajor.attack_started [0=corrupt] |
| `amb_boss1_lockscreen` | amb_boss1_lockscreen.ogg | assets/audio/ | Ambience | Ambiente (bucle) | Ambiente de la arena «Pantalla de bloqueo»: relojes y notificaciones flotando; suena en la intro hasta que entra mus_boss1 | bucle 20-40 s | Sin archivo |  | real | fondo de AlertMajor (prioridad 0) |
| `mus_boss1` | mus_boss1.ogg | assets/audio/ | Music | Música en bucle | Música de Alerta Mayor, de la fase 1 al golpe final | bucle 60-120 s | Sin archivo |  | real | fondo de BossMusic (prioridad 20) |

### Jefes: sonidos comunes

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `sfx_boss_phase_change` | sfx_boss_phase_change.wav (o .ogg) | assets/audio/ | World | Efecto | Cambio de fase de cualquier jefe | 1 s | Sin archivo |  | real | EventBus.boss_phase_changed |
| `sfx_boss_defeat` | sfx_boss_defeat.wav (o .ogg) | assets/audio/ | World | Efecto | Jefe vencido: se desarma en píxeles | 2-3 s | Sin archivo |  | real | EventBus.boss_defeated |
| `sfx_weak_point_hit` | sfx_weak_point_hit.wav (o .ogg) | assets/audio/ | World | Efecto | Golpe al punto débil de un jefe: satisfactorio | 0,3 s | Sin archivo |  | del mundo (el Debug baja el tono) | EventBus.boss_weak_point_hit |
| `sfx_weak_point_mark` | sfx_weak_point_mark.wav (o .ogg) | assets/audio/ | World | Efecto | El pulso marca el núcleo del jefe (o refresca la marca) | 0,3 s | Sin archivo |  | del mundo (el Debug baja el tono) | WeakPoint.marked |
| `sfx_weak_point_mark_warn` | sfx_weak_point_mark_warn.wav (o .ogg) | assets/audio/ | World | Efecto | La marca está a punto de caducar (último segundo) | 1 s | Sin archivo |  | del mundo (el Debug baja el tono) | WeakPoint.mark_warning |
| `sfx_weak_point_mark_end` | sfx_weak_point_mark_end.wav (o .ogg) | assets/audio/ | World | Efecto | La marca caduca y el núcleo se oculta | 0,2 s | Sin archivo |  | del mundo (el Debug baja el tono) | WeakPoint.mark_expired |

### Mundo 2 «El Feed» (2-1, 2-2, 2-3)

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `sfx_w2_autoplay_start` | sfx_w2_autoplay_start.wav (o .ogg) | assets/audio/ | World | Efecto | Un video en autoplay empieza su clip (aviso del ataque) | 0,1-0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | AutoplayVideo.clip_started (posicional) |
| `sfx_w2_card_crack` | sfx_w2_card_crack.wav (o .ogg) | assets/audio/ | World | Efecto | Tarjeta frágil pisada: empieza a romperse | 0,1-0,15 s | Provisional (script) |  | del mundo (el Debug baja el tono) | FragileCard.countdown_started (posicional) |
| `sfx_w2_card_break` | sfx_w2_card_break.wav (o .ogg) | assets/audio/ | World | Efecto | La tarjeta frágil cae o la rompe el golpe al suelo | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | FragileCard.fell (posicional); FragileCard.broken_by_pound (posicional) |
| `sfx_w2_story_timer` | sfx_w2_story_timer.wav (o .ogg) | assets/audio/ | World | Efecto | Historia (plataforma) a punto de desaparecer: contador rápido | 0,15-0,2 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | StoryCard.warning_started |
| `sfx_w2_clone_spawn` | sfx_w2_clone_spawn.wav (o .ogg) | assets/audio/ | World | Efecto | «Un video más»: nace un clon | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | CloneZone.clone_spawned |
| `sfx_w2_commenter_spit` | sfx_w2_commenter_spit.wav (o .ogg) | assets/audio/ | World | Efecto | El Comentarista escupe su bocadillo de texto | 0,15 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Commenter.spat (posicional) |
| `sfx_w2_scroll_speed` | sfx_w2_scroll_speed.wav (o .ogg) | assets/audio/ | World | Efecto | Aviso de que el scroll forzado cambia de velocidad o se invierte | 0,2 s | Provisional (script) | Sí (señal sonora de ritmo) | real | ScrollEdgeOverlay.speed_warning |
| `sfx_w2_clock_skip` | sfx_w2_clock_skip.wav (o .ogg) | assets/audio/ | UI | Efecto | El reloj del HUD salta una hora (inquietante, sutil) | 0,3 s | Provisional (script) |  | real | HudClock.skipped |
| `sfx_w2_edge_hit` | sfx_w2_edge_hit.wav (o .ogg) | assets/audio/ | World | Efecto | Isak toca el borde del scroll (pierde Sync y vuelve a una tarjeta segura) | 0,25 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.scroll_edge_hit |
| `sfx_w2_loop_wrap` | sfx_w2_loop_wrap.wav (o .ogg) | assets/audio/ | World | Efecto | La sección en bucle se repite («Solo uno más») | 0,35 s | Provisional (script) |  | real | EventBus.loop_wrapped |
| `sfx_w2_loading_wall_crack` | sfx_w2_loading_wall_crack.wav (o .ogg) | assets/audio/ | World | Efecto | Muro «Cargando más…»: cada golpe al suelo cercano lo agrieta, y al romperse | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | LoadingWall.segment_filled (posicional); LoadingWall.broken (posicional) |
| `sfx_w2_pause_player` | sfx_w2_pause_player.wav (o .ogg) | assets/audio/ | World | Efecto | Reproductor con el botón de pausa (2-2): da el golpe al suelo | 0,4 s | Provisional (script) |  | del mundo (el Debug baja el tono) | PausePlayer.switched_on [1=True] |
| `amb_w2_feed` | amb_w2_feed.ogg | assets/audio/ | Ambience | Ambiente (bucle) | Ambiente del feed: rumor de videos superpuestos. De reserva: solo suena si falta mus_w2_level | bucle 20-40 s | Provisional (script) |  | real | fondo de ScrollEdgeOverlay (prioridad 0) |
| `mus_w2_level` | mus_w2_level.ogg | assets/audio/ | Music | Música en bucle | Música de los niveles 2-1, 2-2 y 2-3 (bucles cortos que se aceleran) | bucle 60-120 s | Provisional (script) |  | real | fondo de ScrollEdgeOverlay (prioridad 10) |

### Jefe del Mundo 2: Autoplay

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `mus_boss2` | mus_boss2.ogg | assets/audio/ | Music | Música en bucle | Música de Autoplay (fragmentos mezclados) | bucle 60-120 s | Provisional (script) |  | real | fondo de AutoplayMusic (prioridad 20) |
| `sfx_boss2_intro` | sfx_boss2_intro.wav (o .ogg) | assets/audio/ | World | Efecto | Aparece Autoplay | 0,5 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.boss_started [0=autoplay] |
| `sfx_boss2_clip_preview` | sfx_boss2_clip_preview.wav (o .ogg) | assets/audio/ | World | Efecto | Miniatura del clip antes de cada ataque (ola, rayos, barrido, cuenta) | 0,1 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Autoplay.attack_started [0=wave\|rays\|sweep_high\|countdown_shots\|expire\|rec\|upload] |
| `sfx_boss2_countdown` | sfx_boss2_countdown.wav (o .ogg) | assets/audio/ | World | Efecto | Tic de la «Cuenta atrás» de la fase 2 | 0,1 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | Autoplay.countdown_tick |
| `sfx_boss2_pause` | sfx_boss2_pause.wav (o .ogg) | assets/audio/ | World | Efecto | El golpe al suelo sobre el cabezal pausa a Autoplay | 0,25 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Autoplay.pause_changed [0=True] |
| `sfx_boss2_resume` | sfx_boss2_resume.wav (o .ogg) | assets/audio/ | World | Efecto | Autoplay vuelve a reproducir | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Autoplay.pause_changed [0=False] |
| `sfx_boss2_kernel_mode` | sfx_boss2_kernel_mode.wav (o .ogg) | assets/audio/ | World | Efecto | Kernel: Autoplay entra en «Modo Kernel» (cuarta fase; glitch de video que se rebobina y se corta) | 1,0-1,5 s | Sin archivo |  | real | Autoplay.attack_started [0=kernel_mode] |
| `sfx_boss2_story_warn` | sfx_boss2_story_warn.wav (o .ogg) | assets/audio/ | World | Efecto | Kernel: una Historia de la barra empieza a caducar (el anillo se vacía; «tic» suave de temporizador de Historia) | 0,3 s | Sin archivo |  | del mundo (el Debug baja el tono) | Autoplay.attack_started [0=expire_warn] |
| `sfx_boss2_story_expire` | sfx_boss2_story_expire.wav (o .ogg) | assets/audio/ | World | Efecto | Kernel: la Historia caduca y desaparece de la barra (chasquido de tarjeta que se cierra) | 0,25 s | Sin archivo |  | del mundo (el Debug baja el tono) | Autoplay.attack_started [0=expire] |
| `sfx_boss2_rec` | sfx_boss2_rec.wav (o .ogg) | assets/audio/ | World | Efecto | Kernel: la pantalla empieza a grabar a Isak (clic de REC con un pitido corto) | 0,3 s | Sin archivo |  | del mundo (el Debug baja el tono) | AutoplayKernel.rec_started |
| `sfx_boss2_replay` | sfx_boss2_replay.wav (o .ogg) | assets/audio/ | World | Efecto | Kernel: la Repetición empieza a moverse (video que se rebobina y arranca) | 0,4 s | Sin archivo |  | del mundo (el Debug baja el tono) | Autoplay.attack_started [0=replay] |
| `sfx_boss2_upload_warn` | sfx_boss2_upload_warn.wav (o .ogg) | assets/audio/ | World | Efecto | Kernel: «Subiendo…» (barra de progreso que se llena, zumbido ascendente) | 1,0 s | Sin archivo |  | del mundo (el Debug baja el tono) | Autoplay.attack_started [0=upload_warn] |
| `sfx_boss2_upload` | sfx_boss2_upload.wav (o .ogg) | assets/audio/ | World | Efecto | Kernel: caen las publicaciones (golpe de varias tarjetas que caen a la vez) | 0,4 s | Sin archivo |  | del mundo (el Debug baja el tono) | Autoplay.attack_started [0=upload] |
| `sfx_boss2_next_expired` | sfx_boss2_next_expired.wav (o .ogg) | assets/audio/ | World | Efecto | Kernel: la cuenta «Siguiente en 3-2-1» llega a 0 sin pausa y empieza otro video (jingle de autoplay acelerado) | 0,5 s | Sin archivo |  | del mundo (el Debug baja el tono) | AutoplayKernel.next_expired |

### Mundo 3 «La Vitrina» (3-1, 3-2, 3-3)

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `sfx_w3_like_collect` | sfx_w3_like_collect.wav (o .ogg) | assets/audio/ | World | Efecto | Recoger un corazón (like) | 0,1 s | Provisional (script) |  | del mundo (el Debug baja el tono) | HeartPickup.collected (posicional) |
| `sfx_w3_like_stolen` | sfx_w3_like_stolen.wav (o .ogg) | assets/audio/ | World | Efecto | El Ladrón de likes roba | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | LikeThief.stole (posicional) |
| `sfx_w3_thief_swipe` | sfx_w3_thief_swipe.wav (o .ogg) | assets/audio/ | World | Efecto | El Ladrón de likes se lanza al zarpazo (Kernel): zarpazo rápido de aire | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | LikeThief.swipe_started (posicional) |
| `sfx_w3_like_platform` | sfx_w3_like_platform.wav (o .ogg) | assets/audio/ | World | Efecto | Una plataforma de likes aparece o avisa de que se va | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | LikePlatform.switched_on (posicional); LikePlatform.warning_started (posicional) |
| `sfx_w3_like_source` | sfx_w3_like_source.wav (o .ogg) | assets/audio/ | World | Efecto | Una publicación suma likes | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | LikeSource.liked (posicional) |
| `sfx_w3_like_reset` | sfx_w3_like_reset.wav (o .ogg) | assets/audio/ | World | Efecto | «Borrar publicaciones» (pulso de espaldas): los likes vuelven a 0 | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | LikeReset.reset_done (posicional) |
| `sfx_w3_flash_charge` | sfx_w3_flash_charge.wav (o .ogg) | assets/audio/ | World | Efecto | El Influencer bot (y La Curadora) cargan el flash: aviso antes de cegar | 0,6 s | Provisional (script) |  | del mundo (el Debug baja el tono) | InfluencerBot.charge_started (posicional); Curator.attack_started [0=flash\|flash_reflected] |
| `sfx_w3_flash` | sfx_w3_flash.wav (o .ogg) | assets/audio/ | World | Efecto | El flash que ciega la pantalla | 0,25 s | Provisional (script) |  | del mundo (el Debug baja el tono) | InfluencerBot.flashed (posicional); Curator.flashed |
| `sfx_w3_mirror_bounce` | sfx_w3_mirror_bounce.wav (o .ogg) | assets/audio/ | World | Efecto | El pulso o el láser rebota en un espejo | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.mirror_bounced |
| `sfx_w3_filter_shimmer` | sfx_w3_filter_shimmer.wav (o .ogg) | assets/audio/ | World | Efecto | Cerca de un peligro oculto bajo un filtro: golpe corto «desafinado» (el filtro también se ve) | 0,6 s | Provisional (script) |  | del mundo (el Debug baja el tono) | FilterZone.hazard_near_changed [0=True] (posicional) |
| `sfx_w3_crop_tool` | sfx_w3_crop_tool.wav (o .ogg) | assets/audio/ | World | Efecto | «Recortar» (3-2): se obtiene Comprimir | 0,45 s | Provisional (script) |  | del mundo (el Debug baja el tono) | CropTool.switched_on [1=True] |
| `sfx_w3_hunter_turn` | sfx_w3_hunter_turn.wav (o .ogg) | assets/audio/ | World | Efecto | El espejo cazador avisa de que va a girar | 0,1 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | HunterMirror.turn_warned |
| `sfx_w3_reflection_spawn` | sfx_w3_reflection_spawn.wav (o .ogg) | assets/audio/ | World | Efecto | Sale un Reflejo falso | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | FalseReflection.emerged (posicional) |
| `sfx_w3_pose_plate` | sfx_w3_pose_plate.wav (o .ogg) | assets/audio/ | World | Efecto | Se pisa una placa de pose o una placa de golpe | 0,1 s | Provisional (script) |  | del mundo (el Debug baja el tono) | PoundPlate.pressed (posicional); PosePlate.pressed_changed [0=True] (posicional) |
| `amb_w3_gallery` | amb_w3_gallery.ogg | assets/audio/ | Ambience | Ambiente (bucle) | Ambiente de la galería: brillo de cristal, flashes lejanos | bucle 20-40 s | Provisional (script) |  | real | fondo de World3Background (prioridad 0) |
| `mus_w3_level` | mus_w3_level.ogg | assets/audio/ | Music | Música en bucle | Música de los niveles 3-1, 3-2 y 3-3: alegre, de anuncio | bucle 60-120 s | Provisional (script) |  | real | fondo de GalleryMusic (prioridad 10) |

### Jefe del Mundo 3: La Curadora

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `mus_boss3` | mus_boss3.ogg | assets/audio/ | Music | Música en bucle | Música de La Curadora | bucle 60-120 s | Provisional (script) |  | real | fondo de CuratorMusic (prioridad 20) |
| `sfx_boss3_intro` | sfx_boss3_intro.wav (o .ogg) | assets/audio/ | World | Efecto | Aparece La Curadora | 0,6 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.boss_started [0=curator] |
| `sfx_boss3_turn` | sfx_boss3_turn.wav (o .ogg) | assets/audio/ | World | Efecto | La Curadora se pone de espaldas (empieza la fase 2) | 0,4 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Curator.phase_changed [0=2] |
| `sfx_boss3_frame_close` | sfx_boss3_frame_close.wav (o .ogg) | assets/audio/ | World | Efecto | Aviso del marco que se cierra (fase 3) | 0,5 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | Curator.attack_started [0=closing_frame] |

### Mundo 4 «El Chat» (4-1, 4-2, 4-3)

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `sfx_w4_typing` | sfx_w4_typing.wav (o .ogg) | assets/audio/ | World | Efecto | «escribiendo…»: aviso de que va a aparecer una burbuja-plataforma (tres toques) | 0,9 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | TypingBubble.typing_started (posicional) |
| `sfx_w4_bubble_pop_in` | sfx_w4_bubble_pop_in.wav (o .ogg) | assets/audio/ | World | Efecto | Aparece la burbuja-plataforma | 0,1 s | Provisional (script) |  | del mundo (el Debug baja el tono) | TypingBubble.appeared (posicional) |
| `sfx_w4_message_deleted` | sfx_w4_message_deleted.wav (o .ogg) | assets/audio/ | World | Efecto | La burbuja-plataforma desaparece («mensaje eliminado») | 0,25 s | Provisional (script) |  | del mundo (el Debug baja el tono) | TypingBubble.vanished (posicional) |
| `sfx_w4_seen_freeze` | sfx_w4_seen_freeze.wav (o .ogg) | assets/audio/ | World | Efecto | Isak queda congelado (zona «Visto», la ola, el mensaje de El Visto y el «Procesando pago…» de El Vendedor) | 0,4 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Isak.frozen_started |
| `sfx_w4_seen_break` | sfx_w4_seen_break.wav (o .ogg) | assets/audio/ | World | Efecto | Isak se libera del congelado | 0,25 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Isak.frozen_released |
| `sfx_w4_seen_interrupt` | sfx_w4_seen_interrupt.wav (o .ogg) | assets/audio/ | World | Efecto | Pulso al doble check de una zona «Visto» o al «escribiendo…» del jefe | 0,15 s | Provisional (script) |  | del mundo (el Debug baja el tono) | SeenZone.interrupted (posicional); Seen.typing_interrupted |
| `sfx_w4_seen_wave` | sfx_w4_seen_wave.wav (o .ogg) | assets/audio/ | World | Efecto | La ola de «Visto» del 4-3 arranca o se reanuda | 1,2 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | SeenWave.state_changed [0=1] |
| `sfx_w4_troll_shot` | sfx_w4_troll_shot.wav (o .ogg) | assets/audio/ | World | Efecto | El Troll (o el Troll disfrazado) dispara un proyectil de texto | 0,15 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Troll.shot_fired (posicional) |
| `sfx_w4_ghost_vanish` | sfx_w4_ghost_vanish.wav (o .ogg) | assets/audio/ | World | Efecto | El Fantasma se esfuma | 0,35 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Ghost.state_changed [1=vanish] (posicional) |
| `sfx_w4_ghost_appear` | sfx_w4_ghost_appear.wav (o .ogg) | assets/audio/ | World | Efecto | El Fantasma reaparece (detrás de Isak) | 0,35 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Ghost.appearing (posicional) |
| `sfx_w4_lurker_wake` | sfx_w4_lurker_wake.wav (o .ogg) | assets/audio/ | World | Efecto | Un acechador del Modo oscuro se delata (unos ojos que se abren) | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Troll.lurk_woke (posicional); Sticker.lurk_woke (posicional) |
| `sfx_w4_autocorrect` | sfx_w4_autocorrect.wav (o .ogg) | assets/audio/ | World | Efecto | El autocorrector reescribe una burbuja (cursor que parpadea) | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | AutocorrectBubble.cursor_started (posicional) |
| `sfx_w4_sticker_explode` | sfx_w4_sticker_explode.wav (o .ogg) | assets/audio/ | World | Efecto | Un Sticker explota | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Sticker.exploded (posicional) |
| `sfx_w4_undo` | sfx_w4_undo.wav (o .ogg) | assets/audio/ | World | Efecto | «¿Deshacer escritura?» (4-2): deshace el muro de texto | 0,6 s | Provisional (script) |  | del mundo (el Debug baja el tono) | UndoPrompt.switched_on [1=True] |
| `sfx_w4_typed_wall_erase` | sfx_w4_typed_wall_erase.wav (o .ogg) | assets/audio/ | World | Efecto | El muro de texto se borra | 0,4 s | Provisional (script) |  | del mundo (el Debug baja el tono) | TypedWall.erased (posicional) |
| `sfx_w4_flashlight_on` | sfx_w4_flashlight_on.wav (o .ogg) | assets/audio/ | World | Efecto | Se recoge la Linterna (4-1) | 0,3 s | Provisional (script) |  | real | FlashlightPickup.collected |
| `amb_w4_chat_night` | amb_w4_chat_night.ogg | assets/audio/ | Ambience | Ambiente (bucle) | Ambiente del chat de madrugada: tecleo lejano, frío | bucle 20-40 s | Provisional (script) |  | real | fondo de World4Background (prioridad 0) |
| `mus_w4_level` | mus_w4_level.ogg | assets/audio/ | Music | Música en bucle | Música de los niveles 4-1, 4-2 y 4-3: melancólica, tecleo como ritmo (se calla al apagarse la ola del 4-3) | bucle 60-120 s | Provisional (script) |  | real | fondo de ChatMusic (prioridad 10) |

### Jefe del Mundo 4: El Visto

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `mus_boss4` | mus_boss4.ogg | assets/audio/ | Music | Música en bucle | Música de El Visto | bucle 60-120 s | Provisional (script) |  | real | fondo de SeenMusic (prioridad 20) |
| `sfx_boss4_intro` | sfx_boss4_intro.wav (o .ogg) | assets/audio/ | World | Efecto | Aparece El Visto | 0,55 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.boss_started [0=seen] |
| `sfx_boss4_vanish` | sfx_boss4_vanish.wav (o .ogg) | assets/audio/ | World | Efecto | El Visto se esfuma para reaparecer detrás de Isak (fase 1) | 0,45 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Seen.attack_started [0=ghost_dash] |
| `sfx_boss4_shield_break` | sfx_boss4_shield_break.wav (o .ogg) | assets/audio/ | World | Efecto | Se rompe el escudo de El Visto (fase 2) | 0,5 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Seen.shield_broken |
| `sfx_boss4_typing` | sfx_boss4_typing.wav (o .ogg) | assets/audio/ | World | Efecto | Cada punto del «escribiendo…» gigante (fase 3) | 0,06 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | Seen.dot_added |
| `sfx_boss4_send` | sfx_boss4_send.wav (o .ogg) | assets/audio/ | World | Efecto | El Visto envía el mensaje que congela | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Seen.message_sent |

### Mundo 5 «La Tienda» (5-1, 5-2, 5-3)

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `sfx_w5_temptation_pull` | sfx_w5_temptation_pull.wav (o .ogg) | assets/audio/ | World | Efecto | Una Oferta empieza a tirar de Isak (tentación) | 0,6 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | OfferSign.pull_changed [0=True] (posicional) |
| `sfx_w5_box_open_good` | sfx_w5_box_open_good.wav (o .ogg) | assets/audio/ | World | Efecto | Caja sorpresa con premio (puntos, energía, fichas, ticket) | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | SurpriseBox.opened [0=points\|energy\|tokens\|ticket] (posicional) |
| `sfx_w5_box_open_bad` | sfx_w5_box_open_bad.wav (o .ogg) | assets/audio/ | World | Efecto | Caja sorpresa con trampa (Suscripción, Oferta, bomba, vacía) | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | SurpriseBox.opened [0=subscription\|offer\|bomb\|empty] (posicional) |
| `sfx_w5_subscription_attach` | sfx_w5_subscription_attach.wav (o .ogg) | assets/audio/ | World | Efecto | Una Suscripción se engancha a Isak | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Subscription.attached (posicional) |
| `sfx_w5_subscription_drain` | sfx_w5_subscription_drain.wav (o .ogg) | assets/audio/ | World | Efecto | La Suscripción drena un punto (tic por punto) | 0,04 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Subscription.drained (posicional) |
| `sfx_w5_subscription_cancel` | sfx_w5_subscription_cancel.wav (o .ogg) | assets/audio/ | World | Efecto | Se cancela la Suscripción | 0,25 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Subscription.cancelled (posicional) |
| `sfx_w5_pay` | sfx_w5_pay.wav (o .ogg) | assets/audio/ | World | Efecto | Pagar en la tienda, un atajo o una plataforma del jefe: caja registradora «trucada» | 0,35 s | Provisional (script) |  | del mundo (el Debug baja el tono) | ShopItem.bought (posicional); ShortcutDoor.paid (posicional); Vendor.platform_paid |
| `sfx_w5_countdown` | sfx_w5_countdown.wav (o .ogg) | assets/audio/ | World | Efecto | Tic por segundo de la cuenta regresiva (plataformas y jefe) | 0,05 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | CountdownPlatform.second_ticked (posicional); Vendor.countdown_ticked |
| `sfx_w5_shutter_break` | sfx_w5_shutter_break.wav (o .ogg) | assets/audio/ | World | Efecto | La Embestida rompe una persiana | 0,45 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Shutter.broken (posicional) |
| `sfx_w5_shelf_restock` | sfx_w5_shelf_restock.wav (o .ogg) | assets/audio/ | World | Efecto | Una estantería de saldos se repone | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | ClearanceShelf.restocked (posicional); Vendor.shelf_restocked |
| `sfx_w5_shelf_fall` | sfx_w5_shelf_fall.wav (o .ogg) | assets/audio/ | World | Efecto | El Sismo tumba una estantería de saldos | 0,5 s | Provisional (script) |  | del mundo (el Debug baja el tono) | ClearanceShelf.knocked (posicional) |
| `sfx_w5_terms_accept` | sfx_w5_terms_accept.wav (o .ogg) | assets/audio/ | World | Efecto | Términos y condiciones aceptados | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | TermsGate.accepted (posicional) |
| `sfx_w5_terms_reject` | sfx_w5_terms_reject.wav (o .ogg) | assets/audio/ | World | Efecto | «rechazar» en los Términos | 0,05 s | Provisional (script) |  | del mundo (el Debug baja el tono) | TermsGate.rejected (posicional) |
| `sfx_w5_free_trial` | sfx_w5_free_trial.wav (o .ogg) | assets/audio/ | World | Efecto | «Prueba gratis» del 5-2: se obtiene la Combinación | 0,8 s | Provisional (script) |  | real | EventBus.ability_obtained [0=combo] |
| `sfx_w5_refund` | sfx_w5_refund.wav (o .ogg) | assets/audio/ | World | Efecto | Devoluciones: se recuperan puntos | 0,5 s | Provisional (script) |  | del mundo (el Debug baja el tono) | RefundDesk.refunded (posicional) |
| `sfx_w5_wishlist_add` | sfx_w5_wishlist_add.wav (o .ogg) | assets/audio/ | World | Efecto | «Añadido al carrito» (lista de deseos) | 0,15-0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | WishlistPlatform.added_to_cart (posicional) |
| `amb_w5_mall` | amb_w5_mall.ogg | assets/audio/ | Ambience | Ambiente (bucle) | Ambiente del centro comercial: megafonía sin palabras, carritos | bucle 30-60 s | Provisional (script) |  | real | fondo de World5Background (prioridad 0) |
| `mus_w5_level` | mus_w5_level.ogg | assets/audio/ | Music | Música en bucle | Música de los niveles 5-1, 5-2 y 5-3: supermercado alegre y repetitivo | bucle 60-120 s | Provisional (script) |  | real | fondo de MallMusic (prioridad 10) |

### Jefe del Mundo 5: El Vendedor

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `mus_boss5` | mus_boss5.ogg | assets/audio/ | Music | Música en bucle | Música de El Vendedor | bucle 60-120 s | Provisional (script) |  | real | fondo de VendorMusic (prioridad 20) |
| `sfx_boss5_intro` | sfx_boss5_intro.wav (o .ogg) | assets/audio/ | World | Efecto | Aparece El Vendedor | 0,75 s | Provisional (script) |  | del mundo (el Debug baja el tono) | EventBus.boss_started [0=vendor] |
| `sfx_boss5_turn` | sfx_boss5_turn.wav (o .ogg) | assets/audio/ | World | Efecto | Aviso de que El Vendedor va a girar | 0,3 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | Vendor.turn_warned (posicional) |
| `sfx_boss5_throw` | sfx_boss5_throw.wav (o .ogg) | assets/audio/ | World | Efecto | El Vendedor lanza cajas | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Vendor.attack_started [0=boxes] |
| `sfx_boss5_processing` | sfx_boss5_processing.wav (o .ogg) | assets/audio/ | World | Efecto | «Procesando pago…» (empieza la devolución) | 1 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Vendor.refund_started |
| `sfx_boss5_glass_break` | sfx_boss5_glass_break.wav (o .ogg) | assets/audio/ | World | Efecto | Se rompe el escaparate (fase 3) | 0,6 s | Provisional (script) |  | del mundo (el Debug baja el tono) | Vendor.showcase_broken |

### Mundo 6 «La Nube» (6-1, 6-2, 6-3) y Modo Avión

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `amb_w6_cloud` | amb_w6_cloud.ogg | assets/audio/ | Ambience | Ambiente (bucle) | Ambiente de La Nube: aire limpio, servidores, casi sin vida | bucle 30-60 s | Provisional (script) |  | real | fondo de World6Background (prioridad 0) |
| `mus_w6_level` | mus_w6_level.ogg | assets/audio/ | Music | Música en bucle | Música de los niveles 6-1, 6-2 y 6-3: limpia, sin emoción; base sobre la que irían las capas de los mundos 1-5 | bucle 60-120 s | Provisional (script) |  | real | fondo de CloudMusic (prioridad 10) |
| `mus_w6_layer_w1` | mus_w6_layer_w1.ogg | assets/audio/ | Music | Música en bucle | Capa con el tema del Mundo 1 encima de mus_w6_level dentro de una zona remix del Mundo 1. NO SUENA TODAVÍA (ver limitaciones) | bucle, mismo tempo y largo que mus_w6_level | Provisional (script) |  | real | NINGUNO (no suena) |
| `mus_w6_layer_w2` | mus_w6_layer_w2.ogg | assets/audio/ | Music | Música en bucle | Capa con el tema del Mundo 2 (zona remix del Mundo 2). NO SUENA TODAVÍA | bucle, mismo tempo y largo que mus_w6_level | Provisional (script) |  | real | NINGUNO (no suena) |
| `mus_w6_layer_w3` | mus_w6_layer_w3.ogg | assets/audio/ | Music | Música en bucle | Capa con el tema del Mundo 3 (zona remix del Mundo 3). NO SUENA TODAVÍA | bucle, mismo tempo y largo que mus_w6_level | Provisional (script) |  | real | NINGUNO (no suena) |
| `mus_w6_layer_w4` | mus_w6_layer_w4.ogg | assets/audio/ | Music | Música en bucle | Capa con el tema del Mundo 4 (zona remix del Mundo 4). NO SUENA TODAVÍA | bucle, mismo tempo y largo que mus_w6_level | Provisional (script) |  | real | NINGUNO (no suena) |
| `mus_w6_layer_w5` | mus_w6_layer_w5.ogg | assets/audio/ | Music | Música en bucle | Capa con el tema del Mundo 5 (zona remix del Mundo 5). NO SUENA TODAVÍA | bucle, mismo tempo y largo que mus_w6_level | Provisional (script) |  | real | NINGUNO (no suena) |
| `sfx_w6_node_pulse` | sfx_w6_node_pulse.wav (o .ogg) | assets/audio/ | World | Efecto | Un nodo de servidor lanza su onda de datos | 0,4 s | Provisional (script) |  | del mundo (el Debug baja el tono) | ServerNode.wave_fired |
| `sfx_w6_node_off` | sfx_w6_node_off.wav (o .ogg) | assets/audio/ | World | Efecto | Un nodo de servidor queda desconectado | 0,35 s | Provisional (script) |  | del mundo (el Debug baja el tono) | ServerNode.disconnected |
| `sfx_w6_session_tick` | sfx_w6_session_tick.wav (o .ogg) | assets/audio/ | World | Efecto | Una sesión empieza su cuenta atrás | 0,05 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | SessionNode.countdown_started |
| `sfx_w6_session_closed` | sfx_w6_session_closed.wav (o .ogg) | assets/audio/ | World | Efecto | Se cierra una sesión | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | SessionNode.closed |
| `sfx_w6_protocol_slot` | sfx_w6_protocol_slot.wav (o .ogg) | assets/audio/ | World | Efecto | Terminal del Protocolo (fin del 6-3): se llena una de las cinco ranuras | 0,2 s | Provisional (script) |  | del mundo (el Debug baja el tono) | ExitTerminal.protocol_slot_filled |
| `sfx_w6_airplane_ready` | sfx_w6_airplane_ready.wav (o .ogg) | assets/audio/ | World | Efecto | Un interruptor de Modo Avión vuelve a estar listo (y, en el jefe final, el aparato que toca se arma) | 0,2 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | IsakOptimized.device_armed; AirplaneSwitch.became_ready |
| `sfx_w6_airplane_on` | sfx_w6_airplane_on.wav (o .ogg) | assets/audio/ | World | Efecto | Modo Avión: se abre la zona sin señal (6 s) | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | AirplaneSwitch.opened |
| `sfx_w6_airplane_tick` | sfx_w6_airplane_tick.wav (o .ogg) | assets/audio/ | World | Efecto | Cada segundo de la zona sin señal | 0,05 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | AirplaneSwitch.ticked |
| `sfx_w6_airplane_off` | sfx_w6_airplane_off.wav (o .ogg) | assets/audio/ | World | Efecto | Se cierra la zona sin señal | 0,3 s | Provisional (script) |  | del mundo (el Debug baja el tono) | AirplaneSwitch.closed |

### Jefe del Mundo 6: Nodo Maestro

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `mus_boss6` | mus_boss6.ogg | assets/audio/ | Music | Música en bucle | Música del Nodo Maestro | bucle 60-120 s | Provisional (script) |  | real | fondo de MasterNodeMusic (prioridad 20) |
| `sfx_boss6_window_open` | sfx_boss6_window_open.wav (o .ogg) | assets/audio/ | World | Efecto | Se abre la ventana de ataque (tono ascendente de tres notas, único de la ventana) | 0,35 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | MasterNode.window_opened |
| `sfx_boss6_window_tick` | sfx_boss6_window_tick.wav (o .ogg) | assets/audio/ | World | Efecto | Cada segundo de la cuenta de la ventana (también la del «Recalculando» del jefe final) | 0,05 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | MasterNode.countdown_ticked; IsakOptimized.countdown_ticked |
| `sfx_boss6_window_close` | sfx_boss6_window_close.wav (o .ogg) | assets/audio/ | World | Efecto | Se cierra la ventana de ataque | 0,25 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | MasterNode.window_closed |
| `sfx_boss6_copy_hit` | sfx_boss6_copy_hit.wav (o .ogg) | assets/audio/ | World | Efecto | Golpe a la copia del rack (sordo, chispa gris) | 0,15 s | Provisional (script) |  | del mundo (el Debug baja el tono) | MasterNode.copy_hit |
| `sfx_boss6_act` | sfx_boss6_act.wav (o .ogg) | assets/audio/ | World | Efecto | El rack real actúa en la fase Espejo (la copia repite 1 s tarde y en silencio) | 0,1 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | MasterNode.real_acted |
| `sfx_boss6_beat` | sfx_boss6_beat.wav (o .ogg) | assets/audio/ | World | Efecto | Compás de la fase Desfragmentar (cada 1,6 s) | 0,08 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | MasterNode.beat |
| `sfx_boss6_swap` | sfx_boss6_swap.wav (o .ogg) | assets/audio/ | World | Efecto | Intercambio entre el real y la copia (fase Espejo) | 0,35 s | Provisional (script) |  | del mundo (el Debug baja el tono) | MasterNode.swapped |
| `sfx_boss6_sector_ready` | sfx_boss6_sector_ready.wav (o .ogg) | assets/audio/ | World | Efecto | Los tres sectores encendidos: momento del Sismo (fase 3) | 0,25 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | MasterNode.sectors_lit |

### Jefe final: Isak Optimizado (Caché)

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `mus_final_boss` | mus_final_boss.ogg | assets/audio/ | Music | Música en bucle | Música de Isak Optimizado (en la fase 3 debería vaciarse) | bucle 60-120 s | Provisional (script) |  | real | fondo de FinalBossMusic (prioridad 20) |
| `sfx_final_recalc` | sfx_final_recalc.wav (o .ogg) | assets/audio/ | World | Efecto | «RECALCULANDO»: la copia se para en seco (momento de actuar, fase 1) | 0,15 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | IsakOptimized.recalc_started |
| `sfx_final_cable_ready` | sfx_final_cable_ready.wav (o .ogg) | assets/audio/ | World | Efecto | Con el Debug, un conector del cable brilla (fase 2) | 0,2 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | IsakOptimized.cable_found |
| `sfx_final_cable_cut` | sfx_final_cable_cut.wav (o .ogg) | assets/audio/ | World | Efecto | Se corta un cable de la copia | 0,25 s | Provisional (script) |  | del mundo (el Debug baja el tono) | IsakOptimized.cable_cut |
| `sfx_final_miss` | sfx_final_miss.wav (o .ogg) | assets/audio/ | World | Efecto | Serie de la copia al vacío (fase 3: Isak en la zona sin señal) | 0,4 s | Provisional (script) | Sí (señal sonora de ritmo) | del mundo (el Debug baja el tono) | IsakOptimized.void_miss |
| `sfx_final_escape` | sfx_final_escape.wav (o .ogg) | assets/audio/ | World | Efecto | La copia escapa al espejo (final de Caché) | 1 s | Provisional (script) |  | del mundo (el Debug baja el tono) | IsakOptimized.escaped |
| `sfx_mirror_break` | sfx_mirror_break.wav (o .ogg) | assets/audio/ | World | Efecto | El espejo se rompe | 0,7 s | Provisional (script) |  | del mundo (el Debug baja el tono) | IsakOptimized.mirror_broke |

### Música y stingers comunes (recuerdos, Eco, fin de nivel)

| ID | Archivo(s) esperado(s) | Ruta | Bus | Tipo | Dónde y cuándo suena | Duración orientativa | Estado | Accesibilidad | Tiempo | Disparo (técnico) |
|---|---|---|---|---|---|---|---|---|---|---|
| `mus_eco_motif` | mus_eco_motif.ogg | assets/audio/ | Music | Música corta (sin bucle) | Motivo de Eco (4-6 notas) en la intro y en la derrota de los jefes de los Mundos 1-5 | 2-4 s, sin bucle | Sin archivo |  | real | AlertMajor.line_said [0=intro\|defeat]; Autoplay.line_said [0=intro\|defeat]; Curator.line_said [0=intro\|defeat]; Seen.line_said [0=intro\|defeat]; Vendor.line_said [0=intro\|defeat] |
| `stg_boss_defeated` | stg_boss_defeated.wav (o .ogg) | assets/audio/ | Music | Stinger (música corta) | Sale la recompensa del jefe vencido (antes de mus_memory) | 3-4 s | Sin archivo |  | real | BossReward.shown |
| `mus_memory` | mus_memory.ogg | assets/audio/ | Music | Música en bucle | Tema de los recuerdos mientras se ve la recompensa del jefe: el más cálido del juego (pads y cuerdas suaves) | bucle 60-90 s | Sin archivo |  | real | fondo de BossReward (prioridad 30) |
| `stg_level_complete` | stg_level_complete.wav (o .ogg) | assets/audio/ | Music | Stinger (música corta) | Nivel completado | 2-3 s | Sin archivo |  | real | EventBus.level_completed |
| `stg_ability_obtained` | stg_ability_obtained.wav (o .ogg) | assets/audio/ | Music | Stinger (música corta) | Habilidad o gesto obtenido | 2 s | Sin archivo |  | real | EventBus.ability_obtained |

### Música y ambientes: todos los bucles

Un solo bucle de fondo a la vez: gana la prioridad más alta (§2).

| ID | Zona | Prioridad | Estado | Disparo |
|---|---|---|---|---|
| `mus_memory` | Música y stingers comunes (recuerdos, Eco, fin de nivel) | 30 | Sin archivo | fondo de BossReward (prioridad 30) |
| `mus_boss1` | Jefe del Mundo 1: Alerta Mayor | 20 | Sin archivo | fondo de BossMusic (prioridad 20) |
| `mus_boss2` | Jefe del Mundo 2: Autoplay | 20 | Provisional (script) | fondo de AutoplayMusic (prioridad 20) |
| `mus_boss3` | Jefe del Mundo 3: La Curadora | 20 | Provisional (script) | fondo de CuratorMusic (prioridad 20) |
| `mus_boss4` | Jefe del Mundo 4: El Visto | 20 | Provisional (script) | fondo de SeenMusic (prioridad 20) |
| `mus_boss5` | Jefe del Mundo 5: El Vendedor | 20 | Provisional (script) | fondo de VendorMusic (prioridad 20) |
| `mus_boss6` | Jefe del Mundo 6: Nodo Maestro | 20 | Provisional (script) | fondo de MasterNodeMusic (prioridad 20) |
| `mus_final_boss` | Jefe final: Isak Optimizado (Caché) | 20 | Provisional (script) | fondo de FinalBossMusic (prioridad 20) |
| `mus_w2_level` | Mundo 2 «El Feed» (2-1, 2-2, 2-3) | 10 | Provisional (script) | fondo de ScrollEdgeOverlay (prioridad 10) |
| `mus_w3_level` | Mundo 3 «La Vitrina» (3-1, 3-2, 3-3) | 10 | Provisional (script) | fondo de GalleryMusic (prioridad 10) |
| `mus_w4_level` | Mundo 4 «El Chat» (4-1, 4-2, 4-3) | 10 | Provisional (script) | fondo de ChatMusic (prioridad 10) |
| `mus_w5_level` | Mundo 5 «La Tienda» (5-1, 5-2, 5-3) | 10 | Provisional (script) | fondo de MallMusic (prioridad 10) |
| `mus_w6_level` | Mundo 6 «La Nube» (6-1, 6-2, 6-3) y Modo Avión | 10 | Provisional (script) | fondo de CloudMusic (prioridad 10) |
| `amb_boss1_lockscreen` | Jefe del Mundo 1: Alerta Mayor | 0 | Sin archivo | fondo de AlertMajor (prioridad 0) |
| `amb_hub` | Hub | 0 | Provisional (script) | fondo de HubRoom (prioridad 0) |
| `amb_w2_feed` | Mundo 2 «El Feed» (2-1, 2-2, 2-3) | 0 | Provisional (script) | fondo de ScrollEdgeOverlay (prioridad 0) |
| `amb_w3_gallery` | Mundo 3 «La Vitrina» (3-1, 3-2, 3-3) | 0 | Provisional (script) | fondo de World3Background (prioridad 0) |
| `amb_w4_chat_night` | Mundo 4 «El Chat» (4-1, 4-2, 4-3) | 0 | Provisional (script) | fondo de World4Background (prioridad 0) |
| `amb_w5_mall` | Mundo 5 «La Tienda» (5-1, 5-2, 5-3) | 0 | Provisional (script) | fondo de World5Background (prioridad 0) |
| `amb_w6_cloud` | Mundo 6 «La Nube» (6-1, 6-2, 6-3) y Modo Avión | 0 | Provisional (script) | fondo de World6Background (prioridad 0) |
| `mus_w6_layer_w1` | Mundo 6 «La Nube» (6-1, 6-2, 6-3) y Modo Avión | — | Provisional (script) | NINGUNO (no suena) |
| `mus_w6_layer_w2` | Mundo 6 «La Nube» (6-1, 6-2, 6-3) y Modo Avión | — | Provisional (script) | NINGUNO (no suena) |
| `mus_w6_layer_w3` | Mundo 6 «La Nube» (6-1, 6-2, 6-3) y Modo Avión | — | Provisional (script) | NINGUNO (no suena) |
| `mus_w6_layer_w4` | Mundo 6 «La Nube» (6-1, 6-2, 6-3) y Modo Avión | — | Provisional (script) | NINGUNO (no suena) |
| `mus_w6_layer_w5` | Mundo 6 «La Nube» (6-1, 6-2, 6-3) y Modo Avión | — | Provisional (script) | NINGUNO (no suena) |

## 5. IDs huérfanos y planeados

### 5.1 En el catálogo pero sin uso

| ID | Motivo |
|---|---|
| `mus_w6_layer_w1` | Sin conexión en `data/audio.json`: las capas de la zona remix del Mundo 6 (`RemixZone.layer_started` / `layer_stopped`) no están enganchadas (un solo bucle a la vez) |
| `mus_w6_layer_w2` | Sin conexión en `data/audio.json`: las capas de la zona remix del Mundo 6 (`RemixZone.layer_started` / `layer_stopped`) no están enganchadas (un solo bucle a la vez) |
| `mus_w6_layer_w3` | Sin conexión en `data/audio.json`: las capas de la zona remix del Mundo 6 (`RemixZone.layer_started` / `layer_stopped`) no están enganchadas (un solo bucle a la vez) |
| `mus_w6_layer_w4` | Sin conexión en `data/audio.json`: las capas de la zona remix del Mundo 6 (`RemixZone.layer_started` / `layer_stopped`) no están enganchadas (un solo bucle a la vez) |
| `mus_w6_layer_w5` | Sin conexión en `data/audio.json`: las capas de la zona remix del Mundo 6 (`RemixZone.layer_started` / `layer_stopped`) no están enganchadas (un solo bucle a la vez) |
| `sfx_gesture_shake` | Conectado a `EventBus.shockwave_fired`, pero Agitar está desactivado desde el 2026-10-28 (`shockwave.enabled: false`): no suena nunca |

### 5.2 Usados en el código o en los datos pero no en el catálogo

Ninguno suena por nombre fuera del catálogo: todo pasa por `data/audio.json`. El único nombre construido en el código es `mus_w6_layer_w<n>` (`scripts/levels/remix_zone.gd`), que corresponde a las capas de §5.1. Los nombres de prueba de `tests/test_audio_catalog.py` (`sfx_no_esta`, `sfx_sin_archivo`…) son a propósito inexistentes.

### 5.3 Planeados sin ID (de la lista anterior del 2026-10-20 y de los docs)

**No suenan aunque se entreguen:** primero hay que añadir el ID a `data/audio.json` con su conexión. Se pueden ir haciendo si sobra tiempo, avisando antes.

| ID propuesto | Qué sería | Nota |
|---|---|---|
| `amb_debug_layer` | Capa del Debug: graves lentos | Mejor como efecto de bus que como archivo |
| `amb_final_room` | Cuarto de Isak del jefe final, solo la luz del celular | La arena 6-final usa hoy mus_final_boss |
| `amb_low_sync_noise` | Estática ligera con Sync bajo | Falta el ID en data/audio.json y su conexión |
| `amb_w1_alarm_tunnel` | Túnel de alarmas del 1-3 | Falta el ID en data/audio.json y su conexión |
| `amb_w1_dark_room` | Cuarto a oscuras de la azotea del 1-2 | Falta el ID en data/audio.json y su conexión |
| `amb_w1_excepciones` | Sala secreta «Excepciones» del 1-3: cálida | Falta el ID en data/audio.json y su conexión |
| `amb_w1_lockscreen` | Ambiente del 1-1: zumbido eléctrico bajo, notificaciones lejanas | Falta el ID en data/audio.json y su conexión |
| `amb_w1_settings` | Sala «Ajustes» del 1-3: silencio limpio | Falta el ID en data/audio.json y su conexión |
| `amb_w1_tower` | Ambiente del 1-2 (centro de notificaciones) | Falta el ID en data/audio.json y su conexión |
| `amb_w1_vibration` | Tramo «Vibración» del 1-3 | Falta el ID en data/audio.json y su conexión |
| `mus_calc_scene` | Escena de Calc («Resta») | Falta el ID en data/audio.json y su conexión |
| `mus_credits` | Créditos | Aún no existen |
| `mus_ending_accept` | Final «aceptación» | Los finales aún no existen |
| `mus_ending_disconnect` | Final «desconexión» | Los finales aún no existen |
| `mus_hub` | Tema del hub | Descartado: el hub lleva solo ambiente (decisión 6) |
| `mus_title` | Pantalla de título | Sin decidir |
| `mus_w1_dnd` | Variante del 1-3 | Opcional; sin sincronizar con el metrónomo (decisión 3) |
| `mus_w1_level` | Música de los niveles del Mundo 1 (1-1, 1-2, 1-3) | Hoy el Mundo 1 no tiene música ni ambiente de nivel: suena en silencio. Prioridad alta |
| `mus_w1_tower` | Variante del 1-2 (torre) | Opcional: puede ser mus_w1_level |
| `sfx_ability_install` | Instalación de la habilidad (anillo cian) | Falta el ID en data/audio.json y su conexión |
| `sfx_ad_cover_break` | Quitar el anuncio | Falta el ID en data/audio.json y su conexión |
| `sfx_ad_cover_tick` | «Saltar anuncio en 5…» | Falta el ID en data/audio.json y su conexión |
| `sfx_ally_met` | Aliado nuevo | Falta el ID en data/audio.json y su conexión |
| `sfx_badge_chase` | Punto rojo persiguiendo | Falta el ID en data/audio.json y su conexión |
| `sfx_badge_lunge` | Embestida del punto rojo | Falta el ID en data/audio.json y su conexión |
| `sfx_badge_wake` | Punto rojo que despierta | Falta el ID en data/audio.json y su conexión |
| `sfx_banner_sweep` | Barrido del banner | Falta el ID en data/audio.json y su conexión |
| `sfx_blink_off` | La plataforma que parpadea se apaga | Falta el ID en data/audio.json y su conexión |
| `sfx_blink_on` | La plataforma que parpadea se enciende | Falta el ID en data/audio.json y su conexión |
| `sfx_boss_rollback_easy` | Rollback del jefe final | Hoy el escape usa sfx_final_escape |
| `sfx_bridge_activate` | Puente que se enciende (1-1) | Falta el ID en data/audio.json y su conexión |
| `sfx_bubble_anticipate` | Burbuja a punto de embestir | Falta el ID en data/audio.json y su conexión |
| `sfx_bubble_patrol` | Burbuja de alerta al girar | Falta el ID en data/audio.json y su conexión |
| `sfx_calc_denied` | Compra sin puntos o con tope | Falta el ID en data/audio.json y su conexión |
| `sfx_calc_step` | Calc caminando | Falta el ID en data/audio.json y su conexión |
| `sfx_calc_wake` | Calc se enciende | Falta el ID en data/audio.json y su conexión |
| `sfx_charge_dock_full` | Medidor de Calc lleno | Falta el ID en data/audio.json y su conexión |
| `sfx_charge_dock_segment` | Medidor de Calc: un segmento | Falta el ID en data/audio.json y su conexión |
| `sfx_charger` | Cargador de energía | Muy usado en las arenas de jefe |
| `sfx_dash_through` | Capa al atravesar un banner o proyectil con el dash | Falta el ID en data/audio.json y su conexión |
| `sfx_debug_charge` | Carga del Debug al mantener (tono que sube) | Falta el ID en data/audio.json y su conexión |
| `sfx_debug_energy_empty` | El Debug se corta por falta de energía | Falta el ID en data/audio.json y su conexión |
| `sfx_debug_reveal` | Aparece una plataforma o pared oculta con el Debug | Falta el ID en data/audio.json y su conexión |
| `sfx_debug_switch` | Panel oculto con el Debug (1-2) | Falta el ID en data/audio.json y su conexión |
| `sfx_eco_companion_hover` | Eco flotando | Falta el ID en data/audio.json y su conexión |
| `sfx_eco_encounter` | Eco se presenta (1-1) | Falta el ID en data/audio.json y su conexión |
| `sfx_eco_fade_out` | Eco se apaga (final desconexión) | Sin diseñar |
| `sfx_eco_line_close` | Cerrar la línea importante | Falta el ID en data/audio.json y su conexión |
| `sfx_eco_line_important` | Línea importante de Eco (pausa) | Falta el ID en data/audio.json y su conexión |
| `sfx_eco_teleport` | Aliado que se teletransporta | Falta el ID en data/audio.json y su conexión |
| `sfx_ending_notification` | Notificación del cuarto real (final aceptación) | Sin diseñar |
| `sfx_enemy_hit` | Daño a un enemigo con el láser | Prioridad alta |
| `sfx_enemy_lost_track` | «?» del perseguidor que pierde el rastro | Falta el ID en data/audio.json y su conexión |
| `sfx_enemy_recover` | El enemigo se recupera | Falta el ID en data/audio.json y su conexión |
| `sfx_enemy_stunned_loop` | Enemigo aturdido | Falta el ID en data/audio.json y su conexión |
| `sfx_exit_door` | Puerta «Marcar como leído» (legado) | Solo salas de prueba |
| `sfx_fall_out` | Caída fuera del nivel | Falta el ID en data/audio.json y su conexión |
| `sfx_final_boss_rollback` | Rollback largo tras el jefe final | Nombre propuesto en la lista anterior |
| `sfx_final_choice` | Momento de decisión del final real (Raíz) | Sin diseñar |
| `sfx_folder_open` | Abrir una carpeta de mundo | Falta el ID en data/audio.json y su conexión |
| `sfx_glitch_wall_hum` | Pared con glitch: zumbido muy bajo | Falta el ID en data/audio.json y su conexión |
| `sfx_glitch_wall_pass` | Revelar la pared con glitch | Falta el ID en data/audio.json y su conexión |
| `sfx_help_prompt` | Aparece la «Q» de ayuda | Falta el ID en data/audio.json y su conexión |
| `sfx_help_q` | Eco brilla en dorado con la Q | Falta el ID en data/audio.json y su conexión |
| `sfx_hide_off` | Fin del Ocultarte | Falta el ID en data/audio.json y su conexión |
| `sfx_hide_on` | Ocultarte (mejora Pulso 4): Isak se apaga | Falta el ID en data/audio.json y su conexión |
| `sfx_hub_eco_intrusion` | Notificaciones en el borde del hub | Falta el ID en data/audio.json y su conexión |
| `sfx_hub_panel_close` | Cerrar el panel | Falta el ID en data/audio.json y su conexión |
| `sfx_hub_panel_open` | Abrir el panel de una estación | Falta el ID en data/audio.json y su conexión |
| `sfx_hub_station_near` | Acercarse a una estación del hub | Falta el ID en data/audio.json y su conexión |
| `sfx_isak_idle_terminal` | Isak saca la terminal holográfica | Falta el ID en data/audio.json y su conexión |
| `sfx_laser_impact` | El láser choca con pared, enemigo o lector | Falta el ID en data/audio.json y su conexión |
| `sfx_laser_pierce` | Láser que perfora (mejora) | Falta el ID en data/audio.json y su conexión |
| `sfx_laser_receiver_on` | Lector láser activado | Falta el ID en data/audio.json y su conexión |
| `sfx_laser_switch` | Interruptor láser / cable | Falta el ID en data/audio.json y su conexión |
| `sfx_level_locked` | Subnivel bloqueado | Parecido a sfx_hub_folder_locked |
| `sfx_level_select` | Elegir subnivel | Falta el ID en data/audio.json y su conexión |
| `sfx_linterna_off` | Apagar la Linterna | Falta el ID en data/audio.json y su conexión |
| `sfx_linterna_on` | Encender la Linterna | Hoy solo existe sfx_w4_flashlight_on (al recogerla) |
| `sfx_low_sync_recover` | Salida del Sync bajo | Falta el ID en data/audio.json y su conexión |
| `sfx_memory_read` | Abrir un recuerdo en Notas | Falta el ID en data/audio.json y su conexión |
| `sfx_notas_album_page` | Pasar página del álbum | Falta el ID en data/audio.json y su conexión |
| `sfx_popup_appear` | Pop-up que aparece | Falta el ID en data/audio.json y su conexión |
| `sfx_popup_close` | Cerrar un pop-up | Falta el ID en data/audio.json y su conexión |
| `sfx_power_bank_no_room` | Power bank sin hueco | Obsoleto: el power bank ya no tiene tope (2026-10-25) |
| `sfx_power_bank_pickup` | Recoger un power bank | Falta el ID en data/audio.json y su conexión |
| `sfx_power_switch` | Interruptor de pulso de la azotea (1-2) | Falta el ID en data/audio.json y su conexión |
| `sfx_pulse_energy_return` | «+4» del Pulso de retorno | Falta el ID en data/audio.json y su conexión |
| `sfx_pulse_hit_object` | El pulso alcanza un objeto activable | Falta el ID en data/audio.json y su conexión |
| `sfx_pulse_receiver_on` | Receptor de pulso activado | Falta el ID en data/audio.json y su conexión |
| `sfx_relay_powered` | Receptor enlazado con corriente | Falta el ID en data/audio.json y su conexión |
| `sfx_reminder_fall` | El recordatorio cae | Falta el ID en data/audio.json y su conexión |
| `sfx_reminder_respawn` | El recordatorio vuelve | Falta el ID en data/audio.json y su conexión |
| `sfx_reminder_tick` | Temporizador del recordatorio (1-2) | Señal de accesibilidad |
| `sfx_snooze` | Botón Posponer | Falta el ID en data/audio.json y su conexión |
| `sfx_trash_pending` | La Papelera tiene algo | Falta el ID en data/audio.json y su conexión |
| `sfx_unsaved_mark` | Aviso «Sin guardar» | Falta el ID en data/audio.json y su conexión |
| `sfx_update_bar_stuck` | Barra del 99 % trabada (1-2) | Falta el ID en data/audio.json y su conexión |
| `sfx_vortex_arrive` | Vórtice de llegada (inicio de nivel y llegada al hub) | Prioridad alta: se ve en cada nivel |
| `sfx_vortex_depart` | Vórtice de salida | Prioridad alta |
| `sfx_w6_memory_photo_on` | Foto de la galería que se enciende (6-x) | Falta el ID en data/audio.json y su conexión |
| `stg_ally_met` | Aliado nuevo | Falta el ID en data/audio.json y su conexión |
| `stg_game_over` | Game over por vidas | Hoy suena sfx_rollback |
| `stg_memory_obtained` | Mensaje de secreto obtenido | Hoy suena sfx_memory_pickup |
| `stg_secret_found` | Entrar en una sala secreta | Falta el ID en data/audio.json y su conexión |
| `ui_ability_notice` | Aviso de control de una habilidad | Falta el ID en data/audio.json y su conexión |
| `ui_error` | Acción no permitida | Falta el ID en data/audio.json y su conexión |
| `ui_hud_attention_tick` | Contador de puntos que sube | Falta el ID en data/audio.json y su conexión |
| `ui_nickname_confirm` | Confirmar el apodo | Falta el ID en data/audio.json y su conexión |
| `ui_nickname_key` | Teclear una letra del apodo | Falta el ID en data/audio.json y su conexión |
| `ui_pause_close` | Cerrar la pausa | Hoy suena ui_back |
| `ui_pause_open` | Abrir la pausa | Hoy suena ui_confirm |
| `ui_quit_prompt` | Aviso de salir sin guardar | Falta el ID en data/audio.json y su conexión |
| `ui_rebind_conflict` | Conflicto de asignación | Falta el ID en data/audio.json y su conexión |
| `ui_rebind_done` | Tecla asignada | Falta el ID en data/audio.json y su conexión |
| `ui_rebind_wait` | Esperando la nueva tecla | Falta el ID en data/audio.json y su conexión |
| `ui_system_notice` | Aviso del sistema («Recuerdo obtenido…») | Falta el ID en data/audio.json y su conexión |
| `ui_title_start` | Pantalla de título | No existe |
| `ui_toggle` | Cambiar una opción Sí / No | Falta el ID en data/audio.json y su conexión |
| `vox_isak_blip` | Blip de Isak (habla desde el Mundo 5) y de Isak Optimizado | Hoy hablan sin blip (no tienen entrada en text_blips) |
| `vox_linterna_blip` | Blip de la Linterna | Falta el ID en data/audio.json y su conexión |
| `vox_system_blip` | Blip de los avisos del sistema | Recomendado: sin blip |

**Nombres antiguos ya sustituidos** (no hacerlos aparte): `sfx_combo_embestida` → `sfx_combo_ram`; `sfx_combo_filo` → `sfx_combo_edge`; `sfx_combo_sismo` → `sfx_combo_quake`; `sfx_w6_node_disconnect` → `sfx_w6_node_off`; `sfx_w6_pause_on` → `sfx_w6_airplane_on / sfx_w6_airplane_off`; `sfx_w6_protocol_ready` → `sfx_w6_protocol_slot`; `vox_eco_blip` → `vox_eco_blip_cache / _kernel / _raiz`. `sfx_w6_copy_silent`: las copias del Mundo 6 no suenan a propósito.

## 6. Referencia técnica (para integrar)

- **Fuente única:** `data/audio.json` (bus, volumen, variantes `files`, `pitch_random`, `loop`, `cooldown_s`, `time`, `cue` y qué señal dispara cada sonido: `event_bus`, `nodes`, `ambience`, `steps`, `text_blips`). Lo lee el autoload `AudioManager` (`scripts/autoload/audio_manager.gd`) y lo valida `python3 tools/validate_audio.py` (`--missing` lista los IDs sin archivo).
- **Buses** (`default_bus_layout.tres`): `Master` (limitador), `Music`, `World`, `Ambience`, `Voice`, `UI`, todos a `Master`. Volumen de cada uno en Pausa > Ajustes > Sonido (`settings.cfg`).
- **Archivo ausente = silencio**, sin error. Si en `files` no se pone extensión, el juego prueba `ogg`, `wav` y `mp3` en ese orden: basta con dejar un `.ogg` con el mismo nombre y borrar el `.wav` provisional, sin tocar el JSON.
- **Integrar un definitivo:** copiar el archivo a `assets/audio/` con el nombre del ID, borrar el provisional si cambia la extensión, importar (abrir el proyecto o `$GODOT --headless --path . --import`) y subir el `.import` junto al audio; añadir el ID a `FINAL` en `tools/gen_sound_list.py` y regenerar esta lista (`python3 tools/gen_sound_list.py`). No volver a ejecutar `tools/gen_audio_placeholders.py` sobre los definitivos (reescribe los `.wav` con el mismo nombre).
- **ID nuevo:** añadirlo a `data/audio.json` con su conexión, a `SOUNDS` en `tools/gen_sound_list.py` y regenerar. `tests/test_sound_list.py` falla si la lista no cubre todos los IDs del catálogo o si no está al día.

## Probar sonidos sin reexportar

Resumen de la carpeta de audio externo (2026-10-21; prueba `tests/test_audio_external.gd`): en el juego exportado, `audio/` junto al ejecutable; en el editor, `user://audio_override/`; `ISAK_AUDIO_DIR` sustituye a ambas. `<nombre>.ogg` / `.wav` / `.mp3` (mayúsculas indiferentes; prioridad ogg > wav > mp3), donde `<nombre>` es el ID (sustituye a todas sus variantes) o una variante de `files`. Formatos: Ogg **Vorbis** (no Opus), WAV PCM 8/16/24/32 bits o coma flotante, mono o estéreo, cualquier frecuencia; MP3. Bucle, bus, volumen, variación y enfriamiento siguen siendo los del catálogo. Un archivo inválido avisa una vez por ID en el log y suena el empaquetado. La carpeta se relee al volver a la ventana del juego si cambió (`AudioManager.reload_external_audio()`).

## Decisiones (2026-10-20)

1. **Origen:** lo crea a mano un amigo del usuario; sin librerías CC0 ni IA. Los nombres de archivo son los IDs.
2. **Estilo:** chiptune como base; capas cálidas solo en Recuerdos, en el hub (ambiente) y en los finales.
3. **Música del 1-3 y metrónomo:** la música no va sincronizada al compás; el metrónomo tiene su propio tic.
4. **Señales sonoras de accesibilidad:** activadas por defecto.
5. **Blips de texto:** sí; el de Eco cambia entre Caché, Kernel y Raíz. La UI nunca dice «vuelta», «Easy», «Normal» ni «Hard».
6. **Hub:** solo ambiente, sin música.
7. **Pasos de Isak:** se oyen.
8. **Créditos:** sí, al final de los finales. **Pantalla de título:** sin decidir.
9. **Sistema de audio:** `AudioManager`, `data/audio.json` y seis buses, con sonidos provisionales por script.
