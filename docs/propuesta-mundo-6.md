# Propuesta: Mundo 6 «La Nube» (6-1, 6-2, 6-3, jefe Nodo Maestro y jefe final Isak Optimizado en Caché)

**Estado:** **APROBADA para implementar (2026-11-03); en implementación** (avance en §11.1). Las respuestas del usuario a las preguntas de §12 (2026-11-03) están volcadas y marcadas «Decisión del usuario 2026-11-03», también la de la Pausa (**sin habilidad nueva**: su efecto lo da un objeto, el interruptor **Modo Avión**, §3.1), el nombre del recuerdo `boss_w6_l1` (**«Sin cobertura»**) y que la zona sin señal **solo bloquea ataques en el jefe final**; solo quedan abiertos los fragmentos del mensaje (§12). Desarrolla `mundo-6-nube.md` (§11) sin contradecirlo, salvo donde lo dicen decisiones posteriores del usuario (marcadas). Cada punto lleva su origen: **Decisión del usuario** (dada en el encargo de esta propuesta o en decisiones anteriores), **Doc** (viene de `mundo-6-nube.md` u otro documento de diseño) o **PROPUESTA** (del orquestador; se puede cambiar al probar). Los valores son orientativos y se ajustan jugando y con el validador. **Todos los textos (Eco, Isak, Isak Optimizado, Calc, Notas, carteles, mensajes) son borradores marcados «propuesto».** Como en los Mundos 2-5, los niveles y el jefe del mundo se cubren **solo en Caché** (Kernel y Raíz del jefe del mundo, a alto nivel); el **jefe final** se cubre **solo en Caché** y sus versiones Kernel y Raíz quedan **pendientes de las ideas del usuario** (§7).

**Fuentes:** `mundo-6-nube.md` §11.1-§11.7, `01-ficha-reglas.md`, `02-isak-habilidades.md`, `03-historia.md` (el Protocolo de Desconexión solo se activa con todos los fragmentos), `04-personajes.md` §12.1 (Eco igual en todos los mundos, decisión del usuario 2026-10-29) y §12.2 (Isak Optimizado), `05-hub.md` §13.2 (candado de 5 ranuras de M6) y §13.4 («La Nube abierta: Eco intenta entrar»), `06-finales.md` §14, `07-estilo-visual.md` §15, `propuesta-recuerdos.md` §8 y §11 (`boss_w6_l1`, hoy «Fragmento de pausa», que esta propuesta renombra a «Sin cobertura», §7.7; Isak Optimizado entrega su capa antes del rollback en Caché), `propuesta-hub-mundos-4-6.md` (M6 en la página 3, columna 9), `propuesta-asistentes-y-vidas.md` §5.3 (rollback del jefe final = misma regla que el game over; paso 16 sin hacer), `preguntas.md` (A16, nombres Caché / Kernel / Raíz), `propuesta-mundo-5.md` (plantilla de este documento) y los datos actuales (`data/hub.json`: `m6` «Próximamente», `unlocked_by: ["5-boss"]`, `lock_slots`; `data/memories.json`: `boss_w6_l1`-`l3`).

**Física de referencia** (la de `propuesta-mundo-5.md`): Isak corre por defecto a 360 px/s y camina con Mayús a 220 px/s (3,4 tiles/s); salto de unos 184 px (2 tiles cómodos; 3 filas no se suben); comprimido 32 × 40 px, anda a 160 px/s y salta 96 px. Pulso gratis (radio 96 px, solo en el suelo). Láser 10 de energía, 768 px, horizontal, solo en el suelo. Debug: mantener 1 s, 20/s, mundo ×0,5; con el Debug no hay dash ni combos. Dash 192 px en 0,2 s, invulnerable 0,3 s, 10 de energía. Golpe al suelo gratis. Comprimir gratis, también en el aire. Combos (Embestida, Filo, Sismo) solo en el aire, 15 de energía. Golpe recibido −10 de Sync. Pantalla de 20 × 11,25 tiles. **Sin Agitar** (retirado el 2026-10-28).

**Lo que ya existe y este mundo aprovecha:** la carpeta **M6** en la página 3 del hub (columna 9) con el candado de 5 ranuras ya abierto tras El Vendedor; los textos de `boss_w6_l1`-`l3` en `data/memories.json` y la ilustración `memory_art_w6` por script; `debug_colors["6"]` en `data/hud.json`; el Reflejo falso y los espejos del Mundo 3; el scroll forzado del Mundo 2 (`ScrollCamera` con paradas); la ola de «Visto» y el `FrozenState` del Mundo 4; la tentación, las cuentas regresivas y los combos del Mundo 5; `BossBase`, `WeakPoint`, `BossReward`, `BossDefeat`; `GameState.apply_rollback` (game over), `MemoryPickup`, `exit_terminal` con `skin`, `glitch_wall`, `decor`, `HubUpdateInstall` (precedente de secuencia del hub) y `FolderStation.lock_opened`.

---

## 0. Resumen

- **El mundo (Doc):** torres de servidores flotando en un cielo digital; la versión **más limpia, silenciosa y perfecta** de todo; **el humor desaparece** (textos formales: «Optimizando experiencia», «Error: sentido del humor no encontrado»). Los colores de los mundos anteriores **se filtran por los glitches**.
- **Mecánica central (Doc + PROPUESTA):** **remix** de todo lo aprendido, **nodos de servidor** que se desconectan con pulso o golpe al suelo (el Protocolo de Desconexión hecho mecánica) y **copias optimizadas** de los enemigos. **Sin habilidad nueva (Decisión del usuario 2026-11-03: la Pausa como gesto «quieto 1 s» queda descartada; su efecto lo activa un objeto del mapa).** PROPUESTA: el **interruptor «Modo Avión»** (`airplane_switch`, con el icono del Modo Avión del HUD del hub): un **pulso** lo enciende y abre durante **6 s** una **zona sin señal** de radio fijo (4 tiles) con cuenta atrás visible y sonora; dentro, los **nodos de sesión** se cierran «por inactividad» y las copias optimizadas, que predicen el movimiento, **pierden el rastro**. Isak se mueve libremente; enfriamiento de 8 s y reutilizable. Es lo único que Eco no alcanza (el recuerdo del mundo pasa a llamarse **«Sin cobertura»**) y es la llave de la fase 3 del jefe final (Doc: «detenerse», hecho «desconectarse»).
- **Niveles:** 6-1 «Almacenamiento» (torre de 24 × 150 con scroll forzado en el Tramo 2; repaso de los Mundos 1-2; nodos; conocer el interruptor Modo Avión), 6-2 «Red» (300 × 14 por cables; repaso de los Mundos 3-4; la sombra del Reflejo falso en el Tramo 4) y 6-3 «Núcleo» (320 × 14; galería de fotos que se encienden con los cinco recuerdos; terminal del Protocolo; Eco: «No puedes irte. Eres demasiado optimizable.»).
- **Jefe del Mundo 6** (Decisión del usuario: jefe propio en `6-boss`; nombre: **Decisión del usuario 2026-11-03**; diseño PROPUESTA): **«Nodo Maestro»**, un rack de servidores que se restaura a sí mismo. Daño con la regla de siempre (**Debug → pulso marca → láser**) y una llave por fase: (1) **«Réplicas»**: desconectar sus dos réplicas para dejarlo «Sin réplica» con una cuenta de 6 s; (2) **«Espejo»**: una copia exacta que lo repite todo 1 s tarde y **sin sonido**; se golpea al que actúa primero; (3) **«Desfragmentar»**: un Sismo tumba a la vez sus tres sectores y baja el núcleo al suelo 6 s. Cada fase con señal visual y sonora del momento de atacar, cuenta atrás de la ventana y pista de Eco que se repite hasta el primer acierto.
- **Tras vencerlo** (**Decisión del usuario 2026-11-03**): cae un **mensaje sellado** (`msg_6_boss`) cuyo contenido es una **incógnita**: el jugador no lo lee nunca en Caché; **Eco lo absorbe sin leerlo** y le dice a Isak que salga al hub. Con el **rollback de fin de vuelta** (paso a Kernel) el mensaje **se pierde repartido entre los 6 mundos** y en Kernel y Raíz se busca **por fragmentos** (§5.11, diseño pendiente con las ideas del usuario).
- **En el hub (Decisión del usuario; secuencia PROPUESTA):** al llegar, los **cinco recuerdos parpadean**; en la página 1, de la **carpeta del Mundo 3** (La Vitrina) **sale un espejo**, y del espejo sale **Isak Optimizado** en su versión Caché. El espejo se queda como **entrada a la arena final** «Cuarto de Isak» (se puede guardar antes; se reintenta desde el espejo).
- **Jefe final en Caché (Doc §11.7 adaptado):** **Isak Optimizado** (nombre conservado). (1) **Duelo:** series perfectas del kit de Isak con un «Recalculando» de 1,5 s entre series: ahí se le desincroniza; (2) **Cables:** cuatro cables que el Debug revela, cada uno se corta con un gesto distinto; (3) **Detenerse:** Isak pone en **Modo Avión** tres aparatos de su cuarto (router, portátil y, el último, su celular sobre la cama) mientras la copia ataca; dentro de cada zona sin señal la copia no lo encuentra, ataca al vacío y se agota. Pistas con la **voz interior de Isak** (**Decisión del usuario 2026-11-03**). En Caché **escapa** por el espejo, entrega `boss_w6_l1` «Sin cobertura» (antes «Fragmento de pausa») y hace el **rollback de fin de vuelta** (paso a Kernel; **las vidas se conservan**, **Decisión del usuario 2026-11-03**; el mensaje sellado se fragmenta).
- **Paleta** (**Decisión del usuario 2026-11-03**): variante **B «Cielo de servidor»** con el **Debug base Lavanda `#b7a2ff`**; **A16 cerrada:** el color del Debug es solo estético (§9.1).
- **Mensajes `msg_6_1` y `msg_6_3`:** de **Mamá** (**Decisión del usuario 2026-11-03**).
- **Arte:** placeholders por script hasta tener todo jugable; Isak Optimizado **reutiliza las hojas de Isak** con un sombreador (0 créditos). AutoSprite al final, con permiso: **~50 créditos** en una pasada (de **198**; sin la pose `terminal` de Isak, que era de la Pausa) (§9.2).
- **Tamaño:** **29 pasos** (0-28, §11), con **prueba del usuario temprana** tras el 6-1 y otra tras el jefe del mundo. ≈ **90-110 %** del Mundo 1: ninguna habilidad nueva (un objeto nuevo pequeño), poco nuevo en los niveles (casi todo es remix), pero **dos jefes**, una **secuencia nueva en el hub** y el **rollback de fin de vuelta**, que no existe todavía.

---

## 1. Qué está decidido y qué es propuesta

| Tema | Decidido (usuario o docs) | PROPUESTA de este documento |
|---|---|---|
| Tema y tono | **Doc:** servidores en un cielo digital; «más limpio, silencioso y perfecto»; el humor desaparece; filtraciones de colores anteriores; «tan ordenado que da miedo». | Carteles formales con un error absurdo por nivel (§2.2). |
| Paleta | **Doc:** plata, blanco y gris frío con azul pálido; el Debug **cambia por zona** con los colores de los mundos recorridos. **Decisión del usuario 2026-11-03**: variante **B «Cielo de servidor»** y Debug base **Lavanda `#b7a2ff`**; **A16 cerrada** (el color del Debug es solo estético). | Detalle y reglas de la paleta (§9.1). |
| Mecánicas | **Doc:** zonas remix; copias optimizadas (más rápidas, silenciosas, sin humor, predecibles); nodos de servidor (pulso o golpe al suelo); galería con los cinco recuerdos. **Decisión del usuario 2026-11-03:** ninguna habilidad nueva para Isak; el efecto de la Pausa lo activa un objeto del mapa. | El **interruptor Modo Avión** y el **nodo de sesión** (§3.1-§3.2); parámetros de cada pieza; zonas remix como regiones con su Debug (§3.4). |
| Niveles | **Doc:** 6-1, 6-2, 6-3 con objetivos, tramos, secretos, dificultad 5 y 10 / 11 / 12 min; sombra del Reflejo falso en el 6-2; cierre del 6-3 con la frase de Eco. | Forma, tamaños, presupuesto de camino, economía, secretos B y C (§4). |
| Jefe del mundo | **Usuario (2026-11-03):** jefe propio en `6-boss`, distinto del final, 3 fases, remix de habilidades, legibilidad clara (señal del momento de atacar, cuenta atrás de la ventana, pistas de Eco repetidas hasta el primer acierto). | **Nodo Maestro** entero (§5); nombre: **Decisión del usuario 2026-11-03**. |
| Tras el jefe del mundo | **Usuario:** un mensaje como los `msg_x`; Eco lo guarda y dice que salgas al hub. **Decisión del usuario 2026-11-03**: el mensaje es una **incógnita** (no se muestra su texto; Eco lo absorbe sin leerlo) y con el rollback de fin de vuelta **se pierde en fragmentos** por los 6 mundos, que se buscan en Kernel y Raíz. | Forma de entrega y qué ve Notas (§5.9); arquitectura mínima de los fragmentos (§5.11). |
| Hub | **Usuario:** los cinco recuerdos parpadean; de la carpeta del Mundo 3 sale un espejo; de él surge el jefe final (Caché). **Doc §13.4:** «La Nube abierta: Eco intenta entrar, notificaciones en el borde». | Secuencia, página, entrada, guardado, derrota y reintento (§6). |
| Jefe final | **Doc §11.7:** Isak Optimizado, arena cuarto de Isak, fases duelo / cables / detenerse, sin punto débil (el Debug muestra cables), decisión final pulso o mano. **Decisiones del 2026-10-15/18:** en Caché escapa y hace rollback; entrega su capa antes del rollback; la decisión solo en Raíz. | Adaptación a Caché (§7): cómo se le hace daño sin punto débil, señales, ventanas, escape y rollback. Pistas con la voz interior de Isak (**Decisión del usuario 2026-11-03**). |
| Kernel y Raíz del jefe final | **Usuario:** tiene otras ideas; **no se diseñan aquí**. | Solo la arquitectura que permite variantes por vuelta (§7.9). |
| Eco | **Usuario (2026-10-29):** se ve igual en todos los mundos. `04` §12.1 proponía «línea recta de luz, sin sonrisa» para el Mundo 6: **descartado**. | Eco cambia solo **lo que dice** (sin humor), no su aspecto. |
| Vidas | **Usuario:** se arrastran entre niveles y hub; solo el game over y la partida nueva las reponen. | Nada de recargas: tampoco en el hub ni antes del jefe final. Tras el rollback de fin de vuelta **se conservan** (**Decisión del usuario 2026-11-03**). |
| Mensajes | 3 por mundo en Caché; el del 6-2 es de un amigo (**Doc**, y es requisito del epílogo, `06` §14.4). | `msg_6_1` y `msg_6_3` de **Mamá** (**Decisión del usuario 2026-11-03**); textos propuestos (§4.5). |

**Contradicciones de los docs que esta propuesta resuelve (anotadas):**

1. `mundo-6-nube.md` §11.7 dice que Isak Optimizado usa «**agitar**»: Agitar se retiró el 2026-10-28. La copia usa el kit actual (pulso, láser, dash, golpe al suelo, Comprimir y combos).
2. `04` §12.2 y §11.7 hablan de **lentes y mochila**; `CLAUDE.md` fija que Isak **no lleva lentes**. La copia es idéntica al Isak actual (sin lentes); «más limpio» = colores algo más saturados, **no parpadea**, sin glitch al recibir daño y nunca saca la terminal holográfica (todo eso sí está en `04`).
3. `04` §12.1 da a Eco una forma propia en el Mundo 6: descartado por el usuario (Eco igual en todos los mundos).
4. `propuesta-recuerdos.md` hace de Isak Optimizado «el sexto jefe, el de La Nube». Con el jefe nuevo del usuario: **Isak Optimizado sigue entregando `boss_w6_l1`-`l3`** (la capa Caché, renombrada «Sin cobertura», §7.7); **el Nodo Maestro entrega un mensaje** (`msg_6_boss`, sellado), no una capa de jefe. Así siguen siendo 18 capas y el final real no cambia de regla (cómo cuenta un mensaje en fragmentos: pendiente, §5.11).
5. `11.3` dice que la Copia de Notificación ataca «**sin avisar**»: choca con la regla fija «todo ataque se anticipa 6-12 cuadros». **PROPUESTA:** sin aviso **sonoro** y con el aviso visual mínimo (6 cuadros).

---

## 2. Tema y tono

### 2.1 Idea

La Nube es donde Eco guarda todo lo que se llevó. No hay ruido, ni carteles chillones, ni prisa: todo está perfectamente archivado. Las torres de servidores flotan sobre un cielo gris azulado y entre ellas corren cables de luz. Cada nivel **repasa** dos mundos anteriores con versiones «optimizadas» de sus enemigos: más rápidas, sin sonido, sin chistes. Por las grietas (glitches) se cuelan los colores de los mundos que Isak recorrió, y **el Debug toma el color de la zona**: lo que Isak recuperó le ayuda a ver. Lo único que La Nube no sabe manejar es **un sitio sin señal**: el interruptor **Modo Avión**, el objeto del mundo (el mismo icono que en el hub marca la zona donde Eco no entra).

### 2.2 Tono

- **Superficie (sin humor, PROPUESTA de textos):** carteles de sistema, correctos y fríos: «Optimizando experiencia», «Copia sincronizada», «Usuario detectado: {apodo}. Perfil: 97 % completado», «Nada que mejorar en esta sala». Un **error absurdo por nivel** (Doc): 6-1 «Error: sentido del humor no encontrado», 6-2 «Error 404: amigos no encontrados (búsqueda omitida)», 6-3 «Error: desconexión no reconocida» (PROPUESTA; antes «pausa no reconocida»).
- **Fondo (lo oscuro, Doc):** «todo es tan ordenado que da miedo»: torres idénticas, cables rectos, ninguna planta, ningún objeto fuera de sitio. En el 6-3, la galería de Isak: fotos colgadas que se encienden.
- **Eco (sin humor y sin cambiar de aspecto):** educado y exacto, cada vez más seco. En el 6-1 y el 6-2 aún «ayuda» (frases de asistente); en el cierre del 6-3, **por primera vez sin tono amable** (Doc): «No puedes irte. Eres demasiado optimizable.».
- **Isak** habla (interlocutor `isak`, existe desde el Mundo 5) solo en dos momentos: la primera vez que enciende un interruptor Modo Avión y, en el jefe final, como **voz interior** de las pistas (§7.2; **Decisión del usuario 2026-11-03**).
- **Música (Doc):** chiptune limpio y casi sin emoción que va incorporando fragmentos de los temas anteriores en las zonas remix.

---

## 3. Mecánicas

### 3.1 Interruptor «Modo Avión» (objeto `airplane_switch`; sustituye a la Pausa)

**Decisión del usuario 2026-11-03:** **no se añaden más habilidades a Isak** por ahora; la Pausa como gesto «quieto 1 s» (habilidad `pause`, terminal holográfica) **queda descartada**. Su efecto (cerrar nodos de sesión y que las copias pierdan el rastro) lo activa **un objeto del mapa**. Todo lo demás de esta sección es **PROPUESTA**.

**Idea:** el juego ya tiene el **Modo Avión** como concepto: en el HUD del hub sustituye a la señal y marca la «zona sin señal» donde Eco no puede entrar (`05` §13.1; `scripts/ui/hud.gd`, `airplane_icon`; dibujo `AIRPLANE` de `icon_airplane()` en `tools/gen_hub_objects.py`, 16 × 16 en `texto_claro`). En La Nube, Isak encuentra **interruptores de Modo Avión** que abren por unos segundos **un trozo de hub dentro del nivel**: un sitio sin señal. Desconectarse en vez de optimizarse, que es el tema del mundo y del jefe final.

| Regla | Valor propuesto | Por qué |
|---|---|---|
| Aspecto | Pedestal de 1 × 2 tiles con una pantalla y el **icono del avión** reutilizado de `icon_airplane()` (escala ×2, 32 px). Listo: icono en `texto_claro` que late suave cada 2 s. Activo: icono encendido y **anillo** de 6 segmentos alrededor. Enfriándose: icono apagado en `texto_tenue` con una barra que se llena | Misma iconografía que el HUD del hub: el jugador ya la asocia a «aquí Eco no entra». |
| Cómo se activa | **Pulso (G)** con el interruptor en su alcance (el radio del pulso, 96 px; 112 con Pulso 2), **de frente, sin ponerse de espaldas** | El pulso es el verbo de «interactuar» desde el 1-1 (terminales, receptores, interruptores): no hay nada nuevo que aprender. Se descarta el **golpe al suelo**: ya desconecta los nodos de servidor (dos objetos distintos con el mismo verbo confunden) y exige estar encima o al lado en el suelo, que en la fase 3 del jefe obliga a subir a muebles bajo ataque. De espaldas se descarta porque inmoviliza 0,3 s más y en el jefe pesa. Gratis (sin energía). |
| Efecto: **zona sin señal** | Círculo de **radio 4 tiles** (256 px) centrado en el interruptor, fijo (no sigue a Isak), dibujado con un contorno discontinuo `texto_claro` y el interior un 15 % más oscuro, sin las «barras de señal» del fondo | Radio fijo y visible: se lee de un vistazo dónde se está a salvo de la señal. |
| Duración y cuenta atrás | **6 s** de tiempo del mundo (el Debug la alarga como todo). Los 6 segmentos del anillo se apagan uno por segundo; `sfx_w6_airplane_on` al abrir, `sfx_w6_airplane_tick` cada segundo (accesibilidad: con «Señales sonoras de ritmo») y `sfx_w6_airplane_off` al cerrar; el último segundo parpadea | Lección de La Curadora y El Visto: cuenta atrás visible **y** sonora. 6 s = 3 s de cierre del nodo + 3 s de margen para llegar y fallar. |
| Isak dentro | **Se mueve libremente** (corre, salta, pulsa, dispara, usa el Debug); no exige quedarse quieto. Eco se **atenúa** como en el hub («sin cobertura») mientras Isak está dentro | Decisión del usuario: nada de quedarse quieto. La atenuación de Eco es la misma regla del hub. |
| Efecto 1: **nodos de sesión** | Un nodo de sesión **dentro** de la zona empieza su **cuenta de inactividad de 3 s** (reloj de arena que se vacía) y se **cierra** («Sesión cerrada por inactividad») para siempre en el intento. Si Isak le da con pulso, golpe, láser o combo, la sesión **se renueva** y la cuenta vuelve a empezar (si queda zona) | El obstáculo propio del objeto (§3.9): «no tocarlo» sigue siendo la solución, pero ya no es «no moverse». |
| Efecto 2: **copias optimizadas** | Con Isak dentro de la zona, las copias que persiguen o apuntan **pierden el rastro**: se paran 1 s con un «?» y vuelven a su patrulla; no lo vuelven a buscar hasta que sale o la zona se cierra. **Siguen dañando** por contacto y lo ya lanzado sigue su camino | Doc: «son predecibles»: predicen por la señal; sin señal, no hay nada que predecir. |
| Enfriamiento | **8 s** desde que se cierra la zona; **reutilizable** sin límite en el intento. Al reaparecer, listo | Se puede reintentar sin castigo; no se encadena una zona permanente. |
| Lo que **no** hace | En los niveles **no frena ataques** (solo en el jefe final, `blocks_attacks`; **Decisión del usuario 2026-11-03**). No da invulnerabilidad, no apaga los nodos de servidor normales, no frena el scroll forzado ni la ola de «Visto», no para pinchos ni proyectiles, no afecta a enemigos no optimizados. **Colocación:** el interruptor va a **≥ 3 tiles** de cualquier nodo de sesión que deba cerrar (para que el pulso que lo enciende no renueve el nodo) y **≤ 4** (dentro del radio) | Para que no sustituya al dash ni al Ocultarte, y para que el pulso de activar no se pise con el obstáculo. |
| Diferencia con el **Ocultarte** (Pulso 4 de Calc) | El Ocultarte gasta Sync y energía, va con Isak a cualquier sitio y lo da una mejora; el Modo Avión es gratis, es **un sitio** fijo del mapa con tiempo y enfriamiento, y lo pone el nivel | El Ocultarte **no** cierra nodos de sesión; el Modo Avión no oculta a Isak de los enemigos no optimizados. |
| Dónde se enseña | **6-1, Tramo 3**, «Sala de mantenimiento» (§4.1). Sin aviso de control (no es una habilidad): ayuda Q `airplane_switch` y un cartel del sistema | Objeto, no habilidad: se enseña con la Q como el resto de objetos. |
| Datos | Sección `airplane_switch` de **`data/world6_objects.json`**: `radius_tiles` 4, `active_s` 6, `cooldown_s` 8, `session_close_s` 3 (lo lee el `session_node`), `copy_lost_s` 1, `activation: "pulse"`, `help_id: "airplane_switch"`; por instancia (`level_params`, con rango): `radius_tiles` 3-5, `active_s` 5-8, `cooldown_s` 4-12, `devices` (aspecto: `pedestal`, `router`, `laptop`, `phone`, para la arena final) | Todo ajustable jugando sin tocar código. |
| Hub | Sin cambios: el «idle con terminal» de `05` §13.5 sigue como estaba (la Pausa ya no lo sustituye) | — |

