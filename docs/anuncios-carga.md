# Carga de anuncios: diagnóstico y propuesta (14/12/2026)

Datos AdMob 30/11–14/12/2026: la app solicita mucho y muestra poco. Tasa de anuncios
mostrados 2,92 % (recompensado 2,72 %, intersticial 3,14 %, España 6,47 %), con respuesta
alta fuera de España (82–84 %; mediación 91,27 %). No es llenado, ni políticas, ni
app-ads.txt, ni bloqueos: es precarga.

## Causa en código (antes de esta rama)

- Al inicializar el SDK se cargaban intersticial y recompensado, y cada cierre o fallo
  recargaba/reintentaba sin fin (1–5 min), aunque el intersticial solo puede mostrarse tras
  10 minutos de juego, 3 finales de partida y 5 minutos entre anuncios
  (`FIRST_PLAY_MS`, `ENDS_PER_AD`, `MIN_INTERVAL_MS` en `core/ads.gd`). Casi todo lo cargado
  caducaba sin llegar a pantalla, y cada reintento contaba como solicitud nueva.
- El recompensado se precargaba igual, aunque solo se muestra si el jugador pulsa una oferta
  concreta (desbloqueo de misión, kit, tanque de prueba, revivir, doble recompensa).
- Meta Audience Network figuraba en la mediación de AdMob pero su adaptador no iba en la
  app: solo Unity estaba habilitado en `core/ads.gd` y en
  `addons/AdmobPlugin/android_export.cfg`. De ahí su 0,98 % de respuesta y 0 impresiones.
  Es fallo de código/exportación, no de consola; la consola ya lo tenía en la mediación.

## Corrección en esta rama

- Intersticial: se carga solo cuando el próximo final puede mostrarlo (un final menos del
  cap y tiempos dentro de 2 minutos, `interstitial_load_due`), o si tocaba y no había uno
  listo, para el siguiente final. Sin precarga al arrancar ni tras cerrar.
- Recompensado: se carga cuando una oferta entra en pantalla (`reward_offer`), que la
  interfaz ya contempla con «Cargando el anuncio…» y la señal `changed`. Sin recarga tras
  cerrar; la siguiente oferta pide el siguiente.
- Reintentos de carga solo mientras el formato sigue haciendo falta.
- Registro local ampliado: `interstitial_load_requested` y `rewarded_load_requested`, junto
  a los ya existentes de cargado/fallo/mostrado/impresión/cierre, para contrastar
  load/show/fail en el diagnóstico del menú.
- Meta habilitado en código y exportación, con su adaptador añadido a la comprobación DEX
  (`tools/verify/check_mediation_dex.py`) y a la verificación de `tools/verify/shots.gd`.

La frecuencia de visualización no cambia: mismo cap de 10 min / 3 finales / 5 min. Ese cap
es, en sí mismo, la razón de que se muestren pocos intersticiales por sesión; si se quiere
más inventario habría que acortarlo (p. ej. 2 finales o 3 minutos), decisión de producto
que no se ha aplicado aquí. Con la carga alineada, la tasa de mostrados debería subir sin
mostrar ni un anuncio más que antes.

## Propuesta no aplicada: banner en menús/resultados

El plugin AdMob actual soporta banner, pero hoy no hay bloque de banner creado en AdMob ni
hueco de diseño en menús/resultados. WakeAgenda muestra el 30,3 % en gran parte por
banner/nativo, que se muestra al cargarse. Para Tank haría falta: crear el bloque en AdMob
(consola), decidir pantalla y posición sin tapar controles (menú principal y resultados son
los candidatos), y respetar Premium y consentimiento como el resto. Queda como propuesta
para decidir con Pablo, no forzada en esta rama.

## Verificación pendiente

- Móvil real: que el intersticial llega a tiempo al tercer final, que el recompensado se
  habilita al cargarse tras ver la oferta, y que Meta inicializa (diagnóstico del menú).
- Tras publicar: contrastar en AdMob solicitudes y tasa de mostrados por formato/país.
