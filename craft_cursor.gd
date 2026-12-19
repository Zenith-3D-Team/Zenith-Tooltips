extends HBoxContainer
## Presentation only. The hover reply supplies stock, rates and timing, and SmoothBar advances
## the existing native progress model. Keep the controls across inventory updates.

const Kit := preload("res://scripts/ui/factorio/kit.gd")
const GuiAssets := preload("res://scripts/ui/factorio/gui_assets.gd")
const Production := preload("res://scripts/ui/factorio/production_panels.gd")
const SmoothBar := preload("res://scripts/ui/factorio/smooth_bar.gd")
const Machine := preload("res://scripts/ui/factorio/machine_screen.gd")
const CountedIcon := preload("counted_icon.gd")

const COLORS := {
	"working": Production.PRODUCTION_GREEN, "idle": Color8(246, 201, 53),
	"power": Production.HEAT_RED, "full": Color8(246, 132, 31),
}
const MAX_RIGHT_ICONS := 6
const INV_ORDER := ["input", "fuel", "ammo", "robots", "repair", "rocket", "output", "burnt", "trash", "chest"]

var options: Dictionary
var _outputs: GridContainer
var _divider: ColorRect
var _body: VBoxContainer
var _inputs: GridContainer
var _speed_row: HBoxContainer
var _left_pool: Array[CountedIcon] = []
var _right_pool: Array[CountedIcon] = []
var _stored: Array[CountedIcon] = []
var _amounts: Array[CountedIcon] = []
var _speed: Label
var _clock: TextureRect
var _time: Label
var _progress: ProgressBar
var _percent: Label
var _bar := SmoothBar.new(true, 2500)
var _info: Dictionary
var _shape: Array
var _scale := 0
var _width := 0
var _state := ""
var _last_percent := -1
var _bar_is_cycle := false
var _bar_static_frac := 0.0
var _bar_has_percent := true
var _bar_color := Production.PRODUCTION_GREEN
var _scaffold_ready := false
var craft_builds := 0


static func _spacing(box: BoxContainer, gap: int) -> void:
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", Kit.px(gap))


static func _grid(gap: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", Kit.px(gap))
	grid.add_theme_constant_override("v_separation", Kit.px(2))
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return grid


static func _number(id: String, size := 16) -> Label:
	var label := Kit.label("")
	label.name = id
	label.add_theme_font_override("font", Kit.font("bold"))
	label.add_theme_font_size_override("font_size", Kit.px(size))
	label.add_theme_color_override("font_color", Kit.WHITE)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


static func _short_si(v: float, suffix: String) -> String:
	for unit in [[1e9, "G"], [1e6, "M"], [1e3, "k"], [1.0, ""]]:
		if absf(v) >= float(unit[0]) or str(unit[1]) == "":
			var scaled := v / float(unit[0])
			var text := str(roundi(scaled)) if absf(scaled) >= 100.0 else String.num(scaled, 1).trim_suffix(".0")
			return text + str(unit[1]) + suffix
	return "0" + suffix


static func _rate_badge(thousandths: int) -> String:
	if thousandths >= 1000000:
		return Kit.count_text(roundi(thousandths / 1000.0)) + "/s"
	if thousandths % 1000 == 0:
		return "%d/s" % (thousandths / 1000)
	if thousandths > 0 and thousandths < 10:
		return "<0.01/s"
	return ("%.2f" % (thousandths / 1000.0)).rstrip("0").rstrip(".") + "/s"


static func _short_status(info: Dictionary, state: String) -> String:
	var reason := str(info.get("reason", ""))
	if reason != "":
		return Machine.status_text(reason)
	return {"working": "Working", "idle": "Idle", "power": "No power", "full": "Output full"}.get(state, "Working")


func _speed_readout() -> void:
	_speed_row = HBoxContainer.new()
	_spacing(_speed_row, 3)
	_speed_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_inputs.add_child(_speed_row)
	var icon := Production.icon(null, 20)
	icon.name = "SpeedIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.icon_into(icon, "signal-speed")
	_speed_row.add_child(icon)
	_speed = _number("CraftSpeed")
	_speed_row.add_child(_speed)


func _metrics(body: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	_spacing(row, 6)
	body.add_child(row)
	_progress = Production.text_bar(Production.PRODUCTION_GREEN, 0.0, "", 20)
	_progress.name = "CraftProgress"
	_progress.custom_minimum_size.x = Kit.px(105)
	row.add_child(_progress)
	var timer := HBoxContainer.new()
	_spacing(timer, 3)
	timer.alignment = BoxContainer.ALIGNMENT_CENTER
	_progress.add_child(timer)
	timer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timer.grow_vertical = Control.GROW_DIRECTION_BOTH
	var clock_tex := GuiAssets.core_sprite("clock-icon.png")
	_clock = Production.icon(clock_tex, 14)
	_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock.visible = clock_tex != null
	timer.add_child(_clock)
	_time = _number("CraftTime", 14)
	_time.add_theme_constant_override("outline_size", Kit.px(4))
	_time.add_theme_color_override("font_outline_color", Color.BLACK)
	timer.add_child(_time)
	_percent = _number("CraftPercent", 15)
	_percent.custom_minimum_size.x = Kit.px(42)
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_percent)


func _ensure_scaffold() -> void:
	var scale_now := Kit.px(100)
	if _scaffold_ready and _scale == scale_now:
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_left_pool.clear()
	_right_pool.clear()
	_stored.clear()
	_amounts.clear()
	_spacing(self, 8)
	_outputs = _grid(4)
	add_child(_outputs)
	_divider = ColorRect.new()
	_divider.color = Color8(102, 100, 98)
	_divider.custom_minimum_size.x = Kit.px(1)
	_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_divider)
	_body = VBoxContainer.new()
	_spacing(_body, 3)
	_body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_body)
	_inputs = _grid(5)
	_body.add_child(_inputs)
	_speed_readout()
	_metrics(_body)
	_scaffold_ready = true
	_scale = scale_now
	_state = ""
	_last_percent = -1
	_bar_color = Color(-1, -1, -1)
	craft_builds += 1