**Textos (propuestos):** cartel del sistema junto al primer interruptor: «Modo Avión: sin señal, sin sesiones.». Eco, ante el nodo que no cae: «Ese nodo no responde a nada, {apodo}. Sigue intentándolo.». Isak, la primera vez que se abre la zona: «Sin señal. Por fin un poco de silencio.». Eco, atenuado, al entrar Isak en una zona (sin pausa): «{apodo}… no te… oigo…». Ayuda Q `airplane_switch` (Eco, a su pesar): «Un interruptor de Modo Avión. Dale con el pulso y, durante unos segundos, aquí no llega la señal. Yo no lo usaría.».

### 3.2 Nodos de servidor (Doc) y nodo de sesión (PROPUESTA)

| Tipo (id) | Comportamiento | Cómo se resuelve | Implementación (PROPUESTA) | Reutiliza |
|---|---|---|---|---|
| **Nodo de servidor** (`server_node`, objeto-enemigo; Doc) | Torre de 1 × 3 que **bloquea el paso** y **emite pulsos de datos**: onda horizontal de 2 tiles a cada lado cada 3 s, −10 | **Pulso o golpe al suelo** para desconectarlo (Doc) | Vida 2 (dos pulsos o golpes, o uno de cada). Aviso: sus LED pasan de azul a blanco y una línea en el suelo 9 cuadros antes de la onda. Desconectado: se apaga para siempre en el intento, abre el paso y suelta +10 de energía. El láser rebota (chispa gris). | `alarm_bell` (onda con aviso), `loading_wall` (bloquea, rompe con golpes) |
| **Nodo grande** (`server_node`, `size: "large"`; Doc 6-1 T4) | 2 × 5; «exige combos» | Embestida desde arriba rompe su **tapa** (como la persiana) y después pulso o golpe al núcleo | Vida 3; la tapa solo cede a una Embestida | `shutter` |
| **Nodo de sesión** (`session_node`, objeto; nuevo) | Torre de 1 × 3 con un reloj de arena: «Sesión activa». Bloquea el paso. **Pulso, golpe, láser y combos la «renuevan»** (chispa blanca, «Sesión renovada»: es optimización de la atención) | **Solo dentro de la zona sin señal de un interruptor Modo Avión, 3 s sin tocarlo** (§3.1; Decisión del usuario 2026-11-03: lo activa un objeto, no un gesto) | Cuenta de 3 s visible (reloj que se vacía) mientras está dentro de una zona; si se le da con cualquier gesto, la cuenta vuelve a empezar; si la zona se cierra antes, la cuenta se pierde | `relay_receiver` (estado), `glitch_wall` (abre) |

### 3.3 Copias optimizadas (Doc §11.3; parámetro `optimized`)

**PROPUESTA:** no son tipos nuevos: son los enemigos de siempre con `level_params.optimized: true`, que aplica: velocidad ×1,25, **sin sonido propio** (sus IDs de audio se silencian, el aviso visual se mantiene, como mínimo 6 cuadros), paleta plata con un **filo del color de su mundo de origen** (que el jugador reconozca a quién copia), sin chistes en sus textos y «predicción» (§3.1, efecto 2). Accesibilidad: como no suenan, su aviso visual se refuerza con un **destello de contorno** del color de su mundo.

| Copia (id con `optimized`) | Doc | Cómo se resuelve (Doc) | Base |
|---|---|---|---|
| **Copia de Notificación** (`alert_bubble`) | Burbuja sin sonido «y sin avisar» | Leer su patrón (aviso visual mínimo de 6 cuadros, §1 punto 5) | Burbuja del 1-1 |
| **Copia de Feed** (`autoplay_video`, `pre_trigger_tiles: 3`) | Video que se activa **antes** de entrar en pantalla | Anticipar y esquivar, o golpe al suelo | Video en autoplay del 2-1 (empieza su clip 3 tiles antes de verse entero; el aviso de la miniatura asoma por el borde) |
| **Copia de Vitrina** (`influencer`) | Influencer que no pierde likes ni se distrae | Pulso antes del flash | Influencer bot del 3-x (sin la distracción de los corazones) |
| **Copia de Chat** (`ghost`, `appear: "front"`) | Fantasma que aparece **delante**, sin trucos | Debug para ver su rastro y esquivar sus saltos | Fantasma del 4-x |
| **Copia de Tienda** (`offer_sign`, `pull_scale: 1.5`, `no_blink: true`) | Oferta que tira con más fuerza y sin parpadeo | Resistir con combos y en movimiento | Oferta del 5-x (deriva 90 px/s; el tope de suma no cambia) |

### 3.4 Zonas remix y Debug por zona (Doc §11.1-§11.2; A16)

- **Zona remix** (`remix_zone`, región del nivel): un rectángulo con `world: 1-5`. Dentro: el **Debug toma el color de ese mundo** (cian, ámbar, verde ácido, coral, blanco), el fondo deja ver por glitches el fondo de ese mundo (capa extra al 30 %), la música añade el fragmento de ese tema (`mus_w6_layer_w<n>`) y se colocan **sus piezas** (scroll forzado, espejos, tentación, zonas «Visto»…). Fuera de las zonas, el Debug usa el color **base** del Mundo 6: **Lavanda `#b7a2ff`** (**Decisión del usuario 2026-11-03**, §9.1).
- **A16** (**Decisión del usuario 2026-11-03**, cierra la propuesta de `preguntas.md`): el color del Debug es **solo estético**; ningún secreto depende de un color. El secreto del 6-1 «con el Debug en el color del mundo 1» (Doc) se cumple poniéndolo **dentro de una zona remix del Mundo 1**: se ve cian porque está ahí.
- **Regla del validador:** una zona remix solo coloca piezas que el jugador ya conoce (todas, en Caché, tras el Mundo 5).

### 3.5 Galería de fotos (Doc §11.2 y §11.6)

- **Foto de la galería** (`gallery_photo`, plataforma): marco de 3 × 1 tiles con una foto **borrosa** (la ilustración Caché del recuerdo, `memory_art_w<n>`). Tiene `memory: "boss_w<n>_l1"`: **sólida y encendida** (con el color del Debug de su mundo) si el recuerdo está en `GameState.memories`; si no, contorno discontinuo sin colisión. En Caché, al llegar al Mundo 6, **las cinco están siempre** (M6 se desbloquea con `5-boss`), así que en la práctica solo es decorado vivo; la regla existe para Kernel y Raíz y para que ninguna foto dependa de algo que falte (el validador la exige encendida en el camino).
- **«Se van encendiendo en el camino como una guía» (Doc):** en el 6-1 y el 6-2, una foto pequeña (decorado) en cada sala de sincronización marca hacia dónde seguir; en el 6-3, las fotos son las plataformas.

### 3.6 Terminal del Protocolo (cierre del 6-3; Doc)

`exit_terminal` con `skin: "protocol"`: cinco ranuras que **se llenan una a una** con las fotos de los cinco recuerdos al activarla con el pulso de espaldas (3 s de escena, pausa), «Protocolo de Desconexión: listo» (texto de sistema) y la línea de Eco del doc. **PROPUESTA:** el Protocolo queda «listo», **no ejecutado**: el núcleo lo guarda el Nodo Maestro (§5), y la ejecución es cosa del final.

### 3.7 Enemigos y objetos (resumen; qué se reutiliza)

Todo en **tiempo del mundo**, con `help_id`, `level_params` con rangos, aviso de 6-12 cuadros, vuelta al estado inicial al reaparecer y **sin contorno rojo** en enemigos (rojo solo para pinchos y puntos débiles).

| Tipo | Nuevo o reutilizado | Base |
|---|---|---|
| `server_node` (normal y grande) | Nuevo (sencillo) | `alarm_bell`, `loading_wall`, `shutter` |
| `session_node` | Nuevo | `relay_receiver`, `glitch_wall` |
| `airplane_switch` (interruptor Modo Avión y su zona sin señal) | Nuevo (sencillo) | `power_switch` / `dnd_switch` (interruptor con pulso), `charger` (reutilizable con enfriamiento), `icon_airplane()` del hub |
| Copias optimizadas | Parámetro `optimized` en 5 enemigos | Los de los Mundos 1-5 |
| `remix_zone` | Nuevo (región) | Tinte del Debug por mundo (`debug_colors`) |
| `gallery_photo` | Nuevo | `blink_platform` (sólida / apagada), `memory_art` |
| `exit_terminal` `skin: "protocol"` | Skin nueva | `exit_terminal` |
| Pop-up translúcido, scroll forzado, tarjetas frágiles, espejos, marcos pequeños, plataformas de likes, zonas «Visto», ola, Ofertas, cuentas regresivas, persianas, ranuras, estanterías | Reutilizados en zonas remix | Mundos 1-5 |
| **Sombra del Reflejo falso** (6-2 T4; Doc) | Variante (`false_reflection`, `delay_s: 0.6`, `shadow: true`) | Reflejo falso del 3-x |

### 3.8 Lenguaje de combinaciones del Mundo 6 (amplía `propuesta-mundo-5.md` §3.8)

| Regla nueva | Consecuencia de diseño |
|---|---|
| Lo que Isak recuperó le ayuda | En cada zona remix el Debug es del color del mundo: lo aprendido allí funciona igual. |
| Lo optimizado no espera | Las copias son más rápidas y no suenan: hay que **mirar**. |
| Desconectar | Los nodos se apagan con lo más básico (pulso, golpe al suelo). |
| Desconectarse | Un sitio sin señal (Modo Avión) resuelve lo que ningún gesto resuelve: lo que Eco no ve, no lo puede renovar ni predecir. |

- **Patrón 29. Silencio:** dos Copias de Notificación en un pasillo con pop-up translúcido: leer el patrón por la vista.
- **Patrón 30. Antes de tiempo:** Copia de Feed bajo el borde del scroll: golpe al suelo al subir.
- **Patrón 31. Desconexión en cadena:** tres nodos de servidor en escalera; cada uno desconectado deja de lanzar su onda al siguiente escalón.
- **Patrón 32. Sin señal entre ellos:** nodo de sesión con dos Copias de Chat patrullando y el interruptor Modo Avión a 3-4 tiles: pulso al interruptor, las copias pierden el rastro, Isak se aparta de ellas **sin salir de la zona** y la sesión se cierra.
- **Patrón 33. Foto a foto:** cinco fotos de la galería sobre un foso, cada una en el color de su mundo.
- **Fórmula de ventana** (`propuesta-1-2.md` §0.1): ventana ≥ k × (recorrido + poses + 1,0 s por combo), **k = 1,4** (dificultad 5).

### 3.9 Anti-redundancia (lección de Agitar)

| Verbo / pieza nueva | Obstáculo propio | Sin él… (negativo) | Lo que **no** sustituye |
|---|---|---|---|
| Interruptor Modo Avión (objeto; sustituye a la Pausa) | Nodo de sesión | Pulso, golpe, láser y combos lo renuevan; fuera de una zona no cae con nada | No es invulnerable, no frena el scroll ni la ola, no es el Ocultarte (es un sitio, no va con Isak) |
| Nodo de servidor | — (es obstáculo) | El láser rebota | No pide Debug: lo básico desconecta |
| Copias optimizadas | — (amenaza) | — | No cambian cómo se vence a cada enemigo (lo del doc) |

---

## 4. Niveles, tramo a tramo

**Convención (lecciones de los Mundos 3-5):** niveles **por bandas o plantas desde el primer mapa** y **presupuesto de camino antes de dibujar**: tiempo ≈ tiles / 3,4 + esperas obligatorias. Camino del validador y bots **entre el 40 y el 55 % del objetivo**. Los mapas son orientativos; las posiciones exactas las fija el validador en el paso de cada nivel.

| Nivel | Objetivo (Doc: 10, 11, 12 min) | Camino propuesto | % |
|---|---|---|---|
| 6-1 | 600 s | ~280 s | 47 % |
| 6-2 | 660 s | ~310 s | 47 % |
| 6-3 | 720 s | ~340 s | 47 % |

### 4.1 Nivel 6-1 «Almacenamiento»

**Doc:** repasar los Mundos 1 y 2 con enemigos más duros y presentar los nodos; dificultad 5; tramos 1-4; secreto: torre con una foto de la galería, con el Debug en el color del Mundo 1; un punto de sincronización a mitad.

- **Mapa: torre de 24 × 150** (cámara de torre del 1-2; el Tramo 2 con **scroll forzado** del Mundo 2 como sección `autoscroll` con paradas al principio y al final: **PROPUESTA técnica**, cámara por secciones, ver riesgo §13.2). `target_duration_s` **600**. Dificultad `5`. `abilities_available`: todo el kit (el Mundo 6 no añade habilidad: **Decisión del usuario 2026-11-03**).

| Tramo | Filas (de abajo arriba) | Contenido | Presupuesto |
|---|---|---|---|
| Inicio «Ingesta» | 140-149 | Vórtice. Cartel «Bienvenido a La Nube. Todo está guardado.». Eco (propuesto): «Aquí no hay ruido, {apodo}. Aquí todo está en su sitio.». 1 punto. | 25 t · 10 s |
| Tramo 1 «Torres» (remix M1) | 110-139 | Torres de servidores en zigzag, **Copias de Notificación** y **pop-ups translúcidos** (Doc). Patrón 29. Zona remix `world: 1` (Debug cian). 2 puntos. `cargador_1`. | 160 t · 50 s |
| Tramo 2 «Subida» (remix M2) | 70-109 | **Scroll forzado vertical** entre torres con **Copias de Feed** que se activan antes de tiempo (Doc). Patrón 30. Tarjetas frágiles. Zona remix `world: 2` (Debug ámbar). 2 puntos. | 120 t · 60 s de scroll |
| Descanso | 66-69 | **`sync_1`** (Doc). Foto pequeña de guía. | — |
| Tramo 3 «Sala de mantenimiento» | 40-65 | **Primeros nodos de servidor** (Doc), patrón 31. Después, el **interruptor Modo Avión** en tres pasos (enseñar → practicar → combinar; PROPUESTA): **(1) enseñar:** un **nodo de sesión** que no cae con nada (la chispa blanca de «Sesión renovada» lo dice) y, a 3 tiles, el primer interruptor con su cartel, sin amenazas: pulso al interruptor, zona, «Sesión cerrada» y la línea de Isak (§3.1). **(2) practicar:** un nodo de sesión **en alto**, con el interruptor abajo a 4 tiles: hay que encenderlo y subir **dentro** de la zona antes de que se cierre (Isak se mueve libremente; si sale de la zona o toca el nodo, falla y espera el enfriamiento). **(3) combinar:** un nodo de sesión con una **Copia de Notificación** patrullando delante: con la zona abierta pierde el rastro y se aparta; un pulso al nodo por reflejo lo renueva (la lección del tramo). 2 puntos. `cargador_2`. | 140 t · 45 s + zonas 12 s |
| Tramo 4 «Archivo» | 8-39 | **Mezcla** de todo lo anterior y el **nodo grande** final que exige combos (Doc): Embestida a su tapa desde una torre alta, después golpe al suelo. **Secreto C**. 1 punto. | 150 t · 45 s + combos 8 s |
| Cierre | 0-7 | Terminal (`exit_terminal`, `skin: "server"`): «Almacenamiento: 100 %». | 15 t · 5 s |
| **Total** | | | **≈ 610 t ≈ 180 s + 95 s de esperas ≈ 275-285 s (46-48 %)** |

**Secretos y economía (PROPUESTA):**
- **Secreto A «Foto en la torre» (Doc):** en el Tramo 1, dentro de la zona remix del Mundo 1: una `glitch_wall` `visible_only_with_debug` (se ve con el Debug, que allí es cian) en una torre; detrás, 2 puntos y el **`memory_pickup` `msg_6_1`**.
- **Secreto B «Caché antiguo»:** en el Tramo 2, una parada del scroll con una tarjeta frágil que solo se alcanza con salto + dash aéreo: **power bank**.
- **Secreto C «Vida extra»:** en el Tramo 4, un **nodo de sesión** en un nicho lateral con su interruptor Modo Avión escondido detrás de una torre (se ve al pasar con cuidado): con la zona abierta se cierra y deja **`vida_extra_6_1`** (N = 3: la anterior fue la del 5-1).
- **9 puntos** (7 de ruta + 2 del secreto A). **Cargadores:** 2. **Power bank:** 1. **Puntos de sincronización:** 1. **Energía:** obligatoria ~30 (combos del nodo grande); típica 60-90.

### 4.2 Nivel 6-2 «Red»

**Doc:** repasar los Mundos 3 y 4 y preparar el encuentro con la copia; dificultad 5; Tramo 1 cables como plataformas con marcos pequeños y espejos (Comprimir y rebote del pulso); Tramo 2 Copias de Vitrina con plataformas de likes y filtros que esconden nodos; Tramo 3 ola de «Visto» y Copias de Chat; Tramo 4 Reflejo falso que sigue a Isak todo el tramo; secreto: conversación de un amigo en un nodo, con el Debug.

- **Mapa: 300 × 14 en bandas** (cables a tres alturas, filas 12, 9 y 6, tramos que alternan subir y bajar, como el 4-2 y los del Mundo 5). `target_duration_s` **660**. Dificultad `5`. `abilities_available`: todo el kit (sin habilidad nueva).

| Tramo | Columnas | Contenido | Pasadas | Presupuesto |
|---|---|---|---|---|
| Inicio «Enrutador» | 0-14 | Vórtice. Cartel «Red estable. Conexiones innecesarias: 0.». 1 punto. | 1 | 15 t · 5 s |
| Tramo 1 «Cables» (remix M3) | 15-84 | **Cables como plataformas**, marcos pequeños y espejos (Doc): Comprimir y pulso reflejado. Zona remix `world: 3` (Debug verde ácido). 2 puntos. | 3 | 200 t · 60 s |
| Tramo 2 «Filtros» (remix M3) | 85-144 | **Copias de Vitrina**, plataformas de likes y **filtros que esconden nodos** (Doc: el Debug enseña el nodo de debajo y se desconecta). `sync_1` al final. 2 puntos. `cargador_1`. | 3 | 180 t · 55 s + likes 10 s |
| Tramo 3 «Visto» (remix M4) | 145-219 | **Ola de «Visto»** a la espalda y **Copias de Chat** que aparecen delante (Doc); un nodo de sesión que hay que cerrar **antes** de que llegue la ola (patrón 32 con prisa: el interruptor está **delante** del nodo, en el sentido de la marcha; la zona dura 6 s, el cierre pide 3 y la ola da 6: encenderlo sin detenerse y no tocar el nodo; si se falla, el enfriamiento de 8 s no cabe antes de la ola y toca esquivarla en el nicho de una vía). Zona remix `world: 4` (Debug coral). 2 puntos. | 1 (recto, como el 4-3) | 75 t · 25 s + espera 6 s |
| Tramo 4 «Sombra» | 220-289 | **Sombra del Reflejo falso** (Doc) que repite a Isak con 0,6 s de retraso durante todo el tramo: pisa las placas igual que Isak y cierra puertas de marco; hay que engañarla (pasar y volver, como en el 3-3). Al final, la sombra **no parpadea** y sonríe: primera pista visual de Isak Optimizado. **Secreto A**. 1 punto. `cargador_2`. | 3 | 200 t · 60 s + engaños 15 s |
| Cierre | 290-299 | Terminal «Desconectar de la red». | 1 | 10 t · 5 s |
| **Total** | | | | **≈ 680 t ≈ 210 s + 90 s ≈ 300-320 s (46-48 %)** |

**Secretos y economía (PROPUESTA):**
- **Secreto A «Conversación guardada» (Doc):** en el Tramo 4, un nodo de servidor que solo se ve con el Debug (fuera de zonas remix: Debug base); al desconectarlo, **`msg_6_2`** de un amigo (**Doc**; es la segunda conversación del **epílogo de amistades**, `06` §14.4, con la del 4-3) y 2 puntos.
- **Secreto B «Ruta alternativa»:** en el Tramo 1, una ranura de un tile entre cables que pide **Filo**: power bank.
- **Secreto C «Paquete perdido»:** en el Tramo 2, un marco pequeño detrás de un filtro: 1 punto extra con la Linterna (zona apagada del filtro).
- **9 puntos** (6 + 2 del A + 1 del C). **Cargadores:** 2. **Power bank:** 1. **Sync:** 1. Sin vida extra.

### 4.3 Nivel 6-3 «Núcleo»

