# A Tank Story

Juego de tanques en primera persona (Godot 4.7, Android). Estética retro-vectorial.

## APK
Cada push a `main` compila un APK y lo publica en **Releases**. El `versionCode` es el número de ejecución del flujo, así que cada APK se instala encima del anterior. Todos se firman con `ci/debug.keystore` (clave de depuración, no de publicación).

## Voces
Frases pregeneradas con Kokoro (fuera del juego). Las locuciones del tutorial se generan con
`python3 tools/voice_gen/tutorial_voice.py MODELO.onnx VOCES.bin` (voz de radio «em_santa») y
se guardan en `assets/voice/tutorial`. Si falta alguna, el tutorial muestra solo el texto.

## Idiomas
Diez idiomas: español (por defecto), inglés, francés, italiano, japonés, portugués de Brasil,
indonesio, hindi, alemán y ruso. La bandera vieja de arriba a la derecha del menú principal y
OPCIONES → «IDIOMA / LANGUAGE» llevan a la pantalla del título «A TANK / STORY», donde se elige entre
las diez banderas (la misma del primer arranque, sin el vídeo; `Intro.pick_only`). El texto del código está en español y es la clave de
traducción: `Loc.t("TEXTO")` lo muestra tal cual en español y lo busca en `core/i18n/<idioma>_table.gd`
en los demás (si falta, se ve en español). Para un texto nuevo basta una línea en cada tabla.

Fuentes: el japonés y el hindi llevan una fuente de respaldo (Noto Sans CJK JP en subconjunto y
Noto Sans Devanagari, ambas con licencia SIL OFL 1.1, en `assets/fonts`), que solo se activa en
esos idiomas. El cirílico y el resto de alfabetos latinos ya los trae la fuente por defecto.

Voces (`assets/voice_<idioma>`; si falta un clip se usa el español):
- Inglés, francés, italiano, japonés, portugués e hindi: Kokoro
  (`voices_en.py`, `voices_lang.py MODELO.onnx VOCES.bin CODIGO`). El francés solo tiene voz femenina.
- Indonesio, alemán y ruso: Supertonic 3 de Supertone Inc. con sherpa-onnx (`voices_supertonic.py`).
  El modelo tiene licencia BigScience Open RAIL-M: uso libre de regalías y sin derechos del autor
  sobre el audio generado, pero con restricciones de uso y la obligación de avisar de que el
  contenido está hecho por una máquina. **Ese aviso va en la ficha de Play Store: los textos, en
  los diez idiomas, están en `store/aviso_voces_ia.md` (hay que pegarlos al crear la ficha).**
  La voz indonesia de Piper (`id_ID-news_tts`) NO se usa: su conjunto de datos (INDspeech_NEWS_TTS)
  es CC BY-NC-SA, solo para uso no comercial. `voices_piper.py` (alemán y ruso con Piper, CC0) se
  conserva como alternativa, pero con el efecto de radio se entiende peor.
- Comprobación: `check_voices.py CARPETA_WHISPER CODIGO` transcribe las voces de un idioma con
  Whisper y las compara con el texto (1.00 = se oye lo escrito). Medias actuales: it 0,98; de 0,97;
  ru 0,97; pt 0,96; id 0,95; ja 0,92; hi 0,92; fr 0,90. Mide si se entiende, no si suena natural.
- Los textos de las voces de los idiomas nuevos están en `tools/voice_gen/lines/<idioma>.txt` y son
  traducciones propias, sin revisar por un nativo.

## Órdenes por voz
Debajo de los dos iconos de órdenes (todos conmigo y atacar al objetivo) hay un micrófono
(`ui/hud/voice_orders.gd`). Entiende cinco órdenes en los diez idiomas, y en todos también en
inglés: «todos conmigo», «atacar a mi objetivo», «localizar objetivo» (fija y apunta la torreta al
enemigo a la vista más cercano, hasta 300 m, aunque la ayuda de apuntado esté apagada), «lanzar
misil» (el misil guiado del botón MISIL) y «solicito bombardeo» (el bombardeo del botón AVIÓN,
sobre el objetivo fijado o donde apunta el cañón); misil y bombardeo por voz no necesitan los
prismáticos. Se reconocen por palabras clave (`LOCATE_WORDS`, `STRIKE_WORDS`, `MISSILE_WORDS`,
`FOLLOW_WORDS`, `ATTACK_WORDS`), de la más concreta a la más general.

**En español se empareja por sonido** (`VoiceOrders.spanish_order`), que es lo que aguanta los
fallos del reconocedor: el texto se pasa a como suena (`fold_es`: sin h, v = b, z y c suave = s,
ll = y, sin letras dobles…), las raíces de cada orden se buscan también partidas o pegadas («lo
calizar», «con migo», «mis silo») y, tras pulsar el micrófono, se les perdona alguna letra
(`_allowance`). «Objetivo» sale en dos órdenes, así que por sí solo no decide: se mira lo que lleva
delante («…alizar objetivo» es localizar; «a mi objetivo», atacar). Con el micrófono siempre
abierto se exige la raíz tal cual y al principio de una palabra, porque ahí llega charla.

- **Banco de pruebas** (`tools/voice_gen/order_corpus.py` → `tools/voice_gen/data/ordenes_es.jsonl`):
  cada orden dicha con tres voces y dos velocidades, con el ruido del juego a tres niveles y con el
  principio cortado, transcrita con Whisper tiny y base (720 casos más 96 de charla). No es el
  reconocedor de Google, pero se equivoca parecido. Prueba `SHOTS_ONLY=vozbanco` (`VOZ_FALLOS=1`
  lista lo que no acierta): el emparejador por sonido acierta el 84 % (el de palabras clave, el
  70 %), confunde 5 órdenes con otra (antes 51) y no toma charla por orden.
- **Registro en el móvil**: lo que oye el micrófono y qué se hace con ello se apunta
  (`VoiceOrders.remember`, las diez últimas veces) y se lee en el diagnóstico oculto del menú
  (cinco toques en el título). Es la forma de saber qué entiende de verdad el reconocedor de Google.
- **El botón del micrófono** se pone ámbar al pulsarlo y rojo latiendo cuando el reconocedor ya oye
  (`VoiceOrders.hearing`): hablar antes de tiempo hacía que se perdiera el principio de la orden.

- **Pulsar para hablar** (siempre): una pulsación abre una ventana de 6 s para dar una orden.
  Mientras dura, el sonido del juego baja 18 dB con un fundido y la radio calla
  (`AudioSetup.mic_duck`): el micrófono tiene al lado el altavoz, y el motor y los cañonazos
  tapan la voz. Al oír la orden, o al agotarse la ventana, el sonido vuelve solo.
- **Micrófono siempre abierto** (OPCIONES del menú principal o de la pausa → «Micro siempre abierto», con la nota «mejor con auriculares»,
  `GameSettings.voice_always_open`, apagado de serie): además escucha sin pulsarlo, y el icono
  queda en verde. En este modo no se toca el sonido: el reconocedor toma el propio ruido del juego
  por voz, y bajar el volumen cada vez que «oía» algo lo hacía subir y bajar sin parar. Con el
  altavoz alto puede no entender; con auriculares no hay ese problema. Mientras habla la radio
  del juego no escucha, para no tomar por órdenes sus propias voces.