func _sync_slots(left_entries: Array, right_entries: Array, has_speed: bool, has_percent: bool) -> void:
	_ensure_scaffold()
	_outputs.columns = clampi(left_entries.size(), 1, 3)
	var left_px := 48 if left_entries.size() == 1 else 40
	while _left_pool.size() < left_entries.size():
		var idx := _left_pool.size()
		var product := CountedIcon.new("", "", left_px, "", 17)
		product.icon.name = "CraftOutput%d" % idx
		product.count.name = "Stored%d" % idx
		_outputs.add_child(product)
		_left_pool.append(product)
	_stored.clear()
	for i in _left_pool.size():
		var product: CountedIcon = _left_pool[i]
		if i < left_entries.size():
			var entry: Dictionary = left_entries[i]
			product.set_icon_size(left_px)
			product.set_item(str(entry["name"]), str(entry.get("quality", "")))
			product.visible = true
			_stored.append(product)
		else:
			product.visible = false
	var added_right := false
	while _right_pool.size() < right_entries.size():
		var idx := _right_pool.size()
		var ingredient := CountedIcon.new("", "", 32, "", 14)
		ingredient.icon.name = "Ingredient%d" % idx
		ingredient.count.name = "Amount%d" % idx
		_inputs.add_child(ingredient)
		_right_pool.append(ingredient)
		added_right = true
	if added_right:
		_inputs.move_child(_speed_row, _inputs.get_child_count() - 1)
	_amounts.clear()
	for i in _right_pool.size():
		var ingredient: CountedIcon = _right_pool[i]
		if i < right_entries.size():
			var entry: Dictionary = right_entries[i]
			ingredient.set_item(str(entry["name"]), str(entry.get("quality", "")))
			ingredient.visible = options.inputs
			_amounts.append(ingredient)
		else:
			ingredient.visible = false
	_speed_row.visible = options.speed and has_speed
	_inputs.visible = _speed_row.visible or (options.inputs and not right_entries.is_empty())
	_progress.visible = options.progress
	_time.get_parent().visible = options.time
	_percent.visible = options.percent and has_percent
	_progress.get_parent().visible = options.progress or _percent.visible
	_body.visible = _inputs.visible or _progress.get_parent().visible
	_divider.visible = _body.visible


