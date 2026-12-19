extends Control
## A bare item or fluid, with its count printed over the lower right corner.
## Long rates and tank capacities can extend past the icon without hitting the next one.

const Kit := preload("res://scripts/ui/factorio/kit.gd")
const Production := preload("res://scripts/ui/factorio/production_panels.gd")
const Slot := preload("res://scripts/ui/factorio/slot.gd")

const WIDTH_CACHE_MAX := 512
static var _width_cache: Dictionary = {}

var icon: TextureRect
var count: Label
var _quality: TextureRect
var _item_name := ""
var _quality_name := ""
var _icon_size := 32
var _icon_scale := 0
var _fitted := false


func _init(item: String, amount: String, icon_size := 32, quality := "", font_size := 14) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_horizontal = SIZE_SHRINK_CENTER
	size_flags_vertical = SIZE_SHRINK_CENTER
	_icon_size = icon_size
	_icon_scale = Kit.px(100)
	icon = Production.icon(null, icon_size)
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.size = icon.custom_minimum_size
	add_child(icon)
	count = Kit.label(amount)
	var font := Kit.font("bold")
	var pixels := Kit.px(font_size)
	count.add_theme_font_override("font", font)
	count.add_theme_font_size_override("font_size", pixels)
	count.add_theme_color_override("font_color", Color.WHITE)
	count.add_theme_color_override("font_outline_color", Color.BLACK)
	count.add_theme_constant_override("outline_size", Kit.px(3))
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(count)
	count.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	count.offset_bottom = roundf(font.get_descent(pixels)) - Kit.px(1)
	set_item(item, quality)


func set_item(item: String, quality := "") -> void:
	if _fitted and item == _item_name and quality == _quality_name:
		return
	var q_was_vis := _quality != null and _quality.visible
	_item_name = item
	_quality_name = quality
	if icon.get_meta(Kit.ICON_META, "") != item:
		Kit.icon_into(icon, item)
	var mark := Slot.quality_icon(quality)
	if mark != null and _quality == null:
		_quality = Production.icon(mark, 14)
		_quality.mouse_filter = MOUSE_FILTER_IGNORE
		_quality.size = _quality.custom_minimum_size
		_quality.position.y = icon.size.y - _quality.size.y
		add_child(_quality)
	if _quality != null:
		_quality.texture = mark
		_quality.visible = mark != null
	var q_now_vis := _quality != null and _quality.visible
	if not _fitted or q_now_vis != q_was_vis:
		_fit()


func set_icon_size(icon_size: int) -> void:
	var scale_now := Kit.px(100)
	if _icon_size == icon_size and _icon_scale == scale_now:
		return
	_icon_size = icon_size
	_icon_scale = scale_now
	icon.custom_minimum_size = Kit.pxv(icon_size, icon_size)
	icon.size = icon.custom_minimum_size
	if _quality != null:
		_quality.position.y = icon.size.y - _quality.size.y
	_fit()


func set_amount(text: String) -> void:
	if count.text != text:
		count.text = text
		_fit()


func _fit() -> void:
	_fitted = true
	# A newly constructed label has no reliable minimum width before it enters
	# the tree. Rates and fluid totals are already filled in at that point.
	var inset := _quality.size.x + Kit.px(1) if _quality != null and _quality.visible else 0.0
	custom_minimum_size = Vector2(maxf(icon.size.x, inset + text_width(count.text, count.get_theme_font_size("font_size"))), icon.size.y)


static func text_width(text: String, pixels: int) -> int:
	if text == "":
		return 0
	var key := "%d|%s" % [pixels, text]
	if _width_cache.has(key):
		return int(_width_cache[key])
	if _width_cache.size() >= WIDTH_CACHE_MAX:
		_width_cache.clear()
	var w := ceili(Kit.font("bold").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x)
	_width_cache[key] = w
	return w
