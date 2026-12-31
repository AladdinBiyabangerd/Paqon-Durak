extends Control

const GAME_PATH := "res://table.tscn"
const Notice = preload("res://scenes/ui/components/UpdateNotice.gd")
# Load heavy textures concurrently. Compile the scene's GDScript graph on the main thread.
const ART_PATHS := ["res://assets/craft/terrace.png", "res://assets/lobby/illustrations.png",
	"res://assets/lobby/room.png", "res://assets/lobby/tea.png", "res://assets/lobby/game-icons.svg",
	"res://assets/qiz-qalasi.jpg", "res://assets/lobby/champion.png", "res://assets/lobby/cup.png"]
var pending_art: Array[String] = []
const POLICY_URL := "https://appsbackend.up.railway.app/v1/apps/pagon/android/update"
const STORE_URL := "https://play.google.com/store/apps/details?id=az.paqon.durak"
const TIMEOUT := 3.0

var cache_path := "user://android_update.cfg"

var plugin
var notice: Notice
var checking := false
var mandatory := false
var started := false
var warm_profile: Node
var waiting_identity := false

func _ready() -> void:
	if not Engine.has_singleton("PaqonUpdate"):
		_start_game()
		return
	_begin(Engine.get_singleton("PaqonUpdate"))

func _begin(provider: Object) -> void:
	plugin = provider
	_request_game()
	if GuestIdentity.android_available() and not GuestIdentity.offline():
		warm_profile = load("res://scripts/lobby_connection.gd").new()
		add_child(warm_profile)
		if GuestIdentity.uid.is_empty():
			waiting_identity = true
			GuestIdentity.ready_for_online_play.connect(_prefetch, CONNECT_ONE_SHOT)
			GuestIdentity.unavailable.connect(_identity_failed, CONNECT_ONE_SHOT)
		else:
			_prefetch(GuestIdentity.uid, GuestIdentity.nickname)
	var config := ConfigFile.new()
	var code := "az"
	if config.load("user://lobby.cfg") == OK:
		code = str(config.get_value("app", "language", "az"))
	TranslationServer.set_locale(code if code in ["az", "ru", "tr", "en"] else "az")
	notice = Notice.new()
	add_child(notice)
	notice.update_requested.connect(_open_store)
	notice.later.connect(_start_game)
	notice.retry.connect(_check)
	plugin.checkPlay()
	_check()

func _identity_failed(_reason: String) -> void:
	waiting_identity = false

func _prefetch(uid: String, _nickname: String) -> void:
	waiting_identity = false
	if is_instance_valid(warm_profile) and uid == GuestIdentity.uid and not uid.is_empty():
		warm_profile.request("profile", false)

func _check() -> void:
	if checking or started:
		return
	checking = true
	notice.loading()
	var deadline := Time.get_ticks_msec() + int(TIMEOUT * 1000)
	var cache := ConfigFile.new()
	var minimum := 0
	if cache.load(cache_path) == OK:
		minimum = int(cache.get_value("android", "minimum", 0))
	var fresh := await _fetch_minimum()
	if fresh >= 0 and fresh != minimum:
		minimum = fresh
		cache.set_value("android", "minimum", minimum)
		if cache.save(cache_path) != OK:
			push_warning("Could not save Android update policy")
	var installed: int = plugin.installedCode()
	mandatory = installed < minimum
	while not mandatory and plugin.availableCode() < 0 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	checking = false
	if mandatory or plugin.availableCode() > installed:
		notice.present(mandatory)
	else:
		_start_game()

func _fetch_minimum() -> int:
	var request := HTTPRequest.new()
	request.timeout = TIMEOUT
	request.body_size_limit = 1024
	add_child(request)
	var minimum := -1
	if request.request(POLICY_URL) == OK:
		var response: Array = await request.request_completed
		if response[0] == HTTPRequest.RESULT_SUCCESS and response[1] == 200:
			minimum = parse_minimum(response[3].get_string_from_utf8())
	request.queue_free()
	if minimum < 0:
		push_warning("Android update policy unavailable, using last known minimum")
	return minimum

static func parse_minimum(body: String) -> int:
	var json := JSON.new()
	if json.parse(body) != OK or not json.data is Dictionary:
		return -1
	var value: Variant = json.data.get("minimum_version_code")
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or value < 0 or value > 2100000000 or value != floor(value):
		return -1
	return int(value)

func _open_store() -> void:
	var result := OS.shell_open(STORE_URL)
	if result != OK:
		push_warning("Cannot open Google Play: %s" % error_string(result))
		notice.store_failed()

func _notification(what: int) -> void:
	if not is_instance_valid(notice) or started:
		return
	if what == NOTIFICATION_APPLICATION_RESUMED and mandatory:
		_check()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if mandatory or checking:
			get_tree().quit()
		else:
			_start_game()

func _request_game() -> void:
	for path in ART_PATHS:
		if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			pending_art.append(path)
		else:
			push_warning("Cannot prefetch " + path)

func _start_game() -> void:
	if mandatory or checking or started:
		return
	started = true
	var warm: Array[Resource] = []
	while not pending_art.is_empty():
		var path: String = pending_art.back()
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			continue
		pending_art.pop_back()
		var art := ResourceLoader.load_threaded_get(path)
		if art:
			warm.append(art)
		else:
			push_warning("Failed to prefetch " + path)
	var scene := load(GAME_PATH) as PackedScene
	warm.clear()
	if not scene:
		push_error("Unable to load game scene")
		started = false
		if is_instance_valid(notice):
			notice.store_failed()
		return
	var game = scene.instantiate()
	if warm_profile:
		var deadline := Time.get_ticks_msec() + 2000
		while (waiting_identity or warm_profile.active) and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		if GuestIdentity.ready_for_online_play.is_connected(_prefetch):
			GuestIdentity.ready_for_online_play.disconnect(_prefetch)
		if GuestIdentity.unavailable.is_connected(_identity_failed):
			GuestIdentity.unavailable.disconnect(_identity_failed)
	if is_instance_valid(notice):
		notice.hide()
		notice.queue_free()
	add_child(game)
	if warm_profile:
		game.board.lobby_api.import_profile(warm_profile)
		warm_profile.stop()
		warm_profile.queue_free()
		warm_profile = null

func _exit_tree() -> void:
	# Pair every request with a get, even when the update gate closes early.
	for path in pending_art:
		ResourceLoader.load_threaded_get(path)
	pending_art.clear()