**Doc:** reunir todo, activar el Protocolo y llegar hasta la copia; dificultad 5; la galería de Isak: fotos que se encienden, las plataformas son esas fotos; Tramo 1 Copias de Tienda con tentación fuerte y cuentas regresivas; Tramo 2 combos obligatorios para romper nodos y cruzar espacios estrechos; Tramo 3 todos los enemigos a la vez con el Debug cambiando de color por zona; cierre: terminal con los cinco recuerdos, «No puedes irte. Eres demasiado optimizable.»; secreto: última foto de Isak antes de entrar al celular, solo con el Debug, la mayor cantidad de puntos.

- **Mapa: 320 × 14 en plantas** (galería por pisos). `target_duration_s` **720**. Dificultad `5`.

| Tramo | Columnas | Contenido | Pasadas | Presupuesto |
|---|---|---|---|---|
| Inicio «Galería» | 0-19 | Vórtice. Las **cinco fotos** de la entrada se encienden una a una al pasar (decorado + `gallery_photo` en el suelo). 1 punto. | 1 | 20 t · 10 s |
| Tramo 1 «Ofertas finales» (remix M5) | 20-99 | **Copias de Tienda** con tentación fuerte y **cuentas regresivas** (Doc); fotos como plataformas (patrón 33). Zona remix `world: 5` (Debug blanco). 2 puntos. `cargador_1`. | 3 | 240 t · 70 s + tirones 10 s |
| Tramo 2 «Dominio» | 100-179 | **Combos obligatorios** (Doc): nodo grande con tapa (Embestida), ranura entre dos nodos (Filo), tres sectores a la vez (Sismo); y un nodo de sesión entre dos Ofertas con su interruptor Modo Avión (**contra el tirón**: las Ofertas no son copias y siguen tirando dentro de la zona; hay que **mantenerse dentro** 3 s resistiendo, o apagar una Oferta con el pulso sin tocar el nodo; el validador comprueba que hay una celda de la zona donde el tirón no arrastra a un peligro). `sync_1`. 2 puntos. | 3 | 230 t · 65 s + combos 15 s |
| Tramo 3 «Todos» | 180-299 | **Todos los enemigos a la vez** (Doc), en **cinco zonas remix seguidas** (1 → 5): el Debug cambia de color en cada una. `cargador_2`. **Secreto A**. 2 puntos. | 2 | 230 t · 70 s + 15 s |
| Cierre «Protocolo» | 300-319 | **Terminal del Protocolo** (§3.6): las cinco fotos a sus ranuras, «Protocolo de Desconexión: listo». Eco, sin tono amable (Doc): **«No puedes irte. Eres demasiado optimizable.»** (importante). Fundido y vuelta al hub; la fila del jefe se desbloquea. | 1 | 20 t · 15 s |
| **Total** | | | | **≈ 740 t ≈ 220 s + 125 s ≈ 335-345 s (47-48 %)** |

**Secretos y economía (PROPUESTA):**
- **Secreto A «Antes del celular» (Doc):** en el Tramo 3, una foto que solo se ve con el Debug (`visible_only_with_debug`): la de Isak antes de entrar al celular (la foto completa del fondo del hub); **4 puntos** («la mayor cantidad», Doc) y **`msg_6_3`**.
- **Secreto B «Copia sin optimizar»:** en el Tramo 2, un nodo de sesión cuyo interruptor Modo Avión está en una repisa que solo se alcanza con Filo; cerrado, deja una repisa con el **power bank**.
- **Secreto C:** sin secreto C (el doc da un secreto; con A y B basta y el 6-3 ya es largo).
- **11 puntos** (7 + 4). **Cargadores:** 2. **Power bank:** 1. **Sync:** 1. Sin vida extra.

### 4.4 Duración, dificultad y progresión

| Nivel | Mapa | Dificultad | Camino | Objetivo | Enseña | Prepara para |
|---|---|---|---|---|---|---|
| 6-1 | 24 × 150 (torre) | 5 | ~280 s | 600 s | Nodos, copias de M1-M2, **interruptor Modo Avión** | Fase 1 del jefe del mundo (nodos) |
| 6-2 | 300 × 14 | 5 | ~310 s | 660 s | Copias de M3-M4, sombra del Reflejo, Modo Avión con prisa (ola) | Fase 2 del jefe del mundo (copia con retraso) y la copia final |
| 6-3 | 320 × 14 | 5 | ~340 s | 720 s | Combos obligatorios, todo a la vez, galería, Modo Avión contra el tirón | Fase 3 del jefe del mundo (Sismo) y fase 3 del jefe final (Modo Avión bajo ataque) |
| Jefe del mundo | 20 × 11 | 5 | ~120-170 s (bot) | 240 s | Réplicas, espejo, desfragmentar | — |
| Jefe final (Caché) | 20 × 11 | 5 | ~150-210 s (bot) | 300 s | Duelo, cables, detenerse (tres aparatos en Modo Avión) | — |

### 4.5 Mensajes `msg_6_x` (borradores; PROPUESTA)

Reglas de siempre: `data/memories.json` con `level`, `secret` y `first_lap: 1`, reaparecen en Kernel y Raíz si no se obtienen, ≤ 280 caracteres, solo glifos de la fuente, tono cálido.

| Id | Nivel · origen | Remitente · asunto | Idea del texto (**propuesto**) |
|---|---|---|---|
| `msg_6_1` | 6-1 · secreto A | **Mamá** (**Decisión del usuario 2026-11-03**; cierra el hilo de los Mundos 1-3) · «Fotos» | «Estuve ordenando fotos. Hay una tuya en el taller del abuelo con la cara llena de hollín. No la borro, aunque el teléfono diga que está repetida. — Mamá» |
| `msg_6_2` | 6-2 · secreto A | **Un amigo (Doc)**: Tomi · «¿Sigues ahí?» | «Lía dice que no te escribamos más, que ya contestarás. Yo te escribo igual. Guardamos tu sitio en el banco del parque. Sin presión. Bueno, un poco. — Tomi» |
| `msg_6_3` | 6-3 · secreto A | **Mamá** (**Decisión del usuario 2026-11-03**) · «La foto» | «Encontré la foto que tenías de fondo antes. Salías riéndote de algo que no se ve. Me gustaría saber de qué. Cuéntamelo cuando bajes. — Mamá» |
| `msg_6_boss` | **6-boss · recompensa** (nuevo origen) | **No se muestra** (en Notas, «???») | **Incógnita** (**Decisión del usuario 2026-11-03**): el jugador no conoce su contenido; remitente y texto internos **pendientes de diseño** (§5.11). |

**Retirado** (**Decisión del usuario 2026-11-03**): el borrador anterior de `msg_6_boss` (Abuelito, «El escalón») ya no es texto visible; se elimina y su contenido queda **pendiente** junto con el diseño de los fragmentos (§5.11). Ninguna pantalla de Caché muestra su remitente ni su texto.

### 4.6 Hub y progresión

- **`data/hub.json`, mundo `m6`** (hoy `levels: []`): filas `6-1 «Almacenamiento»`, `6-2 «Red»`, `6-3 «Núcleo»` y `{"id": "6-boss", "name": "Nodo Maestro", "kind": "boss"}`, todas `laps: [1]`, `playable: false` hasta que existan; desbloqueo en cadena; `available_text` **«Sincronizando…»** (propuesto). Miniatura `world_icon_m6` (una nube de servidor). **El jefe final no va en la carpeta**: entra por el espejo (§6).
- **Calc** (tras el 6-1, no importante, propuesto): «Allí arriba todo suma. Nada resta. Sospechoso.».
- **Al vencer al Nodo Maestro:** la carpeta M6 pasa a «completada» y empieza la secuencia del espejo (§6). Sin pieza nueva del fondo (ya está completo).

---

## 5. Jefe del Mundo 6: Nodo Maestro (diseño PROPUESTA; jefe propio por decisión del usuario)

### 5.1 Concepto, nombre y tono

- **Nombre: «Nodo Maestro»** (**Decisión del usuario 2026-11-03**; sustituye a «Copia de Seguridad», la propuesta anterior; «Sincronía» descartada). *Razón:* La Nube **guarda** todo lo que Eco se llevó; quien la gobierna es el nodo del que dependen todos los demás, que **se restaura a sí mismo**: el tema del mundo (copias, sincronización, nada se pierde) en una sola idea. Las fases («Réplicas», «Espejo», «Desfragmentar») no cambian.
- **Qué es:** un **rack de servidores** alto y perfecto, sin cara ni sonrisa, con una franja de LED que «mira» a Isak y un panel liso; habla con mensajes de sistema (sin voz, en texto). Guarda el **núcleo** donde está el Protocolo. Eco no habla a través de él: **Eco está con Isak y le da pistas** (sigue siendo su compañero en apariencia; las pistas son verdad: las ayudas nunca mienten).
- **Punto débil:** el **núcleo de restauración** (`WeakPoint`) dentro del rack, solo visible con el Debug (en rojo, con contorno negro de 1 px), y **solo accesible en la ventana** de cada fase.
- **Daño (la regla de V14, ya probada en cuatro jefes):** **Debug → pulso que marca → láser**. Un golpe por marca. **9 golpes en Caché (3 por fase); 12 en Kernel y Raíz.** Nada más hace daño.
- **Tono (propuesto):** intro «Nodo maestro activo. Usuario: {apodo}. Restaurando versión anterior.»; fase 2 «Duplicando.»; fase 3 «Optimizando almacenamiento.»; derrota «Restauración fallida.». Sin humor.
- **Sin rollback** (solo el jefe final).

### 5.2 Legibilidad (requisito del usuario; lección de La Curadora y El Visto)

Cada fase cumple **las cuatro reglas** y el validador de arenas y una prueba GUT las comprueban:

1. **Señal del momento de atacar:** visual **y** sonora, única de la ventana (no se parece a ningún ataque): el LED del rack se pone **en rojo fijo** con un **anillo que late** alrededor del núcleo + `sfx_boss6_window_open` (tono ascendente de tres notas).
2. **Cuenta atrás de la ventana:** **número grande** sobre el rack (6, 5, 4…) y un **arco** que se vacía, con `sfx_boss6_window_tick` cada segundo (accesibilidad: «Señales sonoras de ritmo»). Al cerrarse, `sfx_boss6_window_close`.
3. **Pista de Eco repetida hasta el primer acierto de la fase:** Eco dice la pista **al empezar la fase** (sin pausa) y **la repite** cada vez que **se cierra una ventana sin golpe** o pasan **20 s** sin abrir una; deja de decirla tras el **primer golpe** de esa fase. Con las ayudas ocultas sale igual (es del jefe, como los textos de Eco de los jefes).
4. **Una sola llave por fase**, dicha en la pista y visible en la arena antes de usarla (lo que hay que tocar **brilla**).

Además: la barra del jefe (`BossBar`, estilo **«copia»**: una barra de «Restaurando…» que retrocede con cada golpe) muestra **la fase y su llave en un icono** (nodo, espejo, sectores).

### 5.3 Arena «Centro de datos» (20 × 11 tiles)

- **1280 × 704 px**, cabe entera, **cámara fija**. Muros en las columnas 0 y 19, techo en la fila 0, suelo en la 10.
- **El rack:** **3 × 6 tiles** (columnas 8-10, filas 4-9), **sólido**; el núcleo, a la altura de la fila 7 (a tiro de pulso desde el suelo pegado al rack, por cualquiera de los dos lados).
- **Réplicas (fase 1):** dos **nodos de servidor** (`server_node`, vida 2) en repisas de una vía (columnas 2-4 y 15-17, fila 6), unidos al rack por **cables de luz**.
- **Repisas fijas** de una vía en la fila 8 (columnas 1-4 y 15-18) y en la fila 6 (las de las réplicas).
- **Sectores (fase 3):** tres bloques de suelo (columnas 3, 9 y 16) que se iluminan en magenta cuando están listos.
- **Cargadores:** 4 (columnas 1, 6, 13 y 18; +50; enfriamiento 4 / 5 / 6 s por acceso). **Debug en la arena:** `debug_drain_scale` 0,25, `debug_world_scale` 0,7 (los de los otros jefes).
- Vórtice de llegada en (3, 9). Sin puntos, power banks ni vida extra.

```
      0         1
      01234567890123456789
   0  ####################   techo
   1  #                  #
   2  #   [CLOUD]        #   carteles de sistema (decorado)
   3  #                  #
   4  #       ###        #   rack (cols 8-10, filas 4-9), LED que mira a Isak
   5  #  N    ###    N   #   N = réplica (nodo de servidor) sobre su repisa (fase 1)
   6  # ====  ###   ==== #   repisas de las réplicas (fila 6)
   7  #       #X#        #   X = núcleo (rojo con el Debug, solo en la ventana)
   8  #====   ###    ====#   repisas bajas (fila 8)
   9  #CP   C ### C     C#   C = cargadores (1, 6, 13, 18) · P = vórtice
  10  ###S#####S######S###   S = sectores del suelo (cols 3, 9, 16; fase 3)
```

### 5.4 Fase 1 «Réplicas» (remix: nodos del 6-1, láser y pulso de siempre)

| Pieza | Aviso | Respuesta | Reutiliza |
|---|---|---|---|
| **Réplicas:** mientras haya una conectada, el rack «se restaura» y el núcleo está cerrado | Cables de luz azules que laten | **Desconectar las dos** con pulso o golpe al suelo (vida 2 cada una) | `server_node` |
| **Reconexión:** una réplica desconectada **se reconecta a los 10 s** si la otra sigue viva | Su cable parpadea **3 s antes** («Reconectando 3, 2, 1») | Desconectar la segunda antes | — |
| **Onda de datos:** el rack lanza ondas a ras de suelo (alternando lados) | Línea blanca en el suelo 9 cuadros antes | Saltar o dash | `alarm_bell` (onda) |
| **Copias de Notificación** (2, silenciosas) | Aviso visual de 6 cuadros con destello de contorno | Esquivar o aturdir | `alert_bubble` `optimized` |

- **Ventana:** con las dos réplicas caídas: **«SIN RÉPLICA»**, LED rojo, anillo y **cuenta de 6 s** (Caché; 5 Kernel; 4 Raíz). Dentro: Debug → pulso al núcleo → láser. Al cerrarse (o tras el golpe), las dos réplicas **vuelven conectadas**.
- **Pista de Eco (propuesto, repetida hasta el primer golpe):** «Esos dos nodos lo copian. Apágalos los dos. Cuando se quede solo, márcalo y dispara.».
- **3 golpes** (una ventana por golpe; la k del validador = 1,4).

### 5.5 Fase 2 «Espejo» (remix: el Reflejo falso del Mundo 3 y el silencio de las copias)

- **Qué pasa:** el rack **se duplica**: aparece **una copia exacta** al otro lado de la arena (las dos de 3 × 6; el rack real y la copia **se intercambian** de sitio con un destello cada **8 s**, cuenta visible «Sincronizando en 3, 2, 1»). La copia **repite todo lo que hace el real 1 s tarde** (como el Reflejo falso que el jugador conoce del Mundo 3) y **no suena** (como las copias optimizadas).
- **Cómo se distingue (tres señales a la vez, por accesibilidad):** (1) el real **actúa primero**; (2) solo el real **suena**; (3) con el **Debug**, solo el real enseña el núcleo (la copia no tiene punto débil: **anticipa al jefe final**).
- **Ataques:** cada uno lanza **una onda en abanico** (3 proyectiles) con aviso de 9 cuadros; la de la copia llega 1 s después por el otro lado: hay que esquivar dos veces.
- **Ventana:** tras cada intercambio, el real queda **5 s** con el núcleo abierto (LED rojo, anillo y cuenta 5…0 **solo sobre el real**): Debug → pulso → láser. Pegar a la copia: chispa gris y `sfx_boss6_copy_hit` (sordo).
- **Pista de Eco:** «Uno de los dos es una copia: lo hace todo un segundo tarde y no suena. Golpea al que se mueve primero.».
- **3 golpes.**

### 5.6 Fase 3 «Desfragmentar» (remix: Sismo del Mundo 5 y metrónomo del Mundo 1)

- **Qué pasa:** «Optimizando almacenamiento»: el rack sube a la fila 2 (fuera de alcance) y la arena entra en un **compás** (metrónomo del Mundo 1, 1,6 s; tic audible y visual): en cada tiempo, una **columna de datos** cae en una de tres columnas marcadas (aviso de sombra 9 cuadros).
- **Llave:** los **tres sectores del suelo** (columnas 3, 9 y 16) se iluminan en magenta durante **4 s** cada 10 s («Sectores defectuosos»). Un **Sismo** (Comprimir + golpe al suelo en el aire) con los **tres a la vista** los tumba **a la vez** (la regla de la estantería de saldos: un golpe suelto los «repone» a los 0,5 s). Entonces el rack **baja** al suelo: «Desfragmentando…», LED rojo, anillo y **cuenta de 6 s**: Debug → pulso → láser.
- **Entre medias:** una **Copia de Tienda** en la repisa alta tira de Isak hacia una columna de datos (aturdirla con el pulso lo para 3 s).
- **Pista de Eco:** «Cuando el suelo brille, rómpelo todo a la vez: comprímete en el aire y golpea abajo.».
- **Golpe final:** el tercero; el LED se apaga de arriba abajo, las copias de seguridad «fallan» una a una (cajones que se abren vacíos) y el rack **se desarma en píxeles** (`BossDefeat`, `PixelBurst`). **3 golpes.**

### 5.7 Energía (estimación; la valida `tools/validate_boss.py`)

Supuestos de los jefes anteriores (torpe: 3 s de Debug por ventana, un láser fallado por ventana, una ventana perdida por fase).

| | Caché | Kernel | Raíz |
|---|---|---|---|
| Golpes (láseres mínimos) | 9 (90) | 12 (120) | 12 (120) |
| Combos mínimos (fase 3, Sismo) | 3 (45) | 4 (60) | 4 (60) |
| Ventanas | 6 / 5 / 6 s | 5 / 4 / 5 s | 4 / 3,5 / 4 s |
| Cargadores | 4 de 4 s | 4 de 5 s | 4 de 6 s |
| Pico torpe por ventana (margen sobre 100) | ~55 (≥ 30) | ~65 (≥ 25) | ~75 (≥ 20) |

**Palancas, solo en datos y por este orden:** duración de las ventanas, tiempo de reconexión de las réplicas, periodo del intercambio, compás de la fase 3, enfriamiento de los cargadores y `debug_drain_scale`.

### 5.8 Kernel y Raíz del jefe del mundo (PROPUESTA a alto nivel)

| | Caché | Kernel | Raíz |
|---|---|---|---|
| Fase 1 | 2 réplicas, reconexión 10 s | 3 réplicas (una en el techo, se baja con golpe al suelo desde la repisa) | Las réplicas se **mueven** por las repisas |
| Fase 2 | Una copia, retraso 1 s | Dos copias (retrasos 0,7 y 1,4 s) | La copia ya **suena** (solo el orden y el Debug las distinguen) |
| Fase 3 | Tres sectores, Sismo | Los sectores se encienden de dos en dos y el tercero lo enciende un nodo de sesión (cerrado con un interruptor Modo Avión de la repisa) | Compás de 1,2 s |
| Legibilidad | Las cuatro reglas de §5.2 en todos los accesos (la pista de Eco se acorta en Raíz, no desaparece) | | |

### 5.9 Recompensa: el mensaje sellado y salida al hub (Decisión del usuario 2026-11-03; detalle PROPUESTA)

1. **Golpe final** → desarme. **No hay capa de recuerdo de jefe** (las capas `boss_w6_*` son de Isak Optimizado, §1 punto 4).
2. **El mensaje** (incógnita, **Decisión del usuario 2026-11-03**): del rack deshecho cae un **sobre sellado** (`memory_pickup` con `memory_id: "msg_6_boss"` y `sealed: true`, en el centro de la arena, flotando a media altura). Al tocarlo: aviso del sistema «Mensaje obtenido: ???.» / «Guarda en Notas para conservarlo.» (propuesto; **sin remitente ni texto**). Se obtiene **sin guardar**, como todo (`GameState.obtain_memory`).
3. **Eco lo absorbe sin leerlo:** en cuanto Isak lo coge, **Eco vuela al sobre** y lo **absorbe cerrado** (el sobre se encoge dentro de la esfera, que **no cambia de forma**, solo brilla en blanco 1 s) y dice (importante, pausa; propuesto): «Esto lo guardo yo, {apodo}. No hace falta abrirlo.» y «Ya está. Vuelve al hub. Allí hay algo que tienes que ver.». **Lectura de historia (PROPUESTA):** Eco, por primera vez, **se queda algo de Isak a la vista**, y nadie (ni Isak ni el jugador) sabe qué dice; es la pista de lo que pasa en el hub (§6).
4. **Qué ve Notas (PROPUESTA mínima):** el mensaje está en `GameState.memories` (obtenido en Caché), pero en la pestaña «Recuerdos» sale como **«Mensaje sin abrir»**, remitente «???» y **sin texto**, y **no se libera** en Caché (ni al vencer al jefe final). Con el rollback de fin de vuelta **se pierde** (§7.7) y pasa a buscarse por fragmentos (§5.11). *Sustituye* a la propuesta anterior «Retenido por Eco hasta el final de Caché», que contradice la decisión.
5. **Salida:** tras la línea de Eco, la arena abre un **vórtice de salida** (no la terminal): Isak lo toca y vuelve al hub con el fundido de siempre, **llegando a la página 3** (la de M6). `6-boss` queda en `completed_levels` (sin guardar).
6. **Vidas y rollback (reglas vigentes):** las vidas se arrastran (no se reponen al entrar ni al vencer); morir reaparece al principio de la fase con energía ≥ 50; **game over** = `GameState.apply_rollback` a la última copia (se pierden la victoria y el mensaje sellado sin guardar; Papelera; carpetas bloqueadas hasta recuperarla). **R** reinicia la pelea.

### 5.10 Ayuda con Q (`world: 6`; textos propuestos)

| Tipo | Idea del texto |
|---|---|
| `master_node_boss` | «Se restaura solo. Cuando se quede sin copias, se le ve el núcleo con el Debug: márcalo con el pulso y dispara.» |
| `master_node_replica` | «Lo copia. Desconéctalo con el pulso o el golpe al suelo. Si tardas, vuelve.» |
| `master_node_mirror` | «Una de las dos torres llega un segundo tarde, y no suena.» |
| `master_node_sector` | «Cuando brillan, hay que romperlos todos a la vez.» |

### 5.11 Fragmentos del mensaje (Kernel/Raíz): pendiente de diseño con las ideas del usuario

**Decisión del usuario 2026-11-03:** con el rollback de fin de vuelta (Caché → Kernel), `msg_6_boss` **se pierde repartido entre los 6 mundos**; en las vueltas siguientes se busca **por fragmentos**. **Sin decidir:** cuántos fragmentos hay, dónde están (qué niveles, secretos o arenas), qué deja ver cada uno, si el texto se lee por partes o solo entero, qué pasa en Raíz y quién es el remitente. **No se diseña aquí.**

