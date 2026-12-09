#
# © 2024-present https://github.com/cengiz-pz
#
class_name AdapterStatus
extends RefCounted

const ADAPTER_CLASS_PROPERTY := &"adapter_class"
const LATENCY_PROPERTY := &"latency"
const INITIALIZATION_STATE_PROPERTY := &"initialization_state"
const DESCRIPTION_PROPERTY := &"description"

var _data: Dictionary


func _init(a_data: Dictionary):
	_data = a_data


func get_adapter_class() -> String:
	return str(_data.get(ADAPTER_CLASS_PROPERTY, ""))


func get_latency() -> int:
	return int(_data.get(LATENCY_PROPERTY, 0))


func get_initialization_state() -> String:
	return str(_data.get(INITIALIZATION_STATE_PROPERTY, "UNKNOWN"))


func get_description() -> String:
	return str(_data.get(DESCRIPTION_PROPERTY, ""))
