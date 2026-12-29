extends Node

const Cache = preload("res://scripts/remote_ui/assets/asset_cache.gd")
const Downloader = preload("res://scripts/remote_ui/assets/asset_downloader.gd")
const Validator = preload("res://scripts/remote_ui/assets/asset_validator.gd")

var cache: Cache
var downloader: Downloader

func _init(path: String, source: Downloader = null) -> void:
	cache = Cache.new(path)
	downloader = source if source else Downloader.new()
	add_child(downloader)

static func protect(entries: Array) -> Dictionary:
	var keep := {}
	for entry in entries:
		for asset in entry.get("assets", {}).values():
			keep[asset.id] = true
	return keep

func local(manifest: Dictionary) -> Dictionary:
	var textures := {}
	for key in manifest:
		var image := cache.read(manifest[key])
		if not image:
			return {}
		textures[key] = ImageTexture.create_from_image(image)
	return textures

func prepare(manifest: Dictionary, keep: Dictionary) -> Dictionary:
	var textures := {}
	for key in manifest:
		var asset: Dictionary = manifest[key]
		var image := cache.read(asset)
		if not image:
			var data := await downloader.fetch(asset)
			image = Validator.decode(asset, data)
			if not image:
				push_warning("Remote UI image unavailable or invalid: " + key)
				return {}
			var error := cache.write(asset, data, keep)
			if error != OK:
				push_warning("Remote UI image cache: " + error_string(error))
				return {}
		textures[key] = ImageTexture.create_from_image(image)
	return textures