El tutorial tiene una lección propia («voice», tras «todos al objetivo»): se pulsa y se da cada
orden, con un blanco lejano que se repone si cae. Sus locuciones aún no están generadas, así que
de momento es solo texto.

Usa el reconocimiento de voz del propio Android (`android.speech.SpeechRecognizer`, sin interfaz)
con un plugin propio, `android_plugins/speech_commands` (Java), que `build-apk.yml` y `build-aab.yml`
compilan en cada build con `javac` (sin Gradle) y dejan en `addons/SpeechCommands/bin`. Pide el
permiso `RECORD_AUDIO` la primera vez que se pulsa el micrófono. Si el móvil no tiene servicio de
voz (p. ej. sin servicios de Google), el micrófono no aparece, su opción sale desactivada y la
lección del tutorial se salta.

## Clima
Seis climas (`levels/weather/weather.gd`): soleado y nubes y claros (los días claros, con el sol alto),
atardecer, niebla (tormenta de arena en África), lluvia y nieve. Cada frente admite los suyos
(`Fronts.weathers`: África sin lluvia ni nieve, Normandía sin nieve) y al sortear salen más a menudo los
días claros. El jugador elige «aleatorio» o uno de los climas del frente con un desplegable: en la historia,
en el parte de la misión; en supervivencia y captura la bandera, en una pantalla previa (`_page_start`).
La elección se guarda (`GameSettings.weather`) y vale para las partidas siguientes. El tutorial es siempre
soleado.

## Trazados del campo (versión 2)
Cada misión de la historia tiene su propio mapa (`map` en `data/missions/campaign.gd`), pensado para el
sitio real; supervivencia y captura la bandera sortean uno de los abiertos de su frente. Los trazados
están en `levels/layouts.gd` y los monta `levels/arena.gd` (`_build_layout`) antes que el decorado suelto,
que se reparte por los huecos:

- **Ríos, arroyos y ramblas** (`levels/water.gd`): el río es hondo y solo se cruza por los puentes (de
  piedra en Normandía, de madera en el Este) y por los vados, donde se va más despacio; el arroyo y la
  rambla seca del desierto se vadean por cualquier sitio. El río lleva una barrera invisible en una capa
  propia, `Tank.LAYER_WATER` (solo la tocan los tanques: los disparos y la vista pasan por encima). La máquina
  lo ve en su mapa de rutas (`NavGrid`) y cruza por los pasos; nada aparece ni se coloca dentro del agua
  (`Water.deep_at`). El radar pinta el río en azul y los pasos con dos rayas. Con nieve, el agua se hiela.
- **Pueblos de verdad** (`_build_town`): calle mayor, travesía y callejas con las casas alineadas y dando
  a la calle, casas de dos plantas, plaza con pozo, iglesia (normanda u ortodoxa) o morabito, huertos y
  caminos que salen hacia los cuatro lados. En las misiones de resistir «en la aldea» o «en la estación»,
  el pueblo rodea la posición.
- **Vía de tren** con estación, depósito de agua y vagones (Ponyri, Goodwood).
- **Trincheras** (parapetos de tierra en zigzag de lado a lado), **trigales** que tapan el casco y
  **lomas grandes** en las misiones de cotas y crestas.
- Caminos, calles, orillas y agua son cintas a ras de suelo (`levels/ribbon.gd`,
  `shaders/ground_strip.gdshader`, `shaders/water.gdshader`): solo dibujo, se mojan y se nievan con el
  tiempo como el terreno.

## Tres frentes que no se confunden
Cada frente tiene su suelo, su luz, su borde, sus cosas y su horizonte (`levels/backdrop/`,
`entities/props/front_props.gd`, `data/fronts/fronts.gd`, `levels/weather/weather.gd`):

- **Normandía**: prado verde con trébol y margaritas, bocage de verdad (una cuadrícula de setos sobre
  talud con portillos, `_build_bocage`), granjas de piedra, calvarios, planeadores estrellados y
  «espárragos de Rommel». El campo lo cierra un seto. Fuera, colinas con su mosaico de parcelas y
  choperas; según la misión se ven las agujas de Caen, la acería de Colombelles, Saint-Lô en ruinas o
  el mar con la flota de invasión, los globos cautivos, las lanchas en la playa y el puerto artificial.
- **Norte de África**: arena con rizaduras, sin hierba, sol alto y cielo casi sin nubes. Peñascos,
  sangars, jaimas, camiones quemados, campos de minas cercados, acacias y matorral. No lo cierra
  nada: la arena sigue hasta las dunas (`Backdrop.open_border`), la barrera del límite no se ve y
  un aviso en pantalla dice dónde acaba el campo (`Hud._warn_border`). Fuera, mesetas con su escarpe, dunas,
  la sierra en Túnez, el fuerte de Bir Hakeim, Tobruk blanca junto a su puerto.
- **Kursk**: estepa pajiza sobre tierra negra, llana hasta el horizonte. Isbas con su pozo de cigoñal,
  molinos de viento, girasoles, almiares, abedules, línea de telégrafo junto a la vía, carros quemados.
  Fuera, franjas de cultivo, pueblos con su iglesia de cúpula, estaciones con elevador de grano, Járkov
  u Oriol a lo lejos y muchas columnas de humo (todas se tuercen con el mismo viento).

El paisaje de fuera sale de la clave `backdrop` de cada misión (`data/missions/campaign.gd`): hacia qué
lado queda el mar (`sea`, `sea_extras`), qué se ve en cada horizonte (`skyline`), el relieve y el humo.
Son maquetas fundidas en una malla por color (`Blocks`), sin colisión ni sombra. Hay más pueblos dentro
del campo donde los hubo (la costa del desembarco, Carpiquet, la llanura de Caen) y El Alamein tiene su vía.

**Playa**: en las misiones con mar, la última franja del campo es arena de playa, despejada
(`Arena.BEACH_FROM`, `beach_dir` en `shaders/grid_ground.gdshader`).

**Huellas de oruga** (`levels/track_marks.gd`, `shaders/track_marks.gdshader`): cada tanque deja el rastro
de sus dos orugas, más hondo en la arena que en la hierba; se va borrando con el tiempo y el del jugador
dura más. En el agua, los vados y los puentes no se marca.

## Entrada aérea de las misiones
Al empezar una misión de historia (`levels/intro_flight.gd`) la cámara sobrevuela el campo en espiral
desde 210 m, baja en picado y acaba en la cámara del tanque, con el título de la misión. La partida está
en pausa mientras dura (7,5 s) y se salta tocando la pantalla. El barrido se ve como una película
de guerra antigua, igual que el vídeo de introducción (`shaders/film_view.gdshader`, que lee la
pantalla: casi blanco y negro, sepia, grano, rayas, parpadeo); ese aire se va poco a poco durante el
picado (`IntroFlight.FILM_FADE`) y al llegar al tanque la imagen es la del juego. Las pruebas la
quitan con `GameSession.skip_intro`; la suya es `SHOTS_ONLY=intro` (`INTRO_FOTOS=1` guarda momentos).

