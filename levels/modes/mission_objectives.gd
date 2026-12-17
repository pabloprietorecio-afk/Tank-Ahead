extends RefCounted
## A checklist shared by the briefing, field orders and objective announcement.
## A step's position stays stable when only its counter changes.
const COLUMN := ["MANTÉN TU PUESTO EN LA COLUMNA", "BUSCA AL GENERAL CON LOS PRISMÁTICOS, A LA DERECHA", "DISPARA AL GENERAL A PIE", "HUYE HACIA EL ROMBO AZUL DEL NORTE"]
const BUILDINGS := {
	"airfield": [["HANGAR %d",2],["TORRE DE CONTROL",1],["AVIÓN %d",3]],
	"port": [["MERCANTE",1],["GRÚA %d",2],["ALMACÉN",1]],
	"power_plant": [["SALA DE TURBINAS",1],["CHIMENEA %d",2],["TRANSFORMADOR %d",2]],
	"factory": [["NAVE %d",2],["CHIMENEA",1],["DEPÓSITO DE AGUA",1]],
	"hq": [["BÚNKER DE MANDO",1],["ANTENA DE RADIO",1],["BARRACÓN %d",2],["DEPÓSITO DE COMBUSTIBLE",1]],
}

static func _row(title: String, done := false, progress := "") -> Dictionary:
	return {"title":title, "done":done, "progress":progress}

static func targets(mission: Dictionary) -> Array[String]:
	var names: Array[String] = []
	var groups: Array = []
	match mission.type:
		"destroy":
			groups = [["DEPÓSITO %d",StoryMode.DEPOTS.size()]]
		"liberate":
			groups = [["ALAMBRADA %d",4*ceili(float(mission["count"])/4)]]
		"sabotage":
			groups = BUILDINGS[mission.target]
	for group: Array in groups:
		var key: String = group[0]
		for i in int(group[1]):
			names.append(Loc.t(key) % (i+1) if "%d" in key else Loc.t(key))
	if mission.type in ["sabotage","liberate"]:
		for key: String in ["ANTIAÉREO","ANTENA","PUESTO AVANZADO"]:
			names.append(Loc.t("%s (SECUNDARIO)") % Loc.t(key))
	return names

static func rows(mission: Dictionary, sign_index: int, mode: StoryMode = null) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var won := mode != null and mode.is_over and not mode._pending_loss
	match mission.type:
		"base_alert":
			var foot: StoryMode.BaseAlert = mode.base_alert if mode != null else null
			list.append(_row(Loc.t("ROBAR LOS PLANOS"),foot != null and foot.has_plans))
			list.append(_row(Loc.t("ROBA EL TANQUE DEL HANGAR"),foot != null and foot.boarded))
			list.append(_row(Loc.t("SACA EL TANQUE DEL HANGAR"),foot != null and foot.boarded and not foot.leaving_hangar))
			list.append(_row(Loc.t("DESTRUYE %d BLINDADOS") % StoryMode.BaseAlert.GUARDS.size(),won,"%d/%d" % [clampi(StoryMode.BaseAlert.GUARDS.size()-mode.alive,0,StoryMode.BaseAlert.GUARDS.size()),StoryMode.BaseAlert.GUARDS.size()] if mode != null else ""))
		"night_route":
			var read: int = mode.night.signs_read if mode != null and mode.night != null else 0
			for i in StoryMode.NightRoute.ROUTE_HINTS.size():
				list.append(_row(Loc.t(StoryMode.NightRoute.ROUTE_HINTS[i]),i < read))
			list.append(_row(Loc.t("LLEGA AL PUESTO ALIADO"),won))
		"rescue":
			var party: StoryMode.RescueParty = mode.rescue if mode != null else null
			list.append(_row(Loc.t("DETENTE JUNTO A LA BENGALA ROJA"),party != null and party.reached_beacon))
			list.append(_row(Loc.t("RECOGE A TRES TRIPULANTES"),party != null and party.aboard >= 3,"%d/3" % mini(party.aboard,3) if party != null else ""))
			list.append(_row(Loc.t("REGRESA AL PUESTO AZUL"),won))
		"recon":
			list.append(_row(Loc.t("TORRETA · %s · 10× O MÁS" if mission.get("plan_map") == "recon" and (mode == null or mode.route_plan.has("sign")) else "TORRE · %s · 10× O MÁS") % Loc.t(StoryMode.RECON_SIGNS[sign_index]),mode != null and mode.recon_marked))
			list.append(_row(Loc.t("DESTRUYE EL PANZER IV"),won))
		"infiltration":
			for i in COLUMN.size():
				list.append(_row(Loc.t(COLUMN[i]),won or (mode != null and i < mode._phase)))
		"rail_escort":
			list.append(_row(Loc.t("ACOMPAÑA AL TREN HASTA LA ESTACIÓN"),won))
		"assault":
			var total: int = maxi(2,roundi(mission["count"] * 2 * GameSettings.total_factor())) + int(mission.get("dug_in",0)) + int(mission.get("overwatch",0))
			if mode != null:
				total = mode.initial_targets
			list.append(_row(Loc.t("DESTRUYE %d BLINDADOS") % total,won,"%d/%d" % [total-mode.remaining,total] if mode != null else ""))
		"sink":
			var needed := mini(int(mission.get("needed",mission["count"])),int(mission["count"]))
			list.append(_row(Loc.t("HUNDE %d DE LOS %d BARCOS ANTES DE QUE GANEN MAR ABIERTO (ROMBOS EN EL RADAR)") % [needed,mission["count"]],won,"%d/%d" % [mini(needed,mode._sunk),needed] if mode != null else ""))
		"defend":
			list.append(_row(Loc.t("RESISTE EN LA POSICIÓN %d s") % mission.time,won,"%d/%d s" % [clampi(int(mission.time)-ceili(mode.time_left),0,int(mission.time)),mission.time] if mode != null else ""))
		"breakthrough":
			list.append(_row(Loc.t("CRUZA LAS LÍNEAS ENEMIGAS HASTA LA SALIDA (ROMBO AZUL EN EL RADAR)"),won))
		"boss":
			list.append(_row(Loc.t("DESTRUYE AL COMANDANTE (ROMBO VIOLETA EN EL RADAR)"),won))
		"destroy", "liberate", "sabotage":
			var names: Array[String] = mode._objective_names if mode != null else targets(mission)
			for i in names.size():
				var done := mode != null and (not is_instance_valid(mode._objectives[i]) or mode._objectives[i].is_destroyed)
				list.append(_row(Loc.t("OBJETIVO · %s") % names[i],done))
	return list
