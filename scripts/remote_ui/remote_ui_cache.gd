extends RefCounted

const Validator = preload("res://scripts/remote_ui/remote_ui_validator.gd")
const Defaults = preload("res://scripts/remote_ui/remote_ui_defaults.gd")
var _path: String
var _legacy: String
var asset_path: String
var using_backup := false

func _init(version: int, prefix := "user://remote_ui") -> void:
	asset_path = prefix + "_assets"
	_legacy = "%s_android_5_%d.json" % [prefix, version]
	_path = "%s_android_%d_%d.json" % [prefix, Defaults.SCHEMA, version]

func entries() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = [_read(_path), _read(_path + ".bak")]
	if candidates[0].is_empty() and candidates[1].is_empty():
		candidates.append(_read(_legacy))
		candidates.append(_read(_legacy + ".bak"))
	return candidates

func restore() -> Dictionary:
	for entry in entries():
		if not entry.is_empty():
			return entry
	return {}

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() <= 65 or file.get_length() > Defaults.MAX_BYTES + 65:
		return {}
	var digest := file.get_line()
	if digest.length() != 64 or file.get_position() != 65:
		return {}
	var raw := file.get_buffer(file.get_length() - 65).get_string_from_utf8()
	if raw.sha256_text() != digest:
		return {}
	var config := Validator.parse(raw)
	if config.is_empty():
		return {}
	return {"config": config, "etag": '"%s"' % digest}

# Keep the exact response bytes: AppBackend uses their quoted SHA-256 as the ETag.
func store(raw: String) -> Error:
	var temp := _path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_line(raw.sha256_text())
	file.store_string(raw)
	file.close()
	if _read(temp).is_empty():
		return ERR_FILE_CORRUPT
	if not using_backup and not _read(_path).is_empty():
		var result := DirAccess.rename_absolute(_path, _path + ".bak")
		if result != OK:
			return result
	var result := DirAccess.rename_absolute(temp, _path)
	if result == OK:
		using_backup = false
	return result