## Sum quality stacks by inventory role. A fluid's network total can span many machines,
## so the recipe uses only its own boxes, never the pipe segment.
func _quantity(info: Dictionary, entry_type: String, entry_name: String, role: String) -> String:
	var count := 0
	var capacity := 0
	if entry_type == "fluid":
		for box in info.get("fl", []):
			if box["fluid"] != entry_name or box.get("role", role) != role:
				continue
			if not box.has("role"):
				var io: Dictionary = info.get("io", {})
				# Without direction, a shared catalyst cannot safely be assigned to either side.
				for other in io.get("o" if role == "input" else "i", []):
					if other[0] == "fluid" and other[1] == entry_name:
						return "–"
			count += int(box["amount"])
			capacity += int(box["capacity"])
	else:
		for inventory in info.get("inv", []):
			if inventory[0] == role:
				for stack in inventory[1]:
					if stack[0] == entry_name:
						count += int(stack[1])
	if options.capacity and capacity > 0 and role == "input":
		return "%s/%s" % [Kit.count_text(count), Kit.count_text(capacity)]
	return Kit.count_text(count)


func _has_stored_output(info: Dictionary, entry: Dictionary, kind: String) -> bool:
	if kind in ["assembling-machine", "furnace", "rocket-silo"]:
		return true
	if str(entry["kind"]) == "fluid":
		for box in info.get("fl", []):
			if str(box["fluid"]) == str(entry["name"]):
				return true
		return false
	for inventory in info.get("inv", []):
		if str(inventory[0]) == "output":
			return true
	return false


func _derive_left(info: Dictionary, proto_name: String) -> Array:
	var out: Array = []
	var io: Dictionary = info.get("io", {})
	var io_o: Array = io.get("o", [])
	if not io_o.is_empty():
		for item in io_o:
			if item is Array and (item as Array).size() >= 3:
				out.append({"kind": str(item[0]), "name": str(item[1]), "role": "output", "rate": int(item[2])})
		return out
	for box in info.get("fl", []):
		if box is Dictionary and str(box.get("role", "")) == "output":
			out.append({"kind": "fluid", "name": str(box["fluid"]), "role": "output_fluid",
				"amount": int(box.get("amount", 0)), "capacity": int(box.get("capacity", 0))})
	if not out.is_empty():
		return out
	if proto_name != "":
		return [{"kind": "entity", "name": proto_name, "role": "metric"}]
	return [{"kind": "entity", "name": "iron-gear-wheel", "role": "metric"}]


func _derive_right(info: Dictionary, left_entries: Array, kind: String) -> Array:
	var out: Array = []
	var io: Dictionary = info.get("io", {})
	var io_i: Array = io.get("i", [])
	if not io_i.is_empty():
		var seen_i := {}
		for item in io_i:
			if item is Array and (item as Array).size() >= 3:
				var iname := str(item[1])
				seen_i[iname] = true
				out.append({"kind": str(item[0]), "name": iname, "quality": "", "role": "input"})
		for inv in info.get("inv", []):
			if str(inv[0]) == "fuel":
				for stack in inv[1]:
					var fname := str(stack[0])
					if not seen_i.has(fname) and out.size() < MAX_RIGHT_ICONS:
						seen_i[fname] = true
						out.append({"kind": "inv", "name": fname, "quality": str(stack[2]) if stack.size() > 2 else "",
							"role": "fuel", "count": int(stack[1])})
		return out
	var left_fluids := {}
	for le in left_entries:
		if str(le["kind"]) == "fluid":
			left_fluids[str(le["name"])] = true
	for box in info.get("fl", []):
		if out.size() >= MAX_RIGHT_ICONS:
			break
		if box is Dictionary:
			var fname := str(box.get("fluid", ""))
			if fname != "" and not (left_fluids.has(fname) and str(box.get("role", "")) != "input"):
				out.append({"kind": "fluid", "name": fname, "quality": "", "role": "fluid",
					"amount": int(box.get("amount", 0)), "capacity": int(box.get("capacity", 0))})
	if info.get("held") is Array and (info["held"] as Array).size() >= 2 and out.size() < MAX_RIGHT_ICONS:
		var h: Array = info["held"]
		out.append({"kind": "held", "name": str(h[0]), "quality": str(h[2]) if h.size() >= 3 else "",
			"role": "held", "count": int(h[1])})
	for role in INV_ORDER:
		if out.size() >= MAX_RIGHT_ICONS:
			break
		for inv in info.get("inv", []):
			if str(inv[0]) != role:
				continue
			for stack in inv[1]:
				if out.size() >= MAX_RIGHT_ICONS:
					break
				out.append({"kind": "inv", "name": str(stack[0]), "quality": str(stack[2]) if stack.size() > 2 else "",
					"role": role, "count": int(stack[1])})
	if out.is_empty() or kind == "beacon":
		for mod in info.get("m", []):
			if out.size() >= MAX_RIGHT_ICONS:
				break
			if mod is Array and (mod as Array).size() >= 2:
				out.append({"kind": "module", "name": str(mod[0]), "quality": str(mod[2]) if mod.size() >= 3 else "",
					"role": "module", "count": int(mod[1])})
	return out


