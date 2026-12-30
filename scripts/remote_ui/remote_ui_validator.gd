extends RefCounted

const Themes = preload("res://scripts/remote_ui/theme_registry.gd")

const Assets = preload("res://scripts/remote_ui/assets/asset_validator.gd")
const Defaults = preload("res://scripts/remote_ui/remote_ui_defaults.gd")

static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is float or value is int) and value >= low and value <= high and value == floor(value)

static func parse(raw: String) -> Dictionary:
	if raw.is_empty() or raw.to_utf8_buffer().size() > Defaults.MAX_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(raw) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if not _integer(data.get("schema_version"), 5, Defaults.SCHEMA):
		return {}
	if data.has("palette") and (data.schema_version < 6 or not preload("res://scripts/remote_ui/theme_tokens.gd").valid(data.palette)):
		return {}
	if data.size() != (11 if data.has("palette") else 10):
		return {}
	if not _integer(data.get("revision"), 0, 9007199254740991) or not _integer(data.get("cache_ttl"), 60, 86400):
		return {}
	if not data.get("enabled") is bool or not data.get("theme") is String or not Themes.ART.has(data.theme):
		return {}
	if data.enabled and data.revision == 0:
		return {}
	if not data.get("features") is Dictionary or data.features.size() != 1 or not data.features.get("campaign_banner") is bool:
		return {}
	if not data.get("hidden") is Array or data.hidden.size() > 3:
		return {}
	for key in data.hidden:
		if key not in ["hero", "shortcuts", "actions"] or data.hidden.count(key) != 1:
			return {}
	if not Assets.manifest(data.get("assets")):
		return {}
	if not _valid_lobby(data.get("lobby")) or not _valid_layout(data.get("layout")):
		return {}
	for key in ["schema_version", "revision", "cache_ttl"]:
		data[key] = int(data[key])
	if not data.enabled:
		var fallback := Defaults.config()
		fallback.revision = data.revision
		fallback.schema_version = data.schema_version
		fallback.cache_ttl = data.cache_ttl
		return fallback
	return data

static func _valid_lobby(lobby: Variant) -> bool:
	if not lobby is Dictionary or lobby.size() != 2 or not lobby.get("background") is String or lobby.background != "courtyard":
		return false
	var keys: Variant = lobby.get("shortcuts")
	if not keys is Array or keys.size() != Defaults.SHORTCUTS.size():
		return false
	for key in Defaults.SHORTCUTS:
		if not keys.has(key):
			return false
	return true

static func _valid_layout(layout: Variant) -> bool:
	if not layout is Dictionary or layout.size() != 3 or layout.get("target") not in Defaults.TARGETS:
		return false
	var sections: Variant = layout.get("sections")
	if not sections is Array or sections.size() != Defaults.SECTIONS.size():
		return false
	for key in Defaults.SECTIONS:
		if not sections.has(key):
			return false
	var copy: Variant = layout.get("copy")
	if not copy is Dictionary or copy.size() != Defaults.LANGUAGES.size():
		return false
	for lang in Defaults.LANGUAGES:
		var item: Variant = copy.get(lang)
		if not item is Dictionary or item.size() != 2:
			return false
		if not _line(item.get("title"), 24) or not _line(item.get("text"), 36):
			return false
	return true

static func _line(value: Variant, limit: int) -> bool:
	if not value is String or value.is_empty() or value.length() > limit or value.strip_edges() != value:
		return false
	for i in value.length():
		var code: int = value.unicode_at(i)
		if code < 32 or (code >= 127 and code <= 159) or (code >= 0x2028 and code <= 0x202F) or (code >= 0x2066 and code <= 0x2069):
			return false
	return true
