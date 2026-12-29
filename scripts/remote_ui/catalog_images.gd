extends Node

# Serialize downloads so a storefront render cannot start dozens of requests.
const Manager = preload("res://scripts/remote_ui/assets/asset_manager.gd")
var manager := Manager.new("user://catalog_images")
var manifest := {}
var queue: Array[String] = []
var callbacks := {}
var active := false

func _ready() -> void:
	add_child(manager)

func configure(items: Dictionary) -> void:
	manifest.clear()
	for key in items:
		var image: Variant = items[key].get("image")
		if "_custom_" in key and Manager.Validator.manifest({"background":image}):
			manifest[key] = image

func request(key: String, done: Callable) -> void:
	if not manifest.has(key):
		return
	if not callbacks.has(key):
		callbacks[key] = []
		queue.append(key)
	if done.is_valid() and not callbacks[key].has(done):
		callbacks[key].append(done)
	if not active:
		active = true
		_drain.call_deferred()

func _drain() -> void:
	while not queue.is_empty():
		var key: String = queue.pop_front()
		var descriptor: Dictionary = manifest.get(key, {})
		var result := {}
		if not descriptor.is_empty():
			result = await manager.prepare({key:descriptor}, {})
		var waiting: Array = callbacks[key]
		callbacks.erase(key)
		if manifest.get(key) == descriptor:
			for done in waiting:
				if done.is_valid():
					done.call(result.get(key))
		await get_tree().process_frame
	active = false
