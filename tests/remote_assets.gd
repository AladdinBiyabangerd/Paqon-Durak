extends RefCounted

const Manager = preload("res://scripts/remote_ui/remote_ui_manager.gd")
const Assets = Manager.Assets
const Defaults = Manager.Defaults

class Offline extends Manager.Client:
	func fetch(_version_code: int, _tag: String) -> void:
		completed.emit(0, "", "")

class Fixture extends Assets.Downloader:
	var files := {}
	var reads := 0
	func fetch(asset: Dictionary) -> PackedByteArray:
		reads += 1
		return files.get(asset.id, PackedByteArray())

func descriptor(data: PackedByteArray, format: String) -> Dictionary:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	var id := hash.finish().hex_encode()
	return {"id":id, "sha256":id, "path":"assets/" + id, "format":format, "version":1,
		"width":16, "height":16, "bytes":data.size()}

func run(host) -> void:
	var cache := Manager.Cache.new(13, host.prefix + "_images")
	var manager := Manager.new()
	host.add_child(manager)
	var source := Fixture.new()
	manager.start(13, Offline.new(), cache, source)
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var png := image.save_png_to_buffer()
	var webp := image.save_webp_to_buffer()
	var background := descriptor(png, "png")
	var banner := descriptor(webp, "webp")
	var config := Defaults.config()
	config.enabled = true
	config.revision = 1
	config.assets.background = background
	source.files[background.id] = png
	host.check(await manager._accept(JSON.stringify(config), ""), "first image")
	host.check(manager.enter_home().textures.background.get_width() == 16, "texture decoded")
	config.features.campaign_banner = true
	config.assets.banner = banner
	config.revision = 2
	source.files[banner.id] = png
	host.check(not await manager._accept(JSON.stringify(config), ""), "reject partial package")
	host.check(manager.enter_home().revision == 1 and cache.restore().config.revision == 1, "old package retained")
	source.files[banner.id] = webp
	host.check(await manager._accept(JSON.stringify(config), ""), "valid WebP package")
	host.check(source.reads == 3 and manager.current().revision == 1, "shared file reused and changes staged")
	host.check(manager.enter_home().textures.size() == 2, "two images activated")
	var keep := Assets.protect([config])
	var storage := manager._assets.cache
	var spare := cache.asset_path.path_join("a".repeat(64))
	var file := FileAccess.open(spare, FileAccess.WRITE)
	file.store_buffer(png)
	file.close()
	host.check(storage.reserve(keep, Assets.Cache.LIMIT - png.size() - webp.size()), "recover space")
	host.check(not FileAccess.file_exists(spare) and manager._assets.local(config.assets).size() == 2, "keep live files")
	file = FileAccess.open(cache.asset_path.path_join(banner.id), FileAccess.WRITE)
	file.store_buffer(png)
	file.close()
	var restart := Manager.new()
	host.add_child(restart)
	restart.start(13, Offline.new(), cache, Fixture.new())
	host.check(restart.current().revision == 1 and restart.current().textures.size() == 1, "offline backup")
	for patch in [{"path":"../escape"}, {"width":2049}, {"format":"svg"}, {"bytes":3000000}, {"sha256":"bad"}]:
		var invalid := config.duplicate(true)
		invalid.assets.background.merge(patch,true)
		host.check(Manager.Validator.parse(JSON.stringify(invalid)).is_empty(), "invalid image metadata")
	manager.queue_free()
	restart.queue_free()
	for name in DirAccess.get_files_at(cache.asset_path):
		host.check(DirAccess.remove_absolute(cache.asset_path.path_join(name)) == OK, "image cleanup")
	host.check(DirAccess.remove_absolute(cache.asset_path) == OK, "folder cleanup")
	for suffix in ["", ".bak", ".tmp"]:
		var path: String = cache._path + suffix
		if FileAccess.file_exists(path):
			host.check(DirAccess.remove_absolute(path) == OK, "config cleanup")
