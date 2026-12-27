extends Control

const Game = preload("res://table.tscn")
const Notice = preload("res://scenes/ui/components/UpdateNotice.gd")
const Lobby = preload("res://scripts/lobby_shell.gd")
const POLICY_URL := "https://appsbackend.up.railway.app/v1/apps/pagon/android/update"
const STORE_URL := "https://play.google.com/store/apps/details?id=az.paqon.durak"
const TIMEOUT := 3.0

var cache_path := "user://android_update.cfg"

var plugin
var notice: Notice
var checking := false
var mandatory := false
var started := false

func _ready() -> void:
	if not Engine.has_singleton("PaqonUpdate"):
		_start_game()
		return
	_begin(Engine.get_singleton("PaqonUpdate"))

func _begin(provider: Object) -> void:
	plugin = provider
	Lobby.load_language()
	notice = Notice.new()
	add_child(notice)
	notice.update_requested.connect(_open_store)
	notice.later.connect(_start_game)
	notice.retry.connect(_check)
	plugin.checkPlay()
	_check()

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

func _start_game() -> void:
	if mandatory or checking or started:
		return
	started = true
	if is_instance_valid(notice):
		notice.hide()
		notice.queue_free()
	add_child(Game.instantiate())
