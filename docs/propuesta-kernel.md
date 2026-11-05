# Propuesta: la vuelta Kernel (2.ª vuelta, interna «Normal»)

**Estado:** **PROPUESTA con las 8 preguntas de §7 respondidas por el usuario el 2026-11-04** (marcadas «Decisión del usuario 2026-11-04»). **Tanda K0 (pasos 0-6) y tanda K1 (pasos 7-10) implementadas el 2026-11-04**; avance y desvíos en §8.1. Cada punto lleva su origen: **Decisión del usuario** (dada en el encargo de esta propuesta o en decisiones anteriores, citada), **Doc** (viene de otro documento de diseño o del código actual) o **PROPUESTA** (del orquestador; se puede cambiar). Lo que depende de ideas que el usuario aún no ha dado va marcado **PREGUNTA** y se recoge en §7. Valores orientativos: se ajustan jugando y con el validador. **Todos los textos son borradores «propuestos».** La UI **nunca** dice vuelta, Easy, Normal ni Hard: para el jugador esto es **«Acceso: Kernel»**.

**Fuentes:** `propuesta-mundo-6.md` (§5.8, §5.9, §5.11, §6.5, §7.7, §7.9 y el avance de los pasos 19-24 en §11.1), `preguntas.md` («Decisiones del 2026-10-15: tres vueltas, hub y guardado», «Sugerencia de dificultad»), `propuesta-hub-mundos-4-6.md` §4.3, `propuesta-asistentes-y-vidas.md` §2.5 y §5.3-§5.4, `propuesta-mejoras.md` (niveles 4 con `min_lap: 2`), `propuesta-recuerdos.md` §10 (mensajes que reaparecen) y las propuestas de los Mundos 1-5 (inventario de enemigos y piezas). Código consultado: `data/hub.json` (todos los subniveles con `laps: [1]`), `scripts/hub/hub_worlds.gd` (`levels_for_lap`, `is_in_lap`, `final_boss_entry` por vuelta), `scripts/bosses/isak_optimized.gd` («Vuelta sin diseñar»), `data/bosses/*.json` (tablas `laps.2` ya hechas para los seis jefes de mundo), `data/upgrades.json`, `data/memories.json` (`msg_6_boss` con `kind: "sealed"` y `fragmented_on_lap: 2`).

---

## 0. Resumen

- **Ideas del usuario (base obligatoria, cita):** «cuando matas al final boss, más adelante agregaremos un video del juego haciendo rollback y eco salvando tu info en la papelera. Por el momento dejémoslo así. Quiero que los iconos o las imágenes de los niveles cambien, por ejemplo la imagen de notificaciones se vea como extraña, como si pasara algo con el mundo, y todas las demás se desactivan. Entonces adentro del mundo, tenemos las notificaciones fortificadas del mundo 6 y adicional uno que otro enemigo de los otros mapas. En kernel debemos subir un poco más la dificultad del nivel y agregar uno que otro componente que requiera usar las habilidades ya adquiridas. En calc ya se desbloquea el nivel 4 de cada habilidad.»
- **Hub (§1):** al llegar a Kernel la Papelera está llena; al recuperarla, la carpeta **M1 se ve «extraña»** (glitch por script) y **M2-M6 están desactivadas**. Los mundos se abren **uno a uno** como en Caché; cada carpeta se vuelve «extraña» al desbloquearse. Las piezas de la foto empiezan apagadas y se encienden con cada jefe de Kernel. El espejo está roto (Caché) y no vuelve: **en Kernel el jefe final aparece desde la Papelera del hub** (Decisión del usuario 2026-11-04, §1.6).
- **Niveles (§2):** **remezcla de los mapas de Caché** (Decisión del usuario 2026-11-04: no mapas nuevos): cada nivel de Kernel es un **parche de datos** sobre su nivel de Caché que genera un JSON completo (`data/levels/<id>k.json`), así el validador, los bots y `build_level.py` sirven sin cambios. En cada mundo entran las **copias optimizadas del Mundo 6 de ese mundo** (en M1, la **Copia de Notificación**: las «notificaciones fortificadas») y **1-2 enemigos de otros mundos**; **dificultad +1 moderada** con números concretos; **1-2 componentes por nivel** que exigen habilidades u objetos ya obtenidos en Caché (sobre todo los de mundos posteriores: Comprimir, Combinación, golpe al suelo, Linterna, Modo Avión).
- **Habilidades (§3):** el rollback las manda a la **Papelera** (regla vigente) y se recuperan **todas de una vez** antes de poder abrir ninguna carpeta: los componentes de Kernel son justos desde el 1-1k. **Calc** abre los **niveles 4** que ya existen en datos (Ocultarte, Láser potente, Más ralentización, Sync reforzado III, Batería ampliada III); nada nuevo. Ningún nivel de Kernel exige una mejora comprada.
- **Fragmentos (§4):** **6 fragmentos** de `msg_6_boss`, **uno por mundo**: los de M1-M5 en un secreto nuevo de Kernel («Sector dañado») y el sexto lo suelta el Nodo Maestro de Kernel. La carpeta «extraña» **es la señal**: late más fuerte mientras su mundo guarda un fragmento sin encontrar. Al reunir los seis, el mensaje queda **recompuesto** en Notas (**contenido pendiente del usuario**).
- **Jefes (§5):** los seis jefes de mundo ya tienen su tabla `laps.2` (más golpes, marca más corta, cargador más lento); Kernel la usa **sin piezas nuevas**, salvo el Nodo Maestro (variantes Kernel y fragmento 6) (Decisión del usuario 2026-11-04). **Isak Optimizado en Kernel**: **aparece desde la Papelera del hub** (Decisión del usuario 2026-11-04); fases, cómo es el engaño y el papel del mensaje recompuesto siguen siendo PREGUNTA (§5.2).
- **Video (§6):** gancho `RollbackCinematic` entre la última línea del escape de Caché y la llegada al hub de Kernel; sin archivo, se salta (como hoy).
- **Arte:** **0 créditos de AutoSprite** (glitch, carpetas, fragmentos y remezcla por script/sombreador). Saldo actual **163** (dato de `propuesta-mundo-6.md` §11.1).
- **Tamaño (§8):** 34 pasos en 9 tandas; ≈ **150-200 %** del Mundo 1 (18 niveles y 6 jefes remezclados, sin mecánicas nuevas, más el sistema de vueltas en datos).

---

## 1. Flujo de Kernel en el hub

### 1.1 Qué ya está decidido o existe (Doc)

| Tema | Estado actual |
|---|---|
| Paso a Kernel | `GameState.apply_rollback(ROLLBACK_FINAL_BOSS)` (paso 22 del M6): estado en memoria, `lap` + 1, `captured_points` y `collected_pickups` vacíos, secretos, niveles completados, upgrade del hub y recuerdos **conservados** salvo `msg_6_boss` (`fragmented_on_lap: 2`); habilidades, power banks, puntos y mejoras **a la Papelera**; **vidas conservadas**; todo sin guardar. Llegada al hub por la página 1 con «Copia de seguridad restaurada, {apodo}. Acceso: Kernel.» y los trozos del espejo que se desvanecen. |
| Hub de 3 páginas | Se conserva (decisión del usuario 2026-10-27): sin acertijo en Kernel. |
| Disponibilidad | Doc (`propuesta-hub-mundos-4-6.md` §4.3): cada mundo pide el jefe del anterior **de la vuelta actual**. |
| Subniveles | Hoy todos tienen `laps: [1]`: en Kernel las carpetas salen vacías y las piezas de la foto apagadas («consecuencia de la lógica de carpetas de siempre: a decidir con el diseño de Kernel»). |
| Jefe final | En Kernel no hay espejo ni entrada; `IsakOptimized` da «Vuelta sin diseñar (Kernel)». |

### 1.2 Llegada (PROPUESTA)

1. Isak llega a la página 1 con la Papelera llena (regla vigente). **Todas las carpetas** muestran «Recupera tus archivos de la papelera» (regla vigente).
2. Al recuperarla (animación de vaciado de siempre), **una sola vez**, la cámara no se mueve pero:
   - La **carpeta M1** hace un **glitch fuerte** de 1 s (desplazamiento de franjas, aberración cian/rojo, la miniatura de la campana se rompe en bloques) y se queda **«extraña»** (§1.3).
   - Las carpetas **M2 y M3** (página 1) y **M4-M6** (páginas 2-3) se **apagan**: icono en gris, sin miniatura, rótulo «Sin señal» y la segunda línea «Completa el mundo anterior» (reutiliza el estado `locked` de las carpetas de M5/M6, con texto nuevo).
   - Eco (atenuado, importante, propuesto): «Qué raro. La copia se ha restaurado… pero algo no encaja en Notificaciones.» / «Vamos a mirar, {apodo}. Solo para asegurarnos.».
3. Calc, si se acerca Isak (no importante, propuesto): «Acceso Kernel. Tengo cosas nuevas que venderte… quiero decir, que restar.» (enlaza con §3.3).
4. **Notas** marca «Sin guardar» (todo el estado del rollback lo está). Guardar es lo primero recomendable (como siempre, no obligatorio).

### 1.3 Los tres estados de una carpeta en Kernel (PROPUESTA)

| Estado | Cuándo | Aspecto (por script, `tools/gen_hub_objects.py` + sombreador `folder_glitch`) | Panel |
|---|---|---|---|
| **Desactivada** | Mundo no disponible en Kernel (su `unlocked_by` de la vuelta 2 sin cumplir) | Icono gris (`texto_tenue`), sin miniatura, sin parpadeo | «Sin señal» + «Completa el mundo anterior» |
| **Extraña** | Disponible en Kernel | Icono de siempre con **glitch continuo**: cada 2-4 s una franja de 2-4 px se desplaza 1-3 px, la miniatura parpadea entre su dibujo y un ruido de bloques del color del Debug de su mundo, 1 cuadro de cada 20 en negativo. **Más fuerte** mientras el mundo guarda un fragmento sin encontrar (§4.3) | Subniveles de Kernel (`1-1k`…); título «Notificaciones» con dos letras sustituidas por «▒» al abrir (propuesto: «Notif▒cacio▒es») |
| **Estable** (Decisión del usuario 2026-11-04) | Jefe de Kernel del mundo vencido **y** su fragmento encontrado | Glitch residual: solo una franja cada 8 s | Normal, con «- Fragmento ✓» (§4.3) |

**Regla del sombreador:** solo estético; nunca cambia la colisión ni la repisa de la carpeta. Respeta «Reducir efectos de Sync bajo» (con el ajuste, el glitch se reduce a un parpadeo suave de la miniatura; sin destellos en negativo).

### 1.4 Desbloqueo uno a uno (PROPUESTA; como en Caché)

| Mundo | Disponible en Kernel cuando… |
|---|---|
| M1 | Al recuperar la Papelera |
| M2 | Se vence `1-bossk` (Alerta Mayor en Kernel) |
| M3 | Se vence `2-bossk` |
| M4 | Se vence `3-bossk` (sin acertijo: el upgrade se conserva) |
| M5 | Se vence `4-bossk` |
| M6 | Se vence `5-bossk` |

Dentro de cada mundo, los subniveles van uno tras otro como en Caché (`Xk-1` → `Xk-2` → `Xk-3` → `X-bossk`). Un game over sin guardar vuelve a bloquear lo no guardado (regla de `unlocked_by`).

**Datos (PROPUESTA técnica):** subniveles nuevos en `data/hub.json` con `laps: [2]` e id con sufijo `k` (`1-1k`, `1-bossk`…); `unlocked_by_lap: {"2": ["1-bossk"]}` en cada mundo (con `unlocked_by` como valor por defecto de Caché). **Por qué ids nuevos:** el rollback conserva `completed_levels`; con el mismo id, los niveles de Kernel saldrían ya completados. Cada nivel de Kernel lleva `base_level: "1-1"` para que los mensajes de secreto que reaparecen (§4.6) y el álbum lo traten como «el mismo sitio».

### 1.5 Piezas de la foto y recuerdos (PROPUESTA)

- **Al entrar en Kernel las cinco piezas están apagadas** (lo que ya pasa hoy): la foto «se ha restaurado» y hay que recuperarla otra vez. Coherente con la idea del usuario («como si pasara algo con el mundo»).
- **Cada jefe de Kernel** (1-5) **enciende su pieza** al volver al hub, ahora **nítida** (la capa Kernel del recuerdo es «la escena completa» y la que lleva ilustración nítida: `propuesta-recuerdos.md`): se enciende con el mismo efecto de Caché más un barrido que quita el desenfoque. Datos: `room.pieces` por vuelta (`lit_by_lap: {"2": "1-bossk"}`).
- Los **recuerdos de jefe** de Kernel (`boss_w<n>_l2`) se entregan con `BossReward.grant(n, 2)` (ya existe por datos). Los de Caché se conservan (regla vigente).
- **El candado de M6** (página 3) vuelve a mostrar las 5 ranuras **apagadas** y se enciende con las capas Kernel `boss_w1_l2`…`boss_w5_l2` (mismo dibujo; condición real `unlocked_by_lap`).

### 1.6 El espejo y la entrada al jefe final

