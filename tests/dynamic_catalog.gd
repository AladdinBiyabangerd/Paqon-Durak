extends RefCounted

const Assets = preload("res://tests/remote_assets.gd")
const Style = preload("res://scripts/member_style.gd")
const ID := "_custom_1234567890abcdef"

func run(host) -> void:
	var ui = host.ui
	ui.select_tab(host.Lobby.Tab.PROFILE, false)
	host._catalog_fixture()
	GuestIdentity.provider = "google"
	var manager = ui.members.catalog_images.manager
	var previous = manager.downloader
	var cache = manager.cache
	var temp := "user://catalog_test_%d" % OS.get_process_id()
	manager.cache = manager.Cache.new(temp)
	var stub := Assets.Fixture.new()
	manager.add_child(stub)
	manager.downloader = stub
	var profile: Dictionary = ui._profile.duplicate(true)
	var shop: Dictionary = profile.shop
	shop.categories = ["frame", "scene", "back"]
	shop.order = []
	for slot in shop.categories:
		var key: String = slot + ID
		var image := _fixture(slot)
		var raw := image.save_png_to_buffer()
		var asset := Assets.new().descriptor(raw, "png")
		asset.width = image.get_width()
		asset.height = image.get_height()
		stub.files[asset.id] = raw
		shop.order.append(key)
		shop.items[key] = {"slot":slot, "name":"Göygöl səhəri", "cost":800, "regular":1000, "vip":false, "image":asset}
		Style.DESIGNS.erase(key)
	shop.order.append_array(["scene_goygol","scene_seki","back_goygol","back_seki","frame_goygol","frame_seki"])
	ui.page = "design"
	ui.accept_data(profile)
	ui.pages._tab(ui, "style")
	for slot in shop.categories:
		var key: String = slot + ID
		ui.pages._category(ui, slot)
		await host._inspect("dynamic-" + slot)
		var tile: Button = ui._body.find_child(key, true, false)
		if not tile or tile.disabled or not tile.accessibility_name.contains("−20%") or not Style.DESIGNS.has(key):
			host.failures.append("Missing remote preview " + key)
			continue
		tile.pressed.emit()
		if ui.pages.confirmed_cost != 800:
			host.failures.append("Quoted price missing")
		shop.items[key].cost = 900
		ui.accept_data(profile)
		if ui._body.find_child(key, true, false).accessibility_name.contains(ui.tr("STYLE_CONFIRM")):
			host.failures.append("Stale price confirmation")
		shop.equipped[slot] = key
		shop.owned.append(key)
		ui.accept_data(profile)
		if Style.choice(slot) != key:
			host.failures.append("Equipped design mismatch")
	if stub.reads != 3:
		host.failures.append("Unexpected catalog download count %d" % stub.reads)
	manager.downloader = previous
	manager.cache = cache
	stub.queue_free()
	if not DirAccess.dir_exists_absolute(temp):
		host.failures.append("Catalog cache missing")
		return
	for file in DirAccess.get_files_at(temp):
		if DirAccess.remove_absolute(temp.path_join(file)) != OK:
			host.failures.append("Could not remove test file")
	if DirAccess.remove_absolute(temp) != OK:
		host.failures.append("Could not remove test directory")
	GuestIdentity.provider = ""
	Style.update({})
	Style.trim()

func _fixture(slot: String) -> Image:
	if slot == "frame":
		var rim := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for x in 128:
			for y in 128:
				var distance := Vector2(x, y).distance_to(Vector2(64, 64))
				if distance > 56 and distance < 64:
					rim.set_pixel(x, y, Style.Design.PAPER_EDGE)
		return rim
	var image := (load(Style.PATHS[slot + "_goygol"]) as Texture2D).get_image()
	if image.is_compressed() and image.decompress() != OK:
		push_error("Fixture decompression failed")
		return image
	image.resize(140, 200)
	return image