func _speed_text(info: Dictionary, kind: String, stats: Dictionary) -> String:
	var pw: Dictionary = info.get("pw", {}) if info.get("pw") is Dictionary else {}
	if info.has("cs"):
		var cs_v := int(info["cs"]) / 1000.0
		if kind in ["mining-drill", "offshore-pump", "pump"]:
			var cs_s := Kit.count_text(roundi(cs_v)) if cs_v >= 1000.0 else String.num(cs_v, 3).trim_suffix(".0")
			return cs_s + "/s"
		return String.num(cs_v, 3).trim_suffix(".0") + "×"
	if kind == "beacon" and info.has("de"):
		return String.num(int(info["de"]) / 1000.0, 3).trim_suffix(".0") + "×"
	if float(stats.get("craft", 0.0)) > 0.0:
		return String.num(float(stats["craft"]), 3).trim_suffix(".0") + "×"
	if float(stats.get("mine_speed", 0.0)) > 0.0:
		return String.num(float(stats["mine_speed"]), 3).trim_suffix(".0") + "/s"
	if float(stats.get("research", 0.0)) > 0.0:
		return String.num(float(stats["research"]), 3).trim_suffix(".0") + "×"
	if float(stats.get("rot", 0.0)) > 0.0:
		return String.num(float(stats["rot"]), 1).trim_suffix(".0") + "°/s"
	if float(stats.get("belt", 0.0)) > 0.0:
		return String.num(float(stats["belt"]), 2).trim_suffix(".0") + "/s"
	if float(pw.get("max", 0.0)) > 0.0:
		return _short_si(float(pw["max"]), "W")
	if float(pw.get("b", 0.0)) > 0.0:
		return _short_si(float(pw["b"]), "J")
	if stats.get("tur") is Dictionary and float((stats["tur"] as Dictionary).get("rate", 0.0)) > 0.0:
		return String.num(float(stats["tur"]["rate"]), 2).trim_suffix(".0") + "/s"
	return ""


func _bar_mode_info(info: Dictionary, kind: String, stats: Dictionary, heat: Variant) -> Dictionary:
	var pw: Dictionary = info.get("pw", {}) if info.get("pw") is Dictionary else {}
	var el: Dictionary = info.get("el", {}) if info.get("el") is Dictionary else {}
	var temp_arr: Array = info.get("temp", []) if info.get("temp") is Array else []
	if info.has("pr") and int(info.get("ms", 0)) > 0:
		return {"cycle": true, "percent": true, "color_kind": "state"}
	if float(pw.get("max", 0.0)) > 0.0:
		var frac := clampf(float(pw.get("out", 0.0)) / float(pw["max"]), 0.0, 1.0)
		return {"cycle": false, "percent": true, "frac": frac, "label": _short_si(float(pw.get("out", 0.0)), "W"), "color_kind": "state"}
	if float(pw.get("b", 0.0)) > 0.0:
		var frac := clampf(float(pw.get("e", 0.0)) / float(pw["b"]), 0.0, 1.0)
		return {"cycle": false, "percent": true, "frac": frac, "label": _short_si(float(pw.get("e", 0.0)), "J"), "color_kind": "state"}
	if info.has("bn"):
		var frac := clampf(int(info["bn"]) / 1000.0, 0.0, 1.0)
		var lbl := ("%d°C" % int(temp_arr[0])) if temp_arr.size() >= 2 else "Fuel"
		return {"cycle": false, "percent": true, "frac": frac, "label": lbl, "color_kind": "burning"}
	if temp_arr.size() >= 2 and int(temp_arr[1]) > 0:
		var frac := clampf(float(temp_arr[0]) / float(temp_arr[1]), 0.0, 1.0)
		return {"cycle": false, "percent": true, "frac": frac, "label": "%d°C" % int(temp_arr[0]), "color_kind": "heat"}
	if float(el.get("b", 0.0)) > 0.0:
		var frac := clampf(float(el.get("e", 0.0)) / float(el["b"]), 0.0, 1.0)
		return {"cycle": false, "percent": true, "frac": frac, "label": "", "color_kind": "state"}
	var fl_amt := 0
	var fl_cap := 0
	for box in info.get("fl", []):
		if box is Dictionary:
			fl_amt += int(box.get("amount", 0))
			fl_cap += int(box.get("capacity", 0))
	if fl_cap > 0:
		var frac := clampf(float(fl_amt) / float(fl_cap), 0.0, 1.0)
		return {"cycle": false, "percent": true, "frac": frac, "label": "", "color_kind": "state"}
	if heat != null:
		return {"cycle": false, "percent": false, "frac": 1.0, "label": "%d°C" % int(heat), "color_kind": "heat"}
	return {"cycle": false, "percent": false, "frac": -1.0, "label": "", "color_kind": "state"}