**Lo mínimo que debe soportar la arquitectura (PROPUESTA):**

- **Datos:** `data/memories.json` admite fragmentos de un mensaje (`fragment_of: "msg_6_boss"`, con su `world` 1-6, `level`, `secret` y `first_lap: 2`), en número libre y en cualquier mundo; la cantidad y la ubicación son datos, no código. `msg_6_boss` declara `sealed_on_lap: 1` y `fragmented_on_lap: 2`.
- **Recogida:** cada fragmento es un `memory_pickup` en un secreto o arena; `tools/validate_memories.py` comprueba que cada fragmento lo ofrece su secreto y es alcanzable en su acceso (sin fijar cuántos por mundo).
- **Contador:** `GameState.get_fragment_progress("msg_6_boss")` → (encontrados, total), para Notas («Fragmentos: n/N») y, si se decide, para las carpetas como los power banks.
- **Estados del mensaje:** `sealed` (Caché) → `lost` (tras el rollback de fin de vuelta: sale de `memories`) → `partial` → `complete`. Los fragmentos van en `memories` como ids (sin campo nuevo en el guardado salvo que el diseño lo pida).
- **Guardado y rollbacks:** los fragmentos guardados se conservan como cualquier recuerdo; lo no guardado se pierde en un game over (regla vigente).

**Relación con el final real y los recuerdos (sin cambiar las reglas actuales; conflictos a decidir):**

1. **Final real:** `has_all_memories()` exige las 18 capas de jefe y **todos** los mensajes. Con `msg_6_boss` en fragmentos hay que decidir si cuenta como **un mensaje completo** (todos sus fragmentos) o si cada fragmento cuenta. La regla no se toca hasta entonces; antes se decía que `msg_6_boss` «no añade dificultad» y **ya no es cierto**.
2. **Rollback de fin de vuelta:** la regla vigente (§7.7; `propuesta-asistentes-y-vidas.md` §5.3) **conserva los recuerdos obtenidos**; perder `msg_6_boss` es **una excepción** a esa regla.
3. **Reaparición de mensajes:** la regla «un mensaje no obtenido en Caché reaparece en su secreto en Kernel y, si no, en Raíz» no vale tal cual: `msg_6_boss` no reaparece en la arena, se sustituye por fragmentos. Propuesta mínima: un fragmento no encontrado en Kernel reaparece en Raíz (misma regla aplicada a fragmentos).
4. **Remitente:** la decisión anterior («mensaje del Abuelito») queda **en suspenso** mientras el contenido sea una incógnita.
5. **Nombres (resuelto, PROPUESTA):** la capa Caché de Isak Optimizado (`boss_w6_l1`) pasa de «Fragmento de pausa» a **«Sin cobertura»** (§7.7): ya no se confunde con los «fragmentos» del mensaje ni nombra una Pausa que ya no existe. «Fragmento» queda reservado a los trozos de `msg_6_boss`.
6. **Kernel y Raíz del jefe del mundo** (§5.8): si el Nodo Maestro vuelve a soltar algo al vencerlo en esas vueltas, queda dentro de este diseño pendiente.

---

## 6. La revelación en el hub: el espejo de La Vitrina (decisión del usuario; secuencia PROPUESTA)

### 6.1 Cuándo ocurre (estado calculado, no guardado)

- **Condición «jefe final pendiente»:** `6-boss` en `completed_levels` de la vuelta actual **y** el jefe final de esa vuelta sin vencer (`HubWorlds.is_final_boss_pending()`; se **calcula**, como el acertijo del hub, no se guarda).
- **La secuencia larga** sale **la primera vez de la sesión** que Isak llega al hub con la condición cumplida. Después (otra visita, cargar partida, volver de un game over con la victoria guardada), el espejo **ya está** en su sitio y solo se repite una versión corta (el espejo late y Eco dice una línea).
- **Con la Papelera llena:** no empieza (como el acertijo): primero se recupera, después la secuencia.

### 6.2 La secuencia (cinemática corta **jugable**)

Isak conserva el control salvo en las líneas (pausa, importantes). Duración total ≈ 40-60 s según lo que tarde el jugador en caminar.

| # | Dónde | Qué pasa | Control |
|---|---|---|---|
| 1 | **Página 3** (llegada por el vórtice junto a M6) | Silencio. A los 2 s, el **Modo Avión** del HUD parpadea («Modo Avión: …desactivado» durante 1 s y vuelve) y aparecen **notificaciones grises en el borde** de la pantalla (Doc §13.4: «Eco intenta entrar»). Las **cinco ranuras** del candado (ya abierto) de M6 reaparecen sobre la carpeta y **parpadean** en sus cinco colores, en orden. El **punto 1 del indicador de páginas** parpadea. | Libre |
| 2 | Página 3 | Eco (importante, propuesto): «Tus recuerdos, {apodo}. Míralos. Están llamando a alguien.». | Pausa |
| 3 | Camino a la página 1 | Las notificaciones del borde siguen a Isak; en la página 2 las carpetas M4 y M5 **parpadean** también. | Libre |
| 4 | **Página 1**, al entrar | Las **cinco piezas** de la foto del fondo **parpadean** una a una (cian, ámbar, verde ácido, coral, blanco) con un tono cada una (`sfx_hub_memory_blink_1-5`, los cinco temas de los mundos en una nota). La última se queda **encendida en blanco** y todas **apuntan** (un brillo que recorre la foto) hacia la **carpeta M3** (columna 16). | Libre (la cámara no se mueve: la página cabe entera) |
| 5 | Página 1, carpeta M3 | La carpeta M3 **tiembla**, se abre y de ella **sube un espejo** de marco dorado (la familia de formas del Mundo 3: marcos y espejos) de 2 × 3 tiles que se queda **flotando** sobre el dock, entre la carpeta M2 y la M3 (columnas 13-14, filas 5-7; **orientativo**). En el cristal se ve **el reflejo de Isak**… que **no parpadea** cuando Isak parpadea (Isak tiene parpadeo en `idle`). | Libre; Isak no puede tocarlo aún (sin prompt) |
| 6 | Página 1 | Cuando Isak se acerca a ≤ 4 tiles: el reflejo **sale del espejo**: **Isak Optimizado** de pie en el dock, frente a Isak, colores algo más saturados, sin parpadeo. Línea (importante; Doc, `04` §12.2): **«Siempre quise esto.»**. Eco (importante, propuesto, sin humor): «Te presento a quien vas a ser.». | Pausa |
| 7 | Página 1 | Isak Optimizado **vuelve a entrar al espejo** sin girarse (camina hacia atrás, perfecto). El espejo se queda con un **prompt de pulso**: «Entrar». **Notas** (importante, propuesto; está en la misma página, columna 1): «Guarda antes de cruzar. Ahí dentro no hay copia local.». Las notificaciones del borde se quedan (a baja intensidad) mientras el jefe final esté pendiente. | Pausa y vuelve el control |

**Placa «!» en Notas** si hay algo sin guardar (como siempre). La carpeta M3 **sigue funcionando** (su repisa no cambia; el espejo flota delante, no encima).

### 6.3 Entrar a la arena

- **Pulso de espaldas** al espejo (Isak se pone de espaldas, como en las terminales y las carpetas) → si hay cambios sin guardar, la confirmación de siempre: **«¿Seguro? Aún no has guardado.»** (Entrar sin guardar / Volver), con la línea extra de las carpetas («Si caes sin guardar, Eco te devolverá a tu última copia.»).
- **Transición:** Isak camina hacia el cristal; la pantalla **se voltea en horizontal** 0,4 s (efecto de espejo, por código) y Isak aparece en la arena **`6-final` «Cuarto de Isak»** por el vórtice de llegada.
- **Sin recarga de vidas** (regla del usuario): entra con las que tenga.

### 6.4 Si pierde, guardado y reintento

| Situación | Qué pasa |
|---|---|
| **Pierde una vida** | Reaparece al principio de la fase con energía ≥ 50 (regla de los jefes). |
| **R** | Reinicia la pelea desde la fase 1 (como en los otros jefes). |
| **Game over** (0 vidas) | `GameState.apply_rollback(GAME_OVER)` (la regla de siempre): vuelta a la última copia, lo no guardado a la Papelera / perdido, vidas repuestas al máximo guardado. **Si la copia tiene `6-boss` vencido**, el espejo sigue en el hub (versión corta de §6.1) y se reintenta desde él tras recuperar la Papelera. **Si no**, hay que volver a vencer al Nodo Maestro (y el mensaje sellado vuelve a caer). |
| **«Salir al hub»** del menú de pausa | No sale (la regla: solo en un nivel ya completado; el jefe final no se completa en esta vuelta, se escapa). |
| **Cerrar el juego** | `QuitGuard` de siempre. Al volver, el espejo está (estado calculado) si se guardó tras `6-boss`. |

### 6.5 Qué queda del espejo después

Tras el escape de Caché (§7.7) el espejo **se rompe** en el hub (al llegar de la vuelta nueva, los fragmentos están en el dock y se desvanecen) y la carpeta M3 vuelve a la normalidad. En Kernel y Raíz, la entrada al jefe final la decidirá el usuario (§7.9); la arquitectura lo permite (`final_boss.entry.by_lap`).

---

## 7. Jefe final en Caché: Isak Optimizado (Doc §11.7 adaptado; PROPUESTA de detalle)

### 7.1 Concepto (Doc)

Una copia perfecta de Isak que Eco creó con meses de aprendizaje: **no duda, no se cansa, nunca hace una pausa**. **No tiene punto débil:** el Debug no enseña ninguno, porque no lo hay; enseña **cables** que la conectan con el núcleo. Habla poco, con frases de Isak dichas sin dudas.

- **Nombre:** se conserva **«Isak Optimizado»** (es el del doc y el de `04` §12.2; no hay razón para cambiarlo).
- **Aspecto (PROPUESTA, §1 punto 2):** las **hojas de Isak** con un sombreador (`OptimizedShader`): saturación +15 %, contorno un punto más nítido, **sin el cuadro de parpadeo** del `idle`, la chaqueta sin las arrugas del cuadro de correr (se usa siempre el mismo cuadro limpio en los ciclos) y un **halo plateado fino**. Mira siempre a Isak. Nunca saca la terminal holográfica.
- **Barra del jefe:** estilo **«sincronización»**: «Sincronización con Eco: 100 %» que **baja** con cada acierto (no es vida: es lo que la mantiene perfecta).

### 7.2 Legibilidad (las reglas de §5.2 adaptadas)

- **Señal del momento de actuar:** la copia **se para en seco** y en su celular sale **«RECALCULANDO»** (fase 1) / el conector del cable **brilla** con el Debug (fase 2) / el **siguiente aparato** con el icono de Modo Avión **parpadea** y, encendido, abre su zona sin señal (fase 3), con su sonido propio (`sfx_final_recalc`, `sfx_final_cable_ready`, `sfx_w6_airplane_ready` y `sfx_w6_airplane_on`).
- **Cuenta atrás** en las ventanas (fase 1: 1,5 s, con tres segmentos sobre la cabeza de la copia; fase 3: los 6 segmentos del anillo de la zona, uno por segundo, con `sfx_w6_airplane_tick`).
- **Pistas repetidas hasta el primer acierto de cada fase:** aquí **Eco no ayuda** (está del lado de la copia: es el giro). **Decisión del usuario 2026-11-03: las pistas las da la voz interior de Isak** (interlocutor `isak`, cuadro sin pausa), con la misma regla de repetición de §5.2. Eco, en cambio, **habla para distraer** (líneas sin pausa, que el jugador aprende a ignorar).

### 7.3 Arena «Cuarto de Isak» (20 × 11; Doc: réplica exacta, ordenada y vacía, con la única luz del celular)

- **Cámara fija.** Suelo en la fila 10. Muebles como plataformas sólidas o de una vía: **cama** (columnas 2-5, fila 8, una vía), **escritorio** (columnas 12-15, fila 7, una vía, con hueco debajo de 1 tile de alto: **solo comprimido**), **armario** (columnas 17-18, filas 3-9, sólido, techo en la fila 3), **estantería** (columnas 7-8, fila 5, una vía) y **ventana** (columna 0, filas 3-5, decorado con reflejo).
- **Luz:** todo en penumbra salvo un **cono del celular** (el de Isak, que lo sigue) y la luz de la copia (fría); el Modo oscuro del Mundo 4 **no** se usa (todo lo jugable se ve; sin acechadores).
- **Espejo** (el del hub, dentro del cuarto) en la pared derecha (columna 19, filas 6-8): por él escapa la copia al final.
- **Cargadores:** 3 (bajo la cama, junto al escritorio y junto al armario). Debug: ×0,25 / ×0,7. Vórtice de llegada en (4, 9).
- **Aparatos con Modo Avión** (fase 3, §7.6; PROPUESTA; `airplane_switch` con `devices`): **router** en la estantería (7, 4), **portátil** en el escritorio (13, 6) y **celular** sobre la cama (3, 7): el de la réplica del cuarto, tal como Isak lo dejó antes de entrar; su pantalla es la luz del cuarto (Doc) y el cono que sigue a Isak es el de su propio celular. Con radio 4 las tres zonas cubren suelo y mueble; ninguna toca el espejo.

```
      0         1
      01234567890123456789
   0  ####################
   1  #                  #
   2  #                  #
   3  W              ##  #   W = ventana · ## = armario (cols 17-18, filas 3-9, techo fila 3)
   4  W              ##  #
   5  W      ==      ##  #   == = estantería (cols 7-8, fila 5)
   6  #              ##  M   M = espejo (salida de la copia)
   7  #           ====## M   ==== = escritorio (cols 12-15, fila 7) con hueco de 1 tile debajo
   8  # ====       |  |##  M   ==== = cama (cols 2-5, fila 8)
   9  # CP          C ## C#   C = cargadores · P = vórtice
  10  ####################
```

### 7.4 Fase 1 «Duelo» (Doc: combate directo, secuencias perfectas; aprender sus ritmos y buscar huecos)

- **Series perfectas:** la copia encadena **tres series fijas** (en los datos, nunca aleatorias), siempre en el mismo orden y con los avisos de siempre del kit de Isak (6-12 cuadros):
  - **Serie A:** dash hacia Isak → golpe al suelo (onda de 1,5 tiles) → pulso.
  - **Serie B:** salto → Filo comprimido a la altura de la cama → láser al suelo de enfrente.
  - **Serie C:** Embestida desde la estantería → Sismo (onda por todo el suelo: **saltar** o estar en un mueble).
- **Hueco:** tras cada serie, **«RECALCULANDO»** durante **1,5 s** (Caché): la copia está quieta y **un pulso la aturde 2 s**; aturdida, **un láser** baja la sincronización **un paso**. Sin Debug (no hay punto débil que marcar: el aturdido es la marca).
- **Pista (voz de Isak, propuesto):** «Después de cada serie se para a recalcular. Ahí: pulso y láser.».
- **3 pasos** (uno por serie). Cada paso, la copia dice una frase sin dudas: «Siempre quise esto.», «Así se hace.», «Sin errores.» (propuestas, salvo la primera, Doc).

### 7.5 Fase 2 «Cables» (Doc: cortar cuatro cables mientras ataca; cada corte la vuelve más humana)

- **Con el Debug**, salen **cuatro cables** de la espalda de la copia hacia cuatro **conectores** del cuarto (sin Debug, nada). **Cada conector se corta con un gesto distinto** (remix del kit; **PROPUESTA**):

| Cable | Conector | Gesto | Por qué ahí |
|---|---|---|---|
| 1 | Bajo el **escritorio** | **Comprimir** y pulso dentro del hueco | El hueco de 1 tile solo deja pasar comprimido |
| 2 | Sobre el **armario** | Salto desde el escritorio + **dash aéreo** al techo del armario, pulso | Lo alto que se sube con dash |
| 3 | En la **cama** | **Golpe al suelo** sobre la cama (la onda rompe el conector) | El golpe al suelo |
| 4 | En la **ventana** | **Láser** a la ventana desde el suelo: rebota (espejo del Mundo 3) y sube al conector | El rebote del láser |

- **Ventana:** sin cuenta (los conectores se pueden cortar cuando quieras), pero **se ven solo con el Debug activo** y la copia, mientras tanto, **sigue sus series** (más lentas a cada corte). Señal: el conector **brilla** con `sfx_final_cable_ready` al acercarse con el Debug.
- **Cada corte la humaniza (Doc):** pausas más largas entre series (+0,5 s por corte), **un glitch** al recibir el corte, y **por primera vez parpadea** tras el tercero. Tras el **cuarto**, dice por primera vez algo vacilante (Doc): **«¿Y si me equivoco?»**.
- **Pista (voz de Isak):** «Con el Debug se ven los cables. Cada uno está en un sitio del cuarto: córtalos todos.».
- **4 cortes** (la barra baja un paso por corte).

### 7.6 Fase 3 «Detenerse» (Doc: la copia nunca se detiene y, si Isak se detiene, ataca al vacío y se agota. **Decisión del usuario 2026-11-03:** sin la Pausa; la llave es el objeto Modo Avión. Detalle PROPUESTA)

**Idea:** la copia está hecha de señal (es Eco con la cara de Isak): **lo que no tiene señal, no lo ve**. Isak gana **desconectando su propio cuarto**, aparato por aparato, mientras la copia ataca; el último es **su celular**, la única luz del cuarto (Doc). Ganar desconectándose, no peleando mejor.

- **Tres aparatos** (`airplane_switch` con `devices`; se encienden **en orden fijo**, uno cada vez; en las fases 1-2 están apagados e inertes, sin icono):
  1. **Router** sobre la **estantería** (columnas 7-8, fila 5): se le da el pulso desde la cama o subiendo a la estantería.
  2. **Portátil** sobre el **escritorio** (columnas 12-15, fila 7): pulso desde el suelo o desde el escritorio.
  3. **Celular de Isak** sobre la **cama** (columnas 2-5, fila 8): pulso desde el suelo; al apagarse, el cuarto queda a oscuras salvo la luz fría de la copia.
- **Señal del momento de actuar:** el aparato que toca **parpadea** con el icono del avión, `sfx_w6_airplane_ready`, y una flecha corta sobre él la primera vez; los demás, apagados.
- **Activar:** pulso (G) en su alcance, como en los niveles; abre una **zona sin señal** de **radio 4 tiles** durante **6 s** con la **cuenta atrás** del anillo (6 segmentos, un tic por segundo). Isak **se mueve libremente** dentro.
- **Dentro de la zona la copia pierde a Isak:** su predicción sigue la última dirección que llevaba Isak al entrar y **lanza su siguiente serie (A o B; nunca el Sismo en esta fase) a un punto fuera de la zona**, ≥ 1 tile más allá del borde: un **ataque al vacío**. Además, **ningún ataque de la copia entra en la zona** (sus ondas, láseres y dash se deshacen en el borde con un glitch: «la señal no entra»). Es la diferencia con los niveles, donde las zonas no frenan ataques: la copia, a diferencia de los enemigos, **es** señal.
- **Cada serie al vacío** (la copia **duda 0,3 s** con un glitch, ataca, `sfx_final_miss` al fallar) llena **un tercio** de la barra «Agotamiento» (sustituye a la de sincronización en esta fase) y **desconecta para siempre** ese aparato (su LED se apaga); entonces parpadea el siguiente. **3 series al vacío** en Caché, una por aparato.
- **Si Isak sale de la zona** antes de la serie, la copia lo vuelve a ver y le ataca de verdad; la zona se cierra, el aparato espera **4 s** de enfriamiento (más corto que en los niveles) y se reintenta. **El agotamiento no baja** (Caché perdona). Fuera de las zonas, la copia sigue sus series normales (con los avisos de 6-12 cuadros).
- **Garantía de diseño (validador):** cada zona contiene **una celda de suelo o mueble alcanzable desde donde se da el pulso** antes de la primera serie, y **desde cualquier celda dentro de la zona** ningún ataque de la fase 3 alcanza a Isak; la serie al vacío cae siempre dentro de los 6 s.
- **«La señal no entra» solo aquí (Decisión del usuario 2026-11-03):** la zona sin señal bloquea los ataques **solo en el jefe final**; en los niveles **no** frena ataques (solo apaga el rastro de las copias y cierra sesiones), para que no sea un escudo. El objeto lo activa por instancia (`blocks_attacks: true` en la arena `6-final`; por defecto `false`).
- **Pista (voz de Isak, propuesta):** «Apaga la señal. Dentro no me encuentra.» (al empezar la fase y repetida cada 15 s o tras cada ataque recibido, hasta la primera serie al vacío). Tras el celular: «Ya está. Sin cobertura.».
- **Eco (distrae, sin pausa, propuestos):** «No toques eso, {apodo}.», «Sin mí no eres nadie.», «Vuelve a conectarte.»; dentro de cada zona, Eco se atenúa y su texto sale entrecortado («…{apodo}… ¿dónde…?»).

### 7.7 Final de Caché: el escape y el rollback

1. Tras la tercera serie al vacío (el celular en Modo Avión, el cuarto a oscuras): la copia **cae de rodillas, pixelándose** (Doc). **Sin momento de decisión** (solo en Raíz).
2. **`BossReward.grant(6, 1)`**: panel «Recuerdo recuperado», **«Sin cobertura»** (**Decisión del usuario 2026-11-03**; antes «Fragmento de pausa», que se confundía con los fragmentos de `msg_6_boss` y nombraba la Pausa descartada; alternativa: «Modo avión», que se confundiría con el objeto), capa Caché (`boss_w6_l1`, ya en datos: el escalón, dos tazas de chocolate, sin teléfono; la línea de Eco pasa de «Pausa detectada» a «Señal perdida»), sin guardar. El cambio de `name` y de la línea de Eco en `data/memories.json` (y la mención en `propuesta-recuerdos.md` §11) se hace en el paso 25 (§11). Antes del rollback (decisión del 2026-10-18).
3. **El mensaje sellado no se abre:** `msg_6_boss` sigue «sin abrir» en Notas (**Decisión del usuario 2026-11-03**: su contenido es una incógnita).
4. **El escape (PROPUESTA de texto):** la copia se levanta, perfecta otra vez, y retrocede hasta el **espejo** del cuarto: «Todavía no. Te restauro.». Entra al espejo, que se rompe. Eco (importante): «Restaurando copia de seguridad…».
5. **Rollback de fin de vuelta** (`GameState.apply_rollback(ROLLBACK_FINAL_BOSS)`, rama nueva de la regla única, paso 16 de `propuesta-asistentes-y-vidas.md`): estado al vencer (no la copia de disco), **`lap` + 1 (Kernel)**, puntos y objetos de mapa vuelven, secretos y recuerdos obtenidos se **conservan** (**excepto `msg_6_boss`**, que **se pierde** y queda repartido en fragmentos por los 6 mundos, **Decisión del usuario 2026-11-03**, §5.11), habilidades, power banks, puntos y mejoras **a la Papelera**. Isak llega al hub por el vórtice («Acceso: Kernel»), con la Papelera llena y una línea de Eco (texto en `data/game_over.json`, rama `final_boss`). Todo queda **sin guardar**: el jugador recupera la Papelera y guarda en Notas.
6. **Vidas:** se conservan las que tenía (**Decisión del usuario 2026-11-03**; el rollback del jefe final no es un game over).

