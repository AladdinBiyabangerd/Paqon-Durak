extends Node

const Tea = preload("res://scenes/ui/components/ArmuduLoader.gd")
const Startup = preload("res://scripts/startup.gd")

class Play extends RefCounted:
	var available := 10
	func installedCode() -> int: return 9
	func availableCode() -> int: return available
	func checkPlay() -> void: pass

class Gate extends Startup:
	var minimum := 10
	var play := Play.new()
	func _ready() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		cache_path = "user://test_update_%d.cfg" % OS.get_process_id()
		_begin(play)
	func _fetch_minimum() -> int:
		await get_tree().process_frame
		return minimum

func _ready() -> void:
	if not OS.is_debug_build() or OS.has_feature("mobile"):
		get_tree().quit(1)
		return
	run.call_deferred()

func _check_warm_profile() -> void:
	const Connection = preload("res://scripts/lobby_connection.gd")
	var source := Connection.new()
	var target := Connection.new()
	add_child(source)
	add_child(target)
	var previous := GuestIdentity.uid
	GuestIdentity.uid = "test-owner"
	source._owner = "other"
	source._profile = {"balance": 1000, "diamonds": 9}
	source._profile_at = Time.get_ticks_msec()
	target.import_profile(source)
	assert(target._profile.is_empty())
	source._owner = GuestIdentity.uid
	source._profile_at -= Connection.TTL_MS
	target.import_profile(source)
	assert(target._profile.is_empty())
	source._profile_at = Time.get_ticks_msec()
	target.import_profile(source)
	source.invalidate()
	assert(target._profile == {"balance": 1000, "diamonds": 9})
	GuestIdentity.uid = previous
	source.free()
	target.free()

func _check_local_startup() -> void:
	var previous := GuestIdentity.uid
	GuestIdentity.uid = OS.get_environment("PAQON_TEST_BEARER")
	var startup = load("res://startup.tscn").instantiate()
	add_child(startup)
	var board = startup.get_child(0).board
	await get_tree().process_frame
	while board.lobby_api.active:
		await get_tree().process_frame
	assert(board.lobby_api._profile.has("balance") and board.lobby_api._profile.has("diamonds"))
	board.lobby._show_page("tournament")
	assert(not board.lobby_api.active and not board.lobby._loading)
	board.lobby._show_page("design")
	assert(board.lobby_api.catalog_api.active)
	board.lobby.handle_back()
	board.lobby._show_page("economy")
	assert(not board.lobby._loading and board.lobby_api.catalog_api.active)
	var button: Button = board.lobby._body.find_child("DailyBonus", true, false)
	assert(button and not button.disabled)
	while board.lobby_api.catalog_api.active:
		await get_tree().process_frame
	assert(board.lobby_api._catalog.has("products") and board.lobby.page == "economy")
	assert(not board.lobby._profile.shop.has("items"))
	var cached_at: int = board.lobby_api._catalog_at
	board.lobby_api._profile_at -= board.lobby_api.TTL_MS
	board.lobby._show_page("design")
	assert(board.lobby_api.active and board.lobby._profile.shop.has("items"))
	while board.lobby_api.active:
		await get_tree().process_frame
	assert(board.lobby_api._catalog_at == cached_at and not board.lobby_api.catalog_api.active)
	startup.queue_free()
	await get_tree().process_frame
	GuestIdentity.uid = previous
	print("PASS local startup, tournament and bonus during catalog request")

func run() -> void:
	if OS.get_environment("PAQON_BACKEND_WS").begins_with("ws://127.0.0.1:") and not OS.get_environment("PAQON_TEST_BEARER").is_empty():
		await _check_local_startup()
	_check_warm_profile()
	assert(Startup.parse_minimum('{"minimum_version_code":10}') == 10)
	assert(Startup.parse_minimum('{"minimum_version_code":0}') == 0)
	for value in ['"9"', 'null', '-1', '1.5', 'true', '2100000001']:
		assert(Startup.parse_minimum('{"minimum_version_code":%s}' % value) == -1)
	assert(Startup.parse_minimum("not json") == -1)
	var gate := Gate.new()
	add_child(gate)
	await get_tree().process_frame
	assert(gate.mandatory and not gate.started)
	gate._start_game()
	assert(not gate.started)
	gate.minimum = -1
	gate.notice.secondary.pressed.emit()
	await get_tree().process_frame
	assert(gate.mandatory and not gate.started)
	gate.minimum = 9
	gate._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await get_tree().process_frame
	assert(not gate.mandatory and not gate.started and gate.notice.visible)
	for language in ["az", "en", "tr", "ru"]:
		TranslationServer.set_locale(language)
		gate.notice.loading()
		await get_tree().process_frame
		await get_tree().process_frame
		assert(gate.notice.title.get_global_rect().end.y <= gate.size.y)
		assert(gate.notice.brand.get_child(0) is Tea)
		assert(not gate.notice.primary.visible and not gate.notice.secondary.visible)
		for required in [false, true]:
			gate.notice.present(required)
			await get_tree().process_frame
			await get_tree().process_frame
			assert(not gate.notice.title.text.begins_with("UPDATE_"))
			assert(gate.notice.secondary.get_global_rect().end.y <= gate.size.y)
			assert(gate.notice.primary.size.y >= 48)
			assert(absf(gate.notice.panel.get_global_rect().get_center().y - gate.size.y / 2) <= 1)
			gate.notice.store_failed()
			await get_tree().process_frame
			await get_tree().process_frame
			assert(gate.notice.detail.text == tr("UPDATE_ERROR"))
			assert(gate.notice.secondary.get_global_rect().end.y <= gate.size.y)
			assert(gate.notice.secondary.caption.text == tr("ECONOMY_RETRY" if required else "UPDATE_LATER"))
	gate.notice.present(false)
	gate.notice.secondary.pressed.emit()
	assert(gate.started)
	var path := gate.cache_path
	gate.queue_free()
	await get_tree().process_frame
	var current := Gate.new()
	current.play.available = 0
	current.minimum = -1
	add_child(current)
	await get_tree().process_frame
	assert(current.started)
	assert(DirAccess.remove_absolute(path) == OK)
	print("PASS startup policy, cache, retry, resume, later, offline and four locales")
	get_tree().quit()
