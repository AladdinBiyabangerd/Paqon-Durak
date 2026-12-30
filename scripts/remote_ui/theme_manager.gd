extends RefCounted

const Registry = preload("res://scripts/remote_ui/theme_registry.gd")
const Lobby = preload("res://scripts/lobby_theme.gd")
const Table = preload("res://scripts/table_theme.gd")

static func active(config: Dictionary) -> String:
	var key: String = config.get("theme", "default")
	return key if config.get("enabled", false) and Registry.ART.has(key) else "default"

static func hero(key: String, custom: Texture2D) -> Texture2D:
	if custom or key == "default":
		return custom
	return load(Registry.ART[key])

static func colors(key: String) -> Dictionary:
	return Lobby.Emerald if key == Lobby.active_key else Lobby.SEASONS.get(key, Lobby.ORIGINAL)

static func felt(key: String) -> Array:
	return Table.SEASONS.get(key, [Table.FELT_CENTER, Table.FELT_EDGE])
