extends RefCounted

const Validator = preload("res://scripts/remote_ui/assets/asset_validator.gd")
const LIMIT := 16 * 1024 * 1024
var root: String

func _init(path: String) -> void:
	root = path

func read(asset: Dictionary) -> Image:
	var path := root.path_join(asset.id)
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() != asset.bytes or file.get_length() > Validator.MAX_BYTES:
		return null
	return Validator.decode(asset, file.get_buffer(file.get_length()))

func write(asset: Dictionary, bytes: PackedByteArray, keep: Dictionary) -> Error:
	var result := DirAccess.make_dir_recursive_absolute(root)
	if result != OK:
		return result
	if not reserve(keep, bytes.size()):
		return ERR_OUT_OF_MEMORY
	var path := root.path_join(asset.id)
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	var ok := file.store_buffer(bytes)
	file.close()
	if not ok or FileAccess.get_sha256(temp) != asset.sha256:
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(temp, path)

func reserve(keep: Dictionary, needed: int) -> bool:
	var used := 0
	var candidates: Array[String] = []
	for name in DirAccess.get_files_at(root):
		var id := name.trim_suffix(".tmp")
		if id.length() != 64 or not id.is_valid_hex_number(false):
			continue
		var path := root.path_join(name)
		var file := FileAccess.open(path, FileAccess.READ)
		if not file:
			return false
		used += file.get_length()
		file.close()
		if not keep.has(name):
			candidates.append(path)
	candidates.sort_custom(func(a, b): return FileAccess.get_modified_time(a) < FileAccess.get_modified_time(b))
	for path in candidates:
		if used + needed <= LIMIT and not path.ends_with(".tmp"):
			continue
		var file := FileAccess.open(path, FileAccess.READ)
		if not file:
			return false
		var length := file.get_length()
		file.close()
		if DirAccess.remove_absolute(path) != OK:
			return false
		used -= length
	return used + needed <= LIMIT