func _left_badge(info: Dictionary, entry: Dictionary, kind: String, heat: Variant) -> String:
	var role := str(entry["role"])
	if role == "output":
		if _has_stored_output(info, entry, kind):
			return _quantity(info, str(entry["kind"]), str(entry["name"]), "output")
		var rate := int(entry.get("rate", 0))
		return _rate_badge(rate) if rate > 0 else ""
	if role == "output_fluid":
		var amt := int(entry.get("amount", 0))
		var cap := int(entry.get("capacity", 0))
		if options.capacity and cap > 0:
			return "%s/%s" % [Kit.count_text(amt), Kit.count_text(cap)]
		return Kit.count_text(amt)
	var pw: Dictionary = info.get("pw", {}) if info.get("pw") is Dictionary else {}
	if pw.has("e"):
		return _short_si(float(pw["e"]), "J")
	if pw.has("out"):
		return _short_si(float(pw["out"]), "W")
	var temp_arr: Array = info.get("temp", []) if info.get("temp") is Array else []
	if temp_arr.size() >= 2:
		return "%d°C" % int(temp_arr[0])
	if heat != null:
		return "%d°C" % int(heat)
	if kind == "beacon" and info.has("n"):
		return str(int(info["n"]))
	if info.has("kills"):
		return Kit.count_text(int(info["kills"]))
	if info.get("ln") is Dictionary and (info["ln"] as Dictionary).get("log") is Array:
		var lr: Array = info["ln"]["log"]
		if lr.size() >= 2:
			return Kit.count_text(int(lr[1]))
	return ""


func _right_badge(info: Dictionary, entry: Dictionary) -> String:
	var role := str(entry["role"])
	if role == "input":
		return _quantity(info, str(entry["kind"]), str(entry["name"]), "input")
	if role == "fluid":
		var text := Kit.count_text(int(entry.get("amount", 0)))
		var cap := int(entry.get("capacity", 0))
		if options.capacity and cap > 0:
			text += "/" + Kit.count_text(cap)
		return text
	return Kit.count_text(int(entry.get("count", 0)))


func _values(info: Dictionary, left_entries: Array, right_entries: Array, kind: String, speed_text: String, bar_mode: Dictionary, state: String, heat: Variant) -> void:
	for i in right_entries.size():
		if options.inputs and options.input_counts:
			_amounts[i].set_amount(_right_badge(info, right_entries[i]))
		else:
			_amounts[i].set_amount("")
	for i in left_entries.size():
		if options.output_counts:
			_stored[i].set_amount(_left_badge(info, left_entries[i], kind, heat))
		else:
			_stored[i].set_amount("")
	if _speed.text != speed_text:
		_speed.text = speed_text
	_speed_row.visible = options.speed and speed_text != ""
	_inputs.visible = _speed_row.visible or (options.inputs and not right_entries.is_empty())
	_bar_is_cycle = bool(bar_mode["cycle"])
	_bar_has_percent = bool(bar_mode["percent"])
	if _clock != null:
		_clock.visible = _bar_is_cycle and _clock.texture != null
	var next_time := ""
	if _bar_is_cycle:
		var ms := int(info.get("ms", 0))
		next_time = String.num(ms / 1000.0, 3 if ms < 1000 else 1).trim_suffix(".0") + " s"
	else:
		var lbl := str(bar_mode["label"])
		next_time = lbl if lbl != "" else _short_status(info, state)
		_bar_static_frac = float(bar_mode["frac"])
	if _time.text != next_time:
		_time.text = next_time
	_progress.visible = options.progress
	_time.get_parent().visible = options.time
	_percent.visible = options.percent and _bar_has_percent
	_progress.get_parent().visible = options.progress or _percent.visible
	_body.visible = _inputs.visible or _progress.get_parent().visible
	_divider.visible = _body.visible


