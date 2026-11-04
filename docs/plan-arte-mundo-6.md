# Arte del Mundo 6 con AutoSprite (`propuesta-mundo-6.md` §9.2)

Presupuesto de `propuesta-mundo-6.md` §9.2, autorizado por el usuario el 2026-11-04: **hasta 50 créditos** (Nodo Maestro: base 3 + poses `Restoring`, `Duplicating`, `Defrag` 9 + animaciones turbo `idle`, `window_open`, `swap`, `rise`, `descend`, `defeat` 30 = 42; Isak Optimizado de rodillas, pixelándose: pose 3 + animación 5 = 8). Sin la animación opcional `escape_walk_back`. **Sin reintentos sin otro permiso**: si una pieza sale mal, se para y se anota. El base del Nodo Maestro salió mal y, por decisión del orquestador (opción b), se dibujó por script y se subió gratis. Flujo y lecciones de El Vendedor (`plan-arte-mundo-5.md`).

## 1. Créditos (2026-11-04)

| # | Llamada | Pieza | Créditos | Saldo tras la llamada |
|---|---|---|---|---|
| — | `get_account` | | 0 | **213** (no 198: la memoria se había quedado corta, como en los Mundos 2 y 5) |
| 1 | `create_character` (`pixelArt`, `isHumanoid: false`) | «Nodo Maestro» (`cmw25b3ml01a9u4d4c40gtphw`) | **3** | 210 |
| 2 | `generate_pose` sobre «Isak» (`cmv8jdhmp002dx53v31enxx9m`) | «Kneeling Defeated» (`cmw25c3ze01b9u4d4eizfg4q7`; job `cf_3764e071-…`) | **3** | 207 |
| 3 | `generate_spritesheet` turbo (`custom`, `first_frame_pose_id` la pose, `raw_prompt`, 25 cuadros de 512, sin bucle) | `kneel_pixelate` (job `wf_77bbee86-…`, video `cmw25cpzj01c1u4d4fwf1qcmf`, hoja `cmw25dr8u01d0u4d4nbnaffta`) | **5** | 202 |
| — | `upload_character` (`isHumanoid: false`) | «Nodo Maestro (rack por script)» (`cmw25m5cg00917dbvg02stjdu`), base de `tools/gen_master_node_base.py` | 0 | 202 |
| 4 | `generate_pose` | `Restoring` (`cmw25msgr002nejalrrmn64he`): franja y LED encendidos, líneas de luz en las bahías | 3 | 199 |
| 5 | `generate_pose` | `Duplicating` (`cmw25muqe009n7dbv44uf6j5i`): brillo plateado con líneas de barrido | 3 | 196 |
| 6 | `generate_pose` | `Defrag` (`cmw25mt64002rejal162109pl`): bahías medio fuera, a izquierda y derecha | 3 | 193 |
| 7 | `generate_spritesheet` turbo (una llamada, 6 × 5; `first_frame` con las poses, `raw_prompt`, 25 cuadros de 512) | `idle`, `window_open`, `swap`, `rise`, `descend`, `defeat` | **30** | **163** (`get_account`) |
| | | **Total** | **50** (tope 50) | **163** |

## 2. Nodo Maestro

### 2.1 Primer base: salió mal

- **Prompt** (`create_character`, `pixelArt`): «A tall narrow server rack seen straight from the front, twice as tall as it is wide, cold silver-grey metal with a thick near-black outline and pale silver trim. Near the top: a thin horizontal dark LED strip with one small pale blue light. Below: rows of identical dark drive bays, each with a tiny pale blue LED. In the middle: a closed round metal hatch. Clean, tidy, symmetrical. No face. Only the rack, nothing else. Clean 16-bit pixel art, flat colors, few shades, plain white background.»
- **Resultado:** `pixelArt` pintó **un chibi humano** (pelirrojo con capa) sin nada de un rack (`hojas/master_node/base.png`, copia `docs/capturas/arte-autosprite-2026-11-04/nodo_maestro_base_fallido.png`). Sin reintento (regla de la tarea): 3 créditos perdidos.

### 2.2 Base por script y subida gratis (opción b, decisión del orquestador)

`tools/gen_master_node_base.py` dibuja el rack a la rejilla del juego (48 × 96 píxeles de arte = la caja de 3 × 6 tiles) con la paleta B y la forma del provisional: contorno `nube_noche`, cuerpo `gris_torre`, filo `plata` / `plata_clara`, franja de LED arriba, seis bahías con su LED `azul_cable` y la escotilla redonda del núcleo abajo (a la altura de `core_dy_px`). Salida `hojas/master_node/base_art.png` y `base_upload.png` (×10 sobre blanco, 1024²), subida con `upload_character`. Base, poses: `docs/capturas/arte-autosprite-2026-11-04/nodo_maestro_base_y_poses.png`.

