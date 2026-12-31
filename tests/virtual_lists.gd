extends SceneTree

# Run with --resolution 360x800 --script tests/virtual_lists.gd
var ui
var failures := PackedStringArray()
var actions := []
var prices := 0
var renders := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if OS.get_environment("PAQON_BACKEND_WS").begins_with("ws://127.0.0.1:") and not OS.get_environment("PAQON_TEST_BEARER").is_empty():
		await _check_live_lists()
	var lobby = load("res://scripts/lobby_shell.gd")
	ui = lobby.new()
	root.add_child(ui)
	# In the game the board adopts this client during campaign startup.
	ui.campaigns.add_child(ui.campaigns.client)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.requested.connect(func(kind, options): actions.append([kind, options.code]))
	await _settle()
	await _check_navigation()
	await _check_cached_open()
	for lang in ["az", "en", "ru"]:
		TranslationServer.set_locale(lang)
		await _check_tables()
		await _check_friends()
		await _check_invites()
		ui._room.clear()
		ui.room_code = ""
	ui.queue_free()
	await _settle()
	for failure in failures:
		push_error(failure)
	print("Virtual list issues: ", failures.size())
	quit(0 if failures.is_empty() else 1)

func _check_live_lists() -> void:
	var game = load("res://table.tscn").instantiate()
	root.add_child(game)
	var shell = game.board.lobby
	var service = shell.members
	await process_frame
	while game.board.lobby_api.active:
		await process_frame
	shell._show_page("friends")
	while service.api.active:
		await process_frame
	service.request("list")
	if service.api.active or service.friends.is_empty():
		failures.append("Local friend list missing or refetched before expiry")
	service.refresh_friends()
	if not service.api.active:
		failures.append("Manual refresh skipped")
	while service.api.active:
		await process_frame
	service._friends_until = 0
	service.request("list")
	if not service.api.active:
		failures.append("Expired friends did not refresh")
	while service.api.active:
		await process_frame
	service.sync_notices()
	while service.notices.active:
		await process_frame
	service.sync_notices()
	if service.notices.active or service.notice_values.is_empty():
		failures.append("Notice preferences missing or refetched before expiry")
	service._notices_until = 0
	service.sync_notices()
	if not service.notices.active:
		failures.append("Expired notice preferences did not refresh")
	while service.notices.active:
		await process_frame
	await _check_shop_covers(shell)
	await _check_live_directory(game.board)
	game.queue_free()
	await _settle()
	print("Local friends, preferences and table checks completed")

func _check_shop_covers(shell) -> void:
	shell._show_page("design", "vip")
	while shell.members.api.active:
		await process_frame
	var pages = shell.pages
	var deadline := Time.get_ticks_msec() + 3000
	while pages._warming and Time.get_ticks_msec() < deadline:
		await process_frame
	if pages._covers.size() != pages.stickers.S.PACKS.size():
		failures.append("Shop covers did not finish loading")
	pages._tab(shell, "stickers")
	await _settle()
	for pack in pages.stickers.S.PACKS:
		var item = shell._body.find_child(pack, true, false)
		if not item or item.glyph.texture != pages._covers.get(pack):
			failures.append("Sticker tile missed cached cover " + pack)
	shell.select_tab(0, false)
	await _settle()
	if not pages._covers.is_empty():
		failures.append("Shop retained covers after exit")

func _check_live_directory(board) -> void:
	var shell = board.lobby
	shell.select_tab(shell.Tab.OPEN)
	while board.lobby_api.active:
		await process_frame
	if shell._tables.is_empty() or shell._poll_seconds != 10 or shell._tables_timer.is_stopped():
		failures.append("Initial directory polling")
	shell.select_tab(shell.Tab.PROFILE)
	if not shell._tables_timer.is_stopped():
		failures.append("Polling outside the directory")
	shell.select_tab(shell.Tab.OPEN)
	if board.lobby_api.active:
		failures.append("Fresh directory fetched twice")
	shell._refresh_open_tables()
	while board.lobby_api.active:
		await process_frame
	if shell._poll_seconds != 15:
		failures.append("Directory backoff")
	shell._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	if not shell._tables_timer.is_stopped():
		failures.append("Background directory polling")
	shell._notification(Node.NOTIFICATION_APPLICATION_RESUMED)

func _settle() -> void:
	for i in 5:
		await process_frame

func _check_navigation() -> void:
	var buttons: Array = ui._nav.get_children()
	var code: Button = buttons[3]
	var locale := TranslationServer.get_locale()
	code.grab_focus()
	await _settle()
	for lang in ["az", "en", "ru", "tr"]:
		TranslationServer.set_locale(lang)
		ui.select_tab(ui.Tab.PRIVATE, false)
		await _settle()
		if ui._nav.get_children() != buttons or not code.has_focus():
			failures.append("Navigation lost controls or focus")
		if code.text != tr("NAV_CODE") or code.accessibility_name != tr("SHELL_PRIVATE"):
			failures.append("Stale navigation language " + lang)
		if not code.button_pressed or buttons[0].button_pressed or not code.has_theme_font_override("font"):
			failures.append("Wrong active navigation tab")
		if code.size.y < ui.LobbyTheme.touch_minimum(root).y:
			failures.append("Small navigation target")
		code.set_pressed_no_signal(false)
		code.pressed.emit()
		if not code.button_pressed:
			failures.append("Reselecting the current tab deselected it")
	TranslationServer.set_locale(locale)
	ui.show_waiting("ONLINE_WAITING")
	if not buttons.all(func(button): return button.disabled):
		failures.append("Navigation enabled while waiting")
	ui._waiting = ""
	ui.select_tab(ui.Tab.PROFILE, false)
	if code.disabled or code.has_theme_font_override("font") or not buttons[0].button_pressed:
		failures.append("Navigation did not recover after waiting")