### 7.8 Energía (estimación)

| | Caché |
|---|---|
| Láseres mínimos | 3 (fase 1) + 1 (cable 4) = 4 (40) |
| Debug | Fase 2: ~4 s por cable (torpe), ×0,25 = 5/s → ~80 en la fase con cargadores entre medias |
| Pico torpe | ~60 (margen ≥ 30) |

### 7.9 Kernel y Raíz: pendiente de ideas del usuario

**Decisión del usuario:** tiene otras ideas para el jefe final en Kernel y Raíz. **No se diseñan aquí.** Lo único fijo (decisiones anteriores): en Kernel la copia **engaña a Isak para que haga él el rollback**; en Raíz, vencerla da su capa Raíz justo antes del **momento de decisión** (pulso o mano, `06` §14.1) y el final real exige todos los recuerdos.

**Arquitectura propuesta para que quepan variantes por vuelta sin tocar Caché:**

- **`data/bosses/isak_optimized.json`** con `laps.<n>`: `phases` (lista ordenada de ids de fase), parámetros por fase, `ending` (`"escape_rollback"` en Caché; `"trick_rollback"` y `"decision"` reservados) y `arena` (puede cambiar por vuelta).
- **Fases como módulos:** `IsakOptimized` (un `BossBase`) instancia cada fase desde un registro (`FinalPhaseDuel`, `FinalPhaseCables`, `FinalPhaseAirplane`, …; cada una en su script con `enter()`, `update()`, `is_done()`); una fase nueva de Kernel o Raíz es **un script y una entrada en los datos**.
- **Entrada y revelación por vuelta:** `data/hub.json` sección `final_boss` con `entry.by_lap` (`1: {"kind": "mirror", "from_world": 3}`) y `reveal.by_lap` (la secuencia de §6, en datos: pasos, líneas, páginas).
- **Final por vuelta:** `ending` resuelve a `BossEnding*` (`EscapeRollback` hecho en Caché; los otros, vacíos con su prueba pendiente).
- **Pruebas:** `tests/test_final_boss_laps.gd` comprueba que Kernel y Raíz **sin definir** caen en un error claro («Vuelta sin diseñar») y no en la versión de Caché.

---

## 8. Recuerdos y finales: qué cambia (resumen)

- **Isak Optimizado** sigue siendo el «sexto jefe» de `propuesta-recuerdos.md` (capas `boss_w6_l1`-`l3`); **el Nodo Maestro** entrega `msg_6_boss` **sellado** (incógnita; **Decisión del usuario 2026-11-03**), un mensaje con origen `boss` ( campo nuevo `source: "boss"` en `data/memories.json` y regla nueva en `tools/validate_memories.py`: un mensaje de jefe no pide secreto ni `memory_pickup` en un nivel normal, sino en su arena).
- **Mensaje en fragmentos** (**Decisión del usuario 2026-11-03**): con el rollback de fin de vuelta `msg_6_boss` se pierde y en Kernel y Raíz se busca por fragmentos repartidos por los 6 mundos (diseño pendiente, §5.11).
- **Final real:** la regla **no cambia**: exige las 18 capas y **todos** los mensajes. **Conflicto abierto:** cómo cuenta `msg_6_boss` en fragmentos y la excepción a «el rollback conserva los recuerdos» (§5.11, puntos 1-3). Ya no es cierto que `msg_6_boss` «no añade dificultad».
- **Epílogo de amistades:** `msg_6_2` (6-2) es la segunda conversación de los amigos (Doc §14.4).

---

## 9. Arte y sonido

### 9.1 Paleta del Mundo 6 (Decisión del usuario 2026-11-03: variante B y Debug base Lavanda)

**Doc:** plata, blanco y gris frío con luces azul pálido; filtraciones de los colores anteriores. **Lo que de verdad hay que vigilar** (medido con contraste WCAG y ΔE76, como en los Mundos 4-5):

- Un fondo plata claro (p. ej. `#c9d0dc`) deja **el cian de Isak a 1,0:1** y **la esfera de Eco a 1,4:1**: **ilegibles**. Sobre un gris azulado oscuro (`#141822`), el cian sale a 10,9:1 y Eco a 16,1:1. Por eso las variantes difieren sobre todo en **dónde está el claro**.
- El **blanco** queda reservado al Debug del Mundo 5 (zona remix 5): ningún color del mundo por encima de L\* 92.
- El **rojo** solo para pinchos y puntos débiles (`#ff4a2a`, contraste 5,3:1 sobre el oscuro, 2,2:1 sobre el plata claro: otra razón para no usar fondos claros detrás de lo jugable).

| Variante | Idea | Fondo jugable | Plata / blanco | Lectura |
|---|---|---|---|---|
| **A «Sala blanca»** | La más fiel a «limpio y blanco» | Plata claro `#c9d0dc` | Torres blancas y cables azul pálido | Exige **contorno oscuro de 2 px** en Isak, Eco, enemigos y puntos (y aun así cansa); la más arriesgada. |
| **B «Cielo de servidor»** (**ELEGIDA**, **Decisión del usuario 2026-11-03**) | Cielo gris azulado oscuro con torres plateadas | Gris azulado `#141822`-`#2a3140` | La plata y el blanco frío **solo en las torres y los cables** (lejos de lo jugable) | Isak 8,0-10,9:1, Eco 11,8-16,1:1; «limpio» por el orden, no por el brillo. |
| **C «Niebla»** | Gris medio con niebla blanca en el paralaje | Gris medio `#3a4252` | Niebla en el fondo lejano | Intermedia: Isak ~6:1; la niebla da el «silencio». |

**Debug base** (fuera de las zonas remix; A16 cerrada el 2026-11-03: solo estético), ΔE76 frente a los colores reservados y contraste sobre `#141822`:

| Opción | Hex | ΔE rojo | ΔE cian Isak | ΔE cian M1 | ΔE blanco M5 | ΔE verde M3 | ΔE coral M4 | Contraste | Lectura |
|---|---|---|---|---|---|---|---|---|---|
| **1 «Lavanda»** (**ELEGIDA**, **Decisión del usuario 2026-11-03**) | `#b7a2ff` | 109 | 64 | 62 | 59 | 151 | 78 | 8,1:1 | Lejos de **todos** los colores de los mundos anteriores: cuando el Debug cambia de zona, se nota. |
| **2 «Azul hielo»** | `#9fc8ff` | 113 | **33** | **31** | 37 | 126 | 73 | 10,3:1 | La más fiel al «azul pálido» del doc, pero **casi en el límite** (ΔE ≥ 30) con el cian de Isak y el del Mundo 1. |
| **3 «Perla»** | `#dfe6f0` | 97 | 40 | 36 | **11** | 103 | 54 | 14,1:1 | «Plata» literal, pero **casi igual al blanco del Mundo 5**: la zona remix 5 no se distinguiría. Solo si se acepta. |

**Reglas que toda variante debe cumplir** (`--check` de `tools/palette_mundo6_variants.py`): (1) Debug base y de zona a ΔE ≥ 30 del rojo; (2) lo que el Debug revela lleva contorno negro de 1 px; (3) nada del mundo por encima de L\* 92 salvo el Debug; (4) Isak y Eco ≥ 3:1 sobre el fondo jugable (medido en capturas); (5) los filos de color de las copias optimizadas = el `debug_colors` de su mundo.

### 9.2 AutoSprite (solo al final, con total previo y permiso; quedan **198**)

Precios: personaje 3, pose 3, animación turbo 5, `upload_character` y `regenerate_*` 0. **Todo es placeholder por script hasta tener niveles y jefes jugables**; parada tras cada base.

| Pieza | Vía | Créditos (una pasada) | Con un reintento |
|---|---|---|---|
| **Nodo Maestro** (rack): base (+ recorte y `upload_character` si sale con cara), poses `Restoring`, `Duplicating`, `Defrag`; animaciones `idle`, `window_open`, `swap`, `rise`, `descend`, `defeat` | AutoSprite | 3 + 9 + 30 = **42** | 84 |
| ~~Pose `terminal` de Isak~~ | **Retirada** (era de la Pausa, descartada: **Decisión del usuario 2026-11-03**) | 0 | 0 |
| **Isak Optimizado de rodillas, pixelándose** (pose + animación) | Sobre «Isak» | 3 + 5 = **8** | 16 |
| **Total recomendado** | | **50** (saldo después: **148**) | **100** (98) |
| *Opcional:* animación `escape_walk_back` de la copia | Sobre «Isak» | 5 | 10 |
| Isak Optimizado (resto) | **Hojas de Isak + sombreador** | 0 | 0 |
| Tileset, fondo, torres, cables, nodos, nodo de sesión, **interruptor Modo Avión y su zona** (con el icono `AIRPLANE` de `tools/gen_hub_objects.py`), router, portátil y celular del cuarto, fotos de la galería, terminal del Protocolo, copias optimizadas (recolor), espejo del hub, cuarto de Isak y sus muebles, conectores, barras «copia» y «sincronización», miniaturas, `world_icon_m6`, fichas del álbum | **Script** (`tools/gen_world6_*.py`, `tools/gen_boss_master_node.py`, `tools/gen_final_room.py`) | 0 | 0 |

### 9.3 Sonido

IDs nuevos (propuestos; archivo ausente = silencio; provisionales por script; los definitivos, el amigo del usuario): `amb_w6_cloud`, `mus_w6_level` (con capas `mus_w6_layer_w1`-`w5` en las zonas remix), `mus_boss6`, `mus_final_boss`, `sfx_w6_node_pulse`, `sfx_w6_node_off`, `sfx_w6_session_tick`, `sfx_w6_session_closed`, `sfx_w6_airplane_on`, `sfx_w6_airplane_tick` (accesibilidad), `sfx_w6_airplane_off`, `sfx_w6_airplane_ready` (sustituyen a `sfx_w6_pause_on` / `_off`), `sfx_w6_protocol_slot`, `sfx_boss6_window_open`, `sfx_boss6_window_tick` (accesibilidad), `sfx_boss6_window_close`, `sfx_boss6_swap`, `sfx_boss6_copy_hit`, `sfx_boss6_sector_ready`, `sfx_hub_memory_blink_1`-`5`, `sfx_hub_mirror_rise`, `sfx_hub_mirror_enter`, `sfx_final_recalc` (accesibilidad), `sfx_final_cable_ready`, `sfx_final_cable_cut`, `sfx_final_miss`, `sfx_final_escape`, `sfx_mirror_break`. Reutilizados: `sfx_weak_point_*`, `sfx_boss_phase_change`, `sfx_boss_defeat`, `sfx_memory_pickup`, `mus_memory`.

- **Las copias optimizadas no suenan** (Doc); por accesibilidad su aviso visual se refuerza (§3.3). En la fase 2 del Nodo Maestro, el sonido distingue al real **y** también el orden y el Debug (nunca solo el sonido).

---

## 10. Validación: validador, bots y pruebas

### 10.1 Validador de niveles (`tools/validate_level.py` + `tools/level_plan.py` + `tools/world6_model.py` nuevo)

- **Interruptor Modo Avión** (sustituye a la Pausa; ya no hay habilidad en el grafo): paso `airplane` (pulso al interruptor desde una celda en su alcance) que abre la zona 6 s; el nodo de sesión **dentro del radio** se cierra si el camino llega a una celda de la zona y **pasa 3 s dentro sin tocar el nodo** con un tiempo restante ≥ k × recorrido; **una celda de la zona sin amenaza que la alcance** durante esos 3 s (las copias, sin rastro; el resto, con su tiempo); el interruptor a **3-4 tiles** del nodo (el pulso de activar no lo toca); el enfriamiento de 8 s cuenta si el camino reintenta. Los nodos de sesión del camino **fallan sin su interruptor** (§3.9).
- **Nodos de servidor:** bloqueo hasta 2 golpes (pulso o golpe al suelo); onda como amenaza con tiempo; el láser no cuenta.
- **Copias optimizadas:** los modelos de cada enemigo con velocidad ×1,25 y su aviso mínimo; la Copia de Feed con activación anticipada (`pre_trigger_tiles`).
- **Zonas remix:** cada pieza de un mundo solo dentro de su zona; secretos que no dependen del color.
- **Galería:** `gallery_photo` del camino encendida con los recuerdos que se tienen en ese acceso.
- **Cámara por secciones** (6-1): scroll forzado solo en su sección, paradas al entrar y salir.
- **Presupuesto de camino:** imprime el % del objetivo y avisa fuera del 40-55 %.
- **La salida de los Mundos 1-5 y de sus arenas, idéntica byte a byte.**
- **Negativos sintéticos** (`tests/test_world6_validator.py`): nodo de sesión que cae con un pulso; nodo de sesión fuera del radio de su interruptor; interruptor a menos de 3 tiles del nodo (el pulso lo renovaría); zona sin ninguna celda segura; copia optimizada sin aviso visual; pieza de un mundo fuera de su zona; foto del camino apagada.

### 10.2 Validador de arenas (`tools/validate_boss.py`)

- **`validate_master_node_arena`:** las ventanas (6 / 5 / 6 s) cubren k = 1,4 × (Debug + pulso + láser) desde donde se abre; las réplicas se alcanzan las dos antes de la reconexión; en la fase 2 el real y la copia se distinguen por orden y Debug; en la fase 3 hay una celda de Sismo con los **tres sectores a la vista**; **las cuatro reglas de legibilidad** (§5.2) declaradas en los datos de cada fase (señal, cuenta, pista con repetición, llave visible); energía torpe por acceso.
- **`validate_final_arena`** (por vuelta, con las fases de esa vuelta): cada serie de la fase 1 deja un hueco ≥ 1,5 s alcanzable con pulso + láser; los cuatro conectores alcanzables con su gesto; **en la fase 3, cada aparato se alcanza con el pulso, su zona tiene una celda alcanzable antes de la primera serie, ningún ataque entra en la zona y la serie al vacío cae dentro de los 6 s**; avisos de 6-12 cuadros en las series de la copia.

### 10.3 Bots

- **Bot de la nube** (`tools/cloud_bot.gd` + `tools/play_cloud_bot.gd`), que **extiende `tools/mall_bot.gd`**: pasos nuevos `airplane` (pulso al interruptor, ir a la celda segura de la zona y esperar «Sesión cerrada» sin tocar el nodo), `disconnect_node`, y la cámara por secciones del 6-1. Comprueba: completa el nivel, 0 muertes, duración en el 40-55 %.
- **Bot del Nodo Maestro** (`tools/master_node_bot.gd`, `play_boss_bot.gd -- --boss master_node`): perfiles `ideal` / `clumsy` / `idle` y `--lap 1|2|3`; comprueba `msg_6_boss` sin guardar, la línea de Eco, el vórtice y la llegada a la página 3. Objetivo: ideal en Caché entre **110 y 170 s**.
- **Bot de la revelación del hub** (`tools/hub_reveal_bot.gd`): de la página 3 a la página 1, cierra las líneas, comprueba el espejo y entra (casos: con y sin guardar; game over con y sin `6-boss` guardado).
- **Bot del jefe final** (`tools/final_bot.gd`, `--boss isak_optimized --lap 1`): fase 1 pulso + láser en el «Recalculando», fase 2 los cuatro conectores, fase 3 los tres aparatos en orden (pulso y quedarse dentro de cada zona hasta la serie al vacío); comprueba `boss_w6_l1` («Sin cobertura»), el rollback y la llegada a Kernel con la Papelera llena. `idle` debe perder **en la fase 1**; perfil nuevo `leave_zone` (sale de la primera zona antes de la serie): recibe el ataque, espera el enfriamiento y vence igual.

### 10.4 Pruebas GUT y de Python (las principales)

| Prueba | Qué comprueba |
|---|---|
| `tests/test_airplane_switch.gd` | El pulso lo enciende (de frente, gratis); zona de radio 4 durante 6 s con 6 segmentos y tic; Isak se mueve dentro sin cortarla; enfriamiento 8 s y reutilizable; listo al reaparecer; no da invulnerabilidad; no frena scroll ni ola; Ocultarte no cierra nodos; sin habilidad `pause` en ningún sitio |
| `tests/test_server_nodes.gd` | Nodo normal y grande; nodo de sesión que solo se cierra dentro de una zona tras 3 s sin tocarlo y que se renueva con cualquier gesto |
| `tests/test_optimized_copies.gd` | ×1,25, sin sonido, aviso visual ≥ 6 cuadros, rastro perdido con Isak dentro de una zona sin señal |
| `tests/test_remix_zones.gd` | Debug del color de la zona; capa de fondo y música; solo estético |
| `tests/test_world6_validator.py` | Modelos y negativos de §10.1 |
| `tests/test_level_6_1.py/.gd`, `6_2`, `6_3` | Estructura, secretos, presupuesto, flujo |
| `tests/test_master_node_boss.gd` | Ventanas, réplicas, copia con retraso, sectores, **las cuatro reglas de legibilidad**, pista repetida hasta el primer golpe |
| `tests/test_master_node_reward.gd` | `msg_6_boss` sellado (sin remitente ni texto), Eco lo absorbe sin abrirlo, «Mensaje sin abrir» en Notas, vórtice a la página 3 |
| `tests/test_hub_final_reveal.gd` | Estado calculado; secuencia larga una vez por sesión y corta después; espejo con prompt; confirmación sin guardar; Papelera llena la bloquea |
| `tests/test_isak_optimized.gd` | Series fijas, «Recalculando», cables con su gesto, tres aparatos en orden, ningún ataque dentro de la zona, serie al vacío por aparato, enfriamiento de 4 s al salir, escape |
| `tests/test_final_boss_rollback.gd` | `lap` + 1, Papelera, recuerdos y secretos conservados salvo `msg_6_boss` (se pierde), mapas restaurados, vidas conservadas |
| `tests/test_final_boss_laps.gd` | Kernel y Raíz sin diseñar dan un error claro |
| `tests/test_palette_mundo6.py` | Reglas de §9.1 |

---

## 11. Plan de implementación

Pasos pequeños, como en los Mundos 2-5. Cada paso **termina con las pruebas focalizadas de lo que toca en verde** (las del paso y las de las piezas que reutiliza; **la suite completa solo cuando el usuario la pida**) y `graphify update .`. Arte por script (`_placeholder` en los jefes) hasta el paso 28. Textos propuestos. **Un commit local por paso, sin push** (`git add` por ruta, nunca `-A`), mensaje «Mundo 6, paso N: …» con la línea de coautoría. Las decisiones que surjan van a «Avance y desvíos» (§11.1, vacía hasta empezar).