## Sonido de ambiente y sonidos nuevos (grabaciones reales)
`levels/ambience.gd` pone un fondo propio de cada frente (pájaros y brisa en Normandía, viento en el
desierto, insectos de prado en Kursk; sin pájaros ni insectos con lluvia o nieve) y, en las misiones con
mar, el oleaje (suena desde la orilla más cercana) y alguna gaviota. Los disparos al mar o a un río
suenan a chapuzón y la cañonera de Tobruk dispara con una ráfaga real de cañón automático. Origen y
licencias en `assets/audio/CREDITS.md`. Las grabaciones se buscan y se bajan con
`.github/workflows/audio-fetch.yml` (`job=discover` busca en Wikimedia Commons; `job=fetch` baja las
elegidas de Commons y de Freesound a la rama `audio-raw`) y se montan con
`tools/sound_gen/field_sounds.py`. Commons exige un `User-Agent` con datos de contacto: sin él responde 429.

### Cañonazo, cañones lejanos y explosiones reales

- **Cañonazo de los carros** (`cannon.ogg`): un disparo de un cañón antiguo en una recreación
  histórica (kevp888, Freesound 654077, CC BY 4.0). Lo eligió de oído el autor del juego entre
  cuatro candidatos; el anterior era una mezcla de sonidos de Kenney.
- **Cañones lejanos** (`Sfx.DISTANT_GUNS`, cuatro variantes): cañonazos grabados de lejos (Andykub,
  Freesound 415293, CC0). Suenan en el duelo de artillería de más allá del horizonte
  (`SkyWar.distant_guns` → `distant_report`), con el retraso del sonido tras los fogonazos, en
  todas las partidas con cielo de guerra. Antes ahí sonaba la explosión bajada de tono.
- **Explosiones**: el menú de pausa tiene el interruptor **«Explosiones reales (prueba)»**
  (encendido de serie). Con él, `Sfx.play_at` y `Sfx.play_2d` cambian la explosión de siempre por
  la detonación de una bomba de aviación de 250 kg de la Segunda Guerra Mundial (`Sfx._pick`). Al
  moverlo suena la elegida, también en pausa (`Sfx.preview_explosion`).
- El cañonazo real de 25 libras que se probó en la 0.1.84 (grabado con una cámara) se retiró:
  sonaba mal. Los impactos contra el blindaje siguen siendo los de Kenney.
- Fuentes y licencias en `assets/audio/CREDITS.md`; el montaje, en
  `tools/sound_gen/field_sounds.py`. Prueba `sonido`.

## Batería antiaérea (supervivencia)
Cada tres oleadas (tras la 3, la 6, la 9…) y después de un respiro de 3,5 s, la vista vuela del tanque a
una batería antiaérea ligera del bando del jugador (`entities/props/aa_battery.gd`: Flak 38 de 2 cm,
Oerlikon de 20 mm o 72-K de 25 mm), montada en un sitio despejado cerca del tanque. Un cañón de tanque
no podía tirar a los aviones (el del Sherman subía a +25° y el del Panzer IV a +20°); la antiaérea sí.
Se apunta con el mismo mando que la torreta y dispara a ráfaga mientras se mantiene el gatillo
(`PlayerInputSource` desvía los mandos a `AaBattery.active`; el HUD pinta su mira de anillos). Sin
cámara lenta: los aviones de la fase van 1,6 veces más deprisa. Hay 28 s para derribar 3
(`SurvivalMode.AIR_GOAL`): al conseguirlo se repone el bombardeo, y si no pasa ni uno, además un misil.
Al acabar, la vista vuelve al tanque. El cañón se lleva con la palanca izquierda (la de mover el
tanque): se apunta con un pulgar y se dispara con el otro; arrastrar por la derecha sirve para el ajuste
fino. Desde el puesto del apuntador el cañón se ve translúcido, para que no tape el cielo.
El cañón solo gira 180° (`AaBattery.arc_half`, 90° a cada lado del centro, que mira al centro del mapa);
en el tope el HUD pinta una barra naranja en ese borde de la pantalla, y los aviones entran por ese
semicírculo (`AirTarget.spawn(…, from_yaw, spread)`, ±65°).
Prueba: `SHOTS_ONLY=aereo` (`AEREO_FOTOS=1` guarda capturas).

## Dificultad de la supervivencia
Tras 15 oleadas era demasiado fácil, así que (`levels/modes/survival_mode.gd`):
- El blindaje solo se repara tras la 3, la 6, la 9… (`REPAIR_EVERY`, +70, no el 40 de cada oleada).
- El presupuesto de amenaza crece como antes (2 + n/2) hasta la oleada 9 y, desde ahí, un punto por
  oleada (`HARD_FROM_WAVE`): 12 en la 15, 18 en la 20, así que los pesados salen en grupo. Hasta 7
  enemigos a la vez (`MAX_ALIVE_LIMIT`).
- Cada 5 oleadas las tripulaciones apuntan mejor (×0,92 el error, mínimo ×0,55) y recargan antes
  (×0,93, mínimo ×0,7), encima de la dificultad del menú.
- Cada 3 oleadas (la 4, la 7, la 10…) cambia el tiempo a otro de los del frente
  (`Weather.transition_to`: fundido a negro, se rehacen cielo, nubes y lluvia o nieve, y se
  restauran el entorno y el sol; `Ambience.set_weather` ajusta el fondo sonoro). Si el jugador eligió un
  clima concreto en el menú, no cambia.
Prueba: `SHOTS_ONLY=dura`.

## Costa en supervivencia y captura la bandera
Cuatro de cada diez partidas de supervivencia y de captura la bandera en Normandía y en el norte de
África se juegan junto al mar (`GameMode.coast_backdrop`): playa a un lado del campo, con la flota de
invasión o un puerto. En supervivencia el mar puede quedar a cualquier lado y nadie entra por él
(`edge_point` salta ese borde); en captura la bandera queda al este o al oeste, igual para las dos bases.
En Kursk no hay costa. `GameSession.debug_coast` la fija en las pruebas (`SHOTS_ONLY=costa`).

## Cámara: cabina y exterior con picado regulable
El botón de la cámara (icono de cámara) alterna dos vistas: cabina y exterior. En la exterior, la cámara va detrás y por encima del
tanque y su **picado se regula con la flecha vertical de doble sentido** que hay encima del botón de disparo,
pegada al borde derecho, entre el radar y el botón (`TiltSlider`, `ui/hud/tilt_slider.gd`): el
marcador indica el picado; al deslizarlo hacia arriba la cámara sube y mira más desde lo alto.

- El recorrido (`Tank.CHASE_PATH`, `Tank.chase_frame`) va de rasante y cerca (unos 5º, la antigua
  «trasera») a unos 35º desde 22 m de altura, pasando por la antigua «trasera lejana» (0,35). El
  tope es 35º porque ahí aún se ven unos 200 m de campo por delante; con más picado, los
  enemigos lejanos y la mira (que marca el punto de impacto) subían a la zona de los mensajes y
  del panel del tutorial.
- Agarrada, la flecha se agranda a todo el alto de la pantalla y el juego se pausa (`Hud._tilt_paused`; la cámara sigue al ajuste desde `Hud._process`): el marcador se queda bajo el dedo y desde ahí recorre lo que le falta hasta cada tope, con unas 5 veces más precisión. Al soltar vuelve a su tamaño y reanuda.
- La flecha solo responde a un dedo que empiece sobre ella y lo sigue por su índice, así que no
  interfiere con apuntar (`TouchControls` la tiene entre sus exclusiones). Se esconde en cabina,
  con el zoom y en la batería antiaérea.