func _check_cached_open() -> void:
	var profile := {"balance":100, "weekly":[], "overall":[]}
	var reply := func(_kind): ui.accept_data(profile)
	ui.data_requested.connect(reply)
	var added := func(child):
		if child.get_index() == 0:
			renders += 1
	ui._body.child_entered_tree.connect(added)
	ui._show_page("ranking")
	if renders != 1 or ui._loading:
		failures.append("Cached ranking should build once")
	ui._body.child_entered_tree.disconnect(added)
	ui.data_requested.disconnect(reply)
	ui.members.changed.connect(func(): prices += 1)
	for key in ["weekly", "monthly", "weekly"]:
		ui.members._price(key, "1")
	await _settle()
	if prices != 1:
		failures.append("Price updates were not batched")

func _check_tables() -> void:
	var rows := []
	for i in 1000:
		var options: Dictionary = ui._settings.duplicate()
		options.entry = 100 if i % 2 else 0
		rows.append({"id":str(i),"host":"Host%d"%i,"options":options,"occupied":1})
	ui.select_tab(ui.Tab.OPEN, false)
	ui.accept_data({"tables":rows})
	await _exercise(ui._table_list_view, "999", "tables")
	var card = ui._table_cards["999"]
	var join = card.find_children("*", "Button", true, false)[0]
	join.pressed.emit()
	if actions.back() != ["public_join","999"] or join.accessibility_description != "Host999":
		failures.append("Recycled join action targets the wrong table")
	ui._filter("entry", 0)
	await _settle()
	if ui._table_list_view._rows.size() != 500 or ui._table_cards.has("999"):
		failures.append("Filtering retained stale rows")
	ui._reset_filters()

func _check_friends() -> void:
	ui.members.friends = []
	for i in 1000:
		ui.members.friends.append({"code":str(i),"nickname":"Friend%d"%i,
			"state":"received" if i % 5 == 0 else "friend","room":str(i) if i % 3 == 0 else ""})
	ui.select_tab(ui.Tab.PROFILE, false)
	ui.page = "friends"
	ui._render()
	var list = ui.pages.friend_list
	await _exercise(list, "999", "friends")
	var card = list.cards["999"]
	var join = card.find_children("*", "Button", true, false)[0]
	join.pressed.emit()
	if actions.back() != ["invite","999"] or join.accessibility_description != "Friend999":
		failures.append("Recycled friend action targets the wrong room")
	ui.members.friends.append({"code":"1000","nickname":"New","state":"friend","room":""})
	ui.members.changed.emit()
	if ui.pages.friend_list != list or list.cards["999"] != card:
		failures.append("Appending friends replaced the list or existing cards")

func _check_invites() -> void:
	ui._room = {"nicknames":["A","B","",""],"occupied":[true,true,false,false],
		"seat":0,"host":true,"options":ui._settings.duplicate()}
	ui.room_code = "A7K9B4"
	ui.select_tab(ui.Tab.PRIVATE, false)
	ui._toggle_invites()
	var list = ui._body.get_child(1).get_child(0).get_child(0)
	await _exercise(list, "1000", "invites")
	if not list.cards["1000"].get_child(-1).accessibility_name.contains("New"):
		failures.append("Invitation label retained a previous name")

func _exercise(list, last: String, title: String) -> void:
	await _settle()
	var bar: VScrollBar = ui._scroll.get_v_scroll_bar()
	var initial := bar.max_value
	var ids := {}
	for card in list.cards.values():
		ids[card.get_instance_id()] = true
	var reused := false
	for fraction in [0.2, 0.5, 0.95, 0.05, 1.0]:
		ui._scroll.scroll_vertical = ceili((bar.max_value - bar.page) * fraction)
		await _settle()
		var covered := false
		var mid: float = ui._scroll.global_position.y + bar.page / 2
		for card in list.cards.values():
			covered = covered or (card.global_position.y <= mid and card.get_global_rect().end.y + ui.Design.LOBBY_GAP >= mid)
			reused = reused or ids.has(card.get_instance_id())
		if not covered or list.cards.size() > 30 or absf(bar.max_value - initial) > 1:
			failures.append("%s: window coverage, count or scroll extent at %s (%s, %s)" % [title, fraction, initial, bar.max_value])
	if not reused or not list.cards.has(last):
		failures.append(title + ": expected reuse and reachable final row")
	print(title, " rows ", list._rows.size(), " live ", list.cards.size(), " nodes ", list.find_children("*","",true,false).size())
