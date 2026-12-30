extends Node

const Manager = preload("res://scripts/remote_ui/remote_ui_manager.gd")
const Game = preload("res://table.tscn")
const Defaults = Manager.Defaults
const Validator = Manager.Validator
const Cache = Manager.Cache

class LocalClient extends Manager.Client:
	var url := ""
	func _endpoint() -> String:
		return url

var server := TCPServer.new()
var prefix := "user://test_remote_ui_%d" % OS.get_process_id()
var cache := Cache.new(13, prefix)
var manager: Manager
var board
var failures: Array[String] = []
var checks := 0

func _ready() -> void:
	if not OS.is_debug_build() or OS.has_feature("mobile"):
		get_tree().quit(1)
		return
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)

func payload(revision: int, enabled := true) -> String:
	var data := Defaults.config()
	data.revision = revision
	data.enabled = enabled
	data.features.campaign_banner = enabled
	data.lobby.shortcuts.reverse()
	return JSON.stringify(data)

func run() -> void:
	get_tree().create_timer(20).timeout.connect(func():
		check(false, "fixture timeout")
		finish())
	test_validation()
	test_cache()
	await preload("res://tests/remote_assets.gd").new().run(self)
	if server.listen(0, "127.0.0.1") != OK:
		check(false, "loopback bind")
		finish()
		return
	var game := Game.instantiate()
	add_child(game)
	board = game.board
	manager = board.remote_ui
	var client := LocalClient.new()
	client.url = "http://127.0.0.1:%d/config" % server.get_local_port()
	manager.start(13, client, cache)
	board.lobby.remote_config = manager.current()
	check(manager.current().revision == 1, "instant offline bootstrap")
	board.lobby.hide()
	await test_network(client)
	board.lobby.show()
	await test_transitions()
	await test_layout()
	await test_live_home()
	await preload("res://tests/remote_trial.gd").new().run(self)
	await preload("res://tests/remote_campaign.gd").new().run(self)
	test_passive_loading()
	while board.lobby.feedback.tap.playing:
		await get_tree().process_frame
	finish()

func test_validation() -> void:
	check(Validator.parse(payload(1)).revision == 1, "valid envelope")
	for raw in ["", "{", "[]", "{}", payload(1).repeat(30)]:
		check(Validator.parse(raw).is_empty(), "invalid or oversized body")
	var data := Defaults.config()
	var legacy := data.duplicate(true)
	legacy.schema_version = 5
	check(not Validator.parse(JSON.stringify(legacy)).is_empty(), "v5 projection")
	legacy.palette = {"name":"Qış","colors":{"bg":"#152D50"}}
	check(Validator.parse(JSON.stringify(legacy)).is_empty(), "no palette in v5")
	legacy.schema_version = 6
	check(not Validator.parse(JSON.stringify(legacy)).is_empty(), "partial v6 tokens")
	legacy.palette.colors.bg = "#FFF"
	check(Validator.parse(JSON.stringify(legacy)).is_empty(), "invalid RGB")
	for theme in Validator.Themes.ART:
		var themed := Defaults.config()
		themed.theme = theme
		themed.enabled = true
		themed.revision = 1
		check(Validator.parse(JSON.stringify(themed)).get("theme") == theme, "valid theme " + theme)
	for key in data:
		var missing := data.duplicate(true)
		missing.erase(key)
		check(Validator.parse(JSON.stringify(missing)).is_empty(), "missing " + key)
	for patch in [{"schema_version":1}, {"revision":-1}, {"revision":1.5}, {"enabled":1},
			{"hidden":["play"]}, {"hidden":["hero","hero"]}, {"hidden":false}, {"theme":"unknown"}, {"theme":[]}, {"features":{"campaign_banner":"true"}}, {"cache_ttl":59},
			{"cache_ttl":86401}, {"script":"invalid"}, {"lobby":null}]:
		var bad := data.duplicate(true)
		bad.merge(patch, true)
		check(Validator.parse(JSON.stringify(bad)).is_empty(), "invalid " + str(patch))
	for patch in [{"target":"url"}, {"copy":{}}, {"sections":["hero","hero","banner","play","actions"]}]:
		var bad := Defaults.config()
		bad.layout.merge(patch, true)
		check(Validator.parse(JSON.stringify(bad)).is_empty(), "invalid layout")
	for keys in [["bonus"], ["shop","shop","ranking","rules"], ["bonus","shop","ranking","other"]]:
		data.lobby.shortcuts = keys
		check(Validator.parse(JSON.stringify(data)).is_empty(), "invalid shortcuts")

func manager_defaults() -> bool:
	var fresh := Manager.new()
	var initial := fresh.current()
	fresh.free()
	return initial == Defaults.config()