- El picado se guarda (`GameSettings.camera_tilt`). Los ajustes de cuando había tres vistas se
  convierten: la «trasera lejana» pasa a exterior con picado 0,35.
- El tutorial (lección de la cámara) pide pulsar el botón de la cámara dos veces y mover la flecha.

- **La mira con la cámara alta.** La mira marca lo primero que encuentra el disparo sobre la línea
  del cañón, y esa distancia da saltos (el borde de un edificio: la pared a 60 m o el campo de
  detrás a 250; el suelo, con el cañón casi a ras, según cabecea el tanque). Desde detrás del cañón
  apenas se notaba; con la cámara alta cada salto movía la mira media pantalla. Ahora la distancia
  se suaviza (`Hud.follow_range`): a algo más cercano va deprisa; a algo más lejano, solo cuando
  lleva 0,3 s siéndolo y poco a poco. Además la mira se pinta en un control aparte (`Hud._sight`)
  por encima de los mensajes y del panel del tutorial, que con la cámara alta le caían encima, y
  mientras hay un mensaje no sube hasta su renglón.

Prueba: `SHOTS_ONLY=camara` (capturas `camara_rasante`, `camara_media`, `camara_picado`).

## Mira con objetivo fijado
Con la cámara por detrás del tanque, la mira se pinta donde la línea del cañón pasa a la distancia del
objetivo fijado (`Hud._aim_screen_point`), con una amortiguación ligera. Antes se pintaba en lo primero
que tocara esa línea sin contar los tanques (el suelo lejano o un punto a 250 m), y desde la cámara
elevada quedaba por encima del objetivo. Sin objetivo fijado cuenta también los tanques. Prueba:
`SHOTS_ONLY=mira`.

## Pantalla de carga
Al entrar en una partida (`ui/loading/`), una pantalla tapa el montaje del campo: un carro de perfil
avanza por un terreno ondulado (ruedas, eslabones y polvo animados, dibujado por código en
`LoadingArt`), con el título de la misión, «CARGANDO…» y una barra de avance. Montar el campo ocupa al
juego entero, así que se hace a trocitos para que la animación vaya fluida:

- la escena se lee del disco en otro hilo (`Loading.open`);
- la arena, el horizonte y el modo de juego ceden un cuadro cada 10 ms de trabajo dentro de sus
  bucles (`await Loading.breathe()`), además de en cada paso grande (`await Loading.step(...)`, que
  mueve la barra). Por eso `GameMode.start` y lo que monta tropas se llaman con `await`;
- mientras carga no se pinta el mundo 3D (`Viewport.disable_3d`: lo tapa la pantalla y pintarlo en
  cada cuadro alargaría la carga); se pinta en los tres últimos cuadros, ya con todo montado;
- el dibujo no da saltos: si un cuadro tarda de más, el carro avanza lo de un cuadro normal.

Lo que no se puede trocear es montar un tanque (unos 10-30 ms en un PC, más en un móvil): al
colocar las tropas la animación va más lenta. Mientras dura, el árbol está en pausa. Sin pantalla
abierta (las pruebas) nada cede y la arena se monta de una vez. `LOAD_TIMES=1` imprime lo que tarda
cada paso y los cuadros largos. En el móvil, el diagnóstico oculto del menú (cinco toques en el
título) enseña cómo fue la última carga: cuadros, duración, el más largo y lo que tardó en pintarse
el campo por primera vez. Prueba: `SHOTS_ONLY=carga` (`CARGA_FOTOS=1` guarda la pantalla a tres
tamaños).

## Seguir en el campo tras la victoria
El menú de misión cumplida (y el de victoria en captura la bandera) ofrece «SEGUIR EN EL CAMPO»,
solo con premium (sin premium sale marcada y lleva a la pantalla que lo explica): se
cierra y la partida sigue donde estaba. El botón de pausa lo devuelve; si destruyen el tanque del
jugador, vuelve solo. Prueba: `SHOTS_ONLY=seguir`.

## Hundir barcos: el puerto de Tobruk
Misión de tipo `sink` (campaña del Eje en África). El 20 de junio de 1942 los carros alemanes llegaron al
puerto de Tobruk y dispararon a los barcos que intentaban salir; el parte del Panzerarmee da por hundidos
una cañonera y seis transportes pequeños. En la misión, esa flotilla (`entities/props/ship.gd`) está
fondeada en la rada, fuera del campo y a tiro desde la orilla; zarpan de uno en uno hacia mar abierto y
hay que hundir cinco de los siete (`needed`). Arden, se escoran y se van a pique; la cañonera responde con
su cañón automático. Los disparos que caen al mar levantan un surtidor de espuma (`Fx.shell_water`).
Sustituye a «El cuartel general» (la campaña ya tenía otro asalto a un cuartel, Bir Hakeim) para seguir
con ocho misiones por campaña. Prueba: `SHOTS_ONLY=barcos`.

## Asaltos: oleadas y carros en posición
En las misiones de asalto (y en la escolta del comandante) el enemigo ya no gotea de uno en uno: entra en
**oleadas** de 2 a 4 carros, juntos y por el mismo lado del mapa (`StoryMode.WAVE_SIZE`, `WAVE_ALIVE`). El
objetivo anuncia la cifra real de blindados de esa dificultad. Una misión puede llevar además carros que
no salen a buscar al jugador (`AIBrain.hold_position`): `dug_in` (en pozos de tirador, con el casco
cubierto por taludes; Operación Ciudadela) u `overwatch` (carros pesados en apoyo desde lejos; La estepa
arde). Cuentan para el total.

## La guerra en el cielo
`levels/weather/sky_war.gd`: pasan formaciones más a menudo y la mitad de los cazas y aviones de asalto
lo hacen en vuelo rasante sobre el campo; más duelos de artillería en el horizonte, salvas de cohetes y
bengalas. Parte de los aviones derribados caen ahora **dentro** del campo, a la vista: solo en suelo
despejado y a más de 30 m de todo tanque, y si alguno se acerca mientras caen se desvían. No hacen daño;
dejan los restos ardiendo un rato (sin colisión). Pasa una formación cada 6-13 s, seis de cada diez
pierden un avión y dos de cada tres cazas van rasantes. Los **bombarderos sueltan su carga sobre el
terreno lejano** (`_bomb_run`): las bombas caen con su parábola siempre a más de 90 m del muro, con
fogonazo, surtidor de humo y el estampido que llega con su retraso. Y hay casi el doble de fogonazos de
artillería en el horizonte.

## Relieve: lomas
`levels/terrain.gd`. Además de las colinas y montañas (empinadas: hacen de pared, como siempre), cada
campo lleva tres o cuatro lomas suaves, de unos 12 grados de pendiente como mucho, por las que suben y
bajan todos los tanques. Cada loma es una función de altura conocida: `TankMovement` posa el tanque en
ella e inclina su chasis (`Tank.chassis`), y `TurretController` compensa esa inclinación para que el cañón
apunte igual que en el llano. La máquina las trata como suelo llano (no cuentan como obstáculo en sus
rutas); para los disparos y la línea de visión llevan un cuerpo en la capa `Terrain.LAYER`, con la que los
tanques no chocan. Nada del decorado se coloca encima de una loma.

