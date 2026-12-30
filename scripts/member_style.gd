extends RefCounted

const Design = preload("res://scripts/table_theme.gd")
const PATHS := {
	"scene_goygol": "res://assets/styles/scene_goygol.png",
	"scene_seki": "res://assets/styles/scene_seki.png",
	"scene_istanbul": "res://assets/styles/scene_istanbul.png",
	"scene_venesiya": "res://assets/styles/scene_venesiya.png",
	"back_goygol": "res://assets/styles/back_goygol.png",
	"back_seki": "res://assets/styles/back_seki.png",
	"back_istanbul": "res://assets/styles/back_istanbul.png",
	"back_venesiya": "res://assets/styles/back_venesiya.png",
}
const CatalogImages = preload("res://scripts/remote_ui/catalog_images.gd")
static var catalog: CatalogImages
static var DESIGNS := {}
static var loading := {}
static var equipped := {}
static var deadline := 0

static func update(profile: Dictionary) -> void:
	var stickers = preload("res://scripts/stickers.gd")
	stickers.owned = stickers.PACKS.keys().filter(func(pack): return pack in profile.get("shop", {}).get("owned", []))
	if is_instance_valid(catalog):
		var shop: Dictionary = profile.get("shop", {})
		catalog.configure(shop.get("items", shop.get("active", {})))
	equipped = profile.get("shop", {}).get("equipped", {}).duplicate()
	var seconds := int(profile.get("vip_until", 0)) - int(profile.get("server_time", 0))
	deadline = Time.get_ticks_msec() + maxi(0, seconds) * 1000 if profile.get("vip", false) else 0

	for slot in ["scene", "back", "frame"]:
		request(choice(slot))

static func request(key: String, ready := Callable(), failed := Callable()) -> void:
	if DESIGNS.has(key):
		return
	if is_instance_valid(catalog) and catalog.manifest.has(key):
		catalog.request(key, _received.bind(key, ready, failed))
		return
	if not PATHS.has(key):
		return
	if loading.has(key):
		if ready.is_valid() and not loading[key].has(ready):
			loading[key].append(ready)
		return
	var path: String = PATHS[key]
	if ResourceLoader.load_threaded_request(path, "Texture2D") != OK:
		push_warning("Could not request " + key)
		return
	loading[key] = [ready] if ready.is_valid() else []
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await Engine.get_main_loop().process_frame
	var texture := ResourceLoader.load_threaded_get(path) as Texture2D
	var callbacks: Array = loading[key]
	loading.erase(key)
	if not texture:
		push_warning("Could not load " + key)
		return
	DESIGNS[key] = texture
	for callback in callbacks:
		if callback.is_valid():
			callback.call()
	# Allow a full shop category plus the two equipped designs.
	if DESIGNS.size() > 6:
		for cached in DESIGNS.keys():
			if PATHS.has(cached) and cached != key and cached not in equipped.values() and cached.begins_with("back"):
				DESIGNS.erase(cached)
				break

static func _received(texture: Texture2D, key: String, ready: Callable, failed: Callable) -> void:
	if not texture:
		if failed.is_valid():
			failed.call()
		return
	DESIGNS[key] = texture
	if ready.is_valid():
		ready.call()

static func trim() -> void:
	for key in DESIGNS.keys():
		if key not in equipped.values():
			DESIGNS.erase(key)

static func vip() -> bool:
	return deadline > Time.get_ticks_msec()

static func choice(slot: String) -> String:
	var item := str(equipped.get(slot, ""))
	if item.ends_with("_royal") and not vip():
		return ""
	return item

static func ornament(canvas: CanvasItem, center: Vector2, radius: float, item: String) -> void:
	if item.is_empty():
		return
	var royal := item.ends_with("_royal")
	var count := 12 if royal else 8
	var points := PackedVector2Array()
	for i in count * 2 + 1:
		var direction := Vector2.UP.rotated(PI * i / count)
		points.append(center + direction * radius * (1.0 if i % 2 == 0 else 0.62))
	var ink := Design.PAPER_EDGE if royal else Design.CARD_BACK
	canvas.draw_colored_polygon(points.slice(0, count * 2), ink)
	canvas.draw_polyline(points, Design.PAPER, 1.5, true)
	canvas.draw_circle(center, radius * 0.36, Design.CARD_BACK_SHADE, true, -1, true)
	canvas.draw_circle(center, radius * 0.20, Design.PAPER_EDGE, true, -1, true)