func test_cache() -> void:
	check(cache.restore().is_empty(), "empty cache")
	check(manager_defaults(), "offline defaults")
	check(cache.store(payload(1)) == OK and cache.store(payload(2)) == OK, "two writes")
	check(cache.restore().config.revision == 2, "latest snapshot")
	check(Cache.new(14, prefix).restore().is_empty(), "version isolation")
	var file := FileAccess.open(cache._path, FileAccess.WRITE)
	file.store_line("0".repeat(64))
	file.store_string(payload(100))
	file.close()
	check(cache.restore().config.revision == 1, "backup after corruption")

func exchange(code: int, raw: String, tag: String) -> String:
	while not server.is_connection_available():
		await get_tree().process_frame
	var peer := server.take_connection()
	var request := ""
	while not request.contains("\r\n\r\n"):
		peer.poll()
		if peer.get_available_bytes() > 0:
			request += peer.get_utf8_string(peer.get_available_bytes())
		await get_tree().process_frame
	if code != 0:
		var header := "HTTP/1.1 %d Test\r\nETag: %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n"
		check(peer.put_data(((header % [code, tag, raw.to_utf8_buffer().size()]) + raw).to_utf8_buffer()) == OK, "HTTP response")
	await manager._client.completed
	peer.disconnect_from_host()
	return request

func test_network(client: LocalClient) -> void:
	var raw := payload(3)
	var tag := '"%s"' % raw.sha256_text()
	var request := await exchange(200, raw, tag)
	check(request.contains("platform=android&schema_version=6&version_code=13"), "client tuple")
	check(cache.restore().config.revision == 3 and manager.current().revision == 1, "stage without interrupt")
	manager._refresh()
	request = await exchange(304, "", tag)
	check(request.contains("If-None-Match: " + tag), "conditional GET")
	check(not manager._timer.is_stopped() and manager._timer.wait_time == 900, "304 rearms TTL")
	board.online.active = true
	await get_tree().process_frame
	await get_tree().process_frame
	manager._timer.stop()
	manager._timer.timeout.emit()
	check(not manager._busy and manager._due, "TTL deferred while playing")
	board.online.active = false
	request = await exchange(304, "", tag)
	check(request.contains(tag) and not manager._due, "pending request after match")
	for invalid in ["{", payload(2), payload(4)]:
		manager._refresh()
		await exchange(200, invalid, tag)
		check(cache.restore().config.revision == 3, "keep valid cache")
	var normal_timeout := client.timeout
	client.timeout = 0.25
	manager._refresh()
	await exchange(0, "", "")
	client.timeout = normal_timeout
	check(manager._timer.wait_time == 240 and manager.current().revision == 1, "timeout and backoff")

func test_transitions() -> void:
	var ui = board.lobby
	ui._render(false)
	check(ui.remote_config.revision == 1, "passive render")
	ui.hide()
	ui.select_tab(ui.Tab.PROFILE, false)
	check(ui.remote_config.revision == 1, "hidden match")
	ui.show()
	ui._room = {"room_code":"TEST"}
	ui.select_tab(ui.Tab.PROFILE, false)
	check(ui.remote_config.revision == 1, "active room")
	ui._room.clear()
	board.online.active = true
	ui.select_tab(ui.Tab.PROFILE, false)
	check(ui.remote_config.revision == 1, "online session")
	board.online.active = false
	ui.show_waiting("ONLINE_RECONNECTING")
	ui.select_tab(ui.Tab.PROFILE, false)
	check(ui.remote_config.revision == 1, "waiting")
	ui._waiting = ""
	board._confirm_back("APP_EXIT_BODY", func(): pass)
	ui.select_tab(ui.Tab.PROFILE, false)
	check(ui.remote_config.revision == 1, "confirmation")
	board.dialog.dismiss()
	ui.select_tab(ui.Tab.PROFILE, false)
	check(ui.remote_config.revision == 3, "safe transition")
	check(cache.restore().config.revision == 3, "offline restart after timeout")
	await manager._received(200, payload(4, false), "")
	ui.select_tab(ui.Tab.PROFILE, false)
	check(not ui.remote_config.enabled and ui.remote_config.lobby.shortcuts == Defaults.SHORTCUTS, "disable")
	await manager._received(200, payload(5), "")
	ui.select_tab(ui.Tab.PROFILE, false)
	check(ui.remote_config.enabled and ui.remote_config.revision == 5, "rollback as newer revision")

