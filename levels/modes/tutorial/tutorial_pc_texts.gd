class_name TutorialPcTexts
extends RefCounted
## Versión de PC: los pasos del tutorial que hablan de controles táctiles, con teclas y ratón.
## {fwd}, {back}… son las teclas que tenga puestas cada jugador (PcControls); se rellenan al
## mostrarlos. Los pasos que no están aquí se ven igual que en el móvil. Sus locuciones (que
## nombran el joystick o el dedo) no suenan en PC.

const TEXTS: Dictionary = {
	"move_a": ["AVANZA CON {fwd}.\nVE HASTA LA BALIZA AMARILLA",
		"MANTÉN PULSADA {fwd}\nHASTA LLEGAR A LA BALIZA"],
	"move_b": ["AHORA MARCHA ATRÁS: MANTÉN {back}\nY RETROCEDE UNOS METROS",
		"MANTÉN {back} PULSADA\nHASTA QUE EL TANQUE RETROCEDA"],
	"turn": ["GIRA EL CASCO CON {left} Y {right}.\nPASA POR LAS TRES BALIZAS EN ZIGZAG",
		"AVANZA CON {fwd} Y GIRA A LA VEZ CON {left} O {right}.\nVE A LA BALIZA AMARILLA; LAS GRISES VIENEN DESPUÉS"],
	"turret": ["TORRETA: MUEVE EL RATÓN O USA {tleft} {tright} {tup} {tdown}.\nPON LA MIRA SOBRE LAS TRES DIANAS",
		"{tleft} Y {tright} GIRAN EL CAÑÓN; {tup} Y {tdown} LO SUBEN Y BAJAN.\nMANTÉN LA MIRA UN MOMENTO SOBRE CADA DIANA"],
	"fire_a": ["APUNTA A UNA DIANA Y DISPARA CON {fire} O CLIC",
		"PON ANTES LA MIRA SOBRE LA DIANA\nY PULSA {fire} O EL BOTÓN IZQUIERDO DEL RATÓN"],
	"easy_a": ["MOVIMIENTO FÁCIL: AL AVANZAR, EL CASCO SIGUE AL CAÑÓN.\nAPUNTA A LA BALIZA Y PULSA SOLO {fwd}",
		"GIRA LA TORRETA HACIA LA BALIZA CON EL RATÓN\nY MANTÉN {fwd}"],
	"easy_b": ["SE DESACTIVA EN LA PAUSA (ESC) → MOVIMIENTO FÁCIL.\nVE DEL MISMO MODO HASTA LA SEGUNDA BALIZA",
		"APUNTA EL CAÑÓN A LA BALIZA Y MANTÉN {fwd}:\nEL TANQUE GIRA SOLO HACIA DONDE APUNTAS"],
	"camera": ["PULSA {cam} PARA CAMBIAR DE VISTA: CABINA Y EXTERIOR.\nCON LA RUEDA DEL RATÓN SE INCLINA",
		"PULSA {cam} DOS VECES.\nLUEGO GIRA LA RUEDA DEL RATÓN ({tiltup} / {tiltdown})"],
	"radar_b": ["PULSA {radar} PARA AMPLIAR EL RADAR: LA PARTIDA SIGUE.\nCON LA RUEDA DEL RATÓN SE ACERCA",
		"PULSA {radar} Y GIRA LA RUEDA DEL RATÓN\nPARA ACERCAR EL MAPA"],
	"radar_c": ["MANTÉN {tiltup} PARA INCLINARLO.\nDESPUÉS CIÉRRALO CON {radar}",
		"MANTÉN {tiltup} UN MOMENTO PARA INCLINAR EL MAPA\nY PULSA {radar} PARA CERRARLO"],
	"assist_a": ["APUNTADO AUTOMÁTICO: PULSA ESC, ACTÍVALO\nY PULSA CONTINUAR",
		"EN LA PAUSA (ESC) ACTIVA «APUNTADO AUTOMÁTICO»\nY PULSA CONTINUAR"],
	"assist_c": ["FIJADO: SOBRE LA MIRA VES SU BLINDAJE Y SU ATAQUE.\nPULSA {release} PARA SOLTARLO",
		"{release} SUELTA EL OBJETIVO FIJADO"],
	"zoom_a": ["PULSA {zoom} O EL BOTÓN DERECHO DEL RATÓN\nPARA VER DE LEJOS",
		"{zoom} O EL BOTÓN DERECHO DEL RATÓN\nPONEN Y QUITAN LOS PRISMÁTICOS"],
	"zoom_b": ["SOLO CON PRISMÁTICOS APARECEN MISIL Y AVIÓN.\nACIERTA A LA DIANA LEJANA",
		"CON PRISMÁTICOS EL RATÓN MUEVE LA MIRA MÁS FINO.\nCENTRA LA DIANA Y DISPARA"],
	"missile": ["MISIL GUIADO: FIJA AL ENEMIGO CON LA MIRA\nY, CON PRISMÁTICOS, PULSA {missile}",
		"PRIMERO PASA LA MIRA SOBRE EL TANQUE HASTA FIJARLO.\nDESPUÉS {zoom} Y {missile}"],
	"strike_a": ["BOMBARDEO ALIADO: CON PRISMÁTICOS, APUNTA AL DEPÓSITO CERCANO\nY PULSA {strike}",
		"EL DEPÓSITO CERCANO ESTÁ JUSTO DELANTE.\nPON LA MIRA SOBRE ÉL, {zoom} Y {strike}"],
	"strike_b": ["DENEGADO: A MENOS DE 30 M LAS BOMBAS TE ALCANZARÍAN.\nPÍDELO SOBRE EL DEPÓSITO LEJANO",
		"GIRA HASTA EL DEPÓSITO LEJANO (ROMBO EN EL RADAR),\nAPUNTA A ÉL Y PULSA {strike}"],
	"strike_c": ["AHORA PÍDELO SOBRE EL DEPÓSITO CERCANO\nY ESCUCHA QUÉ RESPONDE LA BASE",
		"APUNTA AL DEPÓSITO QUE TIENES AL LADO Y PULSA {strike}:\nA MENOS DE 30 M NO LO PERMITEN"],
	"raid": ["BOMBARDEO ENEMIGO: CUANDO VEAS LA ZONA ROJA,\nSAL DE ELLA ANTES DE QUE LA CUENTA LLEGUE A CERO",
		"MANTÉN {fwd} PULSADA Y NO PARES\nHASTA ESTAR FUERA DEL CÍRCULO ROJO"],
	"follow_a": ["TODOS CONMIGO: PULSA {follow}\nY TUS ALIADOS TE SEGUIRÁN",
		"PULSA {follow} UNA VEZ"],
	"focus_a": ["TODOS AL OBJETIVO: APUNTA AL TANQUE ENEMIGO\nY PULSA {attack}",
		"PON LA MIRA SOBRE EL TANQUE ENEMIGO\nY PULSA {attack}"],
}