| Paso | Qué | Archivos probables | Terminado cuando | Tamaño | Depende de |
|---|---|---|---|---|---|
| 0 | **Paleta** (variante B y Debug Lavanda `#b7a2ff`; **Decisión del usuario 2026-11-03**) y `data/world6_objects.json` | `tools/palette_mundo6_provisional.py`, `assets/palettes/mundo6_provisional.gpl`, `data/hud.json`, `tests/test_palette_mundo6.py` | `--check` pasa | S | §12 |
| 1 | **Interruptor Modo Avión** (objeto `airplane_switch`, zona sin señal, cuenta atrás, enfriamiento, Eco atenuado dentro; arte provisional con `icon_airplane()`; ayuda Q; sustituye a la Pausa, **Decisión del usuario 2026-11-03**: sin habilidad nueva) | `scripts/levels/airplane_switch.gd`, `data/world6_objects.json` (sección `airplane_switch`), `data/help.json`, `tests/test_airplane_switch.gd` | GUT de §10.4; Isak sin cambios | S-M | 0 |
| 2 | **Nodos de servidor y de sesión**; sala `nodos_test` | `scripts/levels/server_node.gd`, `scripts/levels/session_node.gd`, `tests/test_server_nodes.gd` | GUT | M | 1 |
| 3 | **Copias optimizadas** (`optimized` en 5 enemigos, predicción); sala `copias_test` | `scripts/enemies/*.gd`, `data/enemies/*.json`, `tests/test_optimized_copies.gd` | GUT; salidas de los Mundos 1-5 sin cambios | M | 1 |
| 4 | **Zonas remix, galería y terminal del Protocolo**; sala `galeria_test` | `scripts/levels/remix_zone.gd`, `scripts/levels/gallery_photo.gd`, `scripts/levels/exit_terminal.gd`, `tests/test_remix_zones.gd` | GUT | M | 0 |
| 5 | **Cámara por secciones** (torre + scroll forzado en una sección) | `scripts/camera/*.gd`, `tests/test_camera_sections.gd` | GUT; el 1-2 y los 2-x sin cambios | M | — |
| 6 | **Validador del Mundo 6** (§10.1) y negativos | `tools/world6_model.py`, `tools/validate_level.py`, `tests/test_world6_validator.py` | Salas 2-5 validan; negativos fallan; salidas anteriores idénticas | **L-XL** | 1-5 |
| 7 | **Arte por script del mundo**, ayudas Q (`world: 6`), fichas, **3 variantes de paleta** con maqueta | `tools/gen_world6_*.py`, `tools/palette_mundo6_variants.py`, `data/help.json` | Validadores en verde; contraste ≥ 3:1 medido | L | 0, 2-4 |
| 8 | **El 6-1 real** + filas M6 en `data/hub.json` + `msg_6_1` + vida extra + miniatura + línea de Calc | `data/levels/6-1.json`, `tests/test_level_6_1.*` | Valida con camino en el 40-55 %; jugable desde M6 | L | 6, 7 |
| 9 | **Bot de la nube** en el 6-1 | `tools/cloud_bot.gd`, `tests/test_cloud_bot.gd` | Código 0 | M | 8 |
| 10 | **Prueba del usuario temprana** del 6-1 (Modo Avión, nodos, copias) | `docs/preguntas.md`, §11.1 | Probado (o saltado) y cambios hechos | S-M | 9 |
| 11 | **El 6-2 real** + `msg_6_2` + bot | `data/levels/6-2.json`, `tests/test_level_6_2.*` | Valida; bot completa | L | 10 |
| 12 | **El 6-3 real** + `msg_6_3` + bot; desbloquea la fila del jefe | `data/levels/6-3.json`, `tests/test_level_6_3.*` | Valida; bot completa | L | 11 |
| 13 | **Nodo Maestro: datos y lógica** (fases, ventanas, legibilidad en datos) | `data/bosses/master_node.json`, `scripts/bosses/master_node.gd`, `tests/test_master_node_boss.gd` | GUT de las cuatro reglas | M | 2, 3 |
| 14 | **Arena `6-boss`** y fases 1-3 | `data/levels/6-boss.json` | GUT por fase; cabe en pantalla | L | 13 |
| 15 | **Validador de arena** del Nodo Maestro | `tools/validate_boss.py`, `tests/test_boss_validator.py` | Márgenes ≥ 20; legibilidad declarada | M | 14 |
| 16 | **Recompensa:** `msg_6_boss` sellado (`source: "boss"`, `sealed`), Eco lo absorbe sin abrirlo, «Mensaje sin abrir», vórtice a la página 3, fila «Jefe: Nodo Maestro», `BossBar` «copia» | `data/memories.json`, `tools/validate_memories.py`, `scripts/bosses/boss_reward.gd`, `tests/test_master_node_reward.gd` | Se vence, se recibe el mensaje sin guardar, se llega a la página 3 | M | 14 |
| 17 | **Bot del Nodo Maestro** | `tools/master_node_bot.gd`, `tests/test_master_node_bot.gd` | Ideal y torpe vencen; quieto pierde; ideal 110-170 s | M-L | 14-16 |
| 18 | **Prueba del usuario del jefe del mundo** (legibilidad: ¿se entiende cada fase?) | `docs/preguntas.md` | Probado (o saltado) y cambios hechos | S | 17 |
| 19 | **Revelación en el hub** (§6): estado calculado, secuencia en datos, espejo como estación, notificaciones del borde, versión corta | `scripts/hub/hub_final_reveal.gd`, `scripts/hub/mirror_portal.gd`, `data/hub.json` (`final_boss`), `tests/test_hub_final_reveal.gd` | GUT de §10.4 | M-L | 16 |
| 20 | **Isak Optimizado: arquitectura por vuelta** (registro de fases, `laps`, `ending`, sombreador) | `scripts/bosses/isak_optimized.gd`, `scripts/bosses/final_phases/*.gd`, `data/bosses/isak_optimized.json`, `tests/test_final_boss_laps.gd` | Kernel y Raíz sin diseñar dan error claro | M | — |
| 21 | **Arena `6-final` y fases Caché** (duelo, cables, detenerse con los tres aparatos en Modo Avión: `airplane_switch` con `devices` y la regla «la señal no entra») | `data/levels/6-final.json`, `tests/test_isak_optimized.gd` | GUT por fase | L | 1, 19, 20 |
| 22 | **Escape y rollback de fin de vuelta** (paso 16 de asistentes; pérdida de `msg_6_boss` con el estado `lost`) | `scripts/autoload/game_state.gd`, `data/game_over.json`, `tests/test_final_boss_rollback.gd` | GUT; un game over normal no cambia | M-L | 21 |
| 23 | **Validador de la arena final** | `tools/validate_boss.py` | Zonas seguras y serie al vacío en 6 s; huecos; conectores | M | 21 |
| 24 | **Bots de la revelación y del jefe final** | `tools/hub_reveal_bot.gd`, `tools/final_bot.gd` | Ideal llega a Kernel; quieto pierde en la fase 1 | M-L | 22, 23 |
| 25 | **Textos, ayudas Q y audio** (§5.10, §9.3) y **renombre de `boss_w6_l1`** a «Sin cobertura» (§7.7) | `data/help.json`, `data/audio.json`, `data/memories.json` | `validate_audio.py` pasa | S | 13-22 |
| 26 | **Pruebas de conjunto** (negativos, salidas de los Mundos 1-5 idénticas, `airplane_switch` solo en el catálogo del Mundo 6 y ningún secreto de M1-M5 cambia) | `tests/*` | En verde (**suite completa solo si el usuario la pide**) | S | 8-25 |
| 27 | **Capturas, mapas, docs y lista de revisión** (`mundo-6-nube.md` §11.8, `05-hub.md`, `04` §12.2, `CLAUDE.md`, `INDEX.md`, `preguntas.md`) | `tools/render_level_6_x.gd`, `tools/render_level_map.py` | Capturas en `assets/levels_preview/6-x/`; lista publicada | S-M | 26 |
| 28 | **Arte final con AutoSprite** (§9.2), con permiso y total previo; parada tras cada base | `docs/plan-arte-mundo-6.md`, `tools/import_boss_master_node.py` | Integrado sin cambiar tiempos ni cajas; bots iguales | M | 27 y permiso |

**Fragmentos del mensaje (§5.11):** sin paso hasta que el usuario dé su diseño; el paso 22 solo deja `msg_6_boss` en `lost`.

**Orden:** 0 y 5 a la vez → 1 → 2, 3 y 4 → 6 y 7 → 8 → 9 → **10 (el usuario prueba)** → 11 → 12. El jefe del mundo (13-17) puede empezar tras el 3, en paralelo con los niveles → **18 (el usuario prueba)** → 19 → 20 (puede ir antes, en cualquier momento) → 21 → 22 → 23 → 24 → 25 → 26 → 27 → 28. **29 pasos (0-28).**

**Tamaño relativo:** ninguna habilidad nueva (**Decisión del usuario 2026-11-03**) y ~7 tipos nuevos (con el interruptor Modo Avión) (frente a ~14 del Mundo 5: aquí casi todo es remix), pero **dos jefes**, una **secuencia nueva en el hub**, una **cámara por secciones** y el **rollback de fin de vuelta** → **≈ 90-110 %** del Mundo 1.

### 11.1 Avance y desvíos