## Tanque del jugador
El de serie de cada frente y bando (`Fronts.PLAYER_TANK`) tiene siempre la misma potencia. Con premium,
una misión ya superada se puede repetir con cualquier otro tanque del bando en ese frente (desplegable en
el parte de la misión, o «REPETIR CON OTRO TANQUE» al ganar): `Fronts.player_stats(frente, bando, id)`
cambia la potencia según lo que ese vehículo es frente al de serie (los ligeros corren más y aguantan
menos; los pesados son lentos, duros y pegan más), con su tamaño real y, en los cazacarros de casamata, el
cañón casi fijo: entonces el casco gira solo hacia donde se apunta (`PlayerInputSource`).

## Arranque: vídeo de introducción y elección de idioma

El juego abre en `ui/intro/intro.tscn` (`Intro`), no en el menú:

- **Vídeo de introducción** (`assets/video/intro.ogv`, 9,5 s): la pantalla de carga se vuelve un
  carro de verdad, gira la torreta hacia el espectador, dispara y, sobre el fogonazo, queda el
  título «A TANK / STORY» a máquina, una palabra por cañonazo. Cubre la pantalla entera (se
  recorta lo que sobre) y se salta tocando. Cómo está hecho: `assets/video/CREDITS.md`.
- **Aire de película de guerra antigua**: casi en blanco y negro tirando a sepia, con grano,
  parpadeo, rayas y motas. Va en el propio vídeo y la pantalla de idioma lo continúa (el fondo y
  el título repiten tono y grano; `shaders/old_film.gdshader` pone las rayas y el parpadeo). Las
  banderas y los colores del título se quedan en color.
- **La primera vez** (`GameSession.language_chosen`), al acabar el vídeo se queda en esa misma
  imagen: `TitleCard` pinta el título con las mismas letras y medidas (coincide al píxel), lo
  aparta a la izquierda y salen las diez banderas. Al tocar una cambia el idioma y **el título se
  viste con esa bandera** (`shaders/title_flag.gdshader`: la bandera se extiende por el bloque y
  cada letra enseña su trozo, con un perfil claro para los colores oscuros). De entrada sale el
  idioma del móvil si el juego lo habla. «EMPEZAR LA BATALLA» lleva al menú.
- **Desde el menú**, la bandera de idioma vuelve a esta pantalla (sin vídeo) para cambiarlo.
- **Cada bandera que se toca suena con un cañonazo** (`Intro._fire`), como las palabras del título
  en el vídeo.
- **Los menús** (portada en 3D, textos y botones) llevan el mismo aire de película antigua:
  `MainMenu._build_film` pone encima `shaders/film_view.gdshader` al 90 %, algo más claro, con menos
  grano y casi sin baile de la imagen, para que se lea y se toque a gusto.
- **Las demás veces**, del vídeo al menú. A quien ya jugaba antes no se le pregunta el idioma.

Prueba `arranque`.

## Cazas que ametrallan y derribos a la vista

**Ametrallamiento** (`entities/air/strafe.gd`, `shaders/strafe_lane.gdshader`). Desde la tercera
misión de cada campaña, y desde la oleada 3 en supervivencia (`GameMode.strafes_active`), la mitad
de los ataques aéreos enemigos (`STRAFE_SHARE`) ya no es un bombardeo sino un caza que ametralla:

- La radio dice de dónde viene (norte, este, sur u oeste: `strafe_n`…`strafe_w`, en los diez
  idiomas) y en el suelo se marca un pasillo de 170 × 12 m que pasa por donde está el tanque. No
  va relleno (era demasiado rojo): dos rayas de trazos en los bordes y, por dentro, dos rayas que
  se cierran de fuera hacia el centro como cuenta atrás, igual que el anillo del bombardeo; en
  cada punto se juntan justo cuando llegan allí las balas. También sale en el radar.
- A los 5 s (`WARNING`; un tanque gira despacio) el caza baja, enfila el pasillo y lo barre: dos
  hileras de impactos cosen el suelo (`Fx.bullet_ground`: un pellizco de tierra, una bocanada
  pequeña de polvo, algún rebote) y bajan trazadoras finas desde las alas (`Fx.strafe_tracer`).
  La cuenta de la pantalla es hasta que las balas llegan a la altura del tanque.
- Quien siga dentro cuando le llegan pierde 30 de blindaje (`DAMAGE`), una sola vez: castiga, no
  mata. Vale igual para los aliados. Se esquiva saliendo de lado.
- No cambia la frecuencia de los ataques aéreos (`raid_interval`): alterna con el bombardeo.
- Sonidos: el motor es el del caza de ambiente y el cañón, la ráfaga real de 20 mm de la batería
  antiaérea. No se ha encontrado una grabación libre de un ametrallamiento real.
- Es igual en los tres frentes y con los dos bandos (decisión del autor: jugabilidad antes que
  fidelidad; en Normandía la aviación alemana apenas atacaba a los carros aliados).
- En francés, el texto de la voz del este es «l'este» a propósito: Kokoro lee «l'est» como el verbo.

**Derribos a la vista** (`SkyWar.VIEW_SHARE`). Caía un avión cada 16 s de media, pero casi siempre
a la espalda del jugador (en la prueba, 2 de 62 delante de la cámara). Ahora tres de cada cuatro
formaciones que van a perder un avión pasan por un punto despejado a 85-195 m por delante de lo que
mira el jugador y el avión cae allí (en la prueba, con la cámara girando, uno de cada tres). Al
caer, el motor se embala: su zumbido sube de tono hasta el suelo. Pruebas `ametralla` y `sky`.

## Aliados
En la historia salen dos aliados más de los que marca cada misión (`StoryMode.EXTRA_ALLIES`), con el
blindaje reforzado, y por cada uno que cae entra un refuerzo por el borde sur hasta agotar la reserva.
Supervivencia no tiene aliados; captura la bandera sigue siendo 4 contra 4.
Una misión marcada `"solo": true` en `data/missions/campaign.gd` se juega sin aliados ni refuerzos
propios (y sin los botones de órdenes). En prueba en la segunda misión de cada bando en el Norte de
África («Combustible enemigo» y «El aeródromo británico»), que resultaba demasiado fácil.

Con la orden «todos conmigo» los aliados marchan en formación (`entities/enemies/ai/formation.gd`): una
cuña abierta por detrás del jugador, con cada puesto a 18 m o más de los demás y del propio jugador,
ninguno por delante de él y la calle del centro libre para que pueda recular o dar media vuelta. La
formación sigue el rumbo de marcha del jugador (no gira si él gira parado), se invierte en vez de barrer
por delante cuando da media vuelta, corre a un hueco libre los puestos que caen dentro de un edificio y
reparte los puestos para que nadie se cruce. Cada aliado mantiene su puesto (`PatrolState._keep_station`):
acompasa su velocidad a la del jugador, se para cuando él se para, recula si el puesto le queda detrás,
no pasa rozando a un compañero y se aparta si el jugador viene hacia él. Lejos de su puesto lo deja todo
para volver; cerca, sigue saliendo a por el enemigo que vea.