### 2.3 Poses y animaciones (todas a la primera)

- Poses `Restoring`, `Duplicating` y `Defrag` (prompts: «the same server rack, same pixel art style, same size, proportions and colors as the base image, seen straight from the front…», «Only the rack on a plain white background, nothing else in the picture»): bien las tres.
- Hojas (prompts: vista de frente, cámara fija; `idle` de `Restoring` a `Restoring` en bucle, las líneas de luz laten de arriba abajo; `window_open` desde el base, la escotilla gira y se abre dejando ver un hueco oscuro; `swap` del base al base, brillo plateado con barrido y vuelta; `rise` de `Defrag` a `Defrag` en bucle, las bahías se reordenan; `descend` de `Defrag` al base, las bahías vuelven a su sitio; `defeat` desde el base, se apagan las luces, salen las bahías vacías y se inclina). Hojas: `idle` `cmw25qa3a00hnogx9dect50s2`, `window_open` `cmw25p4o400h6ogx9xwynk0xi`, `swap` `cmw25pyu600j87dbvkfn86wab`, `rise` `cmw25ppdi00hdogx93vr1hsfg`, `descend` `cmw25pmoo00j17dbvvoy9wrlz`, `defeat` `cmw25pbj000iv7dbvbwcx5dxl` (identificadas mirándolas) en `hojas/master_node/<anim>/spritesheet.png`. Contacto (uno de cada tres): `docs/capturas/arte-autosprite-2026-11-04/nodo_maestro_cuadros.png`.

### 2.4 Integración

- `/usr/bin/python3 tools/import_boss_master_node.py` (148 PNG en `assets/sprites/bosses/master_node/`; `--check`; prueba `tests/test_import_boss_master_node.py`, 4): la caja del cuerpo de la celda de referencia llena 48 × 96 de arte con 10 × 4 de margen (lienzo de **272 × 416** en (−40, −16) del rack, `MasterNode.ART_BODY_OFFSET`; hasta el 2026-11-04, 8 × 4 y 256 × 416, que recortaban los últimos cuadros de `defeat`); paleta `mundo6_provisional.gpl` sin rojos, ámbares ni el Lavanda; borde de la silueta en `plata` (≥ 3:1 con `cielo_fondo` y `gris_jugable`); en `idle`, `window_open` y `swap` se borra lo que queda fuera de las columnas del cuerpo (una mancha blanca suelta que dejó la IA a la izquierda); en `window_open` la escotilla abierta, que quedaba al lado de su hueco y con el núcleo por código parecían dos compuertas, se repinta con la rejilla del primer cuadro (2026-11-04, `docs/propuesta-mundo-6.md` §11.1).
- **Cuándo** (`MasterNode.get_art_frame(copy)`, `ART_ANIMS`): `idle` por defecto; `window_open` al abrirse la ventana (se queda abierta); en la fase 2, tras cada intercambio `swap` (1 s) y después `window_open`; la copia repite lo del real `delay_s` tarde; en la fase 3 `rise` (bucle) con el rack arriba, `descend` mientras baja (por su progreso) y `window_open` abajo; `defeat` desde el golpe final, y el desarme en píxeles suelta su último cuadro. `MasterNodeFx._draw_rack` dibuja el cuadro y encima, en la franja del arte (`ART_LED_RECT`), **el LED por código** que mira a Isak y se pone en rojo fijo con la ventana; anillo, cuenta, carteles, cables, ondas, abanicos, columnas y sectores siguen por código. Sin los cuadros, el provisional.
- **Sin cambios**: tiempos, cajas, fases, datos y el rack no sólido.
- Pruebas: `test_master_node_boss` 13/13 (nueva `test_final_art_follows_its_state`), `test_master_node_reward` 5/5, `test_world6_step25` 10/10, `tests/test_boss_validator.py` OK, `tests/test_import_boss_master_node.py` 4/4.
- Capturas regeneradas y revisadas (`tools/render_level_6_boss.gd`, con ventana y `ISAK_SAVE_PATH=user://art_render_save.json`): las 17 de `assets/levels_preview/6-boss/`; recortes `docs/capturas/arte-autosprite-2026-11-04/juego_nodo_maestro_rack.png` y `juego_nodo_maestro_fases.png`.

### 2.5 Defectos vistos (a ojo)