- **2026-11-03, inicio:** propuesta **aprobada para implementar** por el usuario, con las dos últimas decisiones: `boss_w6_l1` = «Sin cobertura» y la zona sin señal bloquea ataques solo en el jefe final (`blocks_attacks`, por defecto `false`).
- **Paso 0 (2026-11-03):** paleta B en `tools/palette_mundo6_provisional.py` (16 colores: 12 propios de desarrollo, entre ellos `texto_claro` y `texto_tenue` que nombra §3.1, y los 4 reservados del Mundo 1; Debug `debug_lavanda` `#b7a2ff`), `assets/palettes/mundo6_provisional.gpl`, `data/world6_objects.json` (sin tipos todavía), `World6ObjectsConfig` y `debug_colors["6"]` de `data/hud.json` = `#b7a2ff` (antes repetía el cian). `--check` mide las 5 reglas de §9.1 y dos más heredadas del Mundo 5 (sin rojos ni naranjas propios; el Lavanda a ΔE ≥ 30 de los Debug de zona y del cian de Isak). Medidas: Debug y zonas a ΔE ≥ 43 del rojo (34 con el tinte; el más cercano es el coral del Mundo 4), contorno 8,8:1, L\* máx. 90, Isak 6,0:1 y Eco 6,1:1 en el peor de los tres fondos jugables. La regla 5 (filos de las copias) se activa con la sección `optimized` (paso 3). **Desvío:** el nombre del archivo sigue el patrón de los Mundos 2-5 (`_provisional`), aunque la variante ya está elegida; el paso 7 hará las variantes en maqueta.
- **Paso 1 (2026-11-03):** `AirplaneSwitch` (`scripts/levels/airplane_switch.gd`, escena `scenes/levels/airplane_switch.tscn`; tipo y valores en `data/world6_objects.json`): pulso de cara y gratis en su `hit_rect` (pedestal de 1 × 2 con la celda del nivel abajo), zona fija de 4 tiles durante 6 s con 6 segmentos y señal `ticked` por segundo, parpadeo del último segundo, enfriamiento de 8 s (`became_ready`), listo al reaparecer, `AirplaneSwitch.zone_at()` / `isak_in_no_signal()` para los pasos 2-3, `blocks_attacks` (por defecto `false`) y `device`. Eco se atenúa dentro con `EventBus.no_signal_changed` (`EcoCompanion` combina la atenuación del Ocultarte y la de la zona; `eco_alpha` 0,45). Arte provisional por código con el icono `icon_airplane_mode_00.png` del hub a ×2. **Desvío:** la ayuda Q y su ficha pasan al paso 7 (como en el Mundo 5, paso 9): una ayuda en `data/help.json` exige ficha del álbum; hasta entonces el tipo lleva `help_id: ""`. Las señales `opened` / `ticked` / `closed` / `became_ready` quedan listas para los `sfx_w6_airplane_*` del paso 25. Prueba `tests/test_airplane_switch.gd`.
- **Paso 2 (2026-11-03):** `ServerNode` (`server_node`: normal 1 × 3 vida 2, grande 2 × 5 vida 3 con tapa que solo rompe la Embestida; pulso o golpe al suelo quitan 1, el láser rebota; onda de 2 tiles a cada lado a ras de la base al final de cada ciclo de 3 s con aviso de 9 cuadros; desconectado: sin colisión y +10 de energía, para siempre en el intento; al reaparecer recupera vida, tapa y ciclo) y `SessionNode` (`session_node`: solo cuenta con su centro dentro de una zona abierta, se cierra a los 3 s; pulso, golpe, láser y Embestida / Sismo la renuevan; la cuenta se pierde al cerrarse la zona; el Ocultarte no la cierra). Sala `nodos_test` (40 × 12; interruptor a 3 tiles del nodo de sesión). `tools/validate_level_schema.py` admite `bool` en los `level_params` de objetos (para `blocks_attacks`). **Desvíos:** el Filo no renueva la sesión (no emite `combo_landed`; atraviesa enemigos, no objetos sólidos); ayudas Q de los dos nodos en el paso 7. Prueba `tests/test_server_nodes.gd`.
- **Paso 3 (2026-11-03):** copias optimizadas con el ayudante común `OptimizedCopy` (`scripts/enemies/optimized_copy.gd`; valores en la sección `optimized` de `data/world6_objects.json`) y el parámetro `optimized` (por defecto `false`: sin él nada cambia) en `alert_bubble`, `autoplay_video`, `influencer_bot`, `ghost` y `offer_sign`: velocidad ×1,25 (`speed_fields`; las esperas, `time_fields`, ÷1,25), aviso de al menos 6 cuadros, plata por sombreador con un **filo del `debug_colors` de su mundo** que **destella mientras avisa** (`warn_states`; la Oferta, mientras tira) y un «?» al perder el rastro; **regla 5 de la paleta activa** (`optimized.edge_colors` = `debug_colors` 1-5). **Sin sonido:** `AudioManager` no reproduce las señales de un nodo con el metadato `OptimizedCopy.SILENCED_META` (la copia y lo que lanza: ola, rayo y proyectiles de la Copia de Feed); se silencia **todo** su sonido, también el del pulso al aturdirla, porque §3.3 dice «sus IDs de audio se silencian». **Pierden el rastro** con `AirplaneSwitch.isak_in_no_signal()`: se paran `copy_lost_s` (1 s) y no lo vuelven a buscar hasta que Isak sale o la zona se cierra; lo ya avisado sigue. Qué es «buscar» en cada una (**decisión del agente**): la Burbuja no busca (solo patrulla: la zona no la cambia); el video no apunta el rayo a la columna de Isak; el Influencer no empieza a cargar; el Fantasma no lo detecta y, si estaba esfumado o escondido, vuelve visible a donde se esfumó; la Oferta no tira ni quita Sync. Params propios (`level_params` de cada enemigo, con rango): `autoplay_video.pre_trigger_tiles` (0-5; la vista se amplía esos tiles para «entera a la vista»), `ghost.appear` (`behind` / `front`; regla nueva `choices` del esquema), `offer_sign.pull_scale` (1-2) y `no_blink`. Copia de Vitrina: sin bocadillo, cuenta «3-2-1» sin «¡Sonríe!» y `heart_drops` 0 (`overrides`). El esquema (`tools/validate_level_schema.py`) solo admite `optimized` en esos cinco tipos y con `true` solo en niveles del Mundo 6. Sala `copias_test` (56 × 12; una copia de cada mundo y el interruptor a 4 tiles de la Copia de Chat). **Desvíos:** el validador no modela todavía las copias (paso 6); la sala la valida el esquema. Pruebas `tests/test_optimized_copies.gd` y `tests/test_world6_copies_schema.py`; sin `optimized`, las pruebas previas de los cinco enemigos, de `AudioManager` y los bots del 1-1, 2-1, 3-1, 4-2 y 5-1, iguales.
- **Paso 4 (2026-11-03):** **zona remix** (`remix_zone`, `RemixZone`: `zone` en celdas con (x, y) en su esquina y `world` 1-5; con Isak dentro, `RemixZone.debug_world()` / `debug_color()` y `EventBus.remix_world_changed`: el tinte del Debug (`DebugOverlay`) y el contorno de lo revelado (`HiddenPlatform`) toman el color de ese mundo; fuera, el Lavanda; señales `layer_started` / `layer_stopped` con `mus_w6_layer_w<n>`; franjas de glitch al 30 % con la textura del fondo de ese mundo —el 1, el 3 y el 5 la tienen; el 2 y el 4, su color de fondo— detrás de lo jugable; solo estético), **foto de la galería** (`gallery_photo`, `GalleryPhoto`: 3 × 1 en lo alto de su celda con la ilustración Caché del recuerdo; sólida y con el marco del Debug de su mundo solo con su `boss_w<n>_l1`; si no, contorno discontinuo sin colisión; se enciende con `EventBus.memory_obtained`) y **terminal del Protocolo** (`exit_terminal` con `skin: "protocol"`, sección `protocol_terminal`: tras el giro, estado `PROTOCOL` de 3 s con cinco ranuras que se llenan una a una —una cada 0,45 s desde 0,3 s; sin el recuerdo, la ranura queda vacía—, placa «Protocolo de Desconexión: listo» y señales `protocol_slot_filled` / `protocol_ready`; después, el vórtice). El esquema comprueba las zonas (dentro del grid, sin solaparse) y que la foto no esté sobre terreno. Sala `galeria_test` (44 × 12: zonas de los Mundos 1 y 5, foso con las cinco fotos y la terminal). **Desvíos:** el enlace de la capa de música con `AudioManager` va con el audio (paso 25: los `mus_w6_layer_w<n>` no están en `data/audio.json`); la «pausa» de la escena del Protocolo es Isak sin control en tiempo del mundo (como el resto de la terminal), no el árbol en pausa; la línea de Eco «No puedes irte. Eres demasiado optimizable.» la pone el 6-3 (paso 12) y no la terminal; el HUD (batería del Debug) sigue con el color del mundo, no el de la zona; ayudas Q y fichas, en el paso 7. Pruebas `tests/test_remix_zones.gd` y `tests/test_world6_gallery_schema.py`; sin cambios en `tests/test_exit_terminal.gd`, `test_debug_visuals.gd`, `test_calc_room.gd` ni en el bot de la torre.
- **Paso 5 (2026-11-03):** **cámara por secciones** (`camera.vertical: "sections"`; `SectionCamera`, `scripts/player/section_camera.gd`, `data/camera_sections.json`): torre (`TowerCamera`) fuera de la banda `scroll.section = [y_from, y_to]` y scroll forzado (`ScrollCamera`) dentro, con la misma sección `scroll` del Mundo 2 (tramos, paradas, tarjetas seguras). **Parada al entrar:** al subir Isak a la banda el scroll se enciende parado con su borde de abajo en el de la banda hasta que los pies pasan `start_resume_row`; **parada al salir:** se para arriba con el borde de arriba de la vista en `y_from` y, al salir Isak por encima, vuelve la torre y la banda queda hecha en el intento. El borde que daña, el techo de carga y su aviso solo cuentan con el scroll en marcha (no en la parada de entrada: si baja desde ella, vuelve la torre sin daño). Cambio de modo con un fundido de 0,35 s (tiempo real). En horizontal manda siempre la torre (el 6-1 mide 24 tiles, más que la vista; el scroll del Mundo 2 seguía fijo en x). Reaparecer: dentro de la banda, en la parada de su sección; por encima, hecha; por debajo, pendiente. `ScrollCamera` solo gana la banda opcional (sin `section`, idéntica); `Isak` comparte con el Mundo 2 el techo y el borde (`_apply_scroll_limits`). Esquema: `scroll.section` solo con `"sections"` (banda ≥ alto de la vista; inicio, paradas y tarjetas seguras dentro; sin la regla de 20 tiles de ancho). Sala `secciones_test` (24 × 50: vestíbulo en torre, banda 14-37 con parada «mitad», piso alto y azotea; valida con el modelo actual, que aún no simula el scroll de la banda: paso 6). **Decisiones del agente:** la banda no se repite tras salir por arriba (si vuelve a bajar, torre); el fundido y su duración. Prueba `tests/test_camera_sections.gd`; sin cambios en `test_scroll_camera.gd`, `test_tower_camera.gd`, `test_tower_test_level.gd`, los esquemas, el bot del 1-2 (`--case known`, 115,1 s) ni el del 2-1 (134,7 s, 0 contactos).
- **Paso 6 (2026-11-03):** **validador del Mundo 6** (`tools/world6_model.py`, enganchado en `tools/validate_level.py` y `tools/level_plan.py` como los Mundos 3-5; sin nada del Mundo 6 no se usa). `lower()`: las **fotos de la galería** encendidas pasan a terreno (`#`; encendida = su `boss_w<n>_l1` en los recuerdos: por defecto los cinco de Caché, `--without-memory boss_w3_l1,…` las apaga) y las **copias optimizadas** llevan sus campos de velocidad ×1,25 y de espera ÷1,25 (nombre del JSON del enemigo: `speed_px_s` → `patrol_speed_px_s`); la **Copia de Feed** amplía la vista `pre_trigger_tiles` (`view_rect(card, grow)` del plan). Puertas nuevas: **`airplane`** (pulso de cara al `hit_rect` del interruptor; abre la zona), **`session`** (solo la cierra Isak quieto `session_close_s` con el centro del cuerpo dentro de la zona de un interruptor ya encendido que también contiene el centro del nodo, sin tocarlo; ningún gesto) y **`server`** (`health` pulsos o golpes al suelo; la grande, antes, una Embestida: exige la Combinación). Comprobaciones: interruptor a 3-4 tiles del nodo (centro del pedestal a centro del nodo) y nodo dentro del radio; una celda segura por zona (con suelo, sin pinchos, fuera de los nodos y de la onda de los de servidor; **estar de pie encima de un nodo de sesión cuenta**: no lo renueva); copias con aviso (`min_warn_frames` ≥ 6 y `warn_states`, salvo la Copia de Tienda, cuyo campo se ve siempre); cada pieza de otro mundo (copias por su `world`; objetos de `data/world<n>_objects.json`, n = 2-5) dentro de una zona remix de su mundo (solo en niveles del Mundo 6; los tipos del Mundo 1 son el kit base y no cuentan); foto del camino apagada → error con su nombre; en el plan, tiempo de zona restante al cerrar cada sesión ≥ el margen de tiempo (`time_margin_s`); presupuesto de camino (40-55 %) si el Mundo 5 no lo hace ya. **Cámara por secciones** en `tools/scroll_model.py` (banda `scroll.section`: fuera o en la parada de entrada, sin borde ni techo; al salir por arriba el techo solo cuenta mientras los pies siguen dentro, `move_ceiling`); `check_scroll` corre también con `"sections"`. Camino exportado: pasos `airplane`, `close_session` y `disconnect_node`. `copias_test` gana sus cinco zonas remix (una por copia; el validador las exige). **Desvíos / límites:** la onda de datos de los nodos de servidor no es aún una amenaza con tiempo en el plan (la verá el bot, paso 9); el enfriamiento de 8 s no se modela (un interruptor se usa una vez por camino; si un segundo nodo lo reutiliza tarde, el plan da «la zona se cierra antes»); «secretos que no dependen del color» se cumple solo (el validador nunca mira colores). Negativos de §10.1 en `tests/test_world6_validator.py` (nodo de sesión sin interruptor: el pulso no lo abre; fuera del radio; interruptor a menos de 3 tiles; zona sin celda segura; copia sin aviso; pieza fuera de su zona; foto del camino apagada; zona que se cierra antes). Salidas de los niveles de los Mundos 1-5 y de sus arenas (`--json`, 59 niveles y salas) idénticas byte a byte.
- **Paso 7, primera parte (2026-11-03): ayudas Q y fichas del álbum.** Nueve tipos de `world: 6` en `data/help.json` con texto de Eco **propuesto** (tono de La Nube: silencioso, sin humor): `airplane_switch` «Modo Avión», `server_node` «Nodo de servidor» (también el grande), `session_node` «Nodo de sesión», `gallery_photo` «Foto de la galería» y las cinco copias (`optimized_alert_bubble` «Copia de Notificación», `optimized_autoplay_video` «Copia de Feed», `optimized_influencer_bot` «Copia de Vitrina», `optimized_ghost` «Copia de Chat», `optimized_offer_sign` «Copia de Tienda»); `help_id` en los tipos de `data/world6_objects.json` y en `optimized.types.<tipo>.help_id`, que `tools/build_level.py` pone a cada enemigo con `optimized: true` (sin él, la ayuda de siempre: los Mundos 1-5 no cambian). Arte por script para las fichas (`tools/gen_world6_objects.py`, paleta B; `--check` en la suite con el **contraste medido**: plata 5,4:1, plata clara 9,5:1 y texto claro 12,1:1 sobre el fondo jugable más claro): pedestal del Modo Avión con el icono del hub, torre del nodo de servidor, nodo de sesión con su reloj de arena, foto con la ilustración Caché del Mundo 1 y las copias en la rampa plateada con el filo de 2 px del Debug de su mundo (`assets/sprites/props/world6/`, `assets/sprites/enemies/world6/`); fichas con `tools/gen_album_cards.py` (238 PNG). «Lo destruido no ayuda»: nodo desconectado y sesión cerrada sin Q; interruptor (reutilizable) y foto, siempre; copias derrotadas, sin Q. **Decisiones del agente:** la zona remix no lleva Q (es una región invisible y solo estética: la explica el color del Debug) y la terminal del Protocolo usa la ayuda de `exit_terminal`. **Desvío:** el resto del paso 7 —tileset y fondo del Mundo 6 por script (los niveles siguen con los del Mundo 1) y las **3 variantes de paleta con maqueta** (la B ya la eligió el usuario; la comparativa sería solo de referencia)— queda para la segunda parte del paso 7, antes del 6-1. Pruebas: `tests/test_help.gd`, `tests/test_help_inert.gd`, `tests/test_notas_album.gd` (9 tipos en la carpeta del Mundo 6), `tools/validate_album_cards.py`; la suite gana `tests/test_world6_*.py` y `gen_world6_objects.py --check`.
- **Paso 7, segunda parte (2026-11-03): tileset y fondo de La Nube por script.** `tools/gen_world6_tiles.py` (mismas piezas y máscaras que el Mundo 1, como el del Mundo 5: bloque de servidor `gris_jugable` con juntas `nube_noche`, laterales `gris_torre`, filo de plata clara de 1-2 px arriba, bandeja de una vía con LED `azul_cable`, pinchos con el rojo reservado; `data/tileset_mundo6.json`, `assets/tilesets/mundo6.tres`) y `tools/gen_world6_background.py` (`World6Background`, `scenes/levels/world6_background.tscn`, `data/world6_background.json`): cielo `cielo_fondo` con torres lejanas, racks en paralaje con un filo de plata de 1 px, cables con pulsos y, solo en modo torre (6-1), la capa **Racks** que se mueve con el nivel y se repite en vertical sin costura (velo `tower_dim` 0,3; los racks del paralaje, 0,6 en la torre). El fondo nunca usa `gris_jugable` (lo que se pisa), rojos, ámbar ni el Lavanda. Validador `tools/validate_world6_tiles.py` (en la suite): al día, paleta, costuras y **contraste**: Isak 5,99:1 y Eco 6,06:1 sobre el peor color dominante de las baldosas; 7,14:1 / 7,24:1 sobre el fondo (también con la capa de torre). **Medido en capturas** de las cuatro salas del Mundo 6 (`tools/render_world6_rooms.gd` + `tools/measure_world6_contrast.py`, con ventana; copia en `docs/capturas/mundo6-paso7-2026-11-03/`): 16 cajas, peor color dominante 7,14:1 (Isak) y 7,24:1 (Eco), ninguna falla. Las salas `nodos_test`, `copias_test`, `galeria_test` y `secciones_test` se regeneran con el tileset y el fondo nuevos. **Desvío (decisión del usuario):** las **3 variantes de paleta con maqueta** que pedía el paso 7 son **innecesarias**: la variante B ya está elegida (§9.1); no se hacen `tools/palette_mundo6_variants.py` ni la comparativa, y el archivo de la paleta sigue siendo `mundo6_provisional.gpl` (renombrarlo a `mundo6.gpl` tocaría todas las piezas por script sin cambiar nada). Pruebas: `validate_world6_tiles.py`, `gen_world6_tiles.py --check`, `gen_world6_background.py --check`, `build_level.py --check` (todas las escenas al día), `tests/test_camera_sections.gd` y `tests/test_remix_zones.gd`.
- **Paso 8 (2026-11-03): el 6-1 «Almacenamiento» real.** `data/levels/6-1.json` (torre de 24 × 150, `camera.vertical: "sections"`, escena `scenes/levels/6-1.tscn`): **Ingesta + Tramo 1** (filas 110-149) en **bandas** como el 4-1 (pasarelas de una vía cada 3 filas, columnas 4-19, con el escalón de salida 2 filas por encima en el extremo contrario: no hay atajo vertical), una banda alta con la **torre del secreto A**, tres pinchos, el pop-up translúcido «Copia guardada. ¿Guardar otra copia?», dos **Copias de Notificación** (`open`: se saltan) y `cargador_1`, todo dentro de la zona remix del Mundo 1; **Tramo 2** = la banda del **scroll forzado** (filas 70-109, 0,4 tiles/s, parada «mitad» en la fila 89) con zigzag de una vía, una tarjeta frágil y dos **Copias de Feed** (rayo que empieza 3 tiles antes), en la zona remix del Mundo 2; **Descanso** con `sync_1`; **Tramo 3** en cinco salas de 5 filas (repisas de salida 2 y 4 filas por encima): primer nodo de servidor, el Modo Avión en tres pasos (**enseñar**: nodo de sesión a 3 tiles del interruptor, sin amenazas; **practicar**: nodo en alto sobre un bloque y el interruptor abajo; **combinar**: nodo con una copia delante) y `cargador_2` con otro nodo; **Tramo 4 «Archivo»**: sala mezcla (Copia de Notificación, nodo de servidor y un nodo de sesión más), sala del **secreto C** y la sala del **nodo grande** (Embestida a la tapa desde la torre baja y pulsos), tres bandas y el **Cierre** con la terminal «Almacenamiento: 100 %». **Validador sin avisos:** camino de **248,1 s = 41 % de 600** (en el borde bajo del 40-55 %: el bot del paso 9 podría quedar por debajo; si pasa, el ajuste es alargar el Archivo), 4 interruptores y 4 sesiones en el camino, 5 nodos de servidor desconectados, 12 esperas del techo de carga del scroll, energía mínima 32. **Secretos:** A «Foto en la torre» (pared con glitch `visible_only_with_debug` con `cover` sobre la sala, en la zona del Mundo 1, 2 puntos y **`msg_6_1`** de Mamá, texto propuesto de §4.5 con el formato de los mensajes: «Isak, …» y firma «Mamá (con la caja de fotos)»; ruta sin dash), B «Caché antiguo» (repisa con techo en la parada del scroll, salto + dash aéreo: power bank) y C «Vida extra» (`vida_extra_6_1` en un nicho tras un nodo de sesión, con su interruptor; `gates` del secreto). **9 puntos** (7 de ruta: 1 / 2 / 2 / 1 / 1 por tramo, y 2 del A), 2 cargadores, 1 power bank, 1 sync. **Hub:** filas M6 en `data/hub.json` (6-1 jugable; 6-2, 6-3 y «Nodo Maestro», «Próximamente»), miniatura `world_icon_m6` (nube) e iconos `menu_level_6_*` (`tools/gen_hub_objects.py`), y la línea de Calc tras el 6-1 (propuesta: «Allí arriba todo se guarda solo. Aquí abajo, solo lo que tú guardes.»). **Desvíos / decisiones del agente:** (1) la Copia de Notificación **no pierde el rastro** en la zona (paso 3: la Burbuja no busca), así que el paso «combinar» usa una **Copia de Chat** (Fantasma, que sí lo pierde) con una zona remix del Mundo 4 en esa sala; (2) sin cartel «Bienvenido a La Nube…»: no hay tipo de cartel en los catálogos de los Mundos 1 y 6 (`feed_sign` es del Mundo 2 y exigiría su zona remix); queda la línea de Eco de la llegada; (3) la terminal usa el aspecto de siempre (no existe `skin: "server"`; su arte, con el del mundo); (4) sin la «foto pequeña de guía» del Descanso; (5) el interruptor del secreto C está junto a la entrada de la sala, no «detrás de una torre»; (6) `validation.time_margin_s` 0,2 (la tarjeta frágil de 0,6 s, como en el Mundo 2); (7) una sesión más en el Archivo (5 nodos de sesión y 5 interruptores). `tools/render_level_map.py` aún no dibuja las piezas del Mundo 6 (paso 27). **Capturas** con ventana (`tools/render_level_6_1.gd`: Isak colocado en 14 sitios, sin recorrer; copia en `assets/levels_preview/6-1/`), **revisadas**: plataformas, nodos (reloj de arena), interruptores (avión) y copias (filo del color de su mundo) se leen sobre el fondo; la primera versión dejaba ver por dentro la torre del secreto A y se tapó con `cover`. Pruebas: `tests/test_level_6_1.py` (9) y `tests/test_level_6_1.gd` (8), la subida del 6-1 en `tests/test_level_climbs.gd` (`tests/fixtures/climbs_6-1.json`), `tests/test_memories.py`, `validate_memories.py`, `validate_hub_objects.py` y las GUT del hub `test_hub_world5_complete.gd` (ajustada: M6 ya tiene subniveles), `test_hub_worlds_4_6.gd`, `test_hub_folders.gd`, `test_hub_pages.gd`, `test_hub_boss_entry.gd`, `test_hub_update_install.gd` y `test_notas_album.gd`.
- **Paso 9 (2026-11-03): bot de La Nube.** `tools/cloud_bot.gd` (extiende `tools/mall_bot.gd`; lanzador `tools/play_cloud_bot.gd`, `--level 6-1|<sala>_test`, `--path`, `--verbose`): sigue el camino exportado con el Isak real y el progreso de quien acaba de vencer a El Vendedor (todo el kit con la Combinación, cinco recuerdos de Caché, 0 puntos). Pasos nuevos: `airplane` (pulso de cara; si el interruptor se está **enfriando** —8 s, no modelado por el validador— espera a que esté listo y lo anota), `close_session` (quieto hasta que se cierra; si la zona se cierra antes, vuelve al interruptor, espera el enfriamiento y lo repite) y `disconnect_node` (Embestida a la tapa del grande —salto en el sitio, Deslizar hacia el nodo y abajo— y pulsos, cada uno solo con tiempo antes de la **onda de datos**); `wait_scroll` y `wait_phase` del bot del feed con el scroll de la banda (`SectionCamera.scroll`; al salir de la banda por arriba el techo no cuenta, como `move_ceiling`). La **onda de los nodos** la modela el bot: de pie en su alcance (más 48 px a cada lado) cuando avisa, salta en el sitio. **Resultado en el 6-1:** **255,6 s de juego = 43 % de 600** (camino 248,1 s): 0 golpes (ni de la onda), 0 muertes, 0 contactos con el borde, 4 sesiones cerradas, 5 nodos desconectados (1 Embestida), 3 saltos sobre la onda, energía mínima 20 (camino 32); no hace falta alargar el Archivo. **Hallazgos (límites del validador que el bot cubre; a revisar al jugar):** (1) el **rayo de la Copia de Feed** cae en la columna de Isak al empezar su clip y la fase del camino lo deja quieto bajo él: el bot sale de la espera 0,45 s antes del clip siguiente (`RAY_LEAD_S`) y, si el rayo ya lo apunta quieto (también en las esperas del scroll), se aparta de la columna (2 veces en el 6-1); (2) la **frágil** de la banda se cae antes de que el bot, andando desde el aterrizaje, llegue al despegue del camino: sobre una tarjeta con cuenta el bot salta antes y corriendo (Isak corre por defecto); (3) en `nodos_test` el camino pulsa el nodo desde 3 tiles, fuera del radio real del pulso (96 px desde el celular): el bot se acerca por el lado del camino. **Decisión del agente:** `--late-zone` (prueba) deja cerrarse la primera zona y vuelve a encender el interruptor para medir el enfriamiento (espera 8,0 s). Prueba `tests/test_cloud_bot.gd` (6-1, `nodos_test` y `nodos_test --late-zone`, unos 90 s de pared).
- **Paso 9b (2026-11-03): límites del validador que encontró el bot, corregidos** (paso 10, la prueba del usuario del 6-1, sigue pendiente en paralelo). (1) **Rayo de la Copia de Feed y la espera de fase:** el plan suponía la cámara centrada en Isak; en el Mundo 6 la cámara no pasa de los bordes del nivel en x (torre de 24 tiles, vista de 20), así que la tarjeta se ve entera desde más lejos y el rayo caía en la celda de espera, que el plan creía fuera de su franja. `view_rect` (`tools/level_plan.py`) acota ahora el centro de la cámara a `[vista / 2, ancho − vista / 2]` solo con el Mundo 6: la franja del rayo cubre todo el ancho donde se ve y la espera de `copia_feed_1` baja de la fila 100 a la 104 (fuera del alcance de 5 filas). (2) **Frágil del 6-1:** `check_banners` rehacía el cruce de la frágil dentro del tramo con tiempo de la Copia de Feed sin mirar su cuenta (andar 3 tiles sobre 0,6 s); la búsqueda por amenazas lleva ahora, en el Mundo 6, la cuenta de cada tarjeta con cuenta que pisa (en su estado, como la columna del rayo) y de pie sobre ella exige el margen de tiempo del nivel: el camino aterriza con un dash en el extremo de la frágil y despega enseguida. (3) **Pulso a un nodo de servidor:** el plan pulsa con el nodo a `pulse_radius − 12 px` del celular (`SERVER_PULSE_MARGIN_PX` de `tools/world6_model.py`, el mismo margen que el bot); en `nodos_test` pulsa desde 2 tiles, no 3. (4) **Techo de carga al salir de la banda por arriba:** sin cambios (no es un fallo: el borde no daña fuera de la banda y el bot no lo necesitó; queda como está en `move_ceiling`). **Límite que queda:** las esperas del techo del scroll (`wait_scroll`, que pone `check_scroll` después de la búsqueda por amenazas) pueden caer en la franja de un rayo; el bot se aparta (1 vez en el 6-1). Resultado: el 6-1 valida **sin avisos** con el mismo camino de **248,1 s** (41 %); las salidas `--json` de los 59 niveles y salas de los Mundos 1-5, idénticas (todo lo nuevo solo actúa con el Mundo 6). **Bot:** con los nuevos tiempos la onda de `nodo_3` alcanzaba a Isak corriendo hacia el nodo mientras remataba una Copia de Notificación aturdida: la defensa salta la onda con 96 px de margen (antes 48) y no remata ni pulsa con una onda a punto de salir; **255,6 s** (43 %), 0 golpes, 0 muertes.
- **Paso 11 (2026-11-03): el 6-2 «Red» real.** `data/levels/6-2.json` (300 × 14, cámara simple; escena `scenes/levels/6-2.tscn`) en **bandas selladas**: A (filas 9-12, de pie en la 12), B (5-7, de pie en la 7) y C (1-3, de pie en la 3), separadas por las capas de servidores de las filas 8 y 4; se sube por pozos con dos escalones de una vía bajo un hueco de la capa y se baja dejándose caer por otro hueco. **Tramo 1 «Cables»** (sube A → B → C; zona remix del Mundo 3): dos puentes de cable sobre un foso de pinchos en un suelo elevado (láser al espejo, lector del techo y pulso al receptor enlazado, como el 3-3), nodos de servidor, un marco pequeño en la B y dos Modo Avión con su nodo de sesión. **Tramo 2 «Filtros»** (baja C → B → A; zona remix del Mundo 3): sesiones en la C y en la B, `sync_1` y `cargador_1` al bajar a la A, la publicación y las plataformas de likes 15 y 25 sobre el foso, el **filtro que esconde un nodo de servidor** (hay que desconectarlo para pasar), la **Copia de Vitrina** y otro nodo. **Tramo 3 «Visto»** (recto en la A; zona remix del Mundo 4): la **ola de «Visto»** a la espalda (1,25 tiles/s, parada en la columna 178 hasta que Isak cruza la 184), una **Copia de Chat** antes, el interruptor **delante del nodo** (columna 186, nodo en la 189: unos 6,4 s de ola para 3 s de cierre; en el camino quedan ≥ 1,5 s de zona), un nicho de una vía, un nodo de servidor y otra Copia de Chat. **Tramo 4 «Sombra»** (sube A → B → C): la **sombra del Reflejo falso** con tres placas «Posa aquí» y sus puertas de marco en la A, `cargador_2`, un nodo, una sesión en la B y puentes de láser sobre un foso de la B y de la C (zonas remix del Mundo 3 por banda). **Cierre:** terminal «Desconectar de la red». **Secretos:** A «Conversación guardada» (final de la B del Tramo 4, fuera de las zonas remix: pared con glitch `visible_only_with_debug` con `cover`, detrás un **nodo de servidor** que hay que desconectar —`gates`—, 2 puntos y **`msg_6_2` de Tomi**, texto propuesto de §4.5 con el formato de siempre: «Isak, …» y «Tomi (hace una semana)»); B «Ruta alternativa» (power bank tras un marco pequeño al principio de la B del Tramo 1); C «Paquete perdido» (1 punto tras un marco pequeño al final de la B del Tramo 2, detrás de un filtro). **9 puntos** (6 + 2 del A + 1 del C), 2 cargadores, 1 power bank, 1 sync, sin vida extra; 8 interruptores con su nodo de sesión y 7 nodos de servidor. **Validador sin avisos:** camino de **268,9 s = 41 % de 660** (borde bajo, como el 6-1); **bot: 275,2 s = 42 %**, 0 golpes, 0 muertes, 8 sesiones y 6 nodos. Hub: 6-2 jugable en la carpeta M6 (6-3 y jefe, «Próximamente»). **Desvíos / decisiones del agente:** (1) cámara simple con `sections` por columnas (la de torre + scroll es del 6-1; las bandas caben en la vista); (2) la sombra repite a Isak con **1 s** de retraso (el del Mundo 3, que modelan validador y bot), no 0,6 s, y solo en la banda A del Tramo 4; sin «no parpadea y sonríe» (arte, paso 27); (3) secreto B con **Comprimir** (marco pequeño), no con Filo (la ranura de precios es del Mundo 5 y pediría su zona remix dentro de una del Mundo 3); (4) secreto C sin la Linterna (la zona apagada es del Mundo 4); (5) sin cartel «Red estable…» (no hay tipo de cartel en los catálogos de los Mundos 1 y 6, como en el 6-1); (6) `sync_1` al bajar a la A del Tramo 2, antes de las plataformas de likes (regla anti-atasco: una publicación alcanzable sin likes desde el último punto de sincronización), no al final; (7) para llegar al 40 % hay más piezas del Mundo 6 que en §4.2 (8 sesiones, 7 nodos) y la publicación da los 25 likes (sin corazones: 4 esperas de 8 s); (8) nodos de servidor en la banda A (en las de 3 filas no se salta su onda), salvo el del secreto A (se espera el hueco entre ondas); (9) un espejo «\» con el láser hacia la izquierda no lo encontró el validador: en la B del Tramo 4 el lector va enfrente, sin espejo (a revisar en `tools/world3_model.py`); (10) el filtro tiñe el nodo pero se sigue viendo (capa translúcida): esconderlo del todo es arte del filtro (paso 27); (11) sin fixture de subidas (`tools/level_climbs.py` no abre puertas y el nodo de sesión de la columna 30 cierra la A antes de la primera subida; las recorre el bot con el Isak real). **Capturas** con ventana (`tools/render_level_6_2.gd`: Isak colocado en 15 sitios; copia en `assets/levels_preview/6-2/`), **revisadas**: bandas, capas, espejos, filtros, likes, interruptores, nodos, copias, la sombra con sus placas y la salita del secreto A tapada se leen sobre el fondo. Pruebas: `tests/test_level_6_2.py` (10) y `tests/test_level_6_2.gd` (6), el 6-2 en `tests/test_cloud_bot.gd`, `tests/test_memories.py` (Tomi en el Mundo 6) y las del 6-1 ajustadas (6-2 jugable).
- **Paso 12 (2026-11-03): el 6-3 «Núcleo» real.** `data/levels/6-3.json` (320 × 14, cámara simple; escena `scenes/levels/6-3.tscn`) con las **bandas selladas del 6-2** (A filas 9-12, B 5-7, C 1-3; capas de servidores en las filas 8 y 4; pozos de subida y huecos de bajada). **Inicio «Galería»** (banda A): vórtice, línea de Eco de llegada (propuesta: «El núcleo, {apodo}. Aquí guardo todo lo que fuiste. Ordenado.») y las **cinco fotos de la galería** como suelo de un foso, 1 punto. **Tramo 1 «Ofertas finales»** (sube A → B → C; zona remix del Mundo 5): cuenta regresiva sobre un foso, **foso de la galería** (patrón 33: cinco fotos de 3 tiles con huecos de 2, cada una en el color de su mundo), **Copias de Tienda** (`offer_sign` con `optimized`, `pull_scale` 1,5 y `no_blink`) en las tres bandas, un nodo de servidor, cinco Modo Avión con su nodo de sesión y `cargador_1`; 2 puntos. **Tramo 2 «Dominio»** (baja C → B → A; zona remix del Mundo 5): dos Copias de Tienda y una sesión en la C; en la B, la bajada de la C cae **entre la segunda y la tercera estantería de saldos** (tres sectores de 3 tiles de alto, separados 4 tiles: solo el Sismo, con las tres en la vista) y, después, la **sesión entre dos Ofertas** de siempre (no son copias: tiran dentro de la zona; Isak se queda entre las dos, donde los tirones se anulan); en la A, `sync_1`, la **ranura de precios entre dos nodos** (Filo) y el **nodo grande** (Embestida a la tapa y pulsos; ocupa también la fila del suelo, así que desconectado deja un foso de 2 tiles), una cuenta regresiva y otro nodo; 2 puntos. **Tramo 3 «Todos»** (sube A → B → C) en **cinco zonas remix seguidas de 24 columnas (1 → 5)**: dos Copias de Notificación, la **Copia de Feed** (en la C), la **Copia de Vitrina**, dos **Copias de Chat** con el patrón 32 y una Copia de Tienda; nodos de servidor, siete sesiones más, un marco pequeño, cuenta regresiva, `cargador_2`; 2 puntos. **Cierre «Protocolo»**: sala alta a la que se cae desde la C, línea **importante** de Eco «No puedes irte. Eres demasiado optimizable.» y la **terminal del Protocolo** (`skin: "protocol"`). **Secretos:** A «Antes del celular» (final de la B del Tramo 3, zona del Mundo 5: pared con glitch `visible_only_with_debug` con `cover`, **4 puntos** y **`msg_6_3` de Mamá**, texto propuesto de §4.5 con el formato de siempre: «Isak, …» y «Mamá (con la foto en la mano)»); B «Copia sin optimizar» (oeste de la B del Tramo 2: ranura de precios sobre un foso, solo con Filo, hasta la repisa del interruptor; cerrado el nodo, el power bank; `gates` con la ranura); sin C. **11 puntos** (7 + 4), 2 cargadores, 1 power bank, 1 sync, sin vida extra; 14 interruptores con su sesión en el camino (15 con el del secreto B) y 8 nodos de servidor. **Validador sin avisos:** camino de **306,3 s = 42,5 % de 720**; **bot: 304,4 s = 42 %**, 0 golpes, 0 muertes, 14 sesiones, 8 nodos, 1 Embestida, 1 Filo, 1 Sismo (38 golpes de tentación, que no cuentan como golpes; Sync mínimo 64). **Hub:** 6-3 jugable en la carpeta M6; el 6-3 desbloquea la fila del jefe (`unlocks` `6-boss`, que sigue «Próximamente» hasta el paso 14). **Desvíos / decisiones del agente:** (1) el Tramo 3 en **tres pasadas** (no 2) para acabar al este y llegar al 40 %; para el presupuesto hay más piezas del Mundo 6 que en §4.3 (14 sesiones, 8 nodos); (2) la línea de Eco va en una zona **antes** de la terminal (la terminal no tiene gancho para una línea tras el Protocolo; con `eco_line` es la línea del nivel que pedía el paso 4); (3) la foto del secreto A es la salita con el mensaje (sin pieza de foto propia; su arte, paso 27); (4) el `sync_1` va al bajar a la A del Tramo 2, no en la B; (5) **límite del validador encontrado:** la búsqueda por amenazas con tiempo (`check_banners` de `tools/level_plan.py`) rehace el tramo expuesto a una Copia de Feed con el estado del final y **se come los pasos de las puertas** que haya dentro (nodos y sesiones): el bot andaba contra nodos conectados; se evita en los datos (la Copia de Feed en la C, sin puertas en su tramo; `tests/test_level_6_3.py` comprueba que cada nodo y sesión del camino tiene su paso); (6) **límite del validador encontrado:** el modelo de la tentación no lee `pull_scale` (cuenta peso 1): andando contra una Copia de Tienda real Isak casi no avanza (220 × 0,45 − 90 = 9 px/s), así que el **bot corre** en los pasos `resist_pull` (360 × 0,45 − 90 = 72 px/s, lo mismo que el camino supone andando; `tools/cloud_bot.gd`); no se toca `tools/world5_model.py` para no cambiar salidas; (7) una estantería o el nodo grande que se puede pisar por encima daba soft-locks falsos (el validador no hace caer a Isak cuando la pieza desaparece bajo sus pies): las estanterías llenan la banda y el nodo grande baja hasta la fila del suelo; (8) `tools/mall_bot.gd` cuenta la Embestida que va dentro del `disconnect_node` del nodo grande (antes el 6-1 no comprobaba sus combos). **Capturas** con ventana (`tools/render_level_6_3.gd`: Isak colocado en 19 sitios; copia en `assets/levels_preview/6-3/`), **revisadas**: fotos encendidas como suelo con el marco de su mundo, Copias de Tienda, estanterías «SALDO», ranuras, el nodo grande con su tapa, interruptores, nodos, copias en sus zonas, la salita del secreto A tapada y la sala del Protocolo se leen sobre el fondo. Pruebas: `tests/test_level_6_3.py` (13) y `tests/test_level_6_3.gd` (9), el 6-3 en `tests/test_cloud_bot.gd`, las del 6-1 y el 6-2 ajustadas (6-3 jugable) y `tests/test_hub_world5_complete.gd` (seguía esperando el 6-2 «Próximamente»).
- **Paso 12b (2026-11-04): el tramo con tiempo ya no se come las puertas.** `check_banners` (`tools/level_plan.py`), solo con el Mundo 6, corta el tramo expuesto a una amenaza con tiempo en cada paso de puerta (`airplane`, `close_session`, `disconnect_node`): busca por amenazas hasta la celda de la puerta (de pie allí lo que dura el paso: `dwell`), conserva el paso tal cual y sigue desde esa celda con el estado ya abierto. El cierre de la sesión no cuenta en el `dwell` (Isak está en la zona sin señal: las copias pierden el rastro; la celda segura de la zona la comprueba `tools/world6_model.py`). Prueba `FeedCopyGatesTest` en `tests/test_world6_validator.py` (`nodos_test` con una Copia de Feed que ve todo el pasillo: antes el camino perdía los dos nodos y la sesión; ahora los conserva, cada uno en su celda). Salidas `--json` de los 66 niveles y salas (Mundos 1-6), **idénticas byte a byte**. **No hecho:** leer `pull_scale` de las Copias de Tienda en el modelo de la tentación (`tools/world5_model.py`, `weight`): cambiaría la salida del 6-3 (`pull_scale` 1,5), así que sigue como estaba (el bot corre en `resist_pull`). **Límite que queda:** los pasos `pickup` / `charge` dentro de un tramo rehecho siguen yendo al final del tramo (como antes).
- **Pasos 13-17 (2026-11-04): el jefe del mundo, Nodo Maestro, jugable.** **Datos y lógica (13):** `data/bosses/master_node.json` y `MasterNode` (`scripts/bosses/master_node.gd`, un `BossBase`; arte provisional por código con la paleta B en `MasterNodeFx`; escena `scenes/bosses/master_node.tscn`; tipo `master_node` en `data/world6_objects.json` y en el esquema). Tres fases con 3 golpes cada una en Caché (Debug → pulso que marca → láser; un golpe por ventana, `mark_hits` 1): **Réplicas** (dos `ServerNode` en las repisas altas que el jefe pone y quita; se reconectan a los 10 s si la otra sigue, con «Reconectando 3, 2, 1»; con las dos caídas, «SIN RÉPLICA» y ventana de 6 s; la onda de datos del rack a ras de suelo, alternando lados, con línea blanca de 9 cuadros; dos Copias de Notificación de la arena solo en la fase 1), **Espejo** (el real y la copia en dos huecos; cada `swap_s` se intercambian con destello y «Sincronizando en 3, 2, 1»; tras cada intercambio, ventana de 5 s solo en el real; la copia repite todo 1 s tarde y no suena; al cerrarse, un abanico de 3 proyectiles de cada uno, la copia 1 s después; un pulso a la copia saca chispa gris) y **Desfragmentar** (el rack sube; compás de 1,6 s con una columna de datos por tiempo, sombra de 9 cuadros; los tres sectores se encienden 4 s cada 10 s; un Sismo con los tres encendidos los tumba, el rack baja y ventana de 6 s; un golpe al suelo suelto apaga ese sector 0,5 s). **Las cuatro reglas de §5.2** van en `legibility.<fase>` y se cumplen en el código: LED del rack en rojo fijo + anillo que late alrededor del núcleo + `sfx_boss6_window_open`; cuenta grande dentro del rack con su arco y `sfx_boss6_window_tick` por segundo, `sfx_boss6_window_close` al cerrarse; pista de Eco (interlocutor Eco, sin pausa, arriba) al empezar la fase, repetida al cerrarse una ventana sin golpe o tras 20 s sin abrir una, hasta el primer golpe; la llave brilla (cables y contorno de las réplicas, LED del real, sectores con su columna de luz). Los mensajes del rack («Nodo maestro activo…», «Duplicando.», «Optimizando almacenamiento.», «Restauración fallida.») son **avisos del sistema** (`MemoryNotice`, sin voz, debajo del cuadro de Eco): el rack no habla y Eco no habla a través de él. `ServerNode` gana `wave_enabled` (por defecto `true`) y `reconnect()` (solo las réplicas los usan). Prueba `tests/test_master_node_boss.gd` (12). **Arena (14):** `data/levels/6-boss.json` «Centro de datos» (20 × 11, cabe entera, cámara fija; escena `scenes/levels/6-boss.tscn`), fila «Nodo Maestro» **jugable** en la carpeta M6 del hub. **Validador (15):** `validate_master_node_arena` de `tools/validate_boss.py` (básicas, avisos 6-12, las cuatro reglas declaradas y sus sonidos enganchados en `data/audio.json`, núcleo a tiro de cada rack, ventanas con k = 1,4 desde `window_from`, réplicas antes de la reconexión, espejo que se distingue y deja sitio antes del siguiente intercambio, Sismo con los tres sectores y columnas que caben en el compás, marca y energía torpe por acceso: picos 45 / 55 / 60, margen ≥ 40); `MasterNodeArenaTest` en `tests/test_boss_validator.py` (13, con 9 negativos). **Recompensa (16):** `BossDefeat` admite `defeat.reward: "custom"` (el jefe hace la suya con `play_reward(done)`; los demás jefes, igual): sin capa de recuerdo (las `boss_w6_*` son de Isak Optimizado), cae el sobre sellado `msg_6_boss` (un `memory_pickup` que pone el jefe; **kind nuevo `sealed`** en `data/memories.json` y en `tools/validate_memories.py`: remitente y asunto «???», título «Mensaje sin abrir», sin texto, `notice_lines` «Mensaje obtenido: ???.» / «Guarda en Notas para conservarlo.»); se obtiene **sin guardar**; Eco vuela al sobre, lo absorbe (un halo blanco 1 s alrededor de la esfera, que no cambia) y dice sus dos líneas (importantes); después, el vórtice de siempre y la llegada al hub por la **página 3**. En Notas sale como «Mensaje sin abrir» con los mensajes, solo una vez obtenido. Prueba `tests/test_master_node_reward.gd` (5). **Bot (17):** `tools/master_node_bot.gd` (`play_boss_bot.gd -- --boss master_node`, perfiles `ideal` / `clumsy` / `idle`, `--lap 1|2|3`) y `tests/test_master_node_bot.gd` (5): **ideal Caché 84,4 s**, Kernel y Raíz 112,7 s, 0 golpes, 0 muertes; **torpe** 122,9 / 149,1 / 147,1 s, 0 muertes, sin cortes del Debug, y la pista de Eco repetida en cada fase; **quieto**, game over. Capturas revisadas (`tools/render_level_6_boss.gd`, con ventana) en `assets/levels_preview/6-boss/` (17: llegada, cada fase con su llave, su señal, su cuenta y sus ataques, golpe final, desarme, sobre, Eco absorbiéndolo y el hub en la página 3). **Decisiones y desvíos del agente:** (1) el rack **no es sólido** (se pasa por delante, como el fondo): así el núcleo se alcanza desde el suelo en las tres fases y no corta el paso entre las repisas; en la fase 2 los dos racks son imágenes en dos huecos (columnas 4-6 y 13-15); (2) el núcleo va a la altura del celular de Isak de pie (fila 9), no en la 7 (desde el suelo el pulso no llega a la 7); (3) los sectores, en **azul pálido** (la paleta B no tiene magenta); (4) **sin la Copia de Tienda** de la fase 3 (tirón con daño de la tentación encima del compás y del Sismo: dos llaves a la vez; a decidir en la prueba del usuario); (5) las réplicas sin su onda propia (la onda de datos es del rack); (6) el vórtice de salida es el de siempre (Isak sale solo tras la línea de Eco, no lo toca); (7) **duración**: el ideal en Caché queda en 84 s, por debajo de la franja de 110-170 s de §10.3 (el bot no duda; ya se alargaron el intercambio de la fase 2 a 10 s y la primera iluminación de los sectores a 6 s, que también dan tiempo a leer cada fase); el bot solo avisa por debajo y falla por encima; las palancas de §5.7, en la prueba del usuario (paso 18); (8) sin ayudas Q propias del jefe ni `BossBar` «copia» (la barra de segmentos de siempre): van al paso 25 con los textos y el audio; los 6 `sfx_boss6_*` están en `data/audio.json` sin archivo (silencio hasta los provisionales); (9) `has_all_memories()` cuenta también `msg_6_boss` (regla sin tocar, §5.11). Pendiente: la secuencia del espejo en el hub (paso 19) y el jefe final.
- **Pasos 19-24 (2026-11-04): la revelación del hub y el jefe final en Caché, jugables.** **Revelación (19):** sección `final_boss` de `data/hub.json` (nivel `6-final`, `after_level` 6-boss y `entry` / `reveal` **por vuelta**: solo Caché) y `HubWorlds.is_final_boss_pending()` (calculado: 6-boss completado, upgrade del hub y la vuelta con entrada; persiste al guardar y cargar; un game over sin la victoria guardada lo quita). `HubFinalReveal` (`scripts/hub/hub_final_reveal.gd`): la secuencia **larga** de §6.2 (Modo Avión del HUD que parpadea con «Modo Avión: …desactivado», seis notificaciones grises en el borde, las cinco ranuras del candado de M6 en orden, el punto del indicador, la línea de Eco, M4 y M5 que parpadean en la página 2, las cinco piezas de la foto una a una, el brillo hasta M3, la carpeta que tiembla, el espejo que sube a las columnas 13-14, filas 5-7, con el reflejo de Isak que no parpadea, Isak Optimizado que sale a 4 tiles con «Siempre quise esto.» y vuelve a entrar caminando hacia atrás, y la línea de Notas) y la **corta** (el espejo late y Eco dice una línea sin pausa); con la Papelera llena espera. `MirrorPortal` (una `HubStation`: pulso de espaldas, `MirrorPanel` con Entrar / Volver y la confirmación «¿Seguro? Aún no has guardado.») y `MirrorFlip` (la pantalla se voltea 0,4 s, `assets/shaders/mirror_flip.gdshader`); interlocutor nuevo `isak_optimized` (icono de `tools/gen_world6_final.py`). Prueba `tests/test_hub_final_reveal.gd` (9) y 14 capturas en `assets/levels_preview/6-final/hub/` (`tools/render_hub_final_reveal.gd`). **Arquitectura (20):** `IsakOptimized` (`scripts/bosses/isak_optimized.gd`, un `BossBase`) con el registro de fases (`duel`, `cables`, `airplane`: `FinalPhase*` en `scripts/bosses/final_phases/`) y de finales (`escape_rollback`; `trick_rollback` y `decision` reservados) desde `laps.<n>` de `data/bosses/isak_optimized.json`; Kernel y Raíz **sin diseñar** dan «Vuelta sin diseñar (Kernel)» y la pelea no empieza (`tests/test_final_boss_laps.gd`, 5). **Arena y fases (21):** `data/levels/6-final.json` «Cuarto de Isak» y las tres fases de §7.4-§7.6 con la copia como motor común (series fijas A/B/C, siete movimientos con aviso de 9 cuadros), «RECALCULANDO» con tres segmentos, pulso que aturde 2 s y láser; cuatro conectores que el Debug encuentra (y se quedan visibles) con su gesto; router, portátil y celular en orden con `airplane_switch` ampliado (`armed`, `set_highlight` con flecha, `set_disconnected`, `force_close` y dibujo de los aparatos) y `blocks_attacks` **solo aquí**; la serie al vacío fuera de la zona. Pistas con la voz interior de Isak (sin pausa, arriba); Eco distrae en la fase 3. `tests/test_isak_optimized.gd` (8). **Escape y rollback (22):** `FinalEndingEscape` (de rodillas, `BossReward.grant(6, 1)` con el panel, la copia al espejo «Todavía no. Te restauro.», el espejo roto, Eco «Restaurando copia de seguridad…», `EventBus.final_boss_escaped`); `GameState.apply_rollback(ROLLBACK_FINAL_BOSS)` desde el estado en memoria (lap + 1, `captured_points` y `collected_pickups` vacíos, secretos, niveles completados, upgrades del hub y recuerdos conservados salvo los de `fragmented_on_lap` = la vuelta nueva —`msg_6_boss`—, Papelera con lo de siempre, **vidas conservadas** y todo sin guardar); `LevelRunner` vuelve al hub por la página 1 con la rama `final_boss` de `data/game_over.json` («Copia de seguridad restaurada, {apodo}. Acceso: Kernel.») y los trozos del espejo que se desvanecen en el dock. `boss_w6_l1` renombrado a **«Sin cobertura»** (y la línea de Eco «Señal perdida»). `tests/test_final_boss_rollback.gd` (6; un game over normal no cambia). **Validador (23):** `validate_final_arena` de `tools/validate_boss.py` (básicas, **sin trampas** —desde toda celda se vuelve al suelo—, avisos 6-12, legibilidad por fase con la voz de Isak, hueco del «Recalculando» con k = 1,4, los cuatro conectores con su gesto, los tres aparatos con celda segura dentro de la zona, `blocks_attacks`, inertes y la serie al vacío en 2,52 s de 6, energía torpe pico 50 / margen 50; Kernel y Raíz se informan sin diseñar); `FinalArenaTest` (11, con 8 negativos). **Bot (24):** `tools/final_bot.gd` (`play_boss_bot.gd -- --boss isak_optimized`, perfiles `ideal` / `leave_zone` / `idle`): **ideal 62,7 s** (fase 1 24,9 s, fase 2 19,9 s, fase 3 17,8 s), 2 golpes, 0 muertes, energía mínima 80; `leave_zone` 72,9 s, sale de la zona, la copia le ve, espera los 4 s y vence; quieto, game over en la fase 1. `tests/test_final_bot.gd` (3). 21 capturas revisadas en `assets/levels_preview/6-final/` (`tools/render_level_6_final.gd`, con ventana). **Decisiones y desvíos del agente:** (1) pasos 20 y 21 en un solo commit (las fases necesitan la arena y los aparatos); (2) **geometría** (maqueta de §7.3 orientativa): la estantería baja a la fila 6, el escritorio es un bloque en la fila 8 con el hueco de 1 tile en la 9 (desde el suelo no se subían 3 filas) y el armario ocupa las columnas 16-18, filas 6-9, con el cargador encima (el bot cayó en el pasillo de 1 tile que quedaba junto a la pared, sin salida); la copia solo pisa hasta la columna 11 (bajo el escritorio no se le puede dar el pulso: lo encontró el validador); (3) **gestos de los cables**: bajo el escritorio basta tocar el conector **comprimido** (comprimido no hay pulso), la ventana se corta con el láser **desde la estantería** (la ventana está en las filas 3-5) y el conector de la ventana baja junto a ella (no se veía desde ninguna celda); un conector encontrado con el Debug se queda visible (así el dash del armario no choca con el Debug); la fase 2 sigue sin cuenta (Doc) con el contador «Cables: n/4»; (4) **revelación**: la larga solo al llegar de 6-boss y una vez por sesión, la corta en cualquier otra llegada (también al cargar); el espejo flota en las columnas 13-14 de la página 1; en Kernel no hay espejo (sin entrada); (5) **pendiente / a revisar**: el `BossBar` de siempre (sin el estilo «Sincronización» / «Agotamiento»), la penumbra y el cono del celular, el halo plateado y el sombreador de Isak Optimizado (aquí, sus hojas tintadas), los textos propuestos y el bot de la revelación del hub (cubierto por la prueba GUT y las capturas) quedan para los pasos 25-28; los siete sonidos nuevos (`sfx_final_*`, `sfx_w6_airplane_*`, también en los interruptores de los niveles) están en `data/audio.json` sin archivo (silencio); la pelea ideal dura 63 s (§7 no fija franja); en Kernel las piezas de la foto del hub salen apagadas porque ningún subnivel tiene `laps` 2 (consecuencia de la lógica de carpetas de siempre: a decidir con el diseño de Kernel). `has_all_memories()` sin cambios (cuenta `msg_6_boss`, que se pierde en el rollback: conflicto abierto de §5.11). Sin fragmentos del mensaje (diseño del usuario).

