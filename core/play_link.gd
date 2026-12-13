class_name PlayLink
extends RefCounted

# Public resource IDs assigned in Play Console, never OAuth credentials.
const PROJECT = ""
const ACHIEVEMENTS = {}
const BOARDS = {}

static func available() -> bool:
	return PROJECT != "" and Engine.has_singleton("TankGames")

static func publish(plugin: Object) -> void:
	var d := ServiceRecord.data()
	var medals := ServiceRecord.medals(d)
	for id in medals:
		if ACHIEVEMENTS.has(id):
			plugin.unlock(ACHIEVEMENTS[id])
	var values := {"merits":Ranks.merits(),"wave":d.wave,"wins":d.wins,"flags":d.flags,"medals":medals.size()}
	if d.get("week",0) == ServiceRecord.week():
		values.weekly = d.best
	for key in values:
		if BOARDS.has(key) and values[key] > 0:
			plugin.submit(BOARDS[key], int(values[key]))

static func pack() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(GameSession.PROGRESS_PATH) != OK:
		return ""
	var save := {"version":1}
	for section in ["campaign","ranks","survival","tutorial","rewarded_failure","service"]:
		var entries := {}
		if cfg.has_section(section):
			for key in cfg.get_section_keys(section):
				entries[key] = cfg.get_value(section,key)
		save[section] = entries
	return JSON.stringify(save)

static func unpack(raw: String) -> Dictionary:
	if raw.is_empty() or raw.length() > 262144:
		return {}
	var obj: Variant = JSON.parse_string(raw)
	if not obj is Dictionary or obj.get("version") != 1:
		return {}
	for section in ["campaign","ranks","survival","tutorial","rewarded_failure","service"]:
		if not obj.get(section) is Dictionary:
			return {}
		for key in obj[section]:
			var v: Variant = obj[section][key]
			if section == "service":
				if key != "stats" or not v is Dictionary or not _valid_stats(v):
					return {}
			elif section in ["tutorial","rewarded_failure"]:
				if not v is bool:
					return {}
			elif not _counter(v) or (section == "campaign" and v > 8):
				return {}
			else:
				obj[section][key] = int(v)
	if not obj.ranks.has("merits"):
		return {}
	return obj

static func _counter(v: Variant) -> bool:
	return (v is float or v is int) and v >= 0 and v <= 2147483647 and v == int(v)

static func _valid_stats(d: Dictionary) -> bool:
	for key in d:
		if key == "alias":
			if not d.alias is String or d.alias.length() > 22:
				return false
		elif key == "history":
			if not d.history is Array or d.history.size() > 10:
				return false
			for item in d.history:
				if not item is Array or item.size() != 4 or not _counter(item[0]) or item[0] > 2 or not item[1] is bool or not _counter(item[2]) or not item[3] is String:
					return false
				item[0] = int(item[0])
				item[2] = int(item[2])
		elif key == "vehicles":
			if not d.vehicles is Dictionary:
				return false
			for tank in d.vehicles:
				if not _counter(d.vehicles[tank]):
					return false
				d.vehicles[tank] = int(d.vehicles[tank])
		elif not _counter(d[key]):
			return false
		else:
			d[key] = int(d[key])
	return true

static func restore(raw: String) -> bool:
	var save := unpack(raw)
	if save.is_empty():
		return false
	var cfg := ConfigFile.new()
	var path := GameSession.PROGRESS_PATH
	if cfg.load(path) != OK or cfg.save(path + ".backup") != OK:
		return false
	for section in save:
		if section == "version":
			continue
		if cfg.has_section(section):
			cfg.erase_section(section)
		for key in save[section]:
			cfg.set_value(section, key, save[section][key])
	if cfg.save(path + ".tmp") != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path)) == OK