func test_layout() -> void:
	var ui = board.lobby
	for connection in ui.data_requested.get_connections():
		ui.data_requested.disconnect(connection.callable)
	var config := Defaults.config()
	config.enabled = true
	config.features.campaign_banner = true
	config.layout.sections = ["play", "actions", "banner", "shortcuts", "hero"]
	config.lobby.shortcuts.reverse()
	var routes := {"shop":"design", "bonus":"economy", "rules":"rules", "ranking":"ranking", "tournament":"tournament"}
	for target in routes:
		config.layout.target = target
		config.revision = manager.current().revision + 1
		await manager._received(200, JSON.stringify(config), "")
		ui.select_tab(ui.Tab.PROFILE, false)
		check(ui._body.get_child(0).has_node("QuickPlay") and ui._body.get_child(-1).name == "CasualDeck", "section order")
		check(ui._body.get_node("Shortcuts").get_child(0).name == "Shortcut_rules", "shortcut order")
		var banner: Button = ui._body.get_node("CampaignBanner")
		banner.grab_focus()
		banner.pressed.emit()
		check(ui.page == routes[target], "allowed route " + target)
		check(ui.handle_back() and ui.page.is_empty(), "return from " + target)
		check(ui._body.get_node("CampaignBanner").has_focus(), "focus restored")
	ui._body.get_node("Shortcuts/Shortcut_rules").pressed.emit()
	check(ui.page == "rules" and ui.handle_back(), "shortcut action")
	ui._room = {"room_code":"TEST"}
	ui.select_tab(ui.Tab.PROFILE, false)
	var play: Button = ui._body.find_child("QuickPlay", true, false)
	check(play.accessibility_name == tr("HOME_RETURN") and not ui._body.has_node("CampaignBanner"), "room return")
	ui._room.clear()
	await manager._received(200, payload(11, false), "")
	ui.select_tab(ui.Tab.PROFILE, false)
	check(not ui._body.has_node("CampaignBanner") and ui._body.get_node("Shortcuts").get_child(0).name == "Shortcut_economy", "local fallback")

func test_live_home() -> void:
	var ui = board.lobby
	await get_tree().process_frame
	var fresh := Defaults.config()
	fresh.merge({"enabled":true, "revision":12, "theme":"winter"}, true)
	var raw := JSON.stringify(fresh)
	var tag := '"%s"' % raw.sha256_text()
	manager._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	manager._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	var request := await exchange(200, raw, "W/" + tag)
	check(request.contains("If-None-Match:"), "resume revalidates even with unexpired cache")
	await get_tree().process_frame
	await get_tree().process_frame
	check(ui.home_theme == "winter" and cache.restore().config.theme == "winter", "automatic winter without navigation")
	var deck = ui._body.get_node("CasualDeck")
	var hero: Texture2D = deck.get_child(0).texture
	check(hero is AtlasTexture and hero.atlas == preload("res://assets/lobby/season_winter.webp"), "winter artwork replaced on screen")
	manager._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	request = await exchange(304, "", tag)
	await get_tree().process_frame
	check(request.contains(tag) and ui._body.get_node("CasualDeck") == deck, "unchanged lobby stays intact")
	board._confirm_back("APP_EXIT_BODY", func(): pass)
	await manager._received(200, payload(13, false), "")
	await get_tree().process_frame
	check(ui.home_theme == "winter", "modal defers refresh")
	board.dialog.dismiss()
	await get_tree().process_frame
	await get_tree().process_frame
	check(ui.home_theme == "default" and ui.remote_config.revision == 13, "restore default after modal")
	check(ui._body.get_node("CasualDeck").get_child(0).texture == preload("res://assets/lobby/courtyard.png"), "no stale winter artwork")

func test_passive_loading() -> void:
	var ui = board.lobby
	ui.portrait.loaded = false
	ui.profile_page.begin()
	ui._loading = true
	ui._data_error = ""
	for page in ["tables", "account", "economy", "ranking", "design", "tournament", "friends"]:
		ui.page = "" if page == "tables" else page
		ui.tab = ui.Tab.OPEN if page == "tables" else ui.Tab.PROFILE
		ui.members.action = "list"
		ui.members.status = "MEMBER_WAIT" if page == "friends" else ""
		ui._render(false)
		check(not has_label(ui, "SHELL_TABLES_LOADING") and not has_label(ui, "MEMBER_WAIT"), "silent " + page)
	ui.members.action = "search"
	ui._render(false)
	check(has_label(ui, "MEMBER_WAIT"), "explicit request still has feedback")
	ui._loading = false
	ui._data_error = "ECONOMY_UNAVAILABLE"
	ui._render(false)
	check(has_label(ui, "ECONOMY_UNAVAILABLE"), "error stays visible")

func has_label(ui, key: String) -> bool:
	for label: Label in ui._body.find_children("*", "Label", true, false):
		if label.text == tr(key):
			return true
	return false

func finish() -> void:
	server.stop()
	for suffix in ["", ".bak", ".tmp"]:
		var path: String = cache._path + suffix
		if FileAccess.file_exists(path):
			check(DirAccess.remove_absolute(path) == OK, "cache cleanup")
	print("Remote UI checks: ", checks, ", failures: ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
