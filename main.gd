extends Node

const Cursor := preload("cursor.gd")
const Machine := preload("machine_hover.gd")
const Switches := preload("res://scripts/switches.gd")
const GROUPS := {
	"Machine cursor": {"machines": "Show machine tooltip", "inputs": "Ingredient / input icons",
		"input_counts": "Input quantities", "output_counts": "Output / metric quantities",
		"speed": "Speed", "progress": "Progress bar", "time": "Bar label",
		"percent": "Progress percentage"},
	"Fluids": {"fluids": "Compact fluid tooltip", "capacity": "Fluid capacity", "temperature": "Fluid temperature"},
	"Machine side panel": {"details": "Use detailed panel", "owners": "Mod names", "status": "Machine status",
		"panel_speed": "Speed", "rates": "Production rates", "quality": "Quality", "pollution": "Pollution",
		"finished": "Products / kills", "contents": "Inventory", "last": "Last user", "health": "Health", "electricity": "Energy"},
}

var options := {}
var _ui
var _legacy := Switches.has("--entity-tooltip=legacy")


func addon_start(api) -> void:
	_ui = api.ui
	options.size_pct = api.settings.add("size_pct", "number", 100, "Tooltip size",
		{"section": "Cursor", "min": 75, "max": 150, "step": 5, "unit": "%"})
	options.offset = api.settings.add("offset", "number", 18, "Distance from pointer",
		{"section": "Cursor", "min": 4, "max": 48, "unit": "px"})
	for section in GROUPS:
		for key in GROUPS[section]:
			options[key] = api.settings.add(key, "bool", key != "temperature", GROUPS[section][key], {"section": section})
	api.settings.changed.connect(_changed)
	if not _ui.set_hover_provider(self):
		api.note("Another add-on already controls hover tooltips.")


func _changed(id: String, value: Variant) -> void:
	options[id] = value
	_ui.set_hover_provider(self)


func addon_stop() -> void:
	_ui.set_hover_provider(null)
	_ui = null


func create_cursor() -> Control:
	if Switches.value("--fluid-cursor-label").to_lower() == "styled":
		return null
	return Cursor.new(options) if options.machines or options.fluids else null


func wants_hinfo(kind: String) -> bool:
	return (options.details or options.machines) and kind in Machine.MACHINE_TYPES


func handles_entity(kind: String, _info: Dictionary) -> bool:
	return options.details and not _legacy and kind in Machine.MACHINE_TYPES


func draw_entity(panel, stats, info, owners, power, working, health) -> void:
	var reason := str(info.get("reason", ""))
	if power >= 0:
		reason = ["no_power", "low_power", "not_plugged_in_electric_network"][power]
	elif reason == "" and working >= 0:
		reason = "working" if working == 1 else "not_working"
	Machine.present(panel, stats, info, owners, reason, health, options)
