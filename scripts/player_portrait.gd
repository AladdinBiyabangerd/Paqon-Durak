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
	if data.has("photo"):
		var img := Image.new()
		if img.load_jpg_from_buffer(Marshalls.base64_to_raw(data.photo)) == OK:
			return circle(img)
	return Art.portrait(clampi(int(data.get("avatar",0)),0,5))

func texture(data: Dictionary) -> Texture2D:
	var index := int(data.get("avatar", -2))
	if index == -2 and google:
		return google
	return remote(data)

static func circle(image: Image) -> Texture2D:
	var side := mini(image.get_width(), image.get_height())
	var square := image.get_region(Rect2i((image.get_size() - Vector2i.ONE * side) / 2, Vector2i.ONE * side))
	square.convert(Image.FORMAT_RGBA8)
	square.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	for y in 128:
		for x in 128:
			var pixel := square.get_pixel(x,y)
			pixel.a = clampf(64.0 - Vector2(x - 63.5, y - 63.5).length(), 0.0, 1.0)
			square.set_pixel(x,y,pixel)
	return ImageTexture.create_from_image(square)

func _google_received(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if uid != GuestIdentity.uid or result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.is_empty():
		return
	var img := Image.new()
	var status := img.load_png_from_buffer(body) if body[0] == 137 else img.load_jpg_from_buffer(body)
	if status == OK:
		google = circle(img)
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