## Keep five inputs and the speed in a single row when they fit. Allow extra rows
## on small displays or for longer recipes without shrinking the icons.
func _fit(width: int) -> void:
	_width = width
	var bar_w := Kit.px(105)
	if not _bar_is_cycle and _time.get_parent().visible:
		bar_w = clampi(CountedIcon.text_width(_time.text, Kit.px(14)) + Kit.px(18), Kit.px(105), Kit.px(195))
	_progress.custom_minimum_size.x = bar_w
	var vis_inputs: int = (_amounts.size() if options.inputs else 0) + (1 if _speed_row != null and _speed_row.visible else 0)
	_inputs.columns = clampi(vis_inputs, 1, 6)
	while _inputs.columns > 1 and get_combined_minimum_size().x > width:
		_inputs.columns -= 1


func _report(info: Dictionary, kind: String, bar_mode: Dictionary, state: String) -> void:
	var color_kind := str(bar_mode["color_kind"])
	var color: Color = COLORS.get(state, Production.PRODUCTION_GREEN)
	if color_kind == "burning":
		color = Production.BURNING_RED
	elif color_kind == "heat":
		color = Production.HEAT_RED
	if state != _state or color != _bar_color:
		_state = state
		_bar_color = color
		_progress.add_theme_stylebox_override("fill", Kit.bar_style(color))
		var text_color: Color = Kit.WHITE if (state == "working" or color_kind != "state") else color
		_percent.add_theme_color_override("font_color", text_color)
	if _bar_is_cycle:
		var rate := int(info["ps"]) / 1000.0 if kind == "lab" and info.has("ps") else 1000.0 / int(info["ms"])
		_bar.report(int(info["pr"]) / 1000.0, rate, state == "working")
	else:
		_bar_static_frac = float(bar_mode["frac"])
		if _bar_static_frac < 0.0:
			_bar_static_frac = 1.0 if state == "working" else 0.0


## A new dictionary arrives about once a second. Only refresh controls on that
## boundary, when the UI scale changes, or when we need to wrap for a resize.
func present(info: Dictionary, state: String, width: int, delta: float, kind := "", proto_name := "", stats: Dictionary = {}, heat: Variant = null) -> bool:
	var changed := not is_same(info, _info) or _scale != Kit.px(100)
	var bar_mode: Dictionary = {}
	var left_entries: Array = []
	var right_entries: Array = []
	var speed_text := ""
	if changed or state != _state:
		left_entries = _derive_left(info, proto_name)
		right_entries = _derive_right(info, left_entries, kind)
		speed_text = _speed_text(info, kind, stats)
		bar_mode = _bar_mode_info(info, kind, stats, heat)
	if changed:
		var shape := [left_entries.size(), right_entries.size(), speed_text != "", bool(bar_mode["percent"]), Kit.px(100)]
		for entry in left_entries:
			shape.append(str(entry["kind"]))
			shape.append(str(entry["name"]))
		for entry in right_entries:
			shape.append(str(entry["kind"]))
			shape.append(str(entry["name"]))
			shape.append(str(entry.get("quality", "")))
		if shape != _shape or _scale != Kit.px(100):
			_shape = shape
			_sync_slots(left_entries, right_entries, speed_text != "", bool(bar_mode["percent"]))
			_bar.reset()
		elif int(info.get("u", 0)) != int(_info.get("u", 0)):
			_bar.reset()
		_info = info
		_values(info, left_entries, right_entries, kind, speed_text, bar_mode, state, heat)
	if changed or state != _state:
		_report(info, kind, bar_mode, state)
		if not _bar_is_cycle:
			var next_lbl := str(bar_mode["label"]) if str(bar_mode["label"]) != "" else _short_status(info, state)
			if _time.text != next_lbl:
				_time.text = next_lbl
	if changed or _width != width:
		_fit(width)
		changed = true
	var value := _bar_static_frac
	if _bar_is_cycle:
		# A completed craft held by a full output must stay at 100% instead of looping.
		value = _bar.advance(delta) if state == "working" else int(info["pr"]) / 1000.0
	_progress.value = value * 1000.0
	if _bar_has_percent:
		var percent := floori(value * 100.0) if _bar_is_cycle else roundi(value * 100.0)
		if percent != _last_percent:
			_last_percent = percent
			_percent.text = "%d%%" % percent
	return changed