- Tras el escape de Caché el espejo **se rompe** y sus trozos se desvanecen (hecho). **En Kernel no hay espejo** (ni se recompone).
- **Decisión del usuario 2026-11-04** («el final boss aparece ahora desde la papelera»): en Kernel el jefe final **Isak Optimizado aparece desde la Papelera del hub** (la estación de la columna 10 del dock), no por un espejo. **Sustituye** la recomendación anterior del «espejo recompuesto».
- **PROPUESTA de arquitectura:** `final_boss.entry.by_lap.2` en `data/hub.json` apunta a la Papelera (estación `papelera`), con condición `6-bossk` vencido; hasta entonces la Papelera se comporta como siempre.
- **PREGUNTA 5 (pendiente de ideas del usuario):** cómo es esa aparición (qué ve el jugador, si la Papelera tiene que estar vacía, si hay revelación previa), las fases de Kernel, cómo es el engaño y qué papel tiene el mensaje recompuesto. No se diseña nada de esto hasta que el usuario dé sus ideas.

---

## 2. Los niveles de Kernel, mundo a mundo

### 2.1 Mapas: remezcla de Caché (Decisión del usuario 2026-11-04)

| Opción | Coste | Ventaja | Riesgo |
|---|---|---|---|
| **A. Remezcla** (recomendada): el nivel de Caché + un **parche** (`data/levels/kernel/<id>.patch.json`: objetos que se añaden, quitan o cambian de `level_params`, y parches de rejilla pequeños) que `tools/build_lap_level.py` convierte en `data/levels/<id>k.json` completo | ≈ 25-35 % de un nivel nuevo cada uno | Validador, bots, `build_level.py`, capturas y mapas **sin cambios**; el jugador reconoce el sitio y nota que «algo ha pasado»; encaja con el ejemplo del doc del 2026-10-15 («en Normal el camino se bloquea y los activadores de puente fallan») | Puede sentirse repetido: se compensa con 1-2 rutas alteradas por nivel, copias nuevas y componentes |
| B. Mapas nuevos | ≈ 100 % de un mundo por mundo (×6) | Contenido nuevo total | Duplica el trabajo de los Mundos 1-6; retrasa Raíz |

**Por qué A:** el doc de las tres vueltas pide «contenido nuevo por subnivel», no mapas nuevos; el diseño del juego ya trata cada vuelta como un **rollback del mismo mundo**; y todo el andamiaje (validador por mundo, bots, cámara por secciones) está atado al mapa. **Regla de la remezcla:** cada nivel de Kernel cambia **al menos** un tramo de ruta (bloqueo + desvío), añade sus copias y sus componentes, y conserva la forma general (bandas, torres, scroll).

**Aspecto (PROPUESTA, por script):** la misma paleta del mundo con **un velo de glitch** (franjas horizontales de 1 px que cruzan el fondo cada 3-6 s, el 10 % de las plataformas con un borde que «salta» 1 px al pisarlas, solo estético) y **los carteles con una letra cambiada por «▒»**. Sin cambiar colores de jugabilidad (rojo = daño). Capa `KernelGlitch` en el fondo del nivel, activada por `lap_look: "kernel"` del JSON.

### 2.2 Perfil de dificultad de Kernel (aplica a todos los niveles; PROPUESTA)

Va en `data/lap_profiles.json` (`"2"`), y lo aplica **el generador** al escribir `<id>k.json` (no el juego en tiempo real): así el validador mide exactamente lo que se juega.

| Palanca | Caché | Kernel | Notas |
|---|---|---|---|
| Dificultad «X de 5» del nivel | La del doc | **+1** (tope 5) | M5-M6 ya en 4-5: su subida va por los parámetros |
| Velocidad de enemigos normales | ×1 | **×1,15** | Patrullas, persecución, derivas |
| Vida de enemigos con vida ≥ 2 | n | **n + 1** (Burbuja 2 → 3) | Compensa el Láser potente (daño 2) de Calc; con daño 1 se sigue pudiendo |
| Densidad | La del nivel | **+1 enemigo por tramo** (≈ +25-30 %), contando las copias | Nunca dentro de un acertijo (regla del 1-2) |
| Copias optimizadas | Solo en M6 | **1-3 por nivel** en M1-M5 (las de su mundo, §2.3) | ×1,25 y sin sonido (regla de M6) |
| Temporizadores con ventana (lector láser, recordatorios, Historias, cuentas regresivas, zona Modo Avión) | Los del nivel | **−15 %** (lector 6 → 5 s; zona Modo Avión 6 → 5 s; cuenta regresiva 15 → 13 s) | Siempre con la fórmula de ventana (abajo) |
| Compás (metrónomo, campanas, banners con ritmo) | Los del nivel | **−10 %** | Respetando «encendida ≥ aviso + 0,25 s» |
| Scroll forzado y ola de «Visto» | Los del nivel | **+15 %** | Con `scroll_margin_tiles` del validador |
| Fórmula de ventana (`propuesta-1-2.md` §0.1: k = 3 en dif. 1-2, 2 en 3, 1,5 en 4-5) | k de su dificultad | **k de la dificultad + 1** (mín. 1,4, el del M6) | Lo comprueba el validador |
| Avisos de ataque | 6-12 cuadros | **Igual** (regla fija); copias 6 | Nunca por debajo |
| Daño por golpe | −10 | **−10** | Las ayudas del jugador no se ocultan (sugerencia de dificultad del 2026-10-15) |
| Cargadores, sincronización, drops | Los del nivel | **Igual** | Ídem |
| Puntos de atención | ~9 por mapa | **~9 de vuelta** (vuelven con el rollback) **+1-2 en un secreto nuevo de Kernel** | Economía de Calc, §3.3 |
| Camino del validador | 40-55 % del objetivo | **40-55 %** del objetivo de Kernel (objetivo de Caché **+10 %**) | Kernel dura algo más, no mucho más |

### 2.3 Enemigos que entran en Kernel (PROPUESTA)

**«Notificaciones fortificadas del mundo 6» (Decisión del usuario):** las **copias optimizadas** del M6 vuelven a su mundo de origen. Son las cinco que ya existen (`optimized: true`); no se crean tipos nuevos.

| Mundo | Copia de su mundo (fortificada) | Enemigos de otros mundos («uno que otro») |
|---|---|---|
| M1 Notificaciones | **Copia de Notificación** (`alert_bubble` optimizada) | **Comentarista** (M2) y **Sticker** (M4) |
| M2 El Feed | **Copia de Feed** (`autoplay_video`, se activa 3 tiles antes) | **Ladrón de likes** (M3) y **punto rojo** (M1) |
| M3 La Vitrina | **Copia de Vitrina** (`influencer_bot`, con la mira y el láser del 2026-11-04) | **Fantasma** (M4) y **Oferta** (M5, fuera de los acertijos de likes) |
| M4 El Chat | **Copia de Chat** (`ghost`, aparece delante) | **Burbuja** (M1) y **video en autoplay** (M2) en zonas iluminadas |
| M5 La Tienda | **Copia de Tienda** (`offer_sign`, tirón ×1,5 sin parpadeo) | **Troll** (M4) y **Influencer bot** (M3) |
| M6 La Nube | Las cinco copias (como en Caché) **+ la sombra del Reflejo** en dos tramos | **Troll disfrazado** (M4) y **Ladrón de likes** (M3), que en M6 no salían |

**Reglas:** un enemigo de otro mundo conserva su paleta de origen (se lee como «filtrado», como en las zonas remix del M6) y su ayuda Q ya aprendida; el validador lo trata con su modelo de siempre (`tools/world<n>_model.py`). Ningún enemigo «extranjero» depende de la oscuridad fuera del M4 (los acechadores siguen siendo del M4).

### 2.4 Componentes que exigen habilidades ya obtenidas (PROPUESTA; 1-2 por nivel)

**Regla:** en Kernel el jugador tiene **todo el kit de Caché** (recuperado de la Papelera, §3.1) y conoce todos los objetos (incluido el Modo Avión). Los componentes usan sobre todo **lo que en Caché llegó después** de ese mundo, para que el Mundo 1 se juegue distinto. Todo con piezas que ya existen.

| Nivel | Cambio de ruta (remezcla) | Componente 1 | Componente 2 |
|---|---|---|---|
| **1-1k** | El receptor del 2a **falla** (chispa y el puente se retrae: `relay_receiver` con `fails: true`, param nuevo pequeño) | Desvío por un foso de 4 tiles: **salto + dash aéreo** (1-3) | Muro **«Cargando más…»** (M2) en el 3c: **3 golpes al suelo** |
| **1-2k** | El piso 1 (Mensajes) tiene el atajo tapado | **Marco pequeño** (M3) en el Correo: **Comprimir** | **Persiana** (M5) en Actualizaciones: **Embestida** |
| **1-3k** | El Tramo 2 pierde dos plataformas que parpadean | **Estanterías de saldos** (M5) al compás: **Sismo** en el tiempo encendido | Túnel de alarmas con un tramo **a oscuras** (M4): **Linterna** |
| **2-1k** | El bucle tiene una segunda salida falsa | **Marco pequeño** en una parada del scroll: **Comprimir** sin perder la tarjeta | **Nodo de servidor** (M6) que tapa la salida del bucle: **pulso o golpe** |
| **2-2k** | El reproductor arranca encendido (ya se tiene el golpe) y su sala se cierra | **Ranura de precios** (M5): **Filo** | **Persiana** sobre la sala de clones: **Embestida** |
| **2-3k** | La inversión del scroll llega antes | **Interruptor Modo Avión + nodo de sesión** (M6) en una parada | Tramo **a oscuras** con frágiles: **Linterna** |
| **3-1k** | Una vitrina baja tapada | **Estanterías de saldos** delante de las plataformas de likes: **Sismo** | **Muro «Cargando más…»**: **golpe al suelo** |
| **3-2k** | «Recortar» arranca hecho (ya se tiene Comprimir); su sala se usa al revés | Filtros **a oscuras**: **Linterna + Debug** | **Persiana**: **Embestida** |
| **3-3k** | Una puerta de marco más | **Nodo de sesión** junto al espejo cazador: **Modo Avión** | **Ranura de precios**: **Filo** |
| **4-1k** | Un piso cambia el lado de subida | **Ranura** bajo burbujas de chat: **Filo** | **Nodo de servidor**: pulso o golpe |
| **4-2k** | El «¿Deshacer escritura?» está detrás de una pared con glitch | **Persiana**: **Embestida** | **Tarjetas frágiles** (M2) sobre pinchos: dash o golpe al suelo |
| **4-3k** | La ola sale 2 s antes | **Estanterías de saldos** que hay que romper delante de la ola: **Sismo** | **Nodo de sesión** con prisa: **Modo Avión** (patrón 32 del M6) |
| **5-1k** | La tienda cambia de planta | **Marcos pequeños** con el tirón de las Ofertas: **Comprimir** | **Nodo de servidor** |
| **5-2k** | La «Prueba gratis» arranca hecha (ya se tiene la Combinación) | **Interruptor Modo Avión** con Copias de Tienda | **Muro «Cargando más…»** |
| **5-3k** | La cuenta regresiva final más corta | **Nodo grande** (M6): **Embestida + golpe** | Tramo **a oscuras**: **Linterna** |
| **6-1k** | El scroll de la banda +15 % | **Dos nodos de sesión en una misma zona** (cerrar los dos en 5 s) | **Marco pequeño** dentro de la zona remix del M3 |
| **6-2k** | La sombra del Reflejo con 0,45 s de retraso (antes 0,6) | **Persiana** entre cables: **Embestida** | Tramo **a oscuras** (zona remix del M4): **Linterna** |
| **6-3k** | Tramo 3 con seis zonas remix (1 → 5 → 1) | **Estanterías + nodo de sesión** a la vez (Sismo dentro de la zona) | **Ranura** entre dos nodos: **Filo** |

**Reglas para el validador:** cada componente lleva `requires_abilities` y el validador lo comprueba con el **kit completo sin mejoras** (§3.2); un negativo por mundo (sin la habilidad, el nivel no se completa). **Piezas nuevas:** solo `relay_receiver.fails` (pequeña) y `lap_look`; todo lo demás ya existe en el catálogo, y el generador une los catálogos de objetos de los mundos (hoy cada mundo usa el suyo y el del Mundo 1).

### 2.5 Secretos y mensajes en Kernel (PROPUESTA)

- Los **secretos de Caché** siguen en su sitio (rollback: puntos de vuelta, secretos conservados en el registro). Los **mensajes de secreto no obtenidos** reaparecen en el mismo secreto (regla vigente; con `base_level`).
- **Un secreto nuevo por mundo** («Sector dañado»), en uno de sus niveles, con el **fragmento** de §4 y 1-2 puntos. Pide una habilidad de un mundo posterior o el Debug.
- **Vidas extra:** una cada 3 mapas (regla vigente); en Kernel **ninguna nueva** (las de Caché ya se recogieron y no reaparecen). PREGUNTA menor, no listada: si se quiere, una en 3-3k y otra en 6-1k.

---

## 3. Habilidades, Papelera y Calc tras el rollback

### 3.1 Qué recupera el jugador y en qué orden (Doc + PROPUESTA)

**Regla vigente (Doc):** el rollback de fin de vuelta manda a la **Papelera** las habilidades (salvo el pulso), los power banks, los puntos de atención y las mejoras; la Papelera se **recupera entera de una vez** al acercarse (sin botón) y, mientras tenga contenido, **las carpetas no se abren**.

**PROPUESTA: no cambiar la regla.** Consecuencia buscada: **antes de entrar al 1-1k el jugador ya tiene todo** (láser, Debug, Deslizar, golpe al suelo, Comprimir, Combinación, Linterna si es habilidad, y conoce el Modo Avión) y todas sus mejoras de Caché. Así los componentes de §2.4 son justos desde el primer nivel.