## Cultivos que se aplastan
El trigal y los girasoles se tumban al paso de los tanques (el jugador, los aliados y los enemigos)
y se quedan tumbados: cada tanque deja su calle. `CropTrample` (`entities/props/crop_trample.gd`)
cuelga de cada campo con un mapa de lo pisado (un byte por cada medio metro) y cada décima de
segundo estampa en él la huella (`Tank.footprint`) de los tanques que hay dentro. El material del
cultivo (`VectorMaterials.crop`, uno por campo, sobre `textured_fill.gdshader`) lee el mapa en el
sombreador de vértices: donde está pisado baja las hileras a un décimo de su altura, las ensancha
para que tapen la calle entre hileras y las oscurece. Para poder tumbarse por tramos, las hileras
van partidas cada 1,6 m (`PropFactory.CROP_SEGMENT`). El cambio ocurre bajo el casco, así que no
se ve el momento. Prueba: `SHOTS_ONLY=trigo` (capturas `trigo_trigal_alto`, `trigo_girasoles_alto`).

## Ayudas para ver mejor
- **Vienen activadas de entrada**, igual que el movimiento fácil y el apuntado automático
  (`GameSettings`); se quitan en Opciones o en la pausa. Las instalaciones que ya tenían ajustes
  guardados las reciben activadas una vez (`GameSettings.DEFAULTS_VERSION`).
- Opciones «Destacar enemigos (borde amarillo)» y «Destacar objetivos (borde azul)»: edificios objetivo,
  comandante enemigo, bandera enemiga y salida de las misiones de ruptura (`shaders/outline.gdshader`; el
  borde nunca baja de un píxel y medio de grosor, para que se vea de lejos).
- Siempre: los tanques de la máquina llevan un contorno oscuro de un píxel (`shaders/contour.gdshader`) y
  todos una sombra de contacto bajo el casco (`shaders/contact_shadow.gdshader`), que los separan de un
  terreno de color parecido.
- El menú de opciones de la partida se monta a la mayor escala que cabe en la pantalla
  (`Hud._fit_pause_menu`), con interruptores y deslizadores grandes (`ui/ui_kit.gd`).

## Tutorial
Modo propio (`levels/modes/tutorial`): diecisiete lecciones (las dos últimas antes del combate final enseñan las órdenes a los aliados) en un campo de prácticas. Se ofrece la
primera vez que se abre el juego y está siempre en el menú. Lo ofrecido y lo completado se
guardan en la sección `tutorial` de `user://progress.cfg`.

## Sonidos de motor
Los motores de tanque y de avión son grabaciones reales (ver `assets/audio/CREDITS.md`).
`tools/audio_fetch` las descarga de Wikimedia Commons desde GitHub Actions (rama `audio`) y
`python3 tools/sound_gen/real_loop.py` convierte un tramo estable en un bucle sin costura.

## Paisaje detallado (rama `realismo`)
OPCIONES (menú principal y pausa) → «PAISAJE: ALTO / MEDIO / BAJO» (`GameSettings.scenery`, ALTO de serie;
en la pausa vale desde la próxima batalla). Todo está en `levels/scenery.gd` (`Scenery`):
- **BAJO**: el aspecto de siempre, todo generado por código.
- **MEDIO**: fotos CC0 de ambientCG (`assets/textures`, ver su `LICENSE.txt`; no exigen créditos):
  - Copas de árbol hechas de 90-120 «ramilletes» (tarjetas con el atlas `leaves_atlas.png`, compuesto
    con la hoja Leaf001) con normales de esfera, oclusión, vaivén con el viento y luz a contraluz
    (`shaders/leaf_cards.gdshader`); el tronco sube dentro de la copa con 3-4 ramas y corteza Bark001
    (`shaders/bark.gdshader`). Manzanos, abedules y acacias. Al arder, las hojas se calcinan
    (`Remains.scorch`).
  - Setos del bocage: el seto de siempre queda dentro, oscuro, y por fuera ramilletes (`Scenery.hedge_cards`).
  - Suelo y cintas (caminos, orillas…): grano de foto (Grass004, Ground003, Gravel022) multiplicado
    sobre los colores de cada frente, a dos escalas para que no se note la repetición. Las texturas
    guardan solo el detalle (la foto entre su color medio, a la mitad), así que nieve, lluvia,
    playa y paletas de cada frente siguen igual.
  - Agua de río casi sin color propio, lisa como un espejo (refleja el cielo), y orillas con menos barro.
- **ALTO**: además, sondas de reflejo (`ReflectionProbe`, una cada ~70 m de cauce, se fotografían una vez
  0,6 s después de montar el campo) que solo recibe el agua (capa `Scenery.WATER_LAYER`): reflejan
  puentes, orillas y árboles.

- **Objetos del escenario (MEDIO y ALTO)**: grano de foto en los shaders comunes (`surface_box` y
  `textured_fill`), con uniformes globales que pone `Scenery.apply_globals()` al montar el campo y la portada:
  ladrillo (Bricks085) y sillería (Bricks113A) sustituyen al aparejo procedural (ladrillo si el color es
  rojizo), hormigón, yeso, madera (tablas, puertas, troncos), tierra en taludes y sacos, roca en tres
  proyecciones, y tejas o pizarra en los tejados según su color. Muchas casas enlucidas llevan entramado
  de madera normando (`PropFactory._colombage`, una sola malla por casa, sin sombra y solo de cerca).
- **Forma de las casas (MEDIO y ALTO)**: tejado a dos aguas de verdad (`PropFactory._gable_roof`): dos faldones
  con grosor que vuelan sobre muros (aleros) y hastiales, y cumbrera, en una sola malla; los hastiales,
  del material de los muros. En casas, casas de pueblo y la nave de la iglesia. Las casas llevan además
  dinteles sobre puerta y ventanas, peldaño, esquinas de sillería (las que no tienen entramado;
  `_house_trim`, una malla por casa) y contraventanas con grosor colgadas de su gozne, entreabiertas o
  alguna cerrada. El entramado normando sigue en los hastiales (pendolón, tirante y jabalcones).
- **Pinos (MEDIO y ALTO)**: pino silvestre con tronco alto rojizo y pisos de ramillas de acículas (atlas
  `pine_atlas.png`, dibujado; `Scenery.pine_crown_mesh`). Los bosquetes de Kursk mezclan ahora abedules y
  pinos (dos de cada tres bosquetes llevan pinos).
- **Hierba en 3D (ALTO, no en el desierto ni con nieve)**: `GrassField` (`levels/grass_field.gd`,
  `shaders/grass.gdshader`): una rejilla de matas (atlas `grass_atlas.png`, sin compresión VRAM: con ella
  salía negra en el ordenador) que acompaña a la cámara en un radio de 17 m; cada celda del mundo tiene
  siempre la misma mata. Al montar el campo se mira cada 2 m si puede crecer (no en ríos y orillas,
  cintas de suelo —caminos, calles, plazas—, playa ni trigales: las cintas guardan su trazado en la
  meta `ribbon`) y a qué altura está el suelo. Se aplasta bajo los tanques cercanos. En la estepa, más
  alta y pajiza.