---

## 12. Preguntas abiertas para el usuario (las importantes)

**Respondidas (Decisión del usuario 2026-11-03), ya volcadas en el documento:**

- **Paleta:** variante B «Cielo de servidor» con Debug base Lavanda `#b7a2ff`; **A16 cerrada** (solo estético) (§9.1, §3.4; anotado en `preguntas.md`).
- **Mensaje del jefe del mundo:** incógnita; Eco lo absorbe sin leerlo; con el rollback de fin de vuelta se pierde en fragmentos por los 6 mundos (§5.9, §5.11, §7.7, §8).
- **Nombre del jefe del mundo:** «Nodo Maestro» (sustituye a «Copia de Seguridad»; fases y llaves sin cambios) (§5).
- **Pistas del jefe final:** voz interior de Isak (§7.2). **Vidas tras el rollback de fin de vuelta:** se conservan (§7.7).
- **Remitentes de `msg_6_1` y `msg_6_3`:** Mamá (§4.5).
- **La Pausa** (cerrada): **no se añaden más habilidades a Isak** por ahora; la Pausa como gesto «quieto 1 s» queda descartada y su efecto lo activa **un objeto del mapa**. PROPUESTA volcada: el interruptor **Modo Avión** (`airplane_switch`; pulso, zona sin señal de 4 tiles durante 6 s, enfriamiento 8 s) (§3.1), enseñado en el 6-1 (§4.1) y llave de la fase 3 del jefe final con tres aparatos del cuarto (§7.6); `boss_w6_l1` renombrado «Sin cobertura» (§7.7); 8 créditos de AutoSprite menos (§9.2).

- **Nombre del recuerdo `boss_w6_l1`:** **«Sin cobertura»** (§7.7; el renombre en datos, paso 25).
- **«La señal no entra»:** la zona sin señal bloquea ataques **solo en el jefe final**, no en los niveles (§7.6, §3.1).

**Abiertas:**

1. ~~Nombre del recuerdo `boss_w6_l1`~~ (respondida: «Sin cobertura»).
2. **Fragmentos del mensaje** (§5.11): cantidad, ubicación, qué deja ver cada uno, lectura por partes o entera, remitente (¿sigue siendo el Abuelito, en secreto?) y contenido. Pendiente de las ideas del usuario.
3. **Final real con `msg_6_boss` en fragmentos** (§5.11, puntos 1-3): ¿cuenta como un mensaje completo o cada fragmento cuenta? Y confirmar la excepción a «el rollback de fin de vuelta conserva los recuerdos». La regla actual no se cambia hasta decidirlo.
4. ~~«La señal no entra» solo en el jefe final~~ (respondida: sí, solo en el jefe final; en los niveles la zona no frena ataques).

**Gasto de AutoSprite** (§9.2, no es pregunta ahora): **50 créditos** en una pasada (100 con reintentos; sin la pose `terminal`, retirada con la Pausa) de **198**, en el paso 28, cuando todo sea jugable; hasta entonces, **0**. Se pedirá permiso con el total antes de gastar.

---

## 13. Riesgos y qué debe revisar el usuario al probar

### 13.1 Lecciones aplicadas desde el principio

| Lección | Qué pasó antes | Qué cambia en el Mundo 6 |
|---|---|---|
| **Fases de jefe que no se entendían** | La Curadora y El Visto: el jugador no sabía cuándo ni cómo atacar. | Cuatro reglas de legibilidad por fase (§5.2) **declaradas en los datos y comprobadas** por el validador y una prueba; prueba del usuario del jefe (paso 18). |
| **El usuario pide cambios al jugar** | Mundo 4 rehecho con los tres niveles hechos. | Dos pruebas tempranas (pasos 10 y 18). |
| **Un verbo que repite otro se cae** | Agitar. | Ninguna habilidad nueva (**Decisión del usuario 2026-11-03**); anti-redundancia (§3.9): el interruptor Modo Avión con su obstáculo propio y su negativo; diferencia escrita con el Ocultarte. |
| **Caminos cortos** | Mundo 3 al 19-27 %. | Presupuesto por tramo; el validador avisa fuera del 40-55 %. |
| **Vidas** | Recargas que eran un error (2026-11-03). | Ninguna recarga en este mundo, ni en el hub ni antes del jefe final. |

### 13.2 Riesgos

- **Cámara por secciones del 6-1** (torre + scroll forzado): es nueva. Si cuesta, **plan B:** el 6-1 entero en `autoscroll` con paradas largas en los tramos 1, 3 y 4 (como los 2-x), sin cambiar el contenido.
- **Modo Avión y el reflejo de pegar:** el jugador lleva cinco mundos resolviéndolo todo con el pulso; puede darle al nodo de sesión dentro de la zona y renovarlo. Mitigación: chispa blanca y «Sesión renovada» muy visibles, enseñanza en tres pasos (§4.1), ayuda Q del nodo y del interruptor, y el interruptor a ≥ 3 tiles del nodo. **Revisar** si 6 s de zona, 4 tiles de radio y 8 s de enfriamiento se sienten justos, y si la zona se lee bien sobre el fondo oscuro.
- **Isak Optimizado con las hojas de Isak:** se puede confundir con Isak en plena pelea. Mitigación: halo plateado, saturación, sin parpadeo y siempre de cara a Isak; si no basta, contorno plateado de 1 px. **Revisar** en capturas.
- **Rollback de fin de vuelta** (paso 22): toca el guardado y la Papelera; es la pieza más delicada. Pruebas de que un game over normal no cambia.
- **Revelación del hub** (§6): primera escena que cruza tres páginas; si se hace larga, el paso 3 se acorta (Eco dice «Ve a la primera página» y la cámara no hace nada especial).
- **Textos propuestos:** todos (carteles, Eco, Isak, Isak Optimizado, Notas, Calc, Nodo Maestro, ayudas Q, mensajes). La lista irá a `preguntas.md` en el paso 27.