| Orden | Qué | Dónde |
|---|---|---|
| 1 | Llegada con la Papelera llena (vidas conservadas) | Página 1 |
| 2 | Recuperar **todo** (habilidades, puntos, power banks, `upgrade_levels`) | Papelera, columna 10 |
| 3 | La carpeta M1 se vuelve «extraña» (§1.2) | Página 1 |
| 4 | (Opcional) Calc: comprar niveles 4 | Dock |
| 5 | (Recomendado) Guardar en Notas | Columna 1 |

**Objetos de un solo uso que dan habilidades** (chip del láser, chip del Debug, «No molestar», reproductor, «Recortar», «Prueba gratis»): con la habilidad ya obtenida, **arrancan inertes** (regla `unless_ability`, ya implementada). En Kernel se dejan como **decorado roto** (el sitio se reconoce) o se reutiliza su sala para la remezcla (§2.4).

### 3.2 Qué supone el validador en Kernel (PROPUESTA)

- **Kit completo** de Caché en `abilities_available` de cada `<id>k.json` (lo escribe el generador).
- **Mejoras de nivel 1** (sin compras): ningún camino obligatorio de Kernel depende de una mejora. Las mejoras solo facilitan (como en Caché). Se comprueba también con `--access-cap --lap 2` (todas en 4) para que nada se rompa con ellas (p. ej. el Ocultarte).

### 3.3 Calc: los niveles 4 (Decisión del usuario: «en calc ya se desbloquea el nivel 4 de cada habilidad»)

**Doc:** los niveles 4 **ya existen en datos e implementados** (`data/upgrades.json`, `min_lap: 2`; tanda M1/M2 de `propuesta-mejoras.md`, aprobada el 2026-10-17). En Caché salen con candado «Requiere acceso Kernel»; en Kernel se pueden comprar. **PROPUESTA: dejarlos como están** (no se añade ninguna habilidad):

| Pista | Nivel 4 | Qué hace | Coste | Requisito |
|---|---|---|---|---|
| Pulso | **Ocultarte** | Casi invisible; gasta Sync y energía; se corta al 10 % (acción `hide`, H / L3) | 25 | Acceso Kernel + Pulso 3 |
| Láser | **Láser potente** | Daño 1 → 2 (la Burbuja cae de un disparo; en Kernel, la de vida 3, de dos) | 30 | Acceso Kernel + Láser 3 |
| Debug | **Más ralentización** | Mundo ×0,5 → ×0,4 | 30 | Acceso Kernel + Debug 3 |
| Sync Rate | **Sync reforzado III** | Máximo 120 → 130 | 30 | Acceso Kernel + Sync 3 |
| Energía | **Batería ampliada III** | Máximo 120 → 130 | 30 | Acceso Kernel + Energía 3 |

**Total de los cinco: 145 puntos** (sin power banks; los niveles 5 son de Raíz). **Economía:** Kernel devuelve ~9 puntos por mapa (18 mapas ≈ 160) más los de los secretos «Sector dañado» (≈ 6-12) y lo que se recupere de la Papelera: alcanza para los cinco niveles 4 y lo que falte de los niveles 2-3, sin sobrar mucho (lo que pide `propuesta-mejoras.md`: exigente a propósito). **Nota:** el Ocultarte es una mejora aprobada con acción propia; **no es habilidad nueva** (Decisión del usuario 2026-11-04).

**Calc al llegar a Kernel** (propuesto, una vez, no importante): «Acceso Kernel. Nivel 4 disponible en las cinco pistas. Precio: el de siempre. Atención.».

### 3.4 Vidas (Decisión del usuario)

Se **conservan** tras el rollback de fin de vuelta; el **game over deja 3** (`reset_lives_after_game_over`, 2026-11-04); se arrastran entre niveles y hub; solo el game over y la partida nueva las reponen. Kernel no añade recargas.

---

## 4. Fragmentos del mensaje sellado (`msg_6_boss`)

**Decisión del usuario:** el mensaje sellado del Nodo Maestro **se pierde con el rollback** y en Kernel **se busca por fragmentos repartidos entre los 6 mundos**; su contenido es una **incógnita**. Todo lo demás es PROPUESTA.

### 4.1 Cuántos y dónde

**6 fragmentos, uno por mundo** (lo más legible: «uno por carpeta extraña»):

| Fragmento | Mundo | Dónde (PROPUESTA) | Qué pide |
|---|---|---|---|
| `msg_6_boss_f1` | M1 | **1-1k**, secreto «Sector dañado» en el Tramo 3 | Comprimir (un marco pequeño en el Mundo 1) |
| `msg_6_boss_f2` | M2 | **2-2k**, bajo el nivel | Golpe al suelo + Debug |
| `msg_6_boss_f3` | M3 | **3-3k**, detrás de un espejo | Láser reflejado + Comprimir |
| `msg_6_boss_f4` | M4 | **4-1k**, a oscuras | Linterna + Filo |
| `msg_6_boss_f5` | M5 | **5-2k**, tras una persiana | Embestida |
| `msg_6_boss_f6` | M6 | **Lo suelta el Nodo Maestro de Kernel** (`6-bossk`) al vencerlo: «la esquina del sobre» | Vencer al jefe |

Los de M1-M5 son **opcionales** (secretos «Sector dañado»); el sexto llega en el camino principal, para que el jugador vea siempre al menos uno y entienda qué busca. **Decisión del usuario 2026-11-04:** 6 fragmentos, 5 en secretos opcionales «Sector dañado» y el 6.º lo suelta el Nodo Maestro de Kernel (los sitios concretos de la tabla siguen siendo PROPUESTA).

### 4.2 Cómo se encuentran (PROPUESTA)

- **Objeto:** `memory_pickup` con `skin: "fragment"` (un trozo de sobre con borde roto y el sello partido, que **glitchea** como la carpeta; por script). Al tocarlo: aviso del sistema (propuesto) «Fragmento recuperado: ???.» / «Fragmentos: n/6. Guarda en Notas para conservarlo.».
- **Señal en el nivel:** a menos de 10 tiles del fragmento, el borde de la pantalla muestra franjas de glitch que se intensifican al acercarse (solo visual; respeta «Reducir efectos»); **sin Q de Eco**: Eco **no ve** los fragmentos («Ahí no hay nada, {apodo}.» si Isak se queda quieto junto al secreto; propuesto). La primera vez, Isak (interlocutor `isak`, propuesto): «Esto… es lo que se llevó Eco.».
- **Señal en el hub (la idea del usuario):** la carpeta «extraña» de un mundo **late más fuerte** mientras guarda su fragmento; al encontrarlo, se calma (estado «Estable», §1.3, con el jefe vencido; Decisión del usuario 2026-11-04). El panel de la carpeta añade «- Fragmento ?» / «- Fragmento ✓» (como los power banks).

### 4.3 Notas y estados

- **Estados** (ya previstos en `propuesta-mundo-6.md` §5.11): `sealed` (Caché) → `lost` (rollback; hecho) → `partial` (1-5) → `complete` (6).
- **Notas, pestaña «Recuerdos» de la carpeta M6:** «Mensaje perdido» con «Fragmentos: n/6» mientras esté incompleto; cada fragmento recogido se ve como **una ficha con el texto tapado** («▒▒▒ ▒▒▒▒▒ ▒▒»): **no se lee nada por partes** (Decisión del usuario 2026-11-04: el mensaje solo se lee entero), para no adelantar el contenido.
- **Al reunir los seis:** secuencia corta en el hub la próxima vez que se llega (los seis trozos vuelan de Notas al centro de la página 1 y se unen; Eco, atenuado, **intenta absorberlo y no puede**: «Sin cobertura.»; propuesto) y el mensaje pasa a **«Mensaje recompuesto»** en Notas con su texto: **contenido pendiente del usuario**. Qué provoca en la historia (¿lo usa la copia en su engaño?, ¿desbloquea algo del jefe final?) sigue siendo **PREGUNTA 5**.
- **Datos** (`propuesta-mundo-6.md` §5.11): entradas `fragment_of: "msg_6_boss"` en `data/memories.json` con `world`, `level`, `secret` y `first_lap: 2`; `GameState.get_fragment_progress("msg_6_boss")`; `tools/validate_memories.py` comprueba que cada fragmento lo ofrece su secreto y es alcanzable en Kernel.

### 4.4 Guardado, rollbacks y final real (conflictos de §5.11 del M6)

- **Guardado (PROPUESTA):** los fragmentos son recuerdos: lo guardado se conserva, lo no guardado se pierde en un game over (regla vigente).
- **Kernel → Raíz (Decisión del usuario 2026-11-04):** los fragmentos encontrados **se conservan** (como todo recuerdo); los que falten **reaparecen en su secreto en Raíz** (regla de los mensajes aplicada a fragmentos).
- **Final real (Decisión del usuario 2026-11-04):** `msg_6_boss` cuenta como **un mensaje completo** para el final real y está completo con sus 6 fragmentos. `has_all_memories()` se ajusta en la tanda K2.

---

## 5. Jefes en Kernel

### 5.1 Jefes de mundo (Doc + PROPUESTA)

**Decisión del usuario 2026-11-04:** los jefes de mundo usan **solo los números de Kernel ya hechos**, salvo el Nodo Maestro (variantes Kernel y fragmento 6). **Doc:** los seis tienen ya su tabla `laps.2` en `data/bosses/*.json`, validada y con bots en Kernel (ideal, torpe y quieto). **Línea general (PROPUESTA):** cada jefe de Kernel usa **su tabla `laps.2` tal cual** en su arena de siempre (`X-bossk` es solo una fila nueva del hub que carga la misma arena con `lap` 2) y entrega su capa Kernel `boss_w<n>_l2`.

| Jefe | Lo que ya cambia en Kernel (datos) | Añadido (Decisión del usuario 2026-11-04: solo el Nodo Maestro) |
|---|---|---|
| Alerta Mayor | Golpes 3 → 4 por fase, marca 4 → 3 s, cargador 4 → 5 s, pop-ups 2 → 3, compás 2,0 → 2,0/1,6 s | — |
| Autoplay | Golpes 4 → 5, cuenta 5 → 4 s, cabezal que se mueve en la ventana (0,75 tiles/s) | — |
| La Curadora | Golpes 3 → 4, 2 flashes por sesión, ventana a un lado al azar, reflejo 0,5 → 0,4 s | — |
| El Visto | Golpes 3 → 4, 1 señuelo, escudo de 2 capas | — |
| El Vendedor | Golpes 3 → 4, cuenta 15 → 12 s | — |
| Nodo Maestro | Golpes 3 → 4, ventanas 6/5/6 → 5/4/5 s; §5.8 del M6 (3 réplicas, dos copias del Espejo, sector por sesión) **sin hacer** | Hacer el §5.8 del M6; suelta el fragmento 6 (§4.1) |

**Legibilidad:** las cuatro reglas del M6 (§5.2: señal del momento, cuenta atrás de la ventana, pista de Eco repetida hasta el primer acierto) en todos.

### 5.2 Jefe final en Kernel: Isak Optimizado (solo línea general)

- **Doc (decisión de diseño del usuario del 2026-10-15, `preguntas.md`, «Decisiones del 2026-10-15: tres vueltas, hub y guardado», con su corrección del mismo día):** «**Normal:** el jefe final **engaña** al jugador para que sea **él** quien haga el rollback». Es una decisión explícita del usuario registrada en un doc aprobado, así que se mantiene; **cómo** es el engaño no está decidido (PREGUNTA 5). La capa Kernel `boss_w6_l2` se entrega **antes** del rollback (decisión del 2026-10-18, `propuesta-recuerdos.md`).
- **Entrada (Decisión del usuario 2026-11-04):** aparece **desde la Papelera del hub** (§1.6), no por un espejo.
- **PROPUESTA de arquitectura:** `laps.2` en `data/bosses/isak_optimized.json` con `ending: "trick_rollback"` (`BossEnding*` vacío hoy) y entrada `final_boss.entry.by_lap.2` en la Papelera; hasta que se diseñe sigue saliendo «Vuelta sin diseñar (Kernel)» y no hay entrada.
- **PROPUESTA de dificultad** (sobre las fases que se decidan): golpes [3, 4, 3] → [4, 5, 4]; «Recalculando» 1,5 → 1,2 s; huecos entre series −20 %; aturdimiento 2,0 → 1,6 s; enfriamiento de la zona sin señal 4 → 5 s; avisos siempre 9 cuadros.
- **PREGUNTA 5 (sigue abierta):** fases de Kernel (¿las mismas tres con otro orden y otra llave, o fases nuevas?), cómo es el engaño (qué hace Isak creyendo que gana), cómo es la aparición desde la Papelera y qué papel tiene el mensaje recompuesto. **Bloqueado** hasta las ideas del usuario.
- **Después del rollback de Kernel → Raíz:** misma regla (Papelera, vidas conservadas, `lap` 3); su video y su secuencia, fuera de esta propuesta.

---

## 6. Gancho del video de rollback (fin de Caché)

**Decisión del usuario:** «más adelante agregaremos un video del juego haciendo rollback y eco salvando tu info en la papelera. Por el momento dejémoslo así.»

**Dónde se insertará (PROPUESTA):** en `FinalEndingEscape` (paso 22 del M6), **después** de la línea de Eco «Restaurando copia de seguridad…» y **antes** de `GameState.apply_rollback(ROLLBACK_FINAL_BOSS)` y del fundido al hub:

1. Escape (hecho) → 2. **`RollbackCinematic.play(lap_from = 1)`** (nuevo, pequeño) → 3. rollback de fin de vuelta (hecho) → 4. llegada al hub de Kernel con la Papelera llena (hecho), que el video habrá enseñado a llenarse.

- **Datos:** `final_boss.cinematic.by_lap.1` en `data/hub.json` (o en `isak_optimized.json`) con `video: ""` (ruta a `res://assets/video/rollback_cache.ogv` cuando exista; Godot reproduce Ogg Theora con `VideoStreamPlayer`), `skippable_after_first: true` y `audio_id`.
- **Sin archivo o con ruta vacía: se salta sin error** (comportamiento actual; regla de «archivo ausente = silencio» del audio). Prueba GUT de los dos casos.
- El paso del rollback de Kernel → Raíz deja el mismo gancho con `by_lap.2`.

---

## 7. Preguntas para el usuario (respondidas el 2026-11-04)

Queda abierta solo la parte de la **PREGUNTA 5** que el usuario reservó para sus ideas (fases, engaño, aparición desde la Papelera y papel del mensaje recompuesto).


1. **Mapas de Kernel: ¿remezcla de los de Caché o mapas nuevos?** Recomendación: **remezcla** (§2.1): cada nivel cambia una ruta, añade copias y 1-2 componentes; cuesta ≈ un tercio y todo lo hecho (validador, bots) sirve.
   - **Decisión del usuario 2026-11-04:** remezclar los mapas de Caché (no mapas nuevos).
2. **Fragmentos: ¿6, uno por mundo (5 en secretos opcionales y el 6.º lo suelta el Nodo Maestro de Kernel)?** Recomendación: **sí** (§4.1); la carpeta «extraña» que late más fuerte es la pista.
   - **Decisión del usuario 2026-11-04:** sí: 6 fragmentos, 5 en secretos opcionales «Sector dañado» y el 6.º lo suelta el Nodo Maestro de Kernel.
3. **¿Los fragmentos se leen por partes o solo el mensaje entero?** Recomendación: **solo entero** (las fichas de fragmento salen tapadas), para mantener la incógnita hasta reunirlos.
   - **Decisión del usuario 2026-11-04:** el mensaje solo se lee entero (fichas tapadas hasta reunirlos).
4. **Final real: ¿`msg_6_boss` cuenta como un mensaje completo (con sus 6 fragmentos) y los fragmentos se conservan de Kernel a Raíz?** Recomendación: **sí a las dos**; los que falten reaparecen en Raíz.
   - **Decisión del usuario 2026-11-04:** sí a ambas: `msg_6_boss` cuenta como un mensaje completo para el final real y los fragmentos se conservan de Kernel a Raíz; los que falten reaparecen en Raíz.
5. **Jefe final en Kernel: fases, el engaño, la entrada y qué hace el mensaje recompuesto.** Recomendación provisional para no bloquear: entrada por el **espejo recompuesto** en M3 tras `6-bossk` y fases de Caché con el perfil de §5.2 hasta que des tus ideas; el mensaje recompuesto, sin efecto en el combate.
   - **Decisión del usuario 2026-11-04:** «el final boss aparece ahora desde la papelera»: en Kernel Isak Optimizado aparece desde la Papelera del hub (no por un espejo); sustituye la propuesta del espejo recompuesto. **Sus fases, el engaño, cómo es la aparición y el papel del mensaje recompuesto siguen siendo PREGUNTA**, pendientes de ideas del usuario.
6. **Jefes de mundo en Kernel: ¿solo los números que ya tienen o una pieza nueva cada uno?** Recomendación: **solo los números** (ya validados) salvo el Nodo Maestro, que hace su §5.8 y suelta el fragmento 6.
   - **Decisión del usuario 2026-11-04:** de acuerdo: solo los números de Kernel ya hechos, salvo el Nodo Maestro (variantes Kernel y fragmento 6).
7. **Carpetas: ¿el glitch se calma al terminar el mundo en Kernel o se queda siempre?** Recomendación: se calma («Estable») con el jefe de Kernel vencido **y** el fragmento del mundo encontrado; así la carpeta sigue avisando si falta el fragmento.
   - **Decisión del usuario 2026-11-04:** sí: el glitch de una carpeta se calma al vencer su jefe de Kernel y encontrar su fragmento.
8. **¿El Ocultarte (Pulso 4) cuenta como «habilidad nueva»?** Recomendación: **no**; es una mejora de Calc ya aprobada e implementada (2026-10-17) y los cinco niveles 4 se quedan como están.
   - **Decisión del usuario 2026-11-04:** no: el Ocultarte (Pulso 4) no es habilidad nueva.

---

## 8. Plan de implementación

Pasos pequeños, como en los Mundos 2-6. Cada paso termina con **las pruebas focalizadas de lo que toca en verde** (la suite completa solo si el usuario la pide) y `graphify update .`. Arte por script. Textos propuestos. Un commit local por paso, sin push (`git add` por ruta), mensaje «Kernel, paso N: …» con la línea de coautoría. Avance y desvíos en §8.1 (vacía hasta empezar).

### Tanda K0: base de la vuelta (sin contenido de juego)

| Paso | Qué | Archivos probables | Terminado cuando | Tamaño |
|---|---|---|---|---|
| 0 | Respuestas del usuario volcadas en este documento | `docs/propuesta-kernel.md` | §7 respondida (hecho el 2026-11-04) | S |
| 1 | **Hub por vuelta:** subniveles `laps: [2]` con sufijo `k`, `unlocked_by_lap`, `base_level`, `room.pieces` con `lit_by_lap`, candado de M6 por capa Kernel | `data/hub.json`, `scripts/hub/hub_worlds.gd`, `tests/test_hub_worlds_kernel.gd` | GUT: en Kernel M1 disponible tras la Papelera y M2-M6 bloqueadas; cada `X-bossk` abre el siguiente; Caché sin cambios | M |
| 2 | **Carpetas «desactivada / extraña / estable»** (sombreador `folder_glitch`, icono gris, «Sin señal», título con «▒») y la escena de llegada (§1.2) | `scripts/hub/folder_station.gd`, `shaders/folder_glitch.gdshader`, `tools/gen_hub_objects.py`, `data/hub.json` (`kernel_intro`), `tests/test_hub_kernel_folders.gd` | GUT de los tres estados y de «Reducir efectos»; capturas | M |
| 3 | **Generador de niveles por vuelta** (`tools/build_lap_level.py`: base + parche + `data/lap_profiles.json` → `<id>k.json`, `--check` en la suite) y `relay_receiver.fails` | `tools/build_lap_level.py`, `data/lap_profiles.json`, `tests/test_build_lap_level.py` | Un parche vacío da el nivel de Caché con el perfil aplicado; `--check` detecta desfases | M-L |
| 4 | **Validador y bots por vuelta** (kit completo, mejoras 1, `--access-cap --lap 2`, catálogos unidos, negativo de componente) | `tools/validate_level.py`, `tools/level_plan.py`, `tests/test_kernel_validator.py` | Salidas de Caché idénticas byte a byte; negativos fallan | M-L |
| 5 | **Aspecto Kernel** (`lap_look: "kernel"`: capa `KernelGlitch`, carteles con «▒») | `scripts/levels/kernel_glitch.gd`, `tools/build_level.py` | GUT; sin rojo nuevo; contraste medido | S-M |
| 6 | **Gancho del video** (`RollbackCinematic`, `cinematic.by_lap`) | `scripts/bosses/final_phases/final_ending_escape.gd`, `scripts/ui/rollback_cinematic.gd`, `tests/test_rollback_cinematic.gd` | Sin archivo se salta; con un `.ogv` de prueba se reproduce y luego llega a Kernel | S |

### Tanda K1: Mundo 1 en Kernel (y prueba temprana)

| Paso | Qué | Terminado cuando | Tamaño |
|---|---|---|---|
| 7 | **1-1k** (parche: receptor que falla, desvío con dash, muro «Cargando más…», Copias de Notificación, Comentarista, Sticker, «Sector dañado» sin fragmento aún) | Valida en el 40-55 % del objetivo; bot del 1-1 en Kernel código 0 | M |
| 8 | **1-2k** (marco pequeño, persiana) | Valida; bot vertical código 0 | M |
| 9 | **1-3k** (estanterías al compás, tramo a oscuras) | Valida; bot del 1-3 código 0 | M |
| 10 | **Fila `1-bossk`**, capa `boss_w1_l2`, pieza nítida, M2 disponible | GUT del flujo; bot del jefe `--lap 2` código 0 | S |
| 11 | **Prueba del usuario** del Mundo 1 en Kernel (dificultad, carpetas, glitch) | Probado (o saltado) y cambios hechos | S-M |

### Tanda K2: fragmentos

| Paso | Qué | Terminado cuando | Tamaño |
|---|---|---|---|
| 12 | Datos de fragmentos (`fragment_of`), `get_fragment_progress`, estados `partial` / `complete`, validador de recuerdos | `tools/validate_memories.py` en verde; GUT de estados y guardado | M |
| 13 | `memory_pickup` `skin: "fragment"`, señal del borde, carpeta que late más fuerte, «- Fragmento ?/✓», fichas tapadas en Notas | GUT; capturas | M |
| 14 | Fragmento 1 en el 1-1k y secuencia de reunión (con texto vacío: contenido pendiente) | Valida; GUT de la reunión con 6 fragmentos simulados | S-M |

### Tandas K3-K7: Mundos 2-6 en Kernel (un mundo por tanda)

Cada tanda: **tres niveles** (parche + validación + bot de su mundo con `--lap 2`), su **fragmento**, la **fila del jefe** con su capa Kernel y su pieza, y el desbloqueo del mundo siguiente.

| Pasos | Mundo | Notas | Tamaño por tanda |
|---|---|---|---|
| 15-18 | M2 (2-1k, 2-2k con el fragmento 2, 2-3k, `2-bossk`) | Scroll +15 % con su margen | L |
| 19-22 | M3 (3-1k, 3-2k, 3-3k con el fragmento 3, `3-bossk`) | M4 sin acertijo | L |
| 23 | **Prueba del usuario** de los Mundos 2-3 en Kernel | Probado (o saltado) | S |
| 24-27 | M4 (4-1k con el fragmento 4, 4-2k, 4-3k, `4-bossk`) | Ola +15 % | L |
| 28-31 | M5 (5-1k, 5-2k con el fragmento 5, 5-3k, `5-bossk`) | Economía de Calc medida (¿alcanza para los niveles 4?) | L |
| 32 | M6 (6-1k, 6-2k, 6-3k, `6-bossk` con el §5.8 del Nodo Maestro y el fragmento 6) | Paso grande; puede dividirse | XL |

### Tanda K8: cierre

| Paso | Qué | Terminado cuando | Tamaño |
|---|---|---|---|
| 33 | **Jefe final en Kernel**: entrada **por la Papelera del hub** (Decisión del usuario 2026-11-04; `final_boss.entry.by_lap.2` → `papelera`, tras `6-bossk`). **Fases, engaño y aparición bloqueados** hasta la PREGUNTA 5; hasta entonces, «Vuelta sin diseñar» y sin entrada | Diseño del usuario volcado y su propio plan | — |
| 34 | Pruebas de conjunto (Caché idéntico, negativos por mundo, fragmentos y rollbacks), capturas `assets/levels_preview/<id>k/`, docs (`05-hub.md`, `CLAUDE.md`, `INDEX.md`, `preguntas.md`) y lista de revisión | En verde (suite completa solo si el usuario la pide) | S-M |

**Orden:** 0 → 1, 3 y 6 a la vez → 2, 4 y 5 → K1 (7-10) → **11 (el usuario prueba)** → K2 (12-14) → K3-K4 → **23 (el usuario prueba)** → K5-K7 → 34. El 33 entra cuando el usuario dé sus ideas.

**AutoSprite: 0 créditos** (carpetas, glitch, fragmento y aspecto Kernel por script o sombreador; las copias y los enemigos ya tienen arte). Saldo **163**. Si al probar se quiere algo de arte (p. ej. una carpeta rota dibujada), se pedirá permiso con el total antes.

**Tamaño relativo:** sin habilidades ni mecánicas nuevas (solo `relay_receiver.fails` y el aspecto), pero **18 niveles y 6 jefes remezclados**, el **sistema de vueltas en datos** (hub, generador, validador) y los **fragmentos** → **≈ 150-200 %** del Mundo 1, la mayor parte en las tandas K3-K7, que son repetitivas y paralelizables por mundo.

### 8.1 Avance y desvíos

**Alcance (Decisión del usuario 2026-11-04, «lets make 1 to 6 on kernel later we see the final boss trick to rollback»):** primero Kernel de los Mundos 1-6 completos (niveles, jefes de mundo con sus números Kernel, Nodo Maestro Kernel con el fragmento 6, fragmentos, carpetas, Calc nivel 4); el jefe final de Kernel (entrada desde la Papelera, fases y engaño) queda para después (paso 33, bloqueado).

**Tanda K0 hecha (2026-11-04, pasos 0-6).** Pruebas: `tests/test_hub_worlds_kernel.gd`, `tests/test_hub_kernel_folders.gd`, `tests/test_receiver_fails.gd`, `tests/test_kernel_glitch.gd`, `tests/test_rollback_cinematic.gd`, `tests/test_build_lap_level.py` y `tests/test_kernel_validator.py`, más las de Caché afectadas (hub, recuerdos, rollback del jefe final, Papelera) en verde. **Caché sin cambios:** las 68 salidas `tools/validate_level.py --json` de `data/levels/*.json` y sus códigos, idénticos byte a byte antes y después; `build_level.py --check` al día.

