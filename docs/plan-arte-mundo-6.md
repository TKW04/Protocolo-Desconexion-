# Arte del Mundo 6 con AutoSprite (`propuesta-mundo-6.md` §9.2)

Presupuesto de `propuesta-mundo-6.md` §9.2, autorizado por el usuario el 2026-11-04: **hasta 50 créditos** (Nodo Maestro: base 3 + poses `Restoring`, `Duplicating`, `Defrag` 9 + animaciones turbo `idle`, `window_open`, `swap`, `rise`, `descend`, `defeat` 30 = 42; Isak Optimizado de rodillas, pixelándose: pose 3 + animación 5 = 8). Sin la animación opcional `escape_walk_back`. **Sin reintentos sin otro permiso**: si una pieza sale mal, se para y se anota. Flujo y lecciones de El Vendedor (`plan-arte-mundo-5.md`).

## 1. Créditos (2026-11-04)

| # | Llamada | Pieza | Créditos | Saldo tras la llamada |
|---|---|---|---|---|
| — | `get_account` | | 0 | **213** (no 198: la memoria se había quedado corta, como en los Mundos 2 y 5) |
| 1 | `create_character` (`pixelArt`, `isHumanoid: false`) | «Nodo Maestro» (`cmw25b3ml01a9u4d4c40gtphw`) | **3** | 210 |
| 2 | `generate_pose` sobre «Isak» (`cmv8jdhmp002dx53v31enxx9m`) | «Kneeling Defeated» (`cmw25c3ze01b9u4d4eizfg4q7`; job `cf_3764e071-…`) | **3** | 207 |
| 3 | `generate_spritesheet` turbo (`custom`, `first_frame_pose_id` la pose, `raw_prompt`, 25 cuadros de 512, sin bucle) | `kneel_pixelate` (job `wf_77bbee86-…`, video `cmw25cpzj01c1u4d4fwf1qcmf`, hoja `cmw25dr8u01d0u4d4nbnaffta`) | **5** | 202 |
| | | **Total** | **11** (tope 50) | **202** |

## 2. Nodo Maestro: el base salió mal (PARADO, pendiente de permiso)

- **Prompt** (en inglés, solo lo que debe verse, «Only the rack, nothing else»): `characterDescription` «a tall perfect server rack that restores itself; it has no face, always faces the viewer; a thin LED strip near the top, rows of drive bays with small pale blue lights and a closed round hatch in the middle that hides its core»; `prompt` «A tall narrow server rack seen straight from the front, twice as tall as it is wide, cold silver-grey metal with a thick near-black outline and pale silver trim. Near the top: a thin horizontal dark LED strip with one small pale blue light. Below: rows of identical dark drive bays, each with a tiny pale blue LED. In the middle: a closed round metal hatch. Clean, tidy, symmetrical. No face. Only the rack, nothing else. Clean 16-bit pixel art, flat colors, few shades, plain white background.»
- **Resultado:** `pixelArt` pintó **un chibi humano** (chico pelirrojo con capa violeta y túnica azul), sin nada de un rack (`hojas/master_node/base.png`, copia `docs/capturas/arte-autosprite-2026-11-04/nodo_maestro_base_fallido.png`). Es la lección de Alerta Mayor, Autoplay y la Curadora llevada al extremo: allí el chibi salía **debajo** del objeto y se recortaba; aquí no hay objeto que recortar. Los 3 créditos no dan nada utilizable.
- **No se gastó nada más en el Nodo Maestro** (regla de la tarea): ni poses ni animaciones. El jefe sigue con el arte provisional por código (`MasterNodeFx`); `assets/levels_preview/6-boss/` no cambia.
- **Opciones para el usuario:** (a) **reintentar el base** (3 créditos) con `pixelArt: false` (turbo 1 o pro 3) o con otra redacción, y después las poses y las hojas (39); (b) **subir gratis** un base propio con `upload_character` (p. ej. el rack provisional de `MasterNodeFx` redibujado a rejilla 4 por script con la paleta B, o el base de (a) limpiado) y gastar solo las poses y las hojas (39). En cualquier caso quedan 39 créditos del tope (50 − 11).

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
