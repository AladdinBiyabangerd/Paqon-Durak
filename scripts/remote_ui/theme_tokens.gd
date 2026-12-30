extends RefCounted

const FIELDS := ["bg", "surface", "text", "muted", "primary", "on_primary", "secondary", "on_secondary",
	"accent", "border", "popup", "success", "warning", "error"]
const SURFACES := {"winter":"#234467", "novruz":"#235443", "summer":"#115766", "tournament":"#553048"}

static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 2 or not value.get("name") is String \
			or value.name.strip_edges().is_empty() or value.name.length() > 32 or not value.get("colors") is Dictionary:
		return false
	if value.colors.size() > FIELDS.size():
		return false
	for key in value.colors:
		var code: Variant = value.colors[key]
		if key not in FIELDS or not code is String or code.length() != 7 or not code.begins_with("#") or not code.is_valid_html_color():
			return false
	return true

static func resolve(base: Dictionary, key: String, palette: Dictionary) -> Dictionary:
	var surface := Color(SURFACES.get(key, "#34534A"))
	var result := {"bg":base.bg, "surface":surface, "text":Color.WHITE, "muted":Color("#E0EBF4"),
		"primary":base.accent, "on_primary":Color("#0F172A"), "secondary":surface, "on_secondary":Color.WHITE,
		"accent":base.accent, "border":Color("#9FB6CB"), "popup":surface, "success":Color("#ADFFD1"),
		"warning":Color("#FFE394"), "error":Color("#FFD0CF")}
	if not valid(palette):
		return result
	var custom := result.duplicate()
	for field in palette.colors:
		custom[field] = Color(palette.colors[field])
	return custom if readable(custom) else result

static func readable(colors: Dictionary) -> bool:
	for bg in ["bg", "surface", "popup"]:
		for fg in ["text", "muted", "accent", "success", "warning", "error"]:
			if not contrast(colors[bg], colors[fg]):
				return false
	return contrast(colors.primary, colors.on_primary) and contrast(colors.secondary, colors.on_secondary)

static func contrast(a: Color, b: Color) -> bool:
	var x := a.srgb_to_linear().get_luminance() + 0.05
	var y := b.srgb_to_linear().get_luminance() + 0.05
	return maxf(x, y) / minf(x, y) >= 4.5