- **Paso 1 (hub por vuelta):** filas `1-1k` … `6-bossk` en `data/hub.json` con `laps: [2]`, `base_level` y `playable: false` hasta que exista su nivel; `unlocked_by_lap` y `lock_slots_by_lap` (candado de M6 con `boss_w1_l2` … `boss_w5_l2`); `HubWorlds.unlocked_by`, `lock_slots`, `base_level`. El desbloqueo de un mundo solo mira los subniveles de la vuelta actual. **Desvío:** sin `lit_by_lap` en `room.pieces`: `folder_state` ya es por vuelta, así que en Kernel las piezas se apagan y cada mundo de Kernel terminado enciende la suya sin datos nuevos (el barrido «nítido» va con la fila de cada jefe, pasos 10 y siguientes).
- **Paso 2 (carpetas y llegada):** `HubWorlds.kernel_look` (desactivada / extraña / estable), sombreador `assets/shaders/folder_glitch.gdshader` (franja desplazada, aberración, ruido de bloques del color del Debug en la miniatura, negativo; con «Reducir efectos», solo parpadeo suave), «Sin señal» + «Completa el mundo anterior», título del panel con dos «▒» (`HubWorlds.panel_title`), `folders.kernel_glitch` en `data/hub.json`. Llegada (`KernelIntro`, `kernel_intro` de `data/hub.json`): al recuperar la Papelera en Kernel, una vez (`seen_notices`), ráfaga de 1 s en M1 y las líneas propuestas de Eco y de Calc. Las filas de Kernel muestran el número de siempre («1-1 Bandeja de entrada», sin la «k»). Capturas: `$GODOT --fixed-fps 60 --path . -s tools/render_hub_kernel.gd -- <carpeta>` (con ventana; copia en `docs/capturas/kernel-hub-2026-11-04/`). **Desvío:** hasta la tanda K2 no hay datos de fragmentos: una carpeta pasa a «estable» con su jefe de Kernel vencido (`is_fragment_pending` es falso mientras `msg_6_boss_f<n>` no exista en `data/memories.json`).
- **Paso 3 (generador):** `tools/build_lap_level.py` (base + perfil + parche `data/levels/kernel/<id>k.patch.json` → `data/levels/<id>k.json`; `--check` en la suite; `--base` para un parche vacío) y `data/lap_profiles.json`. El perfil se aplica **solo al contenido del base**; lo que el parche añade o cambia va tal cual. **Desvíos:** (a) suelos (`floor`) para que el −10 % / −15 % no rompa las reglas del validador (compás del M1 ≥ 2,0 s, túnel ≥ 1,4 s, banner ≥ 3,0 s) y acotado a `level_params`; (b) el perfil quita el encuentro con Eco (en Kernel ya es conocido; con el pulso de serie el esquema lo rechaza); (c) `fails` va en `receiver` (el receptor del 2a del 1-1 es un `receiver`, no un `relay_receiver`): el pulso da una chispa gris y el puente no se extiende.
- **Paso 4 (validador):** catálogos unidos en Kernel (`level_catalog.catalog_world`: todos los mundos, gana el más alto, como desde el Mundo 3), Calc y la Linterna conocidas de serie (`allies_known` del perfil), `--without <habilidad>` (sin la habilidad ni quien la da: el negativo de un componente), `--access-cap` con la `lap` del nivel (tope 4), el receptor que falla no abre su puente; el esquema acepta `lap`, `base_level` y `lap_look`, y los mensajes de secreto miran `base_level`. **Hallazgo para la tanda K1:** un nivel de Caché sin remezclar ya valida en Kernel con el kit completo, pero muchos puentes y piezas dejan de ser obligatorios y el 1-2k sin parche **falla** (el secreto del Spam se alcanza sin el Debug): los parches de K1 tienen que cerrar esos atajos.
- **Paso 5 (aspecto):** capa `KernelGlitch` (`scripts/levels/kernel_glitch.gd`; la pone `tools/build_level.py` con `lap_look: "kernel"`, encima del fondo y detrás de los tiles; ráfagas de franjas de 1 px gris azulado, nunca rojo; `kernel_look` del perfil) y carteles con una letra «▒» (`sign_glitch` del perfil: hoy solo `feed_sign`, los únicos carteles con texto; el M1 no tiene). **Desvíos:** el glifo «▒» no existía en la fuente y se añadió (`tools/gen_text_font.py`); los bordes de plataforma que «saltan» 1 px al pisarlas **no se han hecho** (solo estético; pendiente, se decide en la prueba del paso 11).
**Tanda K1 hecha (2026-11-04, pasos 7-10; el 11 es la prueba del usuario).** Los cuatro niveles validan sin avisos, el bot los completa sin golpes ni muertes y se juegan desde la carpeta M1 en Kernel; M2 se abre al vencer `1-bossk`. Pruebas: `tests/test_kernel_world1.py` (generados al día, sin avisos, negativos de cada componente con `--without` o sin la Linterna), `tests/test_kernel_bot.gd`, `tests/test_kernel_boss.gd`, `tests/test_build_lap_level.py`, `tests/test_kernel_validator.py` y las del hub de K0 al día. **Caché sin cambios:** las 68 salidas `--json` y sus códigos, idénticas byte a byte. Bot nuevo `tools/kernel_bot.gd` (lanzador `tools/play_kernel_bot.gd -- --level 1-1k|1-2k|1-3k`, sobre el de La Nube; progreso de quien llega a Kernel) y `tools/play_boss_bot.gd -- --kernel` para `1-bossk`. Capturas en `assets/levels_preview/1-1k/`, `1-2k/` y `1-3k/`. Atajo para probar: `$GODOT --path . -- --start-level=hub --kernel-test` (build de depuración; guardado aparte `user://kernel_test_save.json`, Caché completo con todo el kit y 150 puntos, rollback de fin de vuelta: Papelera llena). Objetivos de duración (todos fuera del «Caché +10 %»: el 40-55 % del camino manda, y sin el acertijo del chip ni el de Calc los caminos de Kernel son cortos): 1-1k 200 s (camino 99,6 s, bot 106 s), 1-2k 210 s (camino 92 s, bot 94 s), 1-3k 200 s (camino 88 s, bot 86 s); `1-bossk` 67 s (tabla `laps.2`, perfil ideal).

- **Paso 7 (1-1k):** receptor del 2a con `fails` y foso de 3 tiles (Deslizar); el 2b pierde sus dos puentes y receptores (con el kit completo eran opcionales): sus fosos se cruzan con salto + dash aéreo desde el escalón; la sala del láser pierde el receptor del suelo y `puente_laser_1` (dos repisas de una vía), y el chip del láser y su línea (inertes); muro «Cargando más…» bajo una columna de terreno en el 3c (3 golpes al suelo); dos Copias de Notificación, Comentarista (vida 3) y Sticker (×1,15); «Sector dañado» (1 punto) en una sala de 1 tile de alto tras un marco pequeño en el 3c (Comprimir), **sin fragmento** (tanda K2). **Desvíos:** el generador referencia objetos sin id por posición (`tipo@x,y`); el esquema acepta copias optimizadas en Kernel; el validador no exige el puente de un receptor que falla (y lo explica); `requires_abilities` no sirve en Kernel (el kit ya trae la habilidad): el negativo es `--without`.
- **Paso 8 (1-2k):** atajo de la columna 26 del piso 1 tapado; el acertijo del chip del Debug sale (lector, receptor enlazado, puente, anuncio, pop-up y chip: inertes con el Debug obtenido) y queda una repisa fija; el paso del pozo al Correo es un marco pequeño (el camino lo cruza con el Filo); el Spam vuelve a exigir el Debug (pared con glitch visible solo con el Debug delante de su repisa: cierra el atajo que vio K0); persiana de pared en el piso 4 (Embestida); sin el puente del 3c; dos Copias de Notificación; cargadores nuevos en los pisos 3 y 4. **Desvíos:** con Deslizar y el Filo los recordatorios se cruzan sin Posponer: `snooze_required` vacío y `laser_required` falso; se quita la repisa de la fila 45 (columnas 14-15), donde aterrizaba el salto que esquiva el banner del piso 2.
- **Paso 9 (1-3k):** estantería de saldos sola en su grupo en el túnel bajo del Tramo 3 (Sismo); 4a del túnel de alarmas a oscuras (`dark_zone`) con un foso de pinchos de 7 tiles que solo cruzan los pasos en tinta (Linterna); dos Copias de Notificación y un Sticker; cargador a la salida del túnel. **Desvíos:** la estantería no va «al compás» del Tramo 2 (el plan con tiempo de banners y metrónomo no exporta los combos); las plataformas que parpadean se quedan (sin la primera el secreto «Excepciones», sin dash, no se alcanza) y las dos altas pasan a 0,65 de su ciclo; el túnel pierde las dos campanas sobre el foso y sus **tres banners con compás** (con el kit completo el camino solo los cruzaba con la invulnerabilidad del Filo a 0,1 s de margen y el bot no lo reproducía; con margen 0,25 no hay camino). En el validador, la Linterna de serie de Kernel ya cuenta al bajar los pasos en tinta, y en Kernel no se exigen el interruptor de una habilidad que ya se tiene ni las Burbujas (Deslizar las cruza). El bot se pone en compás con el reloj del túnel del camino desde sitios seguros.
- **Paso 10 (`1-bossk`):** la arena `1-boss` con lap 2 (el generador no aplica el perfil a las arenas: los números son la tabla `laps.2`); entrega `boss_w1_l2`, completa la carpeta M1 en Kernel, abre M2 y la pieza del Mundo 1 se enciende con un **barrido nítido** (`assets/shaders/piece_sharpen.gdshader`, `room.piece_sharpen` de `data/hub.json`, desde la vuelta 2). Sin capturas propias de la arena (las de Caché sirven: es la misma).
- **Pendiente para el paso 11 / K2:** ~~el fragmento `msg_6_boss_f1` en el «Sector dañado» del 1-1k (paso 14)~~ (hecho en K2); bordes de plataforma que «saltan» (paso 5); textos y dificultad a revisar jugando.
- **Paso 6 (video):** `RollbackCinematic` (`scripts/ui/rollback_cinematic.gd`) y `final_boss.cinematic.by_lap` (1 y 2, sin video). **Desvío:** el gancho está en `LevelRunner` (tras el fundido del escape y antes de `apply_rollback`), no dentro de `FinalEndingEscape`: mismo orden, y así no se toca el escape. `skippable_after_first` cuenta por sesión (no se guarda). Video de prueba de 1 s generado con el escritor de video de Godot (`tools/make_test_video.gd` → `tests/fixtures/rollback_test.ogv`).

**Tanda K2 hecha (2026-11-04, pasos 12-14).** Pruebas: `tests/test_memory_fragments.gd` (estados y guardado), `tests/test_memory_fragment_ui.gd` (objeto, borde, aviso, Notas y carpetas), `tests/test_fragment_reunion.gd` (fragmento 1 en el 1-1k, carpeta M1 y reunión), `tests/test_memories.py` (clase `Fragments`), más las de hub, recuerdos/Notas, rollback del jefe final y Kernel (`test_kernel_world1.py`, `test_kernel_bot.gd`, `test_kernel_boss.gd`) en verde. **Caché sin cambios:** las 68 salidas `--json` y sus códigos, idénticas byte a byte; `has_all_memories()` en Caché da lo mismo que antes (el sellado obtenido cubre sus fragmentos). Capturas: `$GODOT --fixed-fps 60 --path . -s tools/render_kernel_fragments.gd -- <carpeta>` (con ventana; copia en `docs/capturas/kernel-fragmentos-2026-11-04/`).

