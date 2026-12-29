extends Node

signal changed
signal saved
signal failed(key: String)
signal selected(photo: String)

const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const Connection = preload("res://scripts/online_connection.gd")
const LOCAL = "user://portrait.cfg"
var api := Connection.new()
var provider_image := HTTPRequest.new()
var current := {}
var google: Texture2D
var face: Texture2D
var uid := ""
var path := LOCAL
var picker_uid := ""
var loaded := false
var account_epoch := 0

const CACHE_LIMIT := 32
static var portraits := {}
static var pending := {}
static var placeholders := {}

# Workers own only Image data. Keep the job alive until the main thread joins it.
class DecodeJob extends RefCounted:
	var task_id: int
	var key: String
	var listeners: Array[Callable] = []
	var texture: ImageTexture

static func _decode(job: DecodeJob, photo: String, body: PackedByteArray) -> void:
	var bytes := body if photo.is_empty() else Marshalls.base64_to_raw(photo)
	var image := Image.new()
	var result := ERR_INVALID_DATA
	if not bytes.is_empty():
		result = image.load_png_from_buffer(bytes) if bytes[0] == 137 else image.load_jpg_from_buffer(bytes)
	_finish.call_deferred(job, circle(image) if result == OK else null)

static func _finish(job: DecodeJob, image: Image) -> void:
	WorkerThreadPool.wait_for_task_completion(job.task_id)
	pending.erase(job.key)
	if image == null:
		push_warning("Invalid portrait image")
		return
	if job.texture:
		job.texture.set_image(image)
	else:
		job.texture = ImageTexture.create_from_image(image)
	if portraits.size() >= CACHE_LIMIT:
		portraits.erase(portraits.keys()[0])
	portraits[job.key] = job.texture
	for listener in job.listeners:
		if listener.is_valid():
			listener.call(job.texture)

func _ready() -> void:
	add_child(api)
	add_child(provider_image)
	api.economy_received.connect(_saved)
	api.economy_failed.connect(func(_error): failed.emit("PROFILE_ERROR"))
	provider_image.body_size_limit = 1024 * 1024
	provider_image.timeout = 8
	provider_image.max_redirects = 0
	provider_image.request_completed.connect(_google_received)
	GuestIdentity.photo_selected.connect(_picked)
	reset()

func reset() -> void:
	account_epoch += 1
	api.stop()
	provider_image.cancel_request()
	google = null
	uid = GuestIdentity.uid
	loaded = not GuestIdentity.android_available()
	var data := {}
	if loaded:
		var file := ConfigFile.new()
		if file.load(path) == OK:
			data = file.get_value("profile", "current", {})
	apply(data)
	var url := GuestIdentity.google_photo()
	if not url.is_empty() and provider_image.request(url) != OK:
		push_warning("Google photo request failed")

func apply(data: Dictionary) -> void:
	current = data.duplicate()
	face = texture(current)
	changed.emit()

func thumbnail() -> String:
	if not loaded or not google or int(current.get("avatar", -2)) != -2 or uid != GuestIdentity.uid:
		return ""
	var img := google.get_image()
	img.resize(48,48,Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	return Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.78))

static func remote(data: Dictionary) -> Texture2D:
	var slot := clampi(int(data.get("avatar", 0)), 0, 5)
	var photo := str(data.get("photo", ""))
	if photo.is_empty():
		return Art.portrait(slot)
	var key := photo.sha256_text()
	if portraits.has(key):
		return portraits[key]
	if pending.has(key):
		return pending[key].texture
	# Each hash owns its own texture. Replacing a seat detaches its previous result.
	if not placeholders.has(slot):
		var pixels := preload("res://scenes/ui/components/IconContrast.gd").pixels(Art.portrait(slot))
		if not pixels:
			push_warning("Cannot decode avatar placeholder")
			pixels = Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
		placeholders[slot] = pixels
	var job := DecodeJob.new()
	job.texture = ImageTexture.create_from_image(placeholders[slot])
	job.key = key
	pending[key] = job
	job.task_id = WorkerThreadPool.add_task(_decode.bind(job, photo, PackedByteArray()))
	return job.texture

func texture(data: Dictionary) -> Texture2D:
	var index := int(data.get("avatar", -2))
	if index == -2 and google:
		return google
	return remote(data)

static func circle(image: Image) -> Image:
	var side := mini(image.get_width(), image.get_height())
	var square := image.get_region(Rect2i((image.get_size() - Vector2i.ONE * side) / 2, Vector2i.ONE * side))
	square.convert(Image.FORMAT_RGBA8)
	square.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	for y in 128:
		for x in 128:
			var pixel := square.get_pixel(x,y)
			pixel.a = clampf(64.0 - Vector2(x - 63.5, y - 63.5).length(), 0.0, 1.0)
			square.set_pixel(x,y,pixel)
	return square

func _google_received(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if uid != GuestIdentity.uid or result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.is_empty():
		return
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(body)
	var key := "google:" + digest.finish().hex_encode()
	if portraits.has(key):
		_set_google(portraits[key], account_epoch)
		return
	var listener := _set_google.bind(account_epoch)
	if pending.has(key):
		pending[key].listeners.append(listener)
		return
	var job := DecodeJob.new()
	job.key = key
	job.listeners.append(listener)
	pending[key] = job
	job.task_id = WorkerThreadPool.add_task(_decode.bind(job, "", body))

func _set_google(texture_value: Texture2D, epoch: int) -> void:
	if not is_inside_tree() or epoch != account_epoch or uid != GuestIdentity.uid:
		return
	google = texture_value
	apply(current)

func pick() -> void:
	picker_uid = uid
	if GuestIdentity.android_available():
		GuestIdentity.pick_photo()
		return
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; PNG, JPEG, WebP"])
	dialog.use_native_dialog = true
	add_child(dialog)
	dialog.canceled.connect(dialog.queue_free)
	dialog.file_selected.connect(func(file: String):
		dialog.queue_free()
		var img := Image.load_from_file(file)
		if img == null or img.is_empty():
			_picked("error")
			return
		var side := mini(img.get_width(),img.get_height())
		var square := img.get_region(Rect2i((img.get_size() - Vector2i.ONE * side) / 2, Vector2i.ONE * side))
		square.resize(128,128,Image.INTERPOLATE_LANCZOS)
		_picked(Marshalls.raw_to_base64(square.save_jpg_to_buffer(0.88))))
	dialog.popup_centered_ratio()

func _picked(photo: String) -> void:
	if picker_uid != uid or photo.is_empty():
		return
	if photo == "error":
		failed.emit("PROFILE_ERROR")
	else:
		selected.emit(photo)

func save(data: Dictionary) -> void:
	if api.active or uid != GuestIdentity.uid or not loaded:
		failed.emit("PROFILE_ERROR")
		return
	if GuestIdentity.android_available():
		api.start("portrait",data)
		return
	var file := ConfigFile.new()
	file.set_value("profile", "current", data)
	if file.save(path) == OK:
		_saved(data)
	else:
		failed.emit("PROFILE_ERROR")

func _saved(data: Dictionary) -> void:
	if uid == GuestIdentity.uid:
		apply(data)
		saved.emit()