- **Palmeras (MEDIO y ALTO)**: penacho de 16 hojas arqueadas, cada una una tira doblada en V con la textura
  `palm_frond.png` (foliolos dibujados con el color de la foto Leaf001; `Scenery.palm_crown_mesh`).
  Los abetos (`PropFactory.tree`) no salen hoy en ninguna misión, así que siguen como estaban.
- **Trigales (MEDIO y ALTO)**: hileras juntas (sin calles), con tallos más oscuros hacia el pie y el moteado
  de las espigas por arriba (`textured_fill`, patrón 9), y encima espigas de verdad: tarjetas con el atlas
  `wheat_atlas.png` (matas dibujadas con su grano y sus barbas) que giran hacia la cámara
  (`wheat_cards.gdshader`, `Scenery.wheat_cards_mesh`). Olas de viento cruzan el campo: mecen las espigas y
  aclaran la masa a su paso. Se tumban con el mismo mapa de lo pisado (`CropTrample`); de lejos (>150 m) solo
  la masa.
- **Rompiente en la playa (MEDIO y ALTO)**: `shaders/surf.gdshader`, una franja a lo largo de la orilla: la
  ola rota llega como espuma (foto Foam002), sube por la arena como lámina de agua y se retira dejando
  la arena mojada. El reloj de las olas (`surf_clock`, `surf_size`: una ola cada 7 s, de tamaño al azar) lo
  lleva `Ambience`, que hace sonar el golpe de cada ola (`surf_1..4.ogg`, cortados de la grabación del
  mar) justo cuando la espuma llega a la orilla; las rompientes del mar (`sea.gdshader`) van al mismo
  compás también en BAJO. De fondo queda el rumor del mar con filtro de graves (`amb_sea_far.ogg`).
  Capturas: `SHOTS_ONLY=realismo REALISMO_MISION=0_0_0` (`_playa_llega/sube/baja`).

Las texturas se descargan con `.github/workflows/assets-fetch.yml` (rama `assets-fetch` → `assets-raw`)
y se preparan con `python3 tools/assets_fetch/make_textures.py CARPETA_ASSETS_RAW` (importadas con
compresión VRAM y mipmaps). Capturas de comparación: `SHOTS_ONLY=realismo` (`REALISMO_PAISAJE=0,2`,
`REALISMO_MISION=bando_frente_misión`; usa `GameSession.debug_seed` para que el mapa salga igual).

## Edificios que se rompen por donde les dan
En todos los niveles de paisaje (`entities/props/building_damage.gd`, `BuildingDamage`). Los edificios
llevan su planta y el material de sus muros (`BuildingDamage.mark`: casas, casas de pueblo, isbas,
casas del desierto, bloques, la nave y el campanario de la iglesia, la iglesia ortodoxa, la estación,
el morabito, el granero, el molino y el palomar de la granja). Cada impacto que no lo tumba (`Destructible.take_hit`):
- abre un boquete en el muro (o el tejado) por donde ha dado: negro, con el borde mellado de ladrillo o
  piedra rota y el tizne alrededor (`shaders/damage.gdshaderinc`, hasta 6 por pieza, en `surface_box` y
  `textured_fill`; los materiales compartidos de los tejados se duplican al primer impacto);
- revienta las ventanas cercanas (hueco negro y lluvia de cristales) y apaga las que estaban encendidas;
- las contraventanas cercanas salen volando y caen al suelo;
- con menos de la mitad de aguante, arde por dentro y echa humo por el boquete.
Al caer, el tejado y lo alto se vienen abajo, pero quedan en pie los muros del lado contrario al último
impacto, más bajos cuanto más cerca de él, con los huecos tiznados, vigas carbonizadas y cascotes
(`BuildingDamage.ruin_shell`, dentro de los restos: no estorba ni para disparos).
Capturas: `SHOTS_ONLY=realismo REALISMO_DANOS=1 REALISMO_MISION=0_0_6` (`_casa_danada`, `_casa_ruina`).

## Anuncios (AdMob)

- Intersticial: al pasar a la siguiente partida tras ganar una misión de la historia y al acabar una de
  supervivencia. Nunca durante el combate ni tras perder en la historia. Política: ninguno en los dos
  primeros finales de la sesión, luego como mucho uno cada dos finales y siempre con 3 minutos de margen.
- Recompensado: en la pantalla premium, «Ver un anuncio y jugar esta misión» abre esa misión de pago una
  vez (hasta superarla). Solo se ofrece para la siguiente misión por jugar.
- Premium quita todos los anuncios. Sin consentimiento (UMP) tampoco se piden; en las regiones que lo exigen
  hay un botón «Privacidad de los anuncios» en Opciones.
- La ventana de consentimiento de Google no sale hasta llegar al menú principal (y al menos 5 s después de
  abrir el juego), 1,5 s después de que se vea el menú: la primera vez tapaba el vídeo de entrada y la
  elección de idioma (`Ads.menu_reached`). Si para entonces ya se ha entrado en una partida, espera a la
  siguiente vuelta al menú. Antes de eso no se pide ningún anuncio.
- El AAB de Google Play lleva los anuncios **reales** (`IS_REAL = true` y los dos ID de bloque en
  `core/ads_config.gd`; `is_real=true` y el ID de aplicación en `addons/AdmobPlugin/android_export.cfg`; la
  verificación comprueba que coinciden). Los APK de pruebas usan siempre los de prueba de Google.
- Si una carga falla (sin red, o «sin relleno» mientras AdMob no tiene anuncios para la app) se reintenta
  al minuto, a los dos, a los tres... y después cada cinco, sin dejar de intentarlo.
- Diagnóstico: cinco toques seguidos en el título «A TANK STORY» del menú enseñan en una esquina el estado
  de los anuncios (en marcha o no, consentimiento, si hay alguno cargado, cuándo toca el próximo y el
  último error de Google). Funciona también en la versión de Google Play; en los APK de pruebas está
  siempre a la vista.
- Plugin oficial `godot-sdk-integrations/godot-admob` v7.0 (paquete Android ya compilado, ver
  `addons/AdmobPlugin/ORIGEN.txt`).

## Nivel premium

En el modo historia, las tres primeras misiones de cada frente son gratuitas y el resto exige premium
(`core/premium.gd`). Premium también quita los anuncios. Supervivencia, captura la bandera,
tutorial y fichas siguen libres. La compra con Google Play Billing aún no está conectada: en el APK de
pruebas hay un botón «[PRUEBAS] Activar premium» en la pantalla premium.

## Publicar en Google Play (AAB firmado)
Workflow `build-aab.yml` (Actions > *Build AAB (Google Play)* > *Run workflow*, o una etiqueta `aab-N`).
1. Una sola vez, crear en GitHub (*Settings > Secrets and variables > Actions*) tres secretos:
   `RELEASE_KEYSTORE_BASE64` (la clave de subida en base64), `RELEASE_KEYSTORE_PASSWORD` y `RELEASE_KEY_ALIAS`.
   La misma contraseña protege el almacén y la clave. Sin ellos el workflow compila con una clave
   desechable («modo prueba») solo para validar; ese AAB **no** se publica y **no** sirve para Google Play.