- **Paso 12 (datos y estados):** `kind: "fragment"` en `data/memories.json` (`fragment_of: "msg_6_boss"`, `level` del subnivel de Kernel —`1-1k`, `2-2k`, `3-3k`, `4-1k`, `5-2k`— con su `secret` «Sector dañado», y `6-bossk` sin `secret`: lo suelta el Nodo Maestro de Kernel; `first_lap: 2`; `text` vacío). `MemoryCatalog.fragments_of` / `fragment_of` / `fragment_for_level`; `GameState.get_fragment_progress` y `get_message_state` (`none` / `sealed` / `lost` / `partial` / `complete`, **calculado**: sin campo nuevo en el guardado). `has_all_memories()` y `real_ending_missing()`: `msg_6_boss` cuenta como **un** mensaje, cubierto si está obtenido (sellado, Caché) o si están sus 6 fragmentos; cada fragmento queda cubierto por su mensaje. Los fragmentos son recuerdos: guardado, game over y rollbacks como siempre (Kernel → Raíz los conserva; los que faltan siguen ofreciéndose en Raíz porque `is_reached` con `first_lap` 2 vale en la vuelta 3). Validadores: `tools/validate_memories.py` (fragmento: `fragment_of` de un sellado, nivel «W-Nk» / «W-bossk», secreto y `memory_pickup` en **su propio** nivel de Kernel, no en el base) y el esquema de niveles. **Desvíos:** `complete_title` / `complete_text` del sellado para «Mensaje recompuesto»; el texto es un **placeholder** «(Contenido pendiente: por escribir.)» hasta que el usuario lo escriba.
- **Paso 13 (juego, Notas y carpetas):** el `memory_pickup` de un fragmento cambia de aspecto solo (por el `kind` del recuerdo; **desvío:** sin param `skin`): trozo de sobre con el borde roto y el sello partido que glitchea (`tools/gen_memory_fragment.py`, `--check`; sin rojo ni ámbar). Eco **no lo ve**: fuera de la ayuda con Q (y `help_id: ""` en el nivel). Señal del borde (`FragmentEdgeGlitch`, `memory_pickup.fragment.edge` de `data/world1_objects.json`): franjas gris azulado y cian en los cuatro bordes a menos de 10 tiles, más fuertes al acercarse; con «Reducir efectos», tenues y sin parpadeo. Aviso del sistema «Fragmento recuperado: ???.» / «Fragmentos: n/6. Guarda en Notas para conservarlo.» (más abajo que el de los mensajes: arriba habla Isak) y, la primera vez (`seen_notices` `fragment_first`), Isak: «Esto… es lo que se llevó Eco.». Carpeta: ya latía más fuerte con el fragmento pendiente (K0); la fila del subnivel suma « - Fragmento ?» / « - Fragmento 1/1» (**desvío:** «1/1» en vez de «✓», que la fuente no tiene) y el fragmento cuenta para el check del mundo. Notas, carpeta de La Nube: fila «Mensaje perdido · Fragmentos: n/6» (no se abre: «Reúne sus fragmentos para leerlo»), sección «Fragmentos» con una ficha **tapada** por fragmento recogido («▒▒▒ ▒▒▒▒▒ ▒▒…») y, con los seis, «Mensaje recompuesto» que se lee entero. **No hecho:** la línea de Eco «Ahí no hay nada, {apodo}.» con Isak quieto junto al secreto (§4.2, opcional; se decide en la prueba).
- **Paso 14 (fragmento 1 y reunión):** `msg_6_boss_f1` en el «Sector dañado» del 1-1k (`fragmento_1`, celda 202, 9, recompensa `["attention_points", "memory"]`); el validador lo da por opcional y alcanzable (solo comprimido); el camino y el bot no cambian. La carpeta M1 de Kernel pasa a **estable** solo con `1-bossk` vencido **y** el fragmento. Reunión (`FragmentReunion`, `fragment_reunion` de `data/hub.json`; textos y tiempos propuestos): la primera llegada al hub con los 6 fragmentos (después de Notas si toca y antes del encuentro con Calc): pausa, los trozos vuelan de Notas al centro de la página 1, se juntan en el sobre entero, Eco (atenuado) «Déjame guardarlo por ti, {apodo}. Como siempre.» / «Sin cobertura.», el sobre se desvanece; una sola vez (`seen_notices` `msg_6_boss_rebuilt`); sin menú de pausa mientras dura. Qué provoca en la historia sigue en la PREGUNTA 5.
- **Mantenimiento:** `tools/render_hub_kernel.gd.uid` commiteado; los bots de Caché que usan `tools/tower_bot.gd` (el arreglo del puente con varios receptores de K1), corridos uno a uno con sus pruebas GUT (`test_tower_bot`, `test_dnd_bot`, `test_feed_bot`, `test_gallery_bot`, `test_chat_bot`, `test_mall_bot`, `test_cloud_bot`): todos completan como antes. Solo `test_gallery_bot` (3-3) fallaba, y no por K1: desde el arreglo del 3-3 del 2026-11-03 (`d1ead298`) el camino ya no aturde al Reflejo falso y la prueba seguía exigiendo esa línea; se quitó la línea de la prueba (sin tocar el nivel ni el bot).

**Tanda K3 hecha (2026-11-05, pasos 15-18).** Los cuatro niveles del Mundo 2 en Kernel validan sin avisos, el bot los completa sin golpes ni muertes ni contactos con el borde del scroll y se juegan desde la carpeta M2 en Kernel; vencer `2-bossk` abre M3 en Kernel y la carpeta M2 se calma con `2-bossk` y el fragmento 2. Pruebas: `tests/test_kernel_world2.py` (generados al día, sin avisos, negativos de cada componente, piezas de la remezcla, reglas del perfil, inversión antes que en Caché y fragmento con el Debug), `tests/test_kernel_world2_fragment.gd` (fragmento 2 en el 2-2k y carpeta M2), `tests/test_kernel_bot.gd` (los seis niveles de Kernel), `tests/test_kernel_boss.gd` (`1-bossk` y `2-bossk`), `tests/test_build_lap_level.py` (`set_path`), `tests/test_hub_worlds_kernel.gd`, `tests/test_autoplay_bot.gd` y las de K1-K2 en verde. **Caché sin cambios:** las 68 salidas `--json` y sus códigos, idénticas byte a byte. Objetivos y duraciones (camino del validador / bot): 2-1k 260 s (118,3 / 118,9 s, 46 %), 2-2k 396 s (209,7 / 209,0 s, 53 %), 2-3k 462 s (214,1 / 214,4 s, 46 %); `2-bossk` 128,4 s (perfil ideal, tabla `laps.2`). Capturas en `assets/levels_preview/2-1k/`, `2-2k/` y `2-3k/`.

- **Perfil (Mundo 2):** vida +1 de los videos en autoplay y los Comentaristas del base (2 → 3) y scroll +15 % (ya estaba). **Desvío:** el compás de las Historias no baja un 10 %: con −10 % el bot espera dentro de las salas del enjambre lo bastante para que los clones le den.
- **Generador:** `set_path` en los parches (un valor anidado ya existente, p. ej. `scroll/reverses/0/trigger`, después del perfil; el resto de la sección conserva lo escalado).
- **Paso 15 (2-1k):** la Pausa (parada `sync_1`) se cierra con una pared en la columna 8 y solo se sigue por un marco pequeño (Comprimir, `--without compress` falla); un nodo de servidor (columna 16, filas 32-34) tapa la salida del bucle (pulso o golpe; `--without pulse,ground_pound` falla), con un tile macizo encima y la tarjeta de su izquierda maciza para que no se rodee por debajo con un Filo; segunda salida falsa del bucle: dos pares de tarjetas ocultas a la izquierda de la banda. Copia de Feed (ola) en el Tramo 1 y punto rojo (vida 3, ×1,15) en el Tramo 4. **Desvío:** objetivo 260 s (no 330): con el scroll +15 % el camino dura 118 s.
- **Paso 16 (2-2k):** sin el reproductor (inerte con el golpe obtenido); ranura de precios sobre un foso de 4 tiles en el pasillo largo del Tramo 1 (Filo; `--without combo` falla) y persiana de pared a la salida de la segunda sala del enjambre (Embestida), sobre una tarjeta maciza (la caída de la Embestida necesita suelo); Copia de Feed (ola) en el Tramo 4 y Ladrón de likes (vida 3, ×1,15) en el pasillo; los dos videos de rayo del bucle arrancan 3 tiles antes de la vista (`pre_trigger_tiles`: con el scroll +15 % el bot llegaba con el video aún parado y el rayo le daba). «Sector dañado» bajo la sala del reproductor (filas 150-154) tras una frágil oculta del suelo (Debug + golpe al suelo; `--without debug`: no se alcanza) con 1 punto y `msg_6_boss_f2`; se vuelve por una escalera de una vía y el scroll aún no ha arrancado (no es una sala sellada bajo el scroll). **Desvío:** la sala del reproductor no se cierra (sin el reproductor no aporta y, cerrada, sería la trampa prohibida); el cambio de ruta es la ranura.
- **Paso 17 (2-3k):** la inversión la arma la caída por la frágil del primer piso de la bajada (fila 103, antes que en Caché; en el primer piso mismo el borde de arriba quedaba a 1,1 tiles, mínimo 2); la Pausa se cierra con un nodo de sesión (columna 14) y el interruptor Modo Avión a 3 tiles (`--without pulse` falla), con el suelo de la derecha macizo; tramo a oscuras en el Tramo 4 con pasos en tinta (Linterna; `--allies calc` falla) y una frágil fuera de la vertical de los pasos (una frágil que se pisa es maciza y no deja estar de pie debajo). Copia de Feed de ola corta (3 tiles) junto a la pared del Tramo 1 (con la de 8 su fase, distinta de la de `video_rafagas`, cortaba la subida).
- **Paso 18 (`2-bossk`):** la arena `2-boss` con lap 2 (tabla `laps.2`), fila jugable tras el 2-3k; entrega `boss_w2_l2`, completa la carpeta M2 en Kernel, abre M3 y la pieza del Mundo 2 se enciende nítida. Bot: `tools/play_boss_bot.gd -- --boss autoplay --kernel`. **Arreglo:** `test_autoplay_bot` con `--lap 2` fallaba desde K0 (M3 ya no lo abre `2-boss` en Kernel): con `--lap 2` sin `--kernel` solo se comprueban los números.
- **Bot de Kernel en el Mundo 2** (`tools/kernel_bot.gd`, sobre la cadena de La Nube, que no es la del feed): lo del bot del feed (rayos de los videos normales en la fase del camino, compás de las Historias por su reloj propio, defensa del enjambre —también a los clones que se despiertan junto a Isak, y sin pulsos que retrasen un despegue—, golpe al suelo con su arrimo, terminal con cuenta, 0 repeticiones del bucle), los pasos que salta una Embestida que aterriza más adelante, el par comprimir / recuperar el tamaño en la misma celda como espera y el dash aéreo con salto en el sitio.

**Tanda K4 hecha (2026-11-05, pasos 19-22; el 23 es la prueba del usuario de los Mundos 2-3).** Los cuatro niveles del Mundo 3 en Kernel validan sin errores ni avisos, el bot de Kernel los completa sin golpes ni muertes y se juegan desde la carpeta M3 en Kernel; vencer `3-bossk` abre M4 en Kernel (sin acertijo: el upgrade del hub se conserva) y la carpeta M3 se calma con `3-bossk` y el fragmento 3. Pruebas: `tests/test_kernel_world3.py` (generados al día, sin avisos, negativos de cada componente, el nodo de sesión sin su interruptor, reglas del perfil, la puerta de más, «Recortar» fuera y el fragmento con el láser), `tests/test_kernel_world3_fragment.gd` (fragmento 3 en el 3-3k, carpeta M3 y M4), `tests/test_kernel_bot.gd` (los nueve niveles de Kernel), `tests/test_kernel_boss.gd` (`1-bossk`, `2-bossk` y `3-bossk`), `tests/test_curator_bot.gd`, `tests/test_hub_worlds_kernel.gd` y `tests/test_hub_kernel_folders.gd` en verde. **Caché sin cambios:** las 68 salidas `--json` y sus códigos, idénticas byte a byte (comparadas contra un `git worktree` de antes de la tanda). Objetivos y duraciones (camino del validador / bot): 3-1k 160 s (77,2 / 77,6 s, 48 %), 3-2k 180 s (87,9 / 89,8 s, 50 %), 3-3k 280 s (129,8 / 135,1 s, 48 %); `3-bossk` 149,2 s (perfil ideal, tabla `laps.2`). Capturas en `assets/levels_preview/3-1k/`, `3-2k/` y `3-3k/`.

- **Perfil (Mundo 3):** vida +1 de los Influencer bot y los Ladrones de likes del base (2 → 3) y Ladrones ×1,15 (`chase_speed_px_s`; el Ladrón no tiene velocidad de patrulla por instancia). Los niveles de K1-K3 no cambian (el Ladrón del 2-2k lo añade su parche).
- **Paso 19 (3-1k):** la subida del Tramo 3 queda tapada por una estantería de saldos sola en su grupo bajo una columna de terreno (124, ante las plataformas inversas y la ♥15; Sismo, `--without combo` falla) y un muro «Cargando más…» bajo otra columna en el Tramo 2 (112; `--without ground_pound` falla). Copia de Vitrina al pie del bloque del Tramo 3, Fantasma tras el bloque B y Oferta en la orilla del Tramo 4. El secreto A pierde `requires_abilities` (en Kernel el kit ya trae Comprimir: daba un aviso). **Desvíos:** «una vitrina baja tapada» es la propia estantería (cambio de ruta = componente, como la ranura del 2-2k); la estantería no va junto a la ♥15: allí el camino hacía el Sismo, iba a por likes y llegaba a los 27 s (vuelve a los 13 s); el muro va antes que la estantería para que cada negativo pare en su pieza.
- **Paso 20 (3-2k):** sin «Recortar» (inerte con Comprimir obtenido); la galería comprimida del Tramo 1 se acorta a 4 tiles (columna 51 abierta: con el kit el camino la cruzaba con un Filo y salía a 5 tiles, por encima del máximo de 4, y el parche vacío fallaba); persiana de pared bajo una columna de terreno en el Tramo 1 (66; Embestida); el filtro «Orejitas» dentro de una zona «Modo oscuro» con un foso de pinchos de 7 tiles en su suelo elevado (101-107) bajo un techo, que solo cruzan dos pasos en tinta (Linterna; `--allies calc` falla) además de sus suelos falsos (Debug; `--without debug` falla). Copia de Vitrina en el Tramo 4, Fantasma en el Tramo 1 y Oferta a la entrada del Tramo 2. **Desvío:** la sala de «Recortar» no se usa «al revés»: se queda como en Caché (sin la herramienta); el cambio de ruta es la galería acortada y la persiana.
- **Paso 21 (3-3k):** una puerta de marco más en la sala del Reflejo falso (`placa_3`, 176 → `puerta_3`, 179; `wait_reflection` como las de Caché); nodo de sesión tras el puente del espejo cazador del Tramo 1 (71) con su interruptor Modo Avión a 3 tiles (68); ranura de precios en el Cierre sobre un foso de pinchos de 4 tiles bajo un techo (268-271; Filo); «Sector dañado» detrás del espejo del secreto B: tras el doble rebote del láser y `puente_rebote`, un marco pequeño junto a la vitrina alta (200, 7) da a una caja de 1 tile de alto (201-203) con 1 punto y `msg_6_boss_f3` (sin dash, como el secreto B; `--without laser`: no se alcanza). Copia de Vitrina tras el nodo, Fantasma bajo la caja del sector y Oferta en el Cierre. **Desvíos:** la ranura no va en el Tramo 2: los secretos A y B se piden sin dash y sin dash no hay Filo, así que va tras ellos; la caja del sector solo ocupa las filas 6-8 (con la columna entera tapada, con `puente_rebote` tendido —que deja 1 tile bajo él— no se podía bajar de la vitrina: soft-lock); el nodo está a 11 tiles del cazador, no pegado (con el pulso cerca, el haz del cazador lo renovaría). El fragmento 3 va en el 3-3k (`data/memories.json` y §4.1), no en el 3-2k.
- **Paso 22 (`3-bossk`):** la arena `3-boss` con lap 2 (tabla `laps.2`), fila jugable tras el 3-3k; entrega `boss_w3_l2`, completa la carpeta M3 en Kernel, abre M4 y la pieza del Mundo 3 se enciende nítida. Bot: `tools/play_boss_bot.gd -- --boss curator --kernel` (`tools/curator_bot.gd`; con `--lap 2` sin `--kernel` sigue comprobando lo de antes).
- **Bot de Kernel en el Mundo 3:** sin cambios de lógica (la cadena de La Nube ya hereda la de la galería: corazones, plataformas de likes, Ladrón, Influencer, Reflejo falso, cazador); solo los niveles nuevos en `KERNEL_LEVELS` / `KERNEL_ORDER`. La Oferta cuesta algo de Sync por tentación (2-4; regla del Mundo 5), sin golpes.

