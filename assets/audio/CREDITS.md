# Créditos de sonido

- Cañonazo de los carros (`cannon.ogg`): un disparo de «VOC_220925-2130_FR_CannonShots» de
  **kevp888 (Kevin Luce)**, www.freesound.org (https://freesound.org/s/654077/), **CC BY 4.0**:
  un cañón antiguo auténtico disparando en una recreación histórica napoleónica en el parque del
  castillo de Malmaison (Rueil-Malmaison, Francia), en septiembre de 2022, grabado con una Olympus
  LS-100. Recorte de 1,5 s desde el disparo, compresión ligera y pico inicial redondeado 4 dB.
  Elegido de oído por el autor del juego entre cuatro candidatos.
- Cañones lejanos del duelo de artillería del horizonte (`distant_gun_1.ogg` a `distant_gun_4.ogg`):
  cuatro disparos de «Cannon shots» de **Andykub** (Freesound 415293, **CC0**): cañonazos de una
  exhibición aérea grabados de lejos, desde una ventana, con un micrófono de condensador de
  membrana grande. Recorte de 1,4 s y compresión ligera. Casi todo eran graves, que un móvil no
  da: desde la 0.1.117 llevan los armónicos del retumbo y el cuerpo del estampido realzados
  (`tools/sound_gen/distant_guns_phone.py`).
- Explosiones (la de siempre) e impactos: mezclas propias a partir de sonidos de **Kenney** (www.kenney.nl),
  packs *Sci-Fi Sounds*, *Impact Sounds* y *Desert Shooter Pack*, con licencia
  **CC0 1.0 (dominio público)**. Obtenidos de la copia de github.com/series-ai/jam-ready-assets.
- Explosión real, en prueba (`explosion_real.ogg`): «FliegerbombensprengungMuenchen2012» de
  Simon Aschenbrenner (Wikimedia Commons, **CC BY 3.0**): la detonación controlada de una bomba de
  aviación de 250 kg de la Segunda Guerra Mundial en Schwabing (Múnich) el 28 de agosto de 2012,
  grabada a unos 300 m. Recorte de 2,8 s desde la detonación y nivel igualado; la grabación satura
  en el primer instante.
  Suena en lugar de la explosión de Kenney mientras esté encendido el ajuste «Explosiones reales
  (prueba)» del menú de pausa. Se eligió por su ficha y por el análisis de la onda y del
  espectrograma, sin escucharla.
- Lluvia y trueno: sintetizados por código para este proyecto.
- Motores de tanque (grabaciones reales, Wikimedia Commons, **CC BY-SA 3.0**, Nederlands Instituut
  voor Beeld en Geluid). Los bucles del juego son adaptaciones (recorte, fundido en bucle y
  ecualización) y se distribuyen con la misma licencia CC BY-SA 3.0:
  - `engine_idle.wav`: «Sherman tank, rijden, stationair en stoppen» (ralentí de un Sherman).
  - `engine_tank.wav`: «Sherman tank, rijden en manoeuvreren» (Sherman pasando de cerca).
  - `engine_heavy.wav`: «Centurion tank, starten, rijden en stoppen»
    (grabado a bordo de un Centurion, motor Rolls-Royce Meteor, el mismo del Cromwell).
- Motores de avión (grabaciones reales, Wikimedia Commons), adaptados igual y con la misma licencia:
  - `plane_fighter.wav`: «RR Merlin 66-266» de Peter Ellis, **CC BY-SA 3.0** (motor Rolls-Royce
    Merlin de un Spitfire Mk VIII/XVI, Temora Aviation Museum).
  - `plane_bomber.wav`: «McDonnell Douglas DC-3 Dakota, vliegen», Beeld en Geluid, **CC BY-SA 3.0**
    (bimotor de la época en vuelo).
- Música («menu_theme», «battle_theme»): composición original para este juego, interpretada con
  la fuente de sonido FluidR3_GM (licencia MIT) mediante FluidSynth.
- Estampido de la antiaérea (`flak.ogg`): un disparo de «Sexton artillery firing» de
  LouiseBrown1981 (Wikimedia Commons, **CC BY-SA 3.0**): cañón autopropulsado Sexton de 25 libras,
  de la Segunda Guerra Mundial, disparando en Fort Nelson. Recortado y ecualizado; misma licencia.
  Sin el silbido que traía de fondo tras el estampido (`tools/sound_gen/clean_flak.py`).
- Cañón automático antiaéreo (`aa_burst.ogg`, `aa_fire.wav`, `aa_tail.ogg`): una ráfaga de «Flabshoot»
  de Kobel (Wikimedia Commons, **CC BY-SA 3.0**), vídeo de un ejercicio de tiro de la antiaérea suiza
  (la ficha no dice el modelo del cañón; cadencia medida, unos 17 disparos por segundo). Recorte, bucle
  del tramo central y cola; misma licencia. La grabación satura en los disparos.
  `aa_burst_far.ogg` es la misma ráfaga oída de lejos (los antiaéreos del cielo de fondo), con el
  cuerpo realzado para el altavoz de un móvil (`tools/sound_gen/distant_guns_phone.py`).
- Chapuzón de un proyectil en el agua (`splash.ogg`): «Rock Splash» de Fission9 (Freesound 583348,
  **CC0**): una piedra de 3 a 5 kg cayendo a un arroyo.
- Ambiente de cada frente (bucles hechos con `tools/sound_gen/field_sounds.py`, que elige el tramo más
  parejo de cada grabación):
  - `amb_normandy.wav`: «Gentle breeze and birds singing» de ezwa (pdsounds, Wikimedia Commons,
    **dominio público**): brisa con una curruca capirotada y un pinzón.
  - `amb_africa.wav`: «Desert binaural Wind» de Benbojangles (Freesound 457159, **CC0**): viento que
    arrastra arena en el desierto del interior de Fuerteventura.
  - `amb_kursk.wav`: «Summer meadow - Houghton Lodge» de richwise (Freesound 815552, **CC0**): insectos
    en la hierba alta y seca de un prado en verano, con algún pájaro y brisa.
  - `amb_sea_far.ogg` y `surf_1.ogg`…`surf_4.ogg`: de «Waves On The Beach (Sand Wash)» de ralph.whitehead
    (Freesound 470648, **CC0**), oleaje en una playa de arena del Atlántico (Falmouth): el rumor de fondo
    es la grabación entera con un filtro de graves (lejana, sin golpes), y cada `surf_N` es una ola
    suelta cortada de ella (el golpe, a 0,9 s del principio), que suena al compás de la espuma.
- Gaviotas: `gull_herring.ogg`, de «XC707075 - European Herring Gull - Larus argentatus» (Sonothèque
  ADVL, Wikimedia Commons, **CC0**); `gull_med.ogg`, de «Yellow-legged Gull - Larus michahellis
  michahellis» de Cedric Mroczko (Wikimedia Commons, **CC BY-SA 4.0**; recorte con la misma licencia).
- De Freesound se usa la escucha previa de alta calidad (MP3), que es pública. Estas grabaciones se
  eligieron por su ficha, su licencia y la forma de la onda, **sin oírlas**.
- Voz de radio «air_phase» (aviso de ataque aéreo): Kokoro TTS, voz «em_santa», con efecto de radio.
- Radio del menú, bando alemán, partes militares (`radio_de_0` a `radio_de_3`): textos originales
  locutados con la voz «Thorsten» (Thorsten-Voice, dataset CC0) y Piper TTS. No son grabaciones de época.
- Radio del menú, grabaciones de época (extractos recortados y filtrados como una emisora de onda
  media). Descargadas de Wikimedia Commons, donde figuran como **dominio público**:
  - `radio_al_0`, `radio_al_1`: Winston Churchill, «Be Ye Men of Valour», BBC, 19-5-1940.
  - `radio_al_2`, `radio_al_3`: Dwight D. Eisenhower, orden del día del Día D, junio de 1944 (US Army).
  - `radio_al_4`: Franklin D. Roosevelt ante el Congreso, 8-12-1941.
  - `radio_al_5`: Neville Chamberlain, declaración de guerra, 3-9-1939.
  - `radio_al_6`: Guy Byam (BBC), salto en paracaídas del Día D, junio de 1944.
  - `radio_al_7`: BBC Home Service, cruce de la frontera holandesa, 4-9-1944.
  - `radio_al_8`: Yuri Levitán, anuncio del ataque alemán a la URSS (regrabación de los años 50).
  - `radio_de_4`: Adolf Hitler, fragmento sobre los tratados internacionales (archivo «Hit43.ogg»).
  - `radio_de_5` a `radio_de_7`: Adolf Hitler, discurso radiado del 30-1-1945. Extractos elegidos
    con la transcripción delante: llamamiento a resistir y referencias a la guerra, sin los
    pasajes de odio. Se usan como documento histórico de ambiente, igual que en un documental.
- Voces en español de tripulación y radio: Kokoro TTS (Apache 2.0), voces «em_alex» y «em_santa»,
  con efecto de radio añadido.
- Voces en inglés de tripulación, radio y tutorial (`assets/voice_en`): Kokoro TTS (Apache 2.0), voces «am_michael» y «bm_george», con el mismo efecto de radio.

- Carro en marcha del tanque propio (`engine_drive.wav`): el sonido del carro avanzando al principio
  del vídeo de introducción (`assets/video/intro.ogv`), generado con **PixVerse** junto con el vídeo.
  Recortado, rehecho en bucle de 10 s, sin el silbido y ecualizado con `tools/sound_gen/intro_engine_loop.py`.
  **Mismo pendiente que el vídeo: confirmar que el plan de PixVerse permite el uso comercial**
  (ver `assets/video/CREDITS.md`). Entre la 0.1.118 y la 0.1.130 sonó un Sherman de verdad («Sherman
  tank, met grote snelheid rijden», Beeld en Geluid, CC BY-SA 3.0, `tools/sound_gen/sherman_drive_loop.py`);
  se quitó porque en el móvil sonaba peor. Sigue en el historial de git.

- Sirena antiaérea (`air_raid_siren.ogg`): «Air Raid Siren» de **cocaine** (Freesound 157463, **CC0**),
  sirena de motor grabada en Bulgaria. Dos ciclos de subida y bajada (`tools/sound_gen/siren_and_whistle.py`).
- Silbido de bomba que cae (`bomb_whistle.ogg`): el silbido de «Incoming Artillery» de **bendodge**
  (Freesound 170991, **CC BY 3.0**, https://freesound.org/people/bendodge/sounds/170991/), cortado antes
  de su explosión (`tools/sound_gen/siren_and_whistle.py`).

- Respiración del soldado al correr (`running_breath.ogg`). Interpretación de SPAudiobooks grabada en cabina, mezclada en mono, con filtrado suave y fundidos en los extremos del bucle. «Breathe Running», CC0. https://freesound.org/people/SPAudiobooks/sounds/843335/

- Aviso de radio para recoger los planos. Voz sintética generada en los diez idiomas con Supertonic 3 de Supertone y el filtrado de radio del juego.