- `window_open`: la escotilla abierta queda **al lado** del hueco (se lee como «dos escotillas»); el núcleo rojo por código cae en el hueco.
- `idle`: la IA pintó algunos LED rojos; reducidos sin rojo caen en gris (correcto, pero se pierde el parpadeo).
- `defeat`: el rack se inclina y las bahías salen fuera del margen de 8 px en los últimos cuadros (se recortan un poco por los lados).
- En la fase 2 el destello plateado de `swap` y el blanco del `flash_s` por código se suman: un instante los dos racks se ven casi blancos.
- Ya pasaba antes (no es del arte): con el golpe final de la fase 3 el rack vuelve arriba (`_lift = 1` al cerrarse la ventana), así que `defeat` se ve medio fuera de la pantalla en `14_golpe_final`.
- El bot de las capturas recibe 1 golpe de la onda de datos (ideal: 0); el arte no cambia la lógica (las capturas del provisional se hicieron con otro estado del bot); no se corrió el bot del jefe (lo corre el orquestador).

## 3. Isak Optimizado de rodillas, pixelándose (HECHO)

### 3.1 Prompts

- **Pose** (vista lateral a la derecha, como las demás de Isak): «Same character (Isak), same pixel art style, colors and proportions as the base image. Strict side view (pure profile) facing RIGHT. Defeated and exhausted, he has fallen to his knees: both knees on the floor, lower legs flat behind him, upper body slumped forward, head hanging down, the left hand pressed flat on the floor in front of his knees to hold himself up, the right hand still holding his black smartphone low near the floor. Backpack on his back. Tired, sad expression. Full body visible, no ground, no shadow, no effects, no text, flat solid background.» Salió bien a la primera (`hojas/kneel_right/pose.png`, copia `docs/capturas/arte-autosprite-2026-11-04/isak_pose_rodillas.png`; fondo magenta de croma).
- **Animación** (desde la pose): sigue de rodillas, tiembla y se pixela «like a broken digital copy»: cuadrados que se sueltan del contorno, del pelo, los hombros y la espalda, suben y se apagan, con franjas horizontales de glitch; al final sigue de rodillas pero deshaciéndose.

### 3.2 Resultado

Hoja `hojas/kneel_right/spritesheet_512.png` (25 × 512) reducida a 256 (`spritesheet.png`; contacto `docs/capturas/arte-autosprite-2026-11-04/isak_rodillas_hoja.png`): **0-10** quieto de rodillas (temblor leve), **11-19** se pixela con cuadrados que suben y franjas de glitch, **20-24** casi deshecho y con **magenta** del croma de la pose en las franjas. Se usan 0, 3, 6, 9 y 11-19 (13 cuadros a 10 fps = 1,3 s, `kneel_s` 1,4); el magenta suelto que quedaba se quita en `tools/prep_kneel_sheet.py`.

### 3.3 Integración

- `tools/prep_kneel_sheet.py` → `tools/import_sheet.py` (comando en `docs/guia-sprites-ia.md`; escala 0,539326 de Isak, centrado en el cuerpo con `--anchor-x 130`) → `assets/sprites/isak/isak_kneel_NN.png` (13) → `tools/build_isak_frames.gd` (`kneel`, 10 fps, sin bucle) → `scenes/player/isak_frames.tres`.
- `IsakOptimized._anim_for_state`: de rodillas (`FinalEndingEscape` KNEEL y el panel de la recompensa, con el árbol en pausa) usa `kneel`; sin los cuadros, `death` como antes. Sigue siendo la hoja de Isak con `optimized_copy.gdshader` (sin halo de rodillas, como ya estaba). Isak no la usa.
- **Sin cambios**: tiempos (`kneel_s`), etapas del escape, cajas y datos.
- Capturas regeneradas (`tools/render_level_6_final.gd`, con ventana y un guardado propio, `ISAK_SAVE_PATH=user://art_render_save.json`, para no tocar `user://bot_save.json`): solo cambian `17_de_rodillas` y `18_sin_cobertura` de `assets/levels_preview/6-final/` (las demás, idénticas píxel a píxel). Recorte ampliado: `docs/capturas/arte-autosprite-2026-11-04/juego_isak_rodillas.png`.
- Pruebas: `test_isak_optimized` 8/8, `test_final_boss_rollback` 6/6, `test_final_boss_laps` 5/5, `test_world6_step25` 10/10, `test_isak_animations` 19/19, `test_master_node_boss` 12/12, `test_master_node_reward` 5/5.

### 3.4 Defectos vistos (a ojo)

- No hay **caída** a las rodillas: la hoja empieza ya de rodillas (el cambio desde la pose anterior es instantáneo, como antes con `death`).
- La captura 17 cae en los primeros cuadros (aún entero, con una franja de glitch); el pixelado fuerte llega al final de `kneel_s` y queda congelado bajo el panel de «Sin cobertura».
- Mochila marrón, como en todas las hojas de Isak de AutoSprite.