## Marcas de pantalla que en PC no existen (joystick, zona de la torreta y botón FIRE).
const HIDDEN_HIGHLIGHTS: Array[String] = ["stick", "look", "fire"]

## Pasos en los que en PC solo cambia la pista: su instrucción (y su locución) es la del móvil.
const SAME_TEXT: Array[String] = ["zoom_b", "strike_b", "strike_c", "raid"]


static func has(id: String) -> bool:
	return TEXTS.has(id)


## ¿Su locución nombra el joystick, el dedo o un icono táctil? (en PC no suena)
static func mutes_voice(id: String) -> bool:
	return TEXTS.has(id) and not id in SAME_TEXT


## Texto ("text" o "hint") del paso `id` para PC, traducido y con las teclas de quien juega.
static func get_text(id: String, which: String) -> String:
	var pair: Array = TEXTS[id]
	var template: String = Loc.t(pair[0] if which == "text" else pair[1])
	return template.format(keys())


static func keys() -> Dictionary:
	return {
		"fwd": PcControls.name_of(&"pc_forward"), "back": PcControls.name_of(&"pc_back"),
		"left": PcControls.name_of(&"pc_left"), "right": PcControls.name_of(&"pc_right"),
		"tleft": PcControls.name_of(&"pc_turret_left"), "tright": PcControls.name_of(&"pc_turret_right"),
		"tup": PcControls.name_of(&"pc_turret_up"), "tdown": PcControls.name_of(&"pc_turret_down"),
		"fire": PcControls.name_of(&"pc_fire"), "zoom": PcControls.name_of(&"pc_zoom"),
		"cam": PcControls.name_of(&"pc_camera"), "tiltup": PcControls.name_of(&"pc_tilt_up"),
		"tiltdown": PcControls.name_of(&"pc_tilt_down"), "release": PcControls.name_of(&"pc_release"),
		"missile": PcControls.name_of(&"pc_missile"), "strike": PcControls.name_of(&"pc_strike"),
		"follow": PcControls.name_of(&"pc_follow"), "attack": PcControls.name_of(&"pc_attack"),
		"radar": PcControls.name_of(&"pc_radar"),
	}