**Tanda K5 hecha (2026-11-05, pasos 24-27; el 23, prueba del usuario de los Mundos 2-3, sigue pendiente).** Los cuatro niveles del Mundo 4 en Kernel validan sin errores ni avisos, el bot de Kernel los completa sin golpes, muertes ni congelaciones y se juegan desde la carpeta M4 en Kernel; vencer `4-bossk` abre M5 en Kernel y la carpeta M4 se calma con `4-bossk` y el fragmento 4. Pruebas: `tests/test_kernel_world4.py` (generados al día, sin avisos, negativos de cada componente, el nodo de sesión sin su interruptor, reglas del perfil, cambio de lado del 4-1k, «¿Deshacer escritura?» tras la pared con glitch, ola que sale antes y fragmento con la Linterna y el Filo), `tests/test_kernel_world4_fragment.gd` (fragmento 4 en el 4-1k, carpeta M4 y M5), `tests/test_kernel_bot.gd` (los doce niveles de Kernel), `tests/test_kernel_boss.gd` (`1-bossk` a `4-bossk`), `tests/test_seen_bot.gd`, `tests/test_hub_worlds_kernel.gd` y `tests/test_hub_kernel_folders.gd` en verde. **Caché sin cambios:** las 68 salidas `--json` y sus códigos, idénticas byte a byte (contra un `git worktree` de 139e0735); los niveles de K1-K4 no cambian (`build_lap_level.py --check`). Objetivos y duraciones (camino del validador / bot): 4-1k 400 s (186,3 / 193,4 s, 48 %), 4-2k 480 s (239,5 / 218,9 s, 46 %), 4-3k 480 s (238,0 / 207,6 s, 43 %); `4-bossk` 166,7 s (perfil ideal, tabla `laps.2`). Capturas en `assets/levels_preview/4-1k/`, `4-2k/` y `4-3k/`.

- **Perfil (Mundo 4):** vida +1 de Trolls y Fantasmas del base (2 → 3), patrulla de los Fantasmas y persecución de los Stickers ×1,15, espera de las zonas «Visto» con ciclo −15 % (`off_s` 5 → 4,25 s) y ola de «Visto» +15 % (`sections`). Los niveles de K1-K4 no cambian (sus Stickers y Fantasmas los añade el parche). **Desvío:** las «escribiendo…» no bajan (en el 4-1 se disparan por zona, sin ventana).
- **Paso 24 (4-1k):** el Piso 1 cambia el lado de subida en dos bandas (los escalones de las filas 73 y 70 cambian de lado: se sube por la izquierda de la 75 a la 72 y por la derecha de la 72 a la 68); ranura de precios en la última banda del Piso 3, bajo el forjado (columnas 10-13, filas 32-34; Filo, `--without combo` falla; quien cae vuelve por la banda 39); nodo de servidor en la pasarela de la azotea (12, filas 2-4; `--without pulse,ground_pound` falla); «Sector dañado» a oscuras en la izquierda de la banda 68, que el cambio de lado deja sin uso: zona «Modo oscuro», pasos en tinta (Linterna; `--allies calc` no lo alcanza) y una ranura de precios bajo el forjado (Filo; `--without combo` no lo alcanza) hasta una burbuja con 1 punto y `msg_6_boss_f4`; se vuelve cayendo a la banda 72, sin gastar energía. Copia de Chat en el Piso 3 y Burbuja (vida 3, ×1,15) en el Piso 1; la Linterna del vestíbulo y su línea salen (en Kernel ya se conoce). **Desvíos:** «una ranura bajo burbujas de chat» va bajo el forjado (la geometría de la ranura del 3-3k: techo, ranura y foso; bajo una banda de una vía se saltaba por encima); el fragmento no va en el Piso 2 (su vacío de la derecha ya lo ocupan los secretos A y C); objetivo 400 s, no 462.
- **Paso 25 (4-2k):** el «¿Deshacer escritura?» queda en una salita del Inicio (columnas 15-17, techo macizo en la fila 9) tras una pared con glitch visible solo con el Debug (14): el Debug es obligatorio (`--without debug` falla) y el secreto A lleva `needs_debug` en Kernel (su mensaje ya no se alcanza sin el Debug); una burbuja nueva junto al muro de texto deja volver al techo de la salita (sin ella, soft-lock). Foso de pinchos de 5 tiles en el suelo del Tramo 3 (176-180; salto + dash o Filo, `--without dash` falla) y persiana de pared tras el foso (186, bajo un tile macizo de la banda media; Embestida desde el suelo, `--without combo` falla), los dos tras los secretos A y B, que se piden sin dash. Copia de Chat en la banda media del Tramo 1 y video en autoplay (ola, vida 3) en su suelo. **Desvíos:** sin tarjetas frágiles en el foso: el grafo las usa de escalón y con su cuenta (0,3-0,6 s) nunca queda el margen de 1,5 s del nivel; la persiana no va en el Tramo 4: allí el camino la rompía con una Embestida desde la banda alta que, en el juego, aterriza en la burbuja de una vía (el validador la deja atravesar las bandas); el pulso de espaldas alcanzaba el panel a través de la pared, por eso va en el centro de la salita; objetivo 480 s, no 528.
- **Paso 26 (4-3k):** la ola sale 2 s antes (columna 13, no la 20) y va +15 % (el último tramo, 2,24 tiles/s, se acota a 2,0, `speed_max` del catálogo, con `set_path`); estantería de saldos sola en su grupo en el suelo del Tramo 1 (53, bajo un tile macizo de la banda media; Sismo con la ola detrás, `--without combo` falla); nodo de sesión con prisa sobre el bloque 217-224 del suelo alto del Tramo 3 (222) con su interruptor Modo Avión a 3 tiles (`--without pulse` falla; sin el interruptor, tampoco). Copia de Chat en el suelo del Tramo 2 y Burbuja en el del Tramo 1. El camino queda como mucho a 3,2 tiles de la ola (mínimo 3). **Desvío:** objetivo 480 s, no 528.
- **Paso 27 (`4-bossk`):** la arena `4-boss` con lap 2 (tabla `laps.2`), fila jugable tras el 4-3k; entrega `boss_w4_l2`, completa la carpeta M4 en Kernel, abre M5 y la pieza del Mundo 4 se enciende nítida. Bot: `tools/play_boss_bot.gd -- --boss seen --kernel` (`tools/seen_bot.gd`). **Arreglo:** con `--lap 2` sin `--kernel` el bot de El Visto ya no exige M5 disponible (desde K0 lo abre `4-bossk`), como el de Autoplay en K3.
- **Bot de Kernel en el Mundo 4** (`tools/kernel_bot.gd`; la cadena de La Nube ya hereda la del chat): dos ajustes solo de Kernel: el Sticker más rápido se despierta, se encara y, si se infla fuera del alcance, el bot se acerca antes de pulsar (en el 4-1k explotaba por detrás); y antes de un pulso recupera el tamaño si va comprimido (el Filo termina comprimido y comprimido no hay pulso; en el 4-3k el Troll que acecha disparaba antes). Los niveles de K1-K4 siguen completándose igual (`test_kernel_bot.gd`).

**Tanda K6 hecha (2026-11-05, pasos 28-31).** Los cuatro niveles del Mundo 5 en Kernel validan sin errores ni avisos, el bot de Kernel los completa sin golpes ni muertes y se juegan desde la carpeta M5 en Kernel; vencer `5-bossk` abre M6 en Kernel (con las cinco ranuras del candado de Kernel) y la carpeta M5 se calma con `5-bossk` y el fragmento 5. Pruebas: `tests/test_kernel_world5.py` (generados al día, sin avisos, negativos de cada componente, el nodo de sesión sin su interruptor y el muro «Cargando más…» tapado, reglas del perfil, la tienda en otra planta, la cuenta final más corta, el tramo a oscuras sin la Linterna y el fragmento tras la persiana), `tests/test_kernel_world5_fragment.gd` (fragmento 5 en el 5-2k, carpeta M5 y M6), `tests/test_kernel_bot.gd` (los quince niveles de Kernel), `tests/test_kernel_boss.gd` (`1-bossk` a `5-bossk`), `tests/test_vendor_bot.gd`, `tests/test_build_lap_level.py`, `tests/test_hub_worlds_kernel.gd` y `tests/test_hub_kernel_folders.gd` en verde. **Caché sin cambios:** las 68 salidas `--json` y sus códigos, idénticas byte a byte (contra un `git worktree` de b618a5cd); los niveles de K1-K5 no cambian (`build_lap_level.py --check`). Objetivos y duraciones (camino del validador / bot): 5-1k 528 s (259,0 / 246,6 s, 47 %), 5-2k 540 s (254,6 / 261,1 s, 48 %), 5-3k 600 s (270,8 / 279,8 s, 47 %); `5-bossk` 182,3 s (perfil ideal, tabla `laps.2`).

- **Perfil (Mundo 5):** vida +1 de las Ofertas del base (2 → 3), persecución ×1,15 de las Suscripciones y cuenta regresiva −15 % (`count_s` 5 → 4,25 s). **Generador:** una regla puede traer `defaults` (el valor del que se parte si la instancia no lo tiene: `count_s` vive en la sección `countdown_platform`, no en `defaults` del catálogo). Los niveles de K1-K5 no cambian (sus Ofertas las añade el parche).
- **Paso 28 (5-1k):** la tienda cambia de planta (de la B2 a la B3 del Tramo 2); en la B2 de los Tramos 1 y 3 (columnas 30 y 165, junto a una Oferta colgada) una pared de banda a banda con un marco pequeño de 1 tile (Comprimir o Filo; `--without compress` falla); nodo de servidor en la B3 del Tramo 4 (222, macizo hasta el techo; `--without pulse,ground_pound` falla). Copia de Tienda en la B3 del Tramo 1, Troll (vida 3, `detect_tiles` 4) en el suelo del Tramo 3 e Influencer bot (vida 3) en el del Tramo 4. **Desvíos:** con el kit completo el camino cruza las Ofertas y los pinchos de la B3 con Filos (15 de energía cada uno) y el parche vacío daba 8 desvíos a un cargador (110 % del objetivo): cuatro cargadores nuevos en la B3; la pared del marco llega a la banda de B3 (con un solo tile era un escalón de la B2 a la B3); el Troll va en la columna 185 (en la 150 disparaba nada más aterrizar de la cuenta del foso, antes del pulso).
- **Paso 29 (5-2k):** sin la «Prueba gratis» (inerte con la Combinación); en el Inicio se baja de la B2 al suelo por un hueco nuevo (columnas 22-23; el de la 2 se tapa) y la B2 de la izquierda es el «Sector dañado»: persiana de pared (17, filas 7-8; Embestida; `--without combo` no lo alcanza) con 1 punto y `msg_6_boss_f5` en la columna 3; se vuelve por la persiana rota. Nodo de sesión de 2 tiles en el suelo del Tramo 2 (145) con su interruptor Modo Avión a 3 tiles y dos Copias de Tienda, una dentro de la zona (pierde el rastro) y otra fuera; muro «Cargando más…» de 2 tiles en el suelo del Tramo 4 (285, 3 golpes al suelo). Troll en la B2 y Influencer bot en el suelo del Tramo 3. **Desvíos:** la Embestida atraviesa las bandas y caía al suelo de abajo (la onda no llegaba a la persiana): suelo macizo bajo la persiana (columnas 16-21) y banda de una vía encima (18-19: con el techo macizo no había salto); los negativos de pulso y golpe al suelo paran antes (el Inicio ya pide la Embestida y el pulso), así que el nodo y el muro se prueban también con copias del nivel (sin el interruptor; muro tapado con terreno); objetivo 540 s (no 594).
- **Paso 30 (5-3k):** sin la Linterna del Inicio (ya conocida); la cuenta regresiva final (`cuenta_t3_suelo`) a 3,5 s; nodo grande en el Cierre (306-307, filas 2-6; Embestida a la tapa y 3 golpes; `--without combo` falla); tramo a oscuras al final del Tramo 2: foso de pinchos de 7 tiles bajo un techo macizo que solo cruzan dos pasos en tinta (Linterna; `--allies calc` falla). Copia de Tienda en el suelo del Tramo 3, Troll en su B2 e Influencer bot en su suelo. **Desvíos:** el nodo grande no va en la Pausa: el secreto del tachón (`msg_5_3`) se pide sin dash y sin dash no hay Embestida; las dos cuentas del foso doble del Tramo 1 (`cuenta_foso_2a/2b`) vuelven a 5 s (con 4,25 el bot llegaba 1,2 s tarde, la segunda se plegaba y caía; tras caer, el bot perdía el camino y no terminaba nunca: el bot de Kernel no tiene tope de tiempo); objetivo 600 s (no 660).
- **Paso 31 (`5-bossk`):** la arena `5-boss` con lap 2 (tabla `laps.2`), fila jugable tras el 5-3k; entrega `boss_w5_l2`, completa la carpeta M5 en Kernel, enciende la quinta ranura del candado de M6 de Kernel, abre M6 y la pieza del Mundo 5 se enciende nítida. Bot: `tools/play_boss_bot.gd -- --boss vendor --kernel` (`tools/vendor_bot.gd`). **Arreglo:** con `--lap 2` sin `--kernel` el bot de El Vendedor ya no exige M6 disponible (desde K0 lo abre `5-bossk`), como los de Autoplay y El Visto. Los niveles del M6 en Kernel son de la tanda K7.
- **Bot de Kernel en el Mundo 5:** sin lógica nueva (la cadena de La Nube ya hereda la de la tienda); solo los niveles nuevos en `KERNEL_LEVELS` / `KERNEL_ORDER`.

