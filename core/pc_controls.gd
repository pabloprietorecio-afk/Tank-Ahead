class_name PcControls
extends RefCounted
## Teclas de la versión de PC: una por acción, cambiables desde CONTROLES (menú principal y
## pausa) y guardadas en user://controls.cfg. El mando y el ratón no cambian (clic izquierdo
## dispara, clic derecho prismáticos, rueda el picado, el ratón también mueve la torreta).
## Esc (pausa) y F11 (pantalla completa) son fijas.

const PATH: String = "user://controls.cfg"

## [acción, texto en el menú, tecla de entrada (física)].
const ACTIONS: Array = [
	[&"pc_forward", "Avanzar", KEY_UP],
	[&"pc_back", "Retroceder", KEY_DOWN],
	[&"pc_left", "Girar a la izquierda", KEY_LEFT],
	[&"pc_right", "Girar a la derecha", KEY_RIGHT],
	[&"pc_turret_left", "Torreta a la izquierda", KEY_A],
	[&"pc_turret_right", "Torreta a la derecha", KEY_S],
	[&"pc_turret_up", "Cañón arriba", KEY_W],
	[&"pc_turret_down", "Cañón abajo", KEY_Z],
	[&"pc_fire", "Disparar", KEY_SPACE],
	[&"pc_zoom", "Prismáticos", KEY_B],
	[&"pc_camera", "Cambiar de cámara", KEY_C],
	[&"pc_tilt_up", "Cámara más picada", KEY_PAGEUP],
	[&"pc_tilt_down", "Cámara más rasante", KEY_PAGEDOWN],
	[&"pc_locate", "Localizar objetivo", KEY_F],
	[&"pc_release", "Soltar objetivo", KEY_R],
	[&"pc_missile", "Misil", KEY_M],
	[&"pc_strike", "Bombardeo", KEY_G],
	[&"pc_follow", "Todos conmigo", KEY_1],
	[&"pc_attack", "Atacar a mi objetivo", KEY_2],
	[&"pc_radar", "Radar en grande", KEY_TAB],
]

static var _keys: Dictionary = {}
static var _loaded: bool = false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	var saved: bool = cfg.load(PATH) == OK
	for entry: Array in ACTIONS:
		_keys[entry[0]] = int(cfg.get_value("keys", String(entry[0]), entry[2])) if saved else int(entry[2])


static func key_of(action: StringName) -> int:
	ensure_loaded()
	return int(_keys.get(action, KEY_NONE))


## Asigna `code` a `action`. Si otra acción ya la usaba, se intercambian: esa se queda con la
## tecla que tenía `action`. Devuelve la acción que ha cambiado de tecla por el intercambio (o "").
static func bind(action: StringName, code: int) -> StringName:
	ensure_loaded()
	var previous: int = key_of(action)
	var swapped: StringName = &""
	for other: StringName in _keys:
		if other != action and int(_keys[other]) == code:
			_keys[other] = previous
			swapped = other
	_keys[action] = code
	save()
	apply()
	return swapped


static func reset() -> void:
	ensure_loaded()
	for entry: Array in ACTIONS:
		_keys[entry[0]] = int(entry[2])
	save()
	apply()


static func save() -> void:
	var cfg := ConfigFile.new()
	for action: StringName in _keys:
		cfg.set_value("keys", String(action), _keys[action])
	cfg.save(PATH)


## Pone las teclas en el mapa de entrada (sin tocar los botones y palancas del mando).
static func apply() -> void:
	ensure_loaded()
	for entry: Array in ACTIONS:
		var action: StringName = entry[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.18)
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)
		var key := InputEventKey.new()
		key.physical_keycode = key_of(action) as Key
		InputMap.action_add_event(action, key)


## Nombre de la tecla como se ve en el teclado de quien juega.
static func key_name(code: int) -> String:
	match code:
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
		KEY_SPACE: return Loc.t("ESPACIO")
		KEY_TAB: return "TAB"
		KEY_PAGEUP: return Loc.t("RE PÁG")
		KEY_PAGEDOWN: return Loc.t("AV PÁG")
		KEY_ENTER: return "INTRO"
		KEY_SHIFT: return Loc.t("MAYÚS")
		KEY_CTRL: return "CTRL"
		KEY_ALT: return "ALT"
		KEY_BACKSPACE: return Loc.t("RETROCESO")
		KEY_NONE: return "—"
	var logical: int = DisplayServer.keyboard_get_keycode_from_physical(code as Key) if DisplayServer.get_name() != "headless" else code
	return OS.get_keycode_string(logical as Key).to_upper()


static func name_of(action: StringName) -> String:
	return key_name(key_of(action))


## Aviso al empezar la batalla con las teclas de ahora.
static func hint() -> String:
	var move: String = name_of(&"pc_forward") + name_of(&"pc_back") + name_of(&"pc_left") + name_of(&"pc_right")
	var turret: String = "%s %s %s %s" % [name_of(&"pc_turret_up"), name_of(&"pc_turret_left"), name_of(&"pc_turret_right"), name_of(&"pc_turret_down")]
	return Loc.t("%s MOVER · %s O RATÓN TORRETA · %s O CLIC DISPARAR · ESC PAUSA") % [move, turret, name_of(&"pc_fire")]