2. El AAB firmado queda en la release privada **aab-latest** (solo se conserva el último). El `versionCode`
   es el número de ejecución de este workflow y `versionName` es `0.2.N` (los APK de pruebas son `0.1.x`).
3. Cada ejecución comprueba el AAB (`tools/aab/inspect_aab.sh`): `targetSdk` ≥ 36, no depurable, permisos
   previstos, librerías nativas alineadas a 16 KB y firma. El informe queda en la rama `aab-report`.
4. Subir el AAB a Play Console. Se usa **Play App Signing**: la clave de este repositorio es solo la de
   *subida* (si se pierde, Google permite restablecerla). El nombre de paquete `com.pabloprieto.tankahead`
   es **permanente** en cuanto se sube el primer AAB.
5. Los textos de la ficha (incluido el aviso de voces IA, obligatorio por la licencia de Supertonic) están en `store/`.

## Comprobación
`verify.yml` se lanza a mano (Actions → Verify → Run workflow, o `gh workflow run verify.yml --ref RAMA`); ya no corre en cada push porque gastaba casi la mitad de los minutos de Actions del plan gratuito. Las mismas pruebas se pasan antes de subir con `SHOTS_ONLY="…" godot --headless --path . res://tools/verify/shots.tscn`. Prueba las misiones nuevas, la navegación de los tanques aliados, su formación al seguir al jugador (recta, giros, media vuelta, marcha atrás, en campo abierto y entre casas) y el tutorial completo
(un jugador automático hace la acción correcta en cada lección) sin gráficos, y guarda capturas y registros en la rama `verify-shots`.
También comprueba que los tanques suben y bajan las lomas (y siguen sin poder subir a las colinas), que el menú de opciones cabe en
pantalla en los diez idiomas, las fichas de los tanques que puede llevar el jugador, los refuerzos aliados y los bordes de ayuda.
Con los trazados: arranca las 48 misiones y comprueba que todo sigue siendo accesible y que nada queda dentro de un río (`mapas`), que los
aliados cruzan el río por los pasos y que un tanque no lo cruza por donde no hay paso (`rios`), y que ningún avión derribado cae sobre un tanque.
`SHOTS_ONLY=vista_mapas` (a mano) guarda vistas de los mapas nuevos y `SHOTS_ONLY=vista_frentes` las del paisaje de cada frente
(`FRENTE_SOLO`, `FRENTE_LADOS`, `FRENTE_ALTO`, `FRENTE_HUELLAS`). `intro` comprueba la entrada aérea y `barcos` la misión de Tobruk; el
cielo (`sky`) comprueba además que las bombas de los aviones de ambiente caen siempre fuera del campo.
Y, ya con gráficos, que los bordes de ayuda y el contorno de los tanques no cambian las sombras del campo: son el modelo hinchado y en la
pasada de sombras se reducen a un punto (`IN_SHADOW_PASS`), porque ahí el grosor «en píxeles» sale de metros.

### Botones con icono

Los botones del HUD llevan un icono dibujado por código (`ui/hud/hud_icon.gd`) en vez de texto:
prismáticos (se ponen en ámbar cuando están en uso), cámara, misil y avión (con los que quedan en
una esquina), mira tachada (soltar el objetivo fijado), libro (ficha histórica) y rueda dentada
(opciones). El botón de disparo muestra un proyectil. Los textos y las locuciones del tutorial
nombran los botones por su icono («pulsa los prismáticos»), en los diez idiomas.

### Graduaciones del jugador

Méritos (`core/ranks.gd`): misión de la historia ganada por primera vez 100, tutorial 50, cada
oleada que mejora el récord de supervivencia 10 y victoria en captura la bandera 40. Once
graduaciones, de recluta (0) a coronel (4.800 y las 48 misiones ganadas). A quien ya jugaba se le
cuentan, la primera vez, sus misiones, el tutorial y su récord. La chapa del menú principal
(`ui/rank_panel.gd`, divisa en `ui/rank_badge.gd`) enseña la graduación y la barra hasta la
siguiente; al tocarla sale el escalafón. Al ascender, aviso encima del panel de fin de partida
(o del resumen del tutorial) y la radio da la enhorabuena (`promotion`). Prueba: `rangos`.

## Versión de PC (rama `pc`)
Prueba para Windows y Linux con el mismo proyecto. `build-pc.yml` exporta en cada push a `pc` y
publica una versión previa `pc-v0.1.N` en Releases; lanzado a mano, saca además capturas de las
tres batallas con el renderizador de PC y con el de móvil (rama `pc-shots-out`).

- Las exportaciones de escritorio llevan la etiqueta `desktop_build` (`PcBuild.active()`): usan
  Forward+ (`rendering_method.desktop_build`), pantalla completa, sin anuncios y con el juego
  completo (`Premium.is_premium()`). Android sigue con el renderizador «mobile» y sin cambios.
- `core/pc_controls.gd` y `ui/desktop/controls_panel.gd`: teclas cambiables (una por acción, se
  intercambian si chocan), en CONTROLES del menú principal y de la pausa; de entrada flechas para
  mover, W A S Z para la torreta y espacio para disparar (`user://controls.cfg`).
- `ui/desktop/desktop_controls.gd`: teclado, ratón y mando; escribe en los mismos campos que los
  controles táctiles, así que apuntado, movimiento fácil y batería antiaérea funcionan igual.
- `core/pc_graphics.gd`: calidad MÍNIMA / BAJA (renderizador «mobile», a 60 % y 85 % con FSR) y
  MEDIA / ALTA (Forward+ con SSAO, SSIL, sombras y suavizado), en el menú de pausa junto a
  pantalla completa, ratón y eje invertido. La primera vez se elige según la tarjeta gráfica
  (integrada → MÍNIMA). El renderizador se guarda en `override.cfg` junto al ejecutable y, si no
  coincide al arrancar, el juego se reabre solo una vez (`PcBuild.ensure_renderer`).
- Para probarla en el editor o en Linux: `godot -- --desktop`; solo los gráficos, `-- --pc-graphics`.
- Tutorial con teclas: `levels/modes/tutorial/tutorial_pc_texts.gd` cambia los pasos que hablan de
  joystick, dedo o iconos táctiles por las teclas de quien juega (y calla esas locuciones). Los
  textos de PC están traducidos a los 9 idiomas.
- Tres versiones por compilación: completa; completa para Alemania (`germany_build`, sin los
  cuatro extractos de discursos de Hitler de la radio del menú, que tampoco van en el paquete); y
  demo (`demo_build` + `germany_build`: tres misiones por frente y botón a Steam). Pruebas:
  `-- --desktop --demo --germany`.
- `core/achievements.gd`: 11 logros (lista en `LIST`, identificadores `ACH_…` para darlos de alta
  en Steamworks). Se guardan en `user://achievements.cfg` y se envían a Steam si existe el objeto
  `Steam` (complemento GodotSteam, aún no incluido).
- Al tener App ID de Steam: ponerlo en `PcBuild.STEAM_APP_ID` (activa el botón de la demo) y
  añadir GodotSteam para los logros.
- El .exe lleva icono, nombre «A Tank Story», versión y copyright (`modify_resources`); no está
  firmado (hace falta un certificado de firma de código de pago).