**Tanda K7 hecha (2026-11-05, paso 32; el 33, jefe final de Kernel, sigue bloqueado hasta las ideas del usuario).** Los tres niveles del Mundo 6 en Kernel validan sin errores ni avisos, el bot de Kernel los completa sin golpes ni muertes y se juegan desde la carpeta M6 en Kernel; `6-bossk` (Nodo Maestro con sus variantes de Kernel) suelta el **fragmento 6**, la carpeta M6 se calma con `6-bossk` y el fragmento, y con los seis fragmentos la reunión del hub funciona (mensaje «recompuesto»). Pruebas: `tests/test_kernel_world6.py` (generados al día, sin avisos y en la banda, negativos de cada componente, nodos de sesión sin su interruptor, regla del perfil, sombra con menos retraso, seis zonas remix y la arena con sus variantes; la 6-boss sin ellas), `tests/test_kernel_world6_fragment.gd` (variantes, fragmento 6, carpeta M6 estable y reunión), `tests/test_kernel_bot.gd` (los dieciocho niveles de Kernel y el tope de tiempo), `tests/test_kernel_boss.gd` (`1-bossk` a `6-bossk`), `tests/test_master_node_boss.gd`, `tests/test_master_node_reward.gd`, `tests/test_master_node_bot.gd`, `tests/test_reflection.gd`, `tests/test_hub_worlds_kernel.gd` y `tests/test_hub_kernel_folders.gd` en verde. **Caché sin cambios:** las 68 salidas `--json` y sus códigos, idénticas byte a byte (contra un `git worktree` de 25be90b8); los niveles de K1-K6 no cambian (`build_lap_level.py --check`); el Nodo Maestro de Caché y su bot, igual (ideal 86,2 s, 0 golpes). Objetivos y duraciones (camino del validador / bot): 6-1k 520 s (247,5 / 263,7 s, 51 %), 6-2k 600 s (269,8 / 292,2 s, 49 %), 6-3k 680 s (313,7 / 334,5 s, 49 %); `6-bossk` 144,0 s (perfil ideal, 0 golpes).

- **Perfil (Mundo 6):** zona Modo Avión −15 % (`active_s` 6 → 5,1 s; `defaults` como la cuenta regresiva de K6). Las copias optimizadas del base ya reciben las reglas de su tipo (vida +1, ×1,15). Los niveles de K1-K6 no cambian. **Validador** (`tools/world6_model.py`): la zona dura el `active_s` de su interruptor (antes, siempre el de la sección: el −15 % no se medía) y dos cierres seguidos de la misma apertura cuentan a la vez (`session_node.gd` cuenta en cuanto la zona lo cubre); sin esos params, Caché igual.
- **Paso 32a (6-1k):** la banda 28-32 del Tramo 4 la cortan **dos nodos de sesión en una misma zona** (columna 12: filas 30-32 y, colgado del techo, 28-29) con un solo interruptor a 3,0 / 3,6 tiles: se cierran a la vez (quedan 2,1 s de zona); sin el interruptor no se pasa. **Marco pequeño en una zona remix nueva del Mundo 3** (columnas 14-21 de la banda 58-62; pared en la 17 con el marco a ras de suelo; `--without compress` falla). Ladrón de likes (vida 3, ×1,15) en la banda 34-38. **Desvíos:** los dos nodos, apilados y no uno al lado del otro (con dos columnas el segundo quedaba a 4,0 tiles, fuera del radio; con un hueco encima, quedarse de pie sobre el de abajo daba un soft-lock del validador); el 6-1 no tiene zona del M3: se crea; la sombra del Reflejo «en dos tramos» del M6 no se añade (ya está en el 6-2); objetivo 520 s (no 660).
- **Paso 32b (6-2k):** la sombra del Reflejo del Tramo 4 a **0,75 s** (en Caché 1 s; `delay_s` por instancia en `data/enemies/false_reflection.json` y `FalseReflection`; la Curadora, que lo pone después de `_ready`, no cambia); **tramo a oscuras en la zona remix del M4** (Tramo 3, con la ola detrás): foso de pinchos de 7 tiles bajo un techo con dos pasos en tinta (`--allies calc` falla); **persiana** de pared tras el cargador de la banda baja del Tramo 4 (Embestida, `--without combo` falla) en una zona remix nueva del M5; Ladrón de likes en el Tramo 2 y **Troll disfrazado** («¿sigues ahí?», Tomi) tras la ola. **Desvíos:** retraso 0,75 s y no 0,45 (la tabla pedía 0,6 → 0,45 y Caché quedó en 1 s: misma proporción); la persiana no va «entre cables» del Tramo 1 (todo él es zona del M3; una pieza del M5 pide su zona): va en la banda baja del Tramo 4, sin zona; objetivo 600 s (no 726).
- **Paso 32c (6-3k):** el Tramo 3 pasa a **seis zonas remix (1 → 5 → 1)**: la del M5 se acorta a 276-287 y 288-299 es una zona nueva del M1 con una Copia de Notificación; **estantería + nodo de sesión**: al final del Tramo 2 una estantería de saldos sola tapa el interruptor de un nodo de sesión (Sismo y, con la estantería en el suelo, la zona; sin el interruptor no se pasa); **ranura de precios entre dos nodos de servidor** en la banda alta del Tramo 1 (Filo). Dos cargadores nuevos (con el Filo y el Sismo de más el camino se quedaba sin energía). **Desvíos:** el Sismo va antes de abrir la zona (un Sismo con la zona abierta renovaría el nodo: el suelo visible lo toca); la Copia de Chat `copia_chat_b` conserva su patrulla de Caché (a ×1,15 se despertaba del aturdimiento justo detrás de Isak y le daba); objetivo 680 s (no 792).
- **Paso 32d (`6-bossk`):** las variantes de §5.8 del M6 en `kernel_variants` de `data/bosses/master_node.json`, activas solo con `kernel_variants` en el objeto `master_node` del nivel (la arena 6-boss de Caché, también con `--lap 2`, no cambia): **fase 1**, tercera réplica colgada del techo (columna 9) que baja con un golpe al suelo en una repisa de las réplicas y se desconecta desde el suelo (vuelve arriba si se reconecta); **fase 2**, tres huecos (izquierda, centro y derecha) y dos copias a 0,7 y 1,4 s; **fase 3**, los sectores de dos en dos: el del centro solo se enciende con su nodo de sesión (columna 17, colgado del techo) cerrado con el interruptor Modo Avión de la repisa de la derecha (los dos, `active_in_phase` 3; el nodo se vuelve a abrir al cerrarse cada ventana: `SessionNode.reopen`). Al vencerlo cae el **fragmento 6** (`msg_6_boss_f6`) en vez del sobre sellado; Eco no lo absorbe (no ve los fragmentos) y a los 2 s sale el vórtice. Validador (`_master_kernel_checks` de `tools/validate_boss.py`): réplica del techo fuera de alcance arriba y a tiro bajada, golpe en una repisa y la cadena réplica → techo → réplica en k × … ≤ reconexión; núcleo de los tres huecos, copias y ventana; nodo e interruptor a 3,2 tiles, solo en la fase 3, y pulso + cierre + bajar + Sismo en un periodo de los sectores. Bot: `tools/play_boss_bot.gd -- --boss master_node --kernel` (golpe al suelo en la repisa, delante del rack con la onda en marcha no sale por su borde, cierra la sesión del sector antes del Sismo, se aparta de las columnas también en las repisas; todo solo con las variantes). **Arte:** el de siempre (la tercera réplica es un nodo de servidor y las copias usan la hoja del rack); **pendiente:** si se quiere arte propio para la réplica colgada o un tercer rack distinto, se pedirá permiso de AutoSprite con el total.
- **Bot de Kernel (arreglo pedido):** tope de tiempo en `tools/kernel_bot.gd` (objetivo del nivel + 60 s de cuadros, o `--max-s`): si pierde el camino falla limpio («tope de tiempo: … el bot perdió el camino en …», código 1); cuando termina, igual que antes (el 1-1k sigue en 106,3 s).
- **Ajuste tras jugar el 1-2k (2026-11-05, pedido del usuario): puntos rojos más agresivos y más daño en Kernel.** (1) Los puntos rojos (`notification_badge`, «notificaciones sin leer» que persiguen a Isak por la torre) eran demasiado blandos: la regla del perfil (`data/lap_profiles.json`, `enemy_rules.notification_badge`) pasa a persecución ×1,5 (70 → 105 px/s; antes ×1,15, 80,5), despiertan desde más lejos (`wake_radius_px` ×1,25: 384 → 480 px) y el pulso los aturde menos (`stun_duration_s` ×0,6: 3 → 1,8 s); vida 3 sin cambios. Vale para todos los puntos rojos de Kernel (1-2k, 1-3k, 2-1k). (2) **Todo enemigo hace más daño en Kernel**: `enemy_damage_scale` 1,5 en el perfil, que `tools/build_lap_level.py` copia a los 24 niveles `Xk` (también a las arenas `X-bossk`) y `tools/build_level.py` a la raíz de la escena; `GeneratedLevel` lo fija en `GameState.enemy_damage_scale` al entrar y lo vuelve a 1 al salir, y `GameState.apply_enemy_damage` (que sustituye a `apply_sync_damage` en enemigos, copias optimizadas, jefes, sus proyectiles, rayos y ondas, el espejo cazador y los nodos de servidor) multiplica: 10 → 15 de Sync por golpe. El tirón de las Ofertas (`TemptationField.tick_damage`) también ×1,5 (su suelo «nunca mata» sigue). Los peligros del nivel no cambian (pinchos, caídas, borde del scroll, liberarse del congelado). El Ladrón de likes y la Suscripción no quitan Sync (likes y puntos): sin cambios. Caché no lleva el campo (escala 1): sus 68 salidas `--json` del validador son idénticas. Validador: el modelo de los puntos rojos (`tools/level_plan.py`) suma el daño ×`enemy_damage_scale`; con `sync_damage_budget` 0 en todos los niveles la coherencia no cambia. Bot de Kernel: el 1-2k en 97,0 s (46 % de 210), 0 golpes, 15 pulsos de defensa. Pruebas `tests/test_kernel_damage.gd` / `.py`.
- **Queda tras el paso 33:** el 34 (pruebas de conjunto, capturas `assets/levels_preview/<id>k/` del Mundo 6, docs `05-hub.md`, `CLAUDE.md`, `INDEX.md`, `preguntas.md` y lista de revisión) no depende del 33 y queda sin hacer a la espera del visto bueno; los textos (Troll disfrazado, carteles) y la dificultad, a revisar jugando.

---

## 9. Riesgos

- **Repetición:** jugar los mismos mapas puede aburrir. Mitigación: una ruta alterada por nivel, copias y componentes nuevos, glitch visible; **revisar** en la prueba del paso 11 y, si no basta, más cambios de rejilla por parche.
- **Enemigos de otros mundos fuera de su paleta:** pueden verse fuera de lugar. Mitigación: se leen como «filtrados» (como las zonas remix); **revisar** en capturas.
- **Ids `Xk` y `completed_levels`:** el álbum, las líneas «Puntos n/N» de las carpetas y los mensajes que reaparecen deben mirar `base_level`. Pruebas en el paso 1.
- **Economía de Calc:** si Kernel no da para los niveles 4, se suben los puntos de los secretos «Sector dañado» (medido en el paso 28).
- **Jefe final sin diseñar:** Kernel se puede jugar hasta `6-bossk`; la entrada por la Papelera y el final de la vuelta esperan a las ideas del usuario.
