extends Node

const Game = preload("res://table.tscn")
const Match = preload("res://scripts/online_match.gd")
const Lobby = preload("res://scripts/lobby_shell.gd")
var board
var ui
var failures: Array[String] = []
var output := OS.get_environment("PAQON_CAPTURE_DIR")

class ChatConnection extends "res://scripts/online_connection.gd":
	var sent := 0

	func send_chat(_match_id: String, _reaction: String) -> bool:
		sent += 1
		return true

class SettingsIdentity:
	extends RefCounted
	func appVersion() -> String:
		return "1.0"

func _ready() -> void:
	if not OS.is_debug_build():
		get_tree().quit(1)
		return
	var game := Game.instantiate()
	add_child(game)
	if DisplayServer.get_name() == "headless":
		game.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		game.size = Vector2(648, 864) if "--tablet" in OS.get_cmdline_user_args() else Vector2(432, 960)
		if "--seat-controls" in OS.get_cmdline_user_args():
			# Use the simulated layout's pixels for touch sizing, not the headless dummy display.
			get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			get_window().size = Vector2i(game.size)
		print("Simulated layout ", game.size)
	board = game.board
	ui = board.lobby
	ui.preferences_path = "user://terrace-%d.cfg" % OS.get_process_id()
	# Fixtures are local and must not send requests or launch a real room.
	for connection in ui.data_requested.get_connections():
		ui.data_requested.disconnect(connection.callable)
	ui.accept_data({"balance": 2500, "daily_claimed": false, "daily_chips": 100,
		"weekly": [{"name": "Aysel", "wins": 48}, {"name": "Murad", "wins": 41}],
		"overall": [], "shop": {"code": "PQ7K4M2R8X3A"}})
	ui.members.friends = [{"code": "AZ7K9B4X6L2P", "state": "received", "room": ""},
		{"code": "TK8F5S7N3M6Z", "nickname": "Elçin", "state": "friend", "room": "A7K9B4"}]
	if "--profiles" in OS.get_cmdline_user_args():
		await preload("res://tests/player_profiles.gd").new().run(self)
		if "--show-vip" in OS.get_cmdline_user_args():
			return
	elif "--notices" in OS.get_cmdline_user_args() and OS.get_environment("PAQON_BACKEND_WS").begins_with("ws://127.0.0.1:"):
		await _notice_preferences()
	elif "--live-seats" in OS.get_cmdline_user_args() and OS.get_environment("PAQON_BACKEND_WS").begins_with("ws://127.0.0.1:"):
		await _live_seats()
	elif "--seat-controls" in OS.get_cmdline_user_args():
		await _check_seat_controls()
	elif "--economy" in OS.get_cmdline_user_args():
		TranslationServer.set_locale("az")
		ui._room_type = "public_create"
		ui.select_tab(Lobby.Tab.CREATE, false)
		ui.accept_data({"balance": 25000, "entry_tiers": Lobby.Fees})
		await _capture("tiers")
		await _check_designs()
	elif "--online-motion" in OS.get_cmdline_user_args():
		await _check_online_motion()
		_check_hand_order()
		await _check_fast_play()
		await _check_cover_choice()
	else:
		await _check_back()
		await _check_lobby()
		await _check_designs()
		await _check_tables()
	# A resume can play a turn cue on either client just before shutdown.
	for player in find_children("*", "AudioStreamPlayer", true, false):
		if player.playing:
			await player.finished
	if FileAccess.file_exists(ui.preferences_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ui.preferences_path))
	for message in failures:
		push_error(message)
	print("Terrace layout ", get_viewport().get_visible_rect().size, " failures: ", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)

func _back() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)

func _check_back() -> void:
	if get_tree().quit_on_go_back:
		failures.append("Android Back still quits automatically")
	for tab in [Lobby.Tab.OPEN, Lobby.Tab.PRIVATE, Lobby.Tab.CREATE]:
		ui.select_tab(tab, false)
		_back()
		if ui.tab != Lobby.Tab.PROFILE or board.dialog.visible:
			failures.append("Back did not return home from tab %d" % tab)
	ui._show_page("ranking")
	ui._show_page("design")
	_back()
	if ui.page != "ranking":
		failures.append("Shop lost its previous page")
	_back()
	_back()
	if not board.dialog.visible or board.dialog.message_label.text != tr("APP_EXIT_BODY"):
		failures.append("Missing exit confirmation")
	_back()
	await get_tree().create_timer(0.3).timeout
	if board.dialog.visible or get_tree().quit_on_go_back:
		failures.append("Back did not safely cancel exit")
	ui.show_waiting("ONLINE_RECONNECTING")
	_back()
	if not board.dialog.visible or ui._waiting.is_empty():
		failures.append("Waiting room was left without confirmation")
	else:
		board.dialog.actions.get_child(1).pressed.emit()
		await get_tree().create_timer(0.3).timeout
		if not ui._waiting.is_empty():
			failures.append("Confirmed room exit did not return to lobby")
	await _check_match_back()

func _check_match_back() -> void:
	board._start_preview("attack")
	board._set_phase(Match.Phase.ATTACK)
	_back()
	var frozen: int = board.match_menu.now()
	var deadline: int = board.turn_deadline
	await get_tree().create_timer(0.1).timeout
	if not _exit_prompt() or not get_tree().paused or board.match_menu.now() != frozen:
		failures.append("Practice Back must open only the exit confirmation and freeze time")
	_back()
	await get_tree().create_timer(0.3).timeout
	if board.dialog.visible or get_tree().paused or ui.visible or board.turn_deadline != deadline or board.match_menu.now() <= frozen:
		failures.append("Back did not resume practice")
	board.buttons.EXIT.pressed.emit()
	if _exit_prompt():
		board.dialog.actions.get_child(1).pressed.emit()
		await get_tree().create_timer(0.3).timeout
	if board.dialog.visible or get_tree().paused or not ui.visible:
		failures.append("Leaving practice did not resume the lobby")
	await _check_online_back()

func _exit_prompt() -> bool:
	return board.dialog.visible and board.dialog.message_label.text == tr("SURRENDER_BODY") and board.dialog.actions.get_child_count() == 2

func _check_online_back() -> void:
	ui.hide()
	var sample := table_sample(4)
	sample.match_id = "exit-test"
	board.chat.trigger.pressed.emit()
	if not board.chat.visible:
		failures.append("Sticker button did not open the picker")
	_back()
	if board.chat.visible or board.dialog.visible:
		failures.append("Back must only close the sticker picker")
	var start: int = board.match_menu.now()
	var deadline: int = board.turn_deadline
	board.buttons.EXIT.pressed.emit()
	await get_tree().create_timer(0.1).timeout
	if not _exit_prompt() or get_tree().paused or board.match_menu.now() <= start or board.turn_deadline != deadline:
		failures.append("Online exit must open a confirmation without pausing or extending the turn")
	if _exit_prompt():
		board.dialog.actions.get_child(0).pressed.emit()
		await get_tree().create_timer(0.3).timeout
	if board.dialog.visible or board.state != sample or ui.visible:
		failures.append("Cancel left the online match")
	sample.chat_enabled = false
	board._sync_buttons()
	if board.chat.trigger.visible or board.chat.visible:
		failures.append("Stickers available in a room with chat disabled")
	board._reset()

func _check_lobby() -> void:
	ui.select_tab(Lobby.Tab.PROFILE, false)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test-language="):
			var code := arg.get_slice("=", 1)
			ui._build_settings()
			ui._body.find_child("Language_" + code, true, false).pressed.emit()
			if TranslationServer.get_locale() != code:
				failures.append("Language did not switch")
			TranslationServer.set_locale("en" if code == "az" else "az")
			Lobby.load_language(ui.preferences_path)
			if TranslationServer.get_locale() != code:
				failures.append("Language not restored")
			ui.settings_page.close()
	await _capture("01-home")
	await _check_portrait()
	if ui._nav.get_child_count() != 5 or not ui._body.has_node("CasualDeck"):
		failures.append("Home navigation incomplete")
	var buy: Button = ui._wallet.find_child("BuyChips", true, false)
	if not buy.text.is_empty() or not buy.icon or buy.tooltip_text != tr("SHOP_PACKS") or buy.accessibility_name != tr("SHOP_PACKS"):
		failures.append("Buy action did not follow the selected language")
	buy.pressed.emit()
	if ui.page != "design" or ui.pages.section != "chips":
		failures.append("Buy must open chip packs")
	ui.select_tab(Lobby.Tab.PROFILE, false)
	ui._header.get_node("Settings").pressed.emit()
	await _capture("settings")
	if not ui.settings_page.opened or ui._body.has_node("CasualDeck"):
		failures.append("Settings must replace home")
	for key in ["SET_PRIVACY","SET_TERMS","SET_DELETE","SET_CONTACT","SET_VIP"]:
		if not ui._body.find_child(key,true,false):
			failures.append("Missing setting " + key)
	var header: Control = ui._pinned_code.get_child(0)
	var title := header.find_child("PageTitle", true, false) as Label
	var touch_height := Lobby.LobbyTheme.touch_minimum(get_window()).y
	if not title or title.text != tr("SHELL_SETTINGS") or title.get_line_count() != 1 or header.size.y > maxf(72, touch_height):
		failures.append("Settings header wrapped")
	if header.get_node("SettingsBack").size.y < touch_height:
		failures.append("Settings back button below minimum touch height")
	var vibration: bool = ui.vibration
	await _check_swipe(ui._body.find_child("SHELL_VIBRATION", true, false).get_global_rect().get_center())
	if ui.vibration != vibration:
		failures.append("Swipe changed vibration")
	var sound: CheckButton = ui._body.find_child("SHELL_SOUND", true, false)
	var previous := sound.button_pressed
	sound.button_pressed = false
	ui.feedback.tap.stop()
	ui._tap_feedback()
	if ui.feedback.tap.playing:
		failures.append("Muted tap played")
	sound.button_pressed = true
	if not ui.feedback.tap.playing:
		failures.append("Sound toggle did not preview the tap")
	sound.button_pressed = previous
	var motion = ui._body.find_child("SET_MOTION",true,false)
	var old_motion: bool = ui.reduced_motion
	motion.button_pressed = not old_motion
	ui._load_preferences()
	if ui.reduced_motion == old_motion:
		failures.append("Motion preference was not saved")
	motion.button_pressed = old_motion
	ui._scroll.scroll_vertical = 2000
	await _capture("settings-bottom")
	ui._body.find_child("SET_DELETE",true,false).pressed.emit()
	await _capture("settings-delete")
	_back()
	await get_tree().create_timer(0.3).timeout
	if ui.settings_page.dialog.visible or not ui.settings_page.opened:
		failures.append("Back did not cancel deletion")
	if not GuestIdentity.android_available():
		await _check_google_settings()
	_back()
	await get_tree().process_frame
	await get_tree().process_frame
	if ui.settings_page.opened or not ui._body.has_node("CasualDeck"):
		failures.append("Back did not restore home")
	if ui._header.get_node("Settings").has_focus():
		failures.append("Pointer dismissal left a focus ring")
	ui._body.find_child("Practice", true, false).pressed.emit()
	if ui._room_type != "practice" or ui.tab != Lobby.Tab.CREATE:
		failures.append("Practice skipped settings")
	ui.select_tab(Lobby.Tab.OPEN, false)
	await _capture("02-open")
	ui._nav.get_child(0).pressed.emit()
	if not ui._body.has_node("CasualDeck"):
		failures.append("Home return failed")
	ui.select_tab(Lobby.Tab.OPEN, false)
	ui._reset_filters()
	ui._show_filters = true
	ui._render()
	await _capture("02-filters")
	ui._filters.entry = Lobby.Fees.back()
	ui._render()
	await _capture("02-max-fee")
	ui._reset_filters()
	ui.select_tab(Lobby.Tab.PRIVATE, false)
	await _capture("03-private")
	var field := ui._body.find_children("*", "LineEdit", true, false)[0] as LineEdit
	var overlap := roundi(ui._scroll.size.y * 0.48)
	var original: int = ui._scroll.scroll_vertical
	await ui._fit_keyboard(field, overlap)
	await get_tree().process_frame
	if field.get_global_rect().end.y + board.Design.LOBBY_CONTROL_HEIGHT > ui._scroll.get_global_rect().end.y - overlap:
		failures.append("Room code actions obscured by keyboard")
	ui._fit_keyboard(null, 0)
	await get_tree().process_frame
	if ui._scroll.scroll_vertical != original:
		failures.append("Keyboard did not restore scroll")
	if Lobby.BetStepper.recommended(25000) != 5000 or Lobby.BetStepper.recommended(499) != 0:
		failures.append("Table recommendation exceeded one fifth")
	ui._settings.merge({"entry": 100, "players": 4, "deck": 36}, true)
	ui._room_type = "public_create"
	ui.select_tab(Lobby.Tab.CREATE, false)
	await _capture("04-create")
	await _check_player_choices()
	ui._change_room_type("practice")
	await _capture("04-practice")
	ui.select_tab(Lobby.Tab.PROFILE, false)
	for key in ["economy", "ranking", "friends", "design", "rules"]:
		ui.page = key
		ui._render_nav()
		ui._render()
		await _capture(key)
	ui._room = {"nicknames": ["Paqon_1289XYAB", "Paqon_B8RF729L", "", ""], "occupied": [true, true, false, false], "seat": 0, "host": true,
		"options": ui._settings.duplicate()}
	ui.room_code = "A7K9B4"
	ui.select_tab(Lobby.Tab.PRIVATE, false)
	await _capture("10-room")
	_check_room_actions(ui._body)
	ui._body.get_child(-1).pressed.emit()
	await _capture("10-invites")
	if not ui._pinned_code.visible or ui._pinned_code.position.y < 0 or ui._pinned_code.get_global_rect().end.y > ui._scroll.global_position.y + 1:
		failures.append("Room code outside fixed area")
	if ui._scroll.scroll_vertical != 0 or ui._pinned_code.get_child(0).get_child(0).get_child_count() < 3:
		failures.append("Invite panel lost room details")
	ui._pinned_code.get_child(-1).pressed.emit()
	if ui._show_invites or ui._pinned_code.visible or ui._room.is_empty():
		failures.append("Invite return lost the room")
	ui._nav.get_child(0).pressed.emit()
	await _capture("01-return")
	ui._body.find_child("QuickPlay", true, false).pressed.emit()
	if ui.tab != Lobby.Tab.PRIVATE:
		failures.append("Active room not restored")
	ui._show_invites = false
	ui._room.clear()
	ui.room_code = ""

func _check_player_choices() -> void:
	var width: float = ui._scroll.size.x
	var minimum := Lobby.LobbyTheme.touch_minimum(get_window())
	for kind in ["public_create", "create"]:
		ui._change_room_type(kind)
		for count in [2, 4, 2, 6, 3, 5, 4]:
			ui._change("players", count)
			# A transient minimum can leave the entire lobby wider even after reflow.
			if ui._content.get_combined_minimum_size().x > width + 0.5:
				failures.append("%s: player row too wide during layout" % kind)
			for frame in 4:
				await get_tree().process_frame
			if ui._scroll.size.x > width + 0.5 or ui._body.get_global_rect().end.x > width - Lobby.Design.LOBBY_PADDING + 0.5:
				failures.append("%s: player selection lost right inset" % kind)
			var found := 0
			for pill in ui._body.find_children("*", "Button", true, false):
				if not pill is Lobby.IconChoicePill or not pill.caption.text.is_valid_int():
					continue
				found += 1
				if pill.size.x < minimum.x or pill.size.y < minimum.y or pill.accessibility_name.is_empty():
					failures.append("%s: inaccessible player choice" % kind)
				if pill.button_pressed != (pill.caption.text == str(count)):
					failures.append("%s: incorrect player selection" % kind)
			if found != 5:
				failures.append("%s: missing player choices" % kind)

func _check_swipe(point: Vector2) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var emulated := Input.is_emulating_touch_from_mouse()
	Input.set_emulate_touch_from_mouse(true)
	var touch := InputEventScreenTouch.new()
	touch.position = get_viewport().get_final_transform() * point
	touch.pressed = true
	Input.parse_input_event(touch)
	await get_tree().process_frame
	for step in 10:
		var drag := InputEventScreenDrag.new()
		drag.relative = Vector2(0, -10)
		touch.position += drag.relative
		drag.position = touch.position
		Input.parse_input_event(drag)
		await get_tree().process_frame
	touch.pressed = false
	Input.parse_input_event(touch)
	await get_tree().process_frame
	Input.set_emulate_touch_from_mouse(emulated)
	if ui._scroll.scroll_vertical <= 0:
		failures.append("Touch drag did not scroll " + ui.page)
	ui._scroll.scroll_vertical = 0

func _check_google_settings() -> void:
	var stub := SettingsIdentity.new()
	GuestIdentity._android = stub
	GuestIdentity.uid = "settings-fixture"
	GuestIdentity.provider = "google"
	ui._profile.account_deletion = true
	ui.members.plugin = stub
	ui._name.text = "Əli Şah"
	ui._render()
	await _capture("settings-google")
	if not ui._body.find_child("SET_RESTORE",true,false):
		failures.append("Google Play restore action missing")
	ui._body.find_child("SET_LOGOUT",true,false).pressed.emit()
	await _capture("settings-signout")
	ui.settings_page.dialog.actions.get_child(0).pressed.emit()
	if ui.settings_page.dialog.closing:
		await ui.settings_page.dialog.dismissed
	ui._body.find_child("SET_DELETE",true,false).pressed.emit()
	await _capture("settings-confirm")
	if not ui.settings_page.dialog.actions.is_visible_in_tree() or ui.settings_page.dialog.actions.get_child_count() != 3:
		failures.append("Account deletion confirmation incomplete")
	var minimum := Lobby.LobbyTheme.touch_minimum(get_window())
	for action: Button in ui.settings_page.dialog.actions.get_children():
		if action.size.x < minimum.x or action.size.y < minimum.y or action.accessibility_name.is_empty():
			failures.append("Account confirmation requires named, touch-sized actions")
	ui.settings_page.dialog.actions.get_child(0).pressed.emit()
	if ui.settings_page.dialog.closing:
		await ui.settings_page.dialog.dismissed
	if GuestIdentity.changing or GuestIdentity.uid != "settings-fixture":
		failures.append("Cancel changed the signed-in account")
	ui.members.plugin = null
	GuestIdentity._android = null
	GuestIdentity.uid = ""
	GuestIdentity.provider = ""
	ui._profile.erase("account_deletion")
	ui._update_header()

func _check_portrait() -> void:
	ui.portrait.path = ui.preferences_path + ".profile"
	ui.portrait.reset()
	ui._header.get_child(0).pressed.emit()
	if ui.page != "account":
		failures.append("Avatar did not open profile")
		return
	var field = ui._body.find_child("PlayerName",true,false)
	field.text = "Əli Şah"
	field.text_changed.emit(field.text)
	ui._body.find_child("Avatar2",true,false).pressed.emit()
	await _capture("profile")
	var overlap := roundi(ui._scroll.size.y * 0.45)
	await ui._fit_keyboard(ui._body.find_child("PlayerName",true,false), overlap)
	await get_tree().process_frame
	var save: Control = ui._body.find_child("SavePortrait",true,false)
	if save.get_global_rect().end.y > ui._scroll.get_global_rect().end.y - overlap:
		failures.append("Save hidden behind keyboard")
	ui._fit_keyboard(null, 0)
	await get_tree().process_frame
	var img := Image.create(128,128,false,Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	ui.portrait.google = ImageTexture.create_from_image(img)
	ui.profile_page._choose("", -2)
	ui._body.find_child("SavePortrait",true,false).pressed.emit()
	if ui.portrait.thumbnail().is_empty() or ui.portrait.current.has("photo"):
		failures.append("Provider photo must be transient")
	ui._name.pressed.emit()
	ui.portrait.selected.emit(Marshalls.raw_to_base64(img.save_jpg_to_buffer()))
	ui._body.find_child("SavePortrait",true,false).pressed.emit()
	ui.portrait.reset()
	if ui._name.text != "Əli Şah" or not ui.portrait.current.has("photo"):
		failures.append("Custom photo and name not restored")
	ui._name.pressed.emit()
	ui._body.find_child("Avatar3",true,false).pressed.emit()
	ui._body.find_child("SavePortrait",true,false).pressed.emit()
	ui.portrait.reset()
	if ui.portrait.current.has("photo") or ui.portrait.current.get("avatar") != 3:
		failures.append("Selecting avatar did not replace custom photo")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ui.portrait.path))
	ui.portrait.reset()

func _check_designs() -> void:
	var items := {}
	var costs := {"scene": [15000, 25000, 35000, 0], "back": [12000, 18000, 25000, 0], "frame": [5000, 10000, 15000, 25000]}
	var cities := ["goygol", "seki", "istanbul", "venesiya"]
	for slot in costs:
		for i in cities.size():
			items[slot + "_" + cities[i]] = {"slot": slot, "cost": costs[slot][i], "vip": false}
	items.frame_star = {"slot": "frame", "cost": 300, "vip": false}
	for slot in ["frame", "back"]:
		items[slot + "_royal"] = {"slot": slot, "cost": 0, "vip": true}
	var shop := {"items": items, "owned": ["scene_goygol", "back_seki", "frame_goygol"],
		"equipped": {"scene": "scene_goygol", "back": "back_seki", "frame": "frame_goygol"}}
	ui.select_tab(Lobby.Tab.PROFILE, false)
	ui.page = "design"
	ui.pages.section = "style"
	ui.accept_data({"balance": 35000, "shop": shop})
	await _capture("design-scenes")
	await _check_swipe(ui._scroll.get_global_rect().get_center())
	ui._body.find_child("Category_back", true, false).pressed.emit()
	await _capture("design-backs")
	ui._body.find_child("Category_frame", true, false).pressed.emit()
	await _capture("design-frames")
	for city in cities + ["star", "royal"]:
		if not ui._body.find_child("frame_" + city, true, false):
			failures.append("Missing frame " + city)
	if ui._body.find_child("table_royal", true, false) or Lobby.Style.choice("frame") != "frame_goygol":
		failures.append("Incorrect shop slots")
	ui._body.find_child("frame_seki", true, false).pressed.emit()
	if ui.pages.confirming != "frame_seki" or ui.members.api.active:
		failures.append("Frame purchase skipped confirmation")
	ui.pages.confirming = ""
	if Lobby.Style.choice("back") != "back_seki":
		failures.append("Equipped back missing")
	board._start_preview("attack")
	await _capture("design-game")
	if board.velvet_material.get_shader_parameter("artwork") != Lobby.Style.DESIGNS.scene_goygol:
		failures.append("Scene not applied")
	for city in cities:
		Lobby.Style.update({"shop":{"equipped":{"scene":"scene_" + city}}})
		board._sync_buttons()
		if board.velvet_material.get_shader_parameter("baku") or board.props.animate_steam:
			failures.append("Baku overlay on shop scene " + city)
		if board.velvet_material.get_shader_parameter("artwork") != Lobby.Style.DESIGNS["scene_" + city]:
			failures.append("Missing shop background " + city)
	board.preview = ""
	Lobby.Style.update({})
	board._sync_buttons()
	if board.velvet_material.get_shader_parameter("artwork") != preload("res://scenes/ui/components/TerraceArt.gd").TABLE:
		failures.append("Default scene not restored")
	if not board.velvet_material.get_shader_parameter("baku"):
		failures.append("Missing default Baku felt")

func _check_fast_play() -> void:
	var game := preload("res://scripts/podkidnoy.gd").new()
	board.state = game
	game.hand.assign(["6♥", "6♣", "6♦", "7♠"])
	game.opponent.assign(["7♥", "7♣", "7♦"])
	game.trump = "A♠"
	game.round_limit = 3
	board._set_phase(Match.Phase.ATTACK)
	for pairs in range(1, 7):
		var start := 6 if pairs > 3 else 0
		var left: Vector2 = board._table_position(start, pairs * 2)
		var right: Vector2 = board._table_position(pairs * 2 - 1, pairs * 2)
		if absf((left.x + right.x) / 2 - board.LAYOUT.play.x) > 1:
			failures.append("Row centering %d" % pairs)
	board.held = "6♣"
	board.dragging = true
	board.drag_mix = 1.0
	board._update_hand_spacing(Time.get_ticks_msec())
	if board.hand_span != 3.0 or board.hand_offsets["6♦"] != 1.5:
		failures.append("Dragged card left a gap")
	board.held = ""
	board.dragging = false
	board._update_hand_spacing(Time.get_ticks_msec())
	for card in ["6♥", "6♣", "6♦"]:
		board.selected = card
		board._play_selected()
	if game.center != ["6♥", "", "6♣", "", "6♦"] or game.can_play("7♠"):
		failures.append("Fast throw or round limit")
	game.stock.assign(["J♠", "K♥", "Q♣", "10♥", "9♣", "A♠"])
	var deadline := Time.get_ticks_msec() + 3000
	while not game.center.is_empty() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	if game.discard != ["6♥", "7♥", "6♣", "7♣", "6♦", "7♦"] or board._can_pass():
		failures.append("Last of three covers did not close the round automatically")
	if not ui.reduced_motion and not board.online_flights.get("6♥", {}).has("sweep"):
		failures.append("Missing discard sweep")
	if not ui.reduced_motion and (not board.online_flights.has("J♠") or not board.online_flights.has("@1:0")):
		failures.append("Missing refill animation")
		board._reset(false)
		return
	elif not ui.reduced_motion and board.online_flights["9♣"].end - board.online_flights["J♠"].start > 700:
		failures.append("Refill used opening timing")
	if not ui.reduced_motion:
		for key in ["J♠", "@1:0"]:
			var flight: Dictionary = board.online_flights[key]
			if flight.end - flight.start != 350:
				failures.append("Unexpected stock draw duration: " + key)
	if game.hand != ["9♣", "Q♣", "10♥", "K♥", "7♠", "J♠"]:
		failures.append("Refill should group suits with trumps last")
	if not ui.reduced_motion and board.online_flights["J♠"].start >= board.online_flights["9♣"].start:
		failures.append("Refill no longer respects draw order")
	if not ui.reduced_motion and board.online_flights["J♠"].start < board.online_flights["6♥"].end:
		failures.append("Refill started before discard arrived")
	await _capture("11-refill")
	board._reset(false)

func _check_cover_choice() -> void:
	var game := preload("res://scripts/podkidnoy.gd").new()
	board.state = game
	game.hand.assign(["7♣", "8♠", "K♥"])
	game.opponent.assign(["J♣", "K♦", "10♥"])
	game.center.assign(["6♥", "", "6♣"])
	game.attacker = game.BOT
	game.round_limit = 3
	game.trump = "A♠"
	board._set_phase(Match.Phase.DEFEND)
	_check_clock(14, "player defense")
	if not board._is_flick(Vector2(10, -90), 110) or board._is_flick(Vector2(100, -80), 90) or board._is_flick(Vector2(5, -76), 300):
		failures.append("Flick speed or direction")
	if game.play_target("7♣", "6♥") or not game.can_play("7♣"):
		failures.append("Wrong suit or second target unavailable")
	await board._test_drag(board._hand_pose(0, "7♣").origin, board._table_position(2))
	if game.center != ["6♥", "", "6♣", "7♣"] or game.uncovered() != 0 or game.play_target("8♠", "6♣"):
		failures.append("Second cover, occupied target or outstanding attack")
	_check_clock(14, "remaining open attack")
	await _capture("15-cover")
	board._reset(false)

func _check_transfer_drop(slot: int) -> void:
	var game := preload("res://scripts/podkidnoy.gd").new()
	board.state = game
	game.hand.assign(["9♠", "9♦", "9♣"])
	game.opponent.assign(["J♣", "K♦", "10♥"])
	game.center.assign(["9♥"])
	game.attacker = game.BOT
	game.round_limit = 3
	game.transfer_mode = true
	game.trump = "A♦"
	board._set_phase(Match.Phase.DEFEND)
	await board._test_drag(board._hand_pose(1,"9♦").origin, board._table_position(slot))
	var expected := ["9♥", "9♦"] if slot == 0 else ["9♥", "", "9♦"]
	if game.center != expected or game.hand != ["9♠", "9♣"]:
		failures.append("Cover or transfer used the wrong card at slot %d" % slot)
	_check_clock(18 if slot == 0 else 14, "cover or transfer")
	board._reset(false)

func _check_online_motion() -> void:
	_check_practice_clocks()
	_check_live_turns()
	var reduced: bool = ui.reduced_motion
	ui.reduced_motion = false
	board._reset(false)
	var game := Match.new()
	board.state = game
	var view := {"match_id": "motion", "revision": 4, "hand": ["A♣", "Q♠", "Q♥"],
		"center": ["6♣", "7♣", "6♦", "8♦", "7♥"], "covers": {"Q♥": ["7♥"]},
		"legal": ["Q♥"], "phase": "defend", "can_pass": false, "can_take": true,
		"trump": "9♦", "stock_count": 17, "discard_count": 6, "opponent_count": 6,
		"remaining_ms": 16000, "deadline_ms": 20000, "active_seat": 0,
		"seats": [{"seat":0,"role":"defender","card_count":3},{"seat":1,"role":"attacker","card_count":6}]}
	game.apply_snapshot(view)
	board.online.pending = true
	board.turn_deadline = game.received_ms + view.remaining_ms
	board.online_turn_length = view.remaining_ms
	board._sync_buttons()
	await board._test_drag(board._hand_pose(2, "Q♥").origin, board._table_position(4))
	var expected: Array = view.center + ["Q♥"]
	var flight: Dictionary = board.online_flights.get("Q♥", {})
	if not flight.has("release") or board._display_center() != expected or game.center != view.center or game.hand != view.hand:
		failures.append("Release must launch the cover immediately without committing it")
	await _capture("17-release")
	await _wait_motion_until(flight.get("start", board.match_menu.now()) + 500)
	if board.online_flights.has("Q♥") or board._display_center() != expected or not game.queued("Q♥"):
		failures.append("Cover did not settle before the delayed reply")
	await _capture("17-pending")
	view.merge({"hand":["A♣","Q♠"], "center":expected, "revision":5, "phase":"rival", "legal":[], "covers":{}, "active_seat":1}, true)
	view.seats[0].card_count = 2
	board.online.pending = false
	board._apply_online_snapshot(view)
	if board.online_flights.has("Q♥") or not game.moves.is_empty() or board._display_center() != expected:
		failures.append("Delayed confirmation replayed the cover")
	await _capture("17-confirmed")
	await _check_queued_motion()
	await _check_transfer_motion()
	board._reset(false)
	ui.reduced_motion = reduced

func _wait_motion_until(deadline: int) -> void:
	# Card flights use the monotonic clock, independent of scene timer deltas.
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await get_tree().process_frame

func _wait_current_flights() -> void:
	var deadline := Time.get_ticks_msec()
	for motion in board.online_flights.values():
		deadline = maxi(deadline, motion.end)
	await _wait_motion_until(deadline)

func _check_queued_motion() -> void:
	board._reset(false)
	var game := Match.new()
	board.state = game
	var view := {"match_id":"throws", "revision":2, "hand":["6♣","6♥","K♦"], "center":[],
		"legal":["6♣","6♥"], "phase":"attack", "can_pass":false, "can_take":false,
		"trump":"9♦", "stock_count":10, "discard_count":6, "opponent_count":6,
		"remaining_ms":0, "deadline_ms":0}
	game.apply_snapshot(view)
	board.online.pending = true
	for card in view.legal:
		board.selected = card
		board._play_selected()
	var first: Dictionary = board.online_flights.get("6♣", {})
	if first.is_empty() or board._display_center() != ["6♣", "", "6♥"] or game.moves.size() != 2:
		failures.append("Queued throws lost a slot")
	view.merge({"hand":["6♥","K♦"], "center":["6♣"], "legal":["6♥"], "phase":"rival", "revision":3}, true)
	board._apply_online_snapshot(view)
	if not is_same(first, board.online_flights.get("6♣")) or not game.queued("6♥"):
		failures.append("Early confirmation interrupted a flight or discarded the next throw")
	await _wait_current_flights()
	board.online._handle_message({"type":"error","code":"invalid_move"})
	var back: Dictionary = board.online_flights.get("6♥", {})
	if not back.get("inserting", false) or back.get("from") != board._table_position(2, 3) or board._display_center() != game.center:
		failures.append("Rejected card expected at %s, return=%s, display=%s" % [board._table_position(2, 3), back, board._display_center()])
	await _wait_current_flights()
	if not board.online_flights.is_empty() or not board.hand_offsets.is_empty() or not game.can_play("6♥"):
		failures.append("Rejected card did not become playable")
	ui.reduced_motion = true
	board.selected = "6♥"
	board._play_selected()
	if board._display_center() != ["6♣", "", "6♥"] or not board.online_flights.is_empty():
		failures.append("Reduced motion did not place the card instantly")
	board._set_online_status("ONLINE_CONNECTING")
	if board._display_center() != game.center or game.queued("6♥"):
		failures.append("Disconnect left a queued card visible")

func _check_transfer_motion() -> void:
	board._reset(false)
	ui.reduced_motion = false
	var game := Match.new()
	board.state = game
	var view := {"match_id":"transfer", "revision":2, "hand":["9♣","K♦"], "center":["9♥"],
		"legal":[], "transfer_legal":["9♣"], "phase":"defend", "can_pass":false, "can_take":true,
		"trump":"A♦", "stock_count":10, "discard_count":6, "opponent_count":6,
		"remaining_ms":0, "deadline_ms":0}
	game.apply_snapshot(view)
	board.online.pending = true
	board.selected = "9♣"
	board._play_selected(true)
	if board._display_center() != ["9♥", "", "9♣"] or not board.online_flights.has("9♣"):
		failures.append("A transfer must preview as a new attack")
	await get_tree().process_frame
	await get_tree().process_frame
	var flight: Dictionary = board.online_flights.get("9♣", {})
	view.merge({"transfer_legal":[], "revision":3, "phase":"rival"}, true)
	board._apply_online_snapshot(view)
	var back: Dictionary = board.online_flights.get("9♣", {})
	if not back.get("inserting", false) or back.get("from") != flight.get("last_at", flight.get("from")):
		failures.append("Invalidated transfer jumped before returning to the hand")
	await _wait_current_flights()

func _check_hand_order() -> void:
	var reduced: bool = ui.reduced_motion
	ui.reduced_motion = false
	var game := Match.new()
	board.state = game
	var view := {"hand": ["A♣", "10♥", "K♠", "2♣", "9♥", "4♦"], "center": [],
		"trump": "♣", "match_id": "hand-test", "revision": 1, "phase": "attack",
		"legal": [], "can_pass": false, "can_take": false, "stock_count": 0,
		"discard_count": 0, "opponent_count": 6, "remaining_ms": 0, "deadline_ms": 0}
	board._apply_online_snapshot(view)
	if game.hand != ["K♠", "9♥", "10♥", "4♦", "2♣", "A♣"] or view.hand[0] != "A♣":
		failures.append("Online order or original deal changed")
	var first: Dictionary = board.online_flights["A♣"]
	board._update_hand_spacing(first.start + 110)
	if board.hand_span <= 0 or board.hand_span >= 2:
		failures.append("Hand did not open progressively")
	board._update_hand_spacing(first.end + 1000)
	if not board.hand_offsets.is_empty():
		failures.append("Arrival spacing did not settle")
	board.online_flights.clear()
	board.held = "10♥"
	board.selected = board.held
	view.hand.append("3♠")
	view.revision += 1
	board._apply_online_snapshot(view)
	if board.held != "10♥" or game.hand[0] != "3♠" or board.online_flights.keys() != ["3♠"]:
		failures.append("Refill interrupted selection or replayed existing cards")
	board._reset(false)
	ui.reduced_motion = true
	board.state = Match.new()
	board._apply_online_snapshot(view)
	if board.state.hand != game.hand or not board.online_flights.is_empty():
		failures.append("Reduced motion changed card order")
	board._reset(false)
	ui.reduced_motion = reduced

func _check_quick_chat() -> void:
	var connection = board.online
	board.chat.library.path = "user://test-reactions-%d.cfg" % OS.get_process_id()
	var stub := ChatConnection.new()
	add_child(stub)
	board.online = stub
	board.chat.open()
	if board.chat.modulate.a != 1.0 or board.chat.scale != Vector2.ONE:
		failures.append("Chat must open fully visible")
	var start := Time.get_ticks_msec()
	board.chat._select("laugh")
	var message = board.chat.bubbles.get(0)
	if not message or board.chat.visible or stub.sent != 1:
		failures.append("Missing immediate local chat")
	if board.chat.next_send < start + 1000 or board.chat.next_send > Time.get_ticks_msec() + 1000:
		failures.append("Expected one second between reactions")
	board.chat.open()
	board.chat._select("like")
	if stub.sent != 1 or not board.chat.choices[0].disabled:
		failures.append("Chat cooldown bypassed")
	board.chat.next_send = Time.get_ticks_msec()
	board.chat._process(0.0)
	board.chat._select("wow")
	var latest = board.chat.bubbles.get(0)
	board._receive_chat({"match_id":"effects","seat":0,"reaction":"laugh"})
	board._receive_chat({"match_id":"effects","seat":0,"reaction":"wow"})
	if stub.sent != 2 or latest == message or latest != board.chat.bubbles.get(0):
		failures.append("Server echo replaced local reaction")
	board.online = connection
	DirAccess.remove_absolute(board.chat.library.path)
	stub.free()

func _check_effects() -> void:
	board._reset(false)
	var previous: bool = ui.reduced_motion
	ui.reduced_motion = false
	var game := Match.new()
	board.state = game
	var view := {"hand": ["7♠"], "center": [], "trump": "A♦", "seat": 0, "active_seat": 0,
		"match_id": "effects", "revision": 1, "phase": "attack", "legal": ["7♠"], "entry": 100,
		"can_pass": false, "can_take": false, "stock_count": 0, "discard_count": 6,
		"opponent_count": 1, "remaining_ms": 4700, "deadline_ms": 9000, "chat": true,
		"seats": [{"seat":0,"role":"attacker","card_count":1},{"seat":1,"role":"defender","card_count":1,"bot":true}]}
	board._apply_online_snapshot(view)
	board._turn_effects()
	if not board.warned_turn:
		failures.append("No final seconds cue")
	board._receive_chat({"match_id":"effects","seat":1,"reaction":"like"})
	if not board.chat.bubbles.has(1):
		failures.append("No emoji")
	await _capture("13-reaction")
	_check_quick_chat()
	var message = board.chat.bubbles.get(0)
	if not message or message.visible or not message.texture:
		failures.append("Local chat obscures the turn controls")
	view.merge({"phase":"complete","result":"win","net_win":35,"revision":2,"remaining_ms":0,"deadline_ms":0},true)
	board._apply_online_snapshot(view)
	board.result_modal.set_balance(1035)
	var modal = board.result_modal
	if modal.summary.text != "+35 " + tr("LOBBY_CHIPS") or ui._chip_balance == 1035:
		failures.append("Private receipt must not credit the local wallet")
	await _capture("13-payout")
	if not modal.leave.visible or modal.replay.get_rect().intersects(modal.leave.get_rect()) \
			or not Rect2(Vector2.ZERO, modal.size).encloses(modal.panel.get_rect()):
		failures.append("Result actions overlap or panel extends outside the table")
	var before: float = modal.elapsed
	board._sync_buttons()
	if modal.elapsed < before or modal.balance != 1035:
		failures.append("Layout update restarted celebration")
	await get_tree().create_timer(1.55).timeout
	await _capture("13-winner")
	if modal.chip_index != 3:
		failures.append("Coin landing cues")
	_check_result_replay()
	board._reset(false)
	ui.reduced_motion = true
	board.state = Match.new()
	view.erase("net_win")
	board._apply_online_snapshot(view)
	if not modal.summary.text.is_empty() or modal.is_processing() or board.props.animate_steam:
		failures.append("Old server or reduced motion fallback")
	board._reset(false)
	ui.reduced_motion = previous

func _check_result_replay() -> void:
	var modal = board.result_modal
	var view := {"match_id":"result-replay", "seat":0, "room_code":"K72BA9",
		"options":{"entry":100, "mode":"podkidnoy"}, "confirm_ms":8000,
		"seats":[{"seat":0,"role":"waiting","card_count":0},{"seat":1,"role":"ready","card_count":0}]}
	board._show_rematch(view)
	board.seat_controls._tick()
	if not modal.visible or not modal.replay.visible or modal.replay.disabled \
			or modal.ready_count.text != tr("REPLAY_COUNT") % [1, 2] or modal.gain != 35:
		failures.append("Rematch lost its receipt, ready count or confirmation")
	view.entry_failed = true
	board._show_rematch(view)
	var exit_button = board.seat_controls.fee_exit
	if not exit_button.visible or not board.replay_button.visible or modal.visible \
			or board.replay_button.get_rect().intersects(exit_button.get_rect()):
		failures.append("Balance retry and exit must be separate actions")

func _check_scan() -> void:
	var game := preload("res://scripts/podkidnoy.gd").new()
	board.state = game
	game.hand.assign(["6♣","7♣","8♣","9♣","10♣","J♣","Q♣","K♣","A♣","6♥","7♥","8♥","9♥","10♥","J♥"])
	game.opponent.assign(["7♦","8♦","K♦"])
	game.trump = "A♠"
	game.round_limit = 3
	board._set_phase(Match.Phase.ATTACK)
	var start: Vector2 = board._hand_pose(1, game.hand[1]).origin - Vector2(24, 0)
	board._send_pointer(start, true)
	var move := InputEventMouseMotion.new()
	var stop: Vector2 = board._hand_pose(9, game.hand[9]).origin - Vector2(24, 0)
	move.position = board.to_global(stop)
	board._input(move)
	if board.selected != "6♥" or board.dragging:
		failures.append("Dense hand selection")
	await _capture("12-scan")
	board._send_pointer(stop, false)
	if not game.center.is_empty():
		failures.append("Scanning played a card")
	board.selected = ""
	game.center.assign(["6♠", ""])
	game.collecting = true
	game.collecting_defender = game.BOT
	board._finish_practice_round(game.PLAYER)
	if not ui.reduced_motion and not board.online_flights.get("6♠", {}).get("pickup", false):
		failures.append("Missing opponent pickup")
	board.online_flights.clear()

func _check_opening() -> void:
	board._reset(false)
	var previous: bool = ui.reduced_motion
	ui.reduced_motion = false
	board.match_random.seed = 3
	board._start_practice(36, "normal", "podkidnoy")
	var flights: Dictionary = board.online_flights
	if flights.size() != 12 or board._visible_count(1, 6) != 0:
		failures.append("Opening hands should start empty")
	else:
		var first: Dictionary = flights["9♥"]
		if flights["@1:5"].end - first.start != 2500 or flights["@1:0"].start - first.start < 180:
			failures.append("Opening deal cadence")
		if board.turn_deadline != 0 or board.state.phase != Match.Phase.DEALING:
			failures.append("Practice clock started during deal")
		await _capture("14-opening")
		await board.timeline.animation_finished
		await get_tree().process_frame
		if board.state.phase != Match.Phase.ATTACK or board.turn_deadline <= 0 or board._visible_count(1, 6) != 6:
			failures.append("Practice turn did not follow last card")
	board._reset(false)
	ui.reduced_motion = previous

func _check_rematch() -> void:
	board._reset(false)
	board.state = Match.new()
	var seats := []
	for i in 4:
		seats.append({"seat": i, "role": "ready", "card_count": 0, "nickname": ["Siz", "Aysel", "", "Elçin"][i]})
	seats[2].role = "empty"
	var view := {"match_id": "rematch", "seat": 0, "room_code": "K72BA9", "seats": seats,
		"options": {"entry": 100, "mode": "podkidnoy"}}
	board._show_rematch(view)
	var at: Vector2 = board._online_seat_origin(3)
	await _capture("16-vacant")
	if board.replay_button.visible or board.result_modal.visible or board.turn_deadline != 0 or board.state.seats[2].role != "empty":
		failures.append("rematch vacancy")
	view.seats = seats.duplicate(true)
	view.seats[2].role = "waiting"
	view.seats[2].nickname = "Fərid"
	view.seats[0].role = "waiting"
	board._show_rematch(view)
	await _capture("16-joined")
	if not board.replay_button.visible or board._online_seat_origin(3) != at or board.state.rematch_ready:
		failures.append("replacement moved players or confirmed for them")
	if get_tree().quit_on_go_back or not board.back_at_result:
		failures.append("Missing back gesture at rematch")
	board.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await get_tree().process_frame
	if not ui.visible or board.back_at_result or board.online.active:
		failures.append("Back did not release the seat and return to lobby")
	board._reset(false)

func _check_last_cover() -> void:
	var previous = board.state
	for outcome in ["bot", "player", "draw", "refill", "pass"]:
		board._reset(false)
		var game := preload("res://scripts/podkidnoy.gd").new()
		board.state = game
		game.trump = "6♥"
		game.center.assign(["Q♦"])
		game.hand.assign(["8♥"])
		game.opponent.assign(["K♦"])
		game.round_limit = 1
		game.phase = Match.Phase.RIVAL
		if outcome == "player":
			game.attacker = game.BOT
			game.hand.assign(["K♦"])
			game.opponent.assign(["8♥"])
			game.phase = Match.Phase.DEFEND
			board.selected = "K♦"
			board._play_selected()
		else:
			if outcome == "draw":
				game.hand.clear()
			elif outcome == "refill":
				game.stock.assign(["6♣","7♣","8♣","9♣","10♣","J♣"])
			elif outcome == "pass":
				game.opponent.append("9♣")
				game.round_limit = 2
			board._run_bot_turn()
		if outcome == "pass":
			if not board._can_pass() or game.center.size() != 2:
				failures.append("Ordinary cover skipped pass")
		elif outcome == "refill":
			if game.winner != -1 or not game.center.is_empty() or game.opponent != ["J♣"] or game.hand.size() != 6:
				failures.append("Last cover did not refill both hands")
		elif game.winner != {"bot": game.BOT, "player": game.PLAYER, "draw": game.DRAW}[outcome] or board.buttons.PASS.visible or board.turn_deadline != 0:
			failures.append("Last cover still waited for pass: " + outcome)
	board._reset(false)
	board.state = previous

func _check_turn_actions() -> void:
	for mode in ["attack", "defend", "full"]:
		board._reset(false)
		board._start_preview(mode)
		var action: Button = board.buttons.TAKE if mode == "defend" else board.buttons.PASS
		if board.chat.trigger.visible or board.buttons.has("RULES") or board.buttons.has("MENU_SHORT"):
			failures.append("Unexpected extra practice controls")
		if mode == "full":
			if not board.state.center.is_empty() or board.state.discard.size() != 14 or board._can_pass() or action.visible:
				failures.append("Six covered pairs still wait for a decision")
		var rect := action.get_rect()
		var local: Rect2 = board.MatchSeats.bounds(board, 0)
		if mode != "full" and (not action.visible or absf(rect.position.x + board.side_space - board.Design.LOBBY_GAP) > 0.5):
			failures.append("Practice action outside toolbar slot: " + mode)
		if action.visible and (rect.intersects(local) or not is_equal_approx(rect.get_center().y, local.get_center().y)):
			failures.append("Practice action or profile out of place: " + mode)
		var face := Rect2(-board.Deck.SIZE / 2, board.Deck.SIZE)
		for i in board.state.hand.size():
			var pose: Transform2D = board._hand_pose(i, board.state.hand[i])
			if (action.visible and rect.intersects(pose * face)) or local.intersects(pose * face):
				failures.append("Turn action touches hand: " + mode)
				break
		if board.header_icons.get_rect().intersects(board.table_badge):
			failures.append("Toolbar covers stake")
		for button in [action,board.buttons.EXIT,board.buttons.SOUND]:
			if not button.visible:
				continue
			var minimum := Lobby.LobbyTheme.touch_minimum(get_window())
			if button.size.x < minimum.x or button.size.y < minimum.y or button.accessibility_name.is_empty():
				failures.append("Inaccessible game control: " + button.accessibility_name)
		var count: int = 12 if mode == "full" else board.state.center.size()
		var top := rect.position.y if action.visible else local.position.y
		if top < board._table_position(count - 1, count).y + board.Deck.SIZE.y * board._played_card_scale(count) / 2:
			failures.append("Turn action overlaps played cards: " + mode)
	board._reset(false)

func _check_practice_clocks() -> void:
	for speed in [18, 12]:
		board._reset(false)
		var game := preload("res://scripts/podkidnoy.gd").new()
		board.state = game
		game.turn_seconds = speed
		game.hand.assign(["6♥", "6♣", "J♠"])
		game.opponent.assign(["7♥", "7♣", "8♠"])
		game.trump = "9♦"
		game.round_limit = 3
		board._set_phase(Match.Phase.ATTACK)
		_check_clock(speed, "opening attack")
		board.selected = "6♥"
		board._play_selected()
		_check_clock(mini(speed, 14), "bot defense")
		var reply: Tween = board.current_animation
		board.turn_deadline = board.match_menu.now() + 500
		var old_deadline: int = board.turn_deadline
		board.selected = "J♠"
		board._play_selected()
		if board.turn_deadline != old_deadline or game.center != ["6♥"]:
			failures.append("Rejected practice throw changed the turn")
		board.selected = "6♣"
		board.turn_deadline = board.match_menu.now()
		board._play_selected()
		if not board._turn_expired() or game.center != ["6♥"]:
			failures.append("Late throw reopened the defense window")
		board.turn_deadline = board.match_menu.now() + 500
		board._play_selected()
		_check_clock(mini(speed, 14), "additional attack")
		if board.current_animation != reply or game.active_seat() != game.BOT:
			failures.append("Extra card replaced the pending bot response")
		if not board.live_seats.flashes.has(game.PLAYER):
			failures.append("Missing extra attack highlight")
		if not game.take_round(game.BOT):
			failures.append("Bot could not pick up an open attack")
		board._sync_match_turn()
		_check_clock(speed, "after pickup")
		if not board.live_seats.notices.has(game.BOT):
			failures.append("Missing bot pickup feedback")
	board._reset(false)

func _check_clock(seconds: int, reason: String) -> void:
	var remaining: int = board.turn_deadline - board.match_menu.now()
	if board.state.turn_limit_ms() != seconds * 1000 or abs(remaining - seconds * 1000) > 250:
		failures.append("Unexpected practice clock for %s: %d" % [reason, remaining])

func _check_live_turns() -> void:
	board._reset(false)
	var game := table_sample(6)
	game.seat = 3
	game.phase = Match.Phase.RIVAL
	game.legal.assign(["6♣"])
	game.sources.assign([5, -1, 2])
	game.center.assign(["6♥", "", "6♦"])
	board.live_seats.receive(game, game.seats, ["6♥"], 100, false)
	if game.attacking_seat() != 2 or game.picking_up() or not board.live_seats.flashes.has(2):
		failures.append("Extra throw must highlight its actual source and keep the defender")
	if board._legal_lift("6♣") != board.Design.MATCH_THROW_LIFT or board._legal_lift("7♥") != 0:
		failures.append("Optional throw must be distinct from a required turn")
	game.center.append("8♦")
	game.sources.append(0)
	if game.attacking_seat() != 5 or game.picking_up():
		failures.append("Out-of-order cover must point back to the open attack")
	game.active_seat = 2
	board.live_seats.receive(game, game.seats, game.center, 200, false)
	if not game.picking_up() or not board.live_seats.notices.has(0) or game.attacking_seat() != 2:
		failures.append("Pickup with an inner gap lost priority or defender")
	game.center.clear()
	board.live_seats.receive(game, game.seats, ["6♥"], 300, false)
	if not board.live_seats.notices.is_empty() or not board.live_seats.flashes.is_empty():
		failures.append("Seat feedback spilled into the next round")

func table_sample(total: int) -> Match:
	var sample := Match.new()
	sample.hand.assign(["6♣","9♠","7♥","Q♦","K♣","A♠"])
	sample.center.assign(["6♥"])
	sample.legal.assign(["7♥"])
	sample.remote_stock = maxi(0, 36 - 6 * total - 4)
	sample.remote_discard = 4
	sample.trump = "♦" if total == 6 else "9♦"
	sample.active_seat = 0
	sample.phase = Match.Phase.DEFEND
	sample.can_take = true
	sample.entry = 100
	sample.chat_enabled = true
	for i in total:
		var attacker: bool = i == total - 1
		sample.seats.append({"seat": i, "nickname": ["Siz","Aysel","Paqon_VQ15Z1A2","Murad","Əli","Nərgiz"][i], "role": "attacker" if attacker else ("defender" if i == 0 else "waiting"),
			"passed": i == 1 and total > 2, "card_count": 5 if attacker else 6})
	board.selected = ""
	board.state = sample
	board.deal_progress = 1.0
	board.online_turn_length = 14000
	board.turn_deadline = Time.get_ticks_msec() + board.online_turn_length
	board._sync_buttons()
	return sample

func _check_tables() -> void:
	await preload("res://tests/decisions.gd").new().run(self)
	ui.hide()
	_check_last_cover()
	_check_turn_actions()
	await _check_rematch()
	await _check_opening()
	await _check_online_motion()
	_check_hand_order()
	await _check_effects()
	await _check_scan()
	await _check_fast_play()
	await _check_cover_choice()
	for slot in [0, 2, 4]:
		await _check_transfer_drop(slot)
	for total in range(2, 7):
		var sample := table_sample(total)
		await _capture("11-table-%d" % total)
		var edge: float = -board.side_space
		for i in range(1, total):
			var area: Rect2 = board.MatchSeats.bounds(board, i)
			var hit: Button = board.profiles.hits[i]
			if area.get_center().y != board.Design.MATCH_SEAT_Y or not hit.visible or not hit.get_rect().encloses(area):
				failures.append("Incorrect opponent row or hit area for %d/%d" % [i, total])
			if hit.position.x < edge - 0.5 or hit.get_rect().end.x > board.hand_width - board.side_space + 0.5:
				failures.append("Opponent controls overlap or leave the screen at %d/%d" % [i, total])
			edge = hit.get_rect().end.x
		var point: Vector2 = board._hand_pose(2, "7♥").origin
		if board._card_at(point) != "7♥":
			failures.append("Card touch mismatch")
		sample.mode = "perevodnoy"
		sample.transfers.assign(["6♣"])
		board._sync_buttons()
		await _capture("11-disabled-%d" % total)
		if board.buttons.has("ONLINE_TRANSFER") or board._can_transfer(""):
			failures.append("Transfer enabled without a selected card")
		board.selected = "6♣"
		board.turn_deadline = Time.get_ticks_msec() + 5000
		board.clock_layer.queue_redraw()
		board._sync_buttons()
		await _capture("11-transfer-%d" % total)
		if not board._can_transfer(board.selected) or board._can_transfer("7♥"):
			failures.append("Transfer unavailable for selected card")
		var take: Rect2 = board.buttons.TAKE.get_rect()
		if not board.buttons.TAKE.visible or absf(take.position.x + board.side_space - board.Design.LOBBY_GAP) > 0.5:
			failures.append("Online take outside left toolbar slot: %d seats" % total)
		if not board._is_transfer_drop("6♣", board._table_position(2)) or board._is_transfer_drop("6♣", board._table_position(0)):
			failures.append("Online side drop overlaps cover")
		if board._is_transfer_drop("7♥", board._table_position(2)) or board._is_transfer_drop("6♣", Vector2(216, 294)):
			failures.append("Invalid transfer target")
		sample.center.assign(["6♥", "", "6♦"])
		if board._is_transfer_drop("6♣", board._table_position(2)) or not board._is_transfer_drop("6♣", board._table_position(4)):
			failures.append("Transfer must use an empty table position")
		var seat: Rect2 = board.MatchSeats.bounds(board, 0)
		if not seat.get_center().is_equal_approx(Vector2(board.Design.WIDTH / 2, take.get_center().y)):
			failures.append("Local seat must stay centered on the toolbar")
		var stickers: Rect2 = board.chat.trigger.get_rect()
		if not board.chat.trigger.visible or seat.intersects(take) or stickers.position.x <= seat.end.x or stickers.intersects(take):
			failures.append("Stickers must sit to the right of the local seat: %d seats" % total)
		if not stickers.size.is_equal_approx(take.size) or not is_equal_approx(stickers.position.y, take.position.y) \
				or board.chat.trigger.accessibility_name != tr("MATCH_STICKERS"):
			failures.append("Sticker button alignment or label missing")
		var face := Rect2(-board.Deck.SIZE / 2, board.Deck.SIZE)
		for i in sample.hand.size():
			var bounds: Rect2 = board._hand_pose(i, sample.hand[i]) * face
			if stickers.intersects(bounds) or take.intersects(bounds):
				failures.append("Online hand overlaps a toolbar button: %d seats" % total)
				break
	board.selected = ""
	board.turn_deadline = 0
	board._preview_result("win")
	await _capture("12-win")
	for kind in ["loss", "draw"]:
		board.result_modal.dismiss()
		board._preview_result(kind)
		await _capture("12-" + kind)
		if board.result_modal.summary.text.contains(tr("GAME_TRAINING")):
			failures.append("Redundant practice caption")
		if board.result_modal.panel.size.y > 88 or board.result_modal.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			failures.append("Result obscures the game")
		if board.result_modal.leave.visible or board.result_modal.replay.get_parent() != board.result_modal:
			failures.append("Practice must keep the separate bottom replay button")
		if not board.result_modal.picture.visible or not board.result_modal.quip.visible:
			failures.append("No result illustration or caption")

func _capture(key: String) -> void:
	for frame in 6:
		await get_tree().process_frame
	if ui.visible:
		var overflow: float = ui._content.get_combined_minimum_size().x - ui._scroll.size.x
		print(key, " body=", ui._body.size, " scroll=", ui._scroll.size)
		if key in ["02-max-fee", "10-room"] and ui._scroll.size.y >= 684 and ui._content.get_combined_minimum_size().y > ui._scroll.size.y + 1:
			failures.append(key + " actions below fold")
		if overflow > 0.5:
			failures.append(key + " wider than viewport")
		for pill in ui._body.find_children("*", "Button", true, false):
			if pill is Lobby.IconChoicePill and pill.caption.size.x + pill.glyph.size.x + 4 > pill.size.x + 1 and not pill.stacked:
				failures.append(key + " clipped choice " + pill.caption.text)
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var error := get_viewport().get_texture().get_image().save_png(output.path_join(key + ".png"))
	if error != OK:
		failures.append("Could not save %s: %s" % [key, error_string(error)])

func _check_room_actions(root: Node) -> void:
	for button in root.find_children("*", "Button", true, false):
		if not button.is_visible_in_tree():
			continue
		var label: String = button.label_az if button is Lobby.AdAction else button.text
		for text in [label, button.accessibility_name]:
			var stray_copy: bool = text.begins_with(tr("LOBBY_COPY")) and button != board.seat_controls.copy_code
			if text in [tr("LOBBY_BOTS"), tr("SHELL_START")] or stray_copy:
				failures.append("unexpected manual room action " + text)

func _check_seat_controls() -> void:
	for lang in Lobby.LANGUAGES:
		TranslationServer.set_locale(lang)
		board._reset(false)
		board.state = Match.new()
		var view := {"options":{"players":4,"mode":"podkidnoy","entry":10000000,"deck":36,"speed":"normal","throw":"all"},
			"match_id":"round","chat":true,"seat":1,"host":false,"room_code":"","confirm_ms":10000,
			"occupied":[true,true,false,false],"ready":[true,false,false,false],
			"nicknames":["Çox uzun ad Əli Şükürov","Siz","",""]}
		board._show_waiting_table(view.duplicate(true))
		await _capture(lang + "-confirm")
		if not board.chat.trigger.visible or board.state.chat_match_id() != "round":
			failures.append("Missing waiting stickers or wrong room")
		board._receive_chat({"match_id":"other","seat":0,"reaction":"laugh"})
		if not board.chat.bubbles.is_empty():
			failures.append("Reaction from another room")
		board._receive_chat({"match_id":"round","seat":0,"reaction":"laugh"})
		if not board.chat.bubbles.has(0):
			failures.append("Waiting reaction missing")
		board.chat.clear_chat()
		var copy: Button = board.seat_controls.copy_code
		if copy.visible:
			failures.append("public table offered a private room code")
		var invite = board.seat_controls.seats[2]
		if board.replay_button.visible or board.seat_controls.expires != 0 or invite.disabled or invite.accessibility_name.is_empty():
			failures.append("premature confirmation or inaccessible invitation")
		var full := view.duplicate(true)
		full.occupied = [true,true,true,true]
		full.nicknames = ["Çox uzun ad Əli Şükürov","Siz","Nigar","Elçin"]
		board._show_waiting_table(full)
		await _capture(lang + "-full")
		if ui.visible or not board.replay_button.visible or board.replay_button.disabled:
			failures.append("missing table confirmation")
		view.ready[1] = true
		view.confirm_ms = 0
		board._show_waiting_table(view.duplicate(true))
		await _capture(lang + "-waiting")
		if board.replay_button.visible or not board.seat_controls.seats[2].visible or board.seat_controls.seats[2].disabled:
			failures.append("missing invite on vacancy")
		board.seat_controls.picking = true
		board.seat_controls._refresh_picker()
		await get_tree().create_timer(0.3).timeout
		await _capture(lang + "-friends")
		board.dialog.dismiss()
		view.room_code = "K72BA9"
		view.host = true
		board._show_waiting_table(view.duplicate(true))
		await _capture(lang + "-private")
		if board.replay_button.visible or not board.seat_controls.seats[2].visible:
			failures.append("private table must wait for all four seats")
		if not copy.visible or copy.disabled or copy.accessibility_name != tr("LOBBY_COPY") or not copy.pressed.is_connected(board.seat_controls._copy_code):
			failures.append("missing accessible private room copy action")
		if copy.size.y * get_window().get_stretch_transform().get_scale().y < 47.99:
			failures.append("small copy target")
		_check_room_actions(board)
		view.options.players = 6
		view.occupied.append_array([false,false])
		view.ready.append_array([false,false])
		view.nicknames.append_array(["",""])
		board._show_waiting_table(view.duplicate(true))
		await _capture(lang + "-six")
		for button in board.seat_controls.seats:
			if button.visible and button.size.y * get_window().get_stretch_transform().get_scale().y < 47.99:
				failures.append("small invite target")
			if button.visible and button.get_rect().position.y < board.table_badge.end.y + board.Design.ACTION_GAP:
				failures.append("seat button overlaps header")
	board._reset()

func _live_seats() -> void:
	TranslationServer.set_locale("az")
	OS.set_environment("PAQON_TEST_BEARER", "one")
	ui.select_tab(Lobby.Tab.PROFILE, false)
	ui._body.find_child("QuickPlay", true, false).pressed.emit()
	await board.online.lobby_received
	if board.replay_button.visible:
		failures.append("solo confirmation")
		return
	await _capture("live-solo")
	await board.online.lobby_received
	await _capture("live-confirm")
	if ui.visible or not board.replay_button.visible:
		failures.append("Quick Play did not show table confirmation")
		return
	var first: String = board.replay_button.caption.text
	await get_tree().create_timer(1.2).timeout
	if board.replay_button.caption.text == first:
		failures.append("timer not counting down")
	var deadline := Time.get_ticks_msec() + 12000
	while board.online.active and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	print("Seat expiration: ", ui._room_error, " socket active: ", board.online.active)
	await _capture("live-expired")
	if not ui.visible or ui._room_error != "SEAT_TIMEOUT" or board.online.active:
		failures.append("timeout did not release seat: " + ui._room_error)
		return
	ui._body.find_child("QuickPlay", true, false).pressed.emit()
	await board.online.lobby_received
	await _capture("live-ready")
	if board.replay_button.visible or board.seat_controls.seats[1].disabled:
		failures.append("no active vacant seat")
		return
	board.seat_controls.seats[1].pressed.emit()
	await ui.members.api.economy_received
	await get_tree().create_timer(0.3).timeout
	await _capture("live-list")
	board.dialog.actions.get_child(0).pressed.emit()
	await ui.members.api.economy_received
	await get_tree().create_timer(0.3).timeout
	await _capture("live-sent")
	if ui.members.status != "FRIEND_INVITED":
		failures.append("invite not sent")
		return
	OS.set_environment("PAQON_TEST_BEARER", "two")
	var guest = Game.instantiate()
	add_child(guest)
	var receiver = guest.board
	receiver.lobby.members.request("list")
	await receiver.lobby.members.api.economy_received
	var id: String = receiver.lobby.members.friends[0].room
	receiver.lobby.members.invitation.emit(id, "")
	await receiver.online.lobby_received
	if receiver.state.rematch_id != board.state.rematch_id or receiver.state.rematch_ready:
		failures.append("unexpected invite acceptance")
		return
	await _capture("live-guest")
	if not board.replay_button.visible or not receiver.replay_button.visible:
		failures.append("both players must confirm")
		return
	board.replay_button.pressed.emit()
	await board.online.lobby_received
	if not board.state.rematch_ready:
		failures.append("missing host consent")
		return
	receiver.replay_button.pressed.emit()
	await receiver.online.snapshot_received
	await get_tree().create_timer(0.85).timeout
	await _capture("live-play")
	if receiver.state.hand.size() != 6:
		failures.append("no deal")
	var profiles = receiver.profiles
	var opponent: int = 1 - receiver.state.seat
	profiles.hits[opponent].pressed.emit()
	if not profiles.panel.vip or profiles.panel.code.length() != 12:
		failures.append("Missing VIP profile on real socket")
		return
	await profiles.api.economy_received
	if not profiles.panel.friend.disabled or profiles.panel.friend.label_az != tr("FRIEND_FRIEND"):
		failures.append("Existing friend not recognized")
	profiles.panel.report.pressed.emit()
	receiver.dialog.actions.get_child(1).pressed.emit()
	await profiles.api.economy_received
	if not profiles.panel.report.disabled or not profiles.panel.notice.visible:
		failures.append("Missing report acknowledgment")
	print("VIP profile, friend and report verified")
	print("Quick Play invitation and independent acceptance verified")
	var active_match: String = receiver.state.match_id
	receiver.online.stop()
	await get_tree().create_timer(0.2).timeout
	receiver._open_notice("resume|" + active_match)
	var resume_limit := Time.get_ticks_msec() + 3500
	while receiver.online.active and receiver.online._first_snapshot and Time.get_ticks_msec() < resume_limit:
		await get_tree().process_frame
	if not receiver.online.active or receiver.online._first_snapshot or receiver.state.match_id != active_match:
		failures.append("Notification did not resume the same match")
	else:
		print("Notification resumed the same table")
		# A fresh client animates the opening deal again. Waiting on the
		# current cue alone misses sounds started by the following flights.
		while not receiver.online_flights.is_empty() and Time.get_ticks_msec() < resume_limit:
			await get_tree().process_frame
		if not receiver.online_flights.is_empty():
			failures.append("Resumed deal did not finish")
	receiver.online.stop()
	board.online.stop()

func _notice_preferences() -> void:
	TranslationServer.set_locale("az")
	ui._build_settings()
	await _capture("settings")
	ui._body.find_child("SET_NOTICES", true, false).pressed.emit()
	while ui.members.notices.active:
		await get_tree().process_frame
	if ui.members.notice_values != {"cups": true, "games": true, "friends": true, "promos": true}:
		failures.append("Notification defaults missing")
		return
	for lang in ["en","ru","tr","az"]:
		TranslationServer.set_locale(lang)
		ui._render(false)
		await _capture("notices-" + lang)
		for key in ["NOTICE_CUPS","NOTICE_GAMES","NOTICE_FRIENDS","NOTICE_PROMOS"]:
			var control: CheckButton = ui._body.find_child(key,true,false)
			if control.accessibility_name != tr(key) or control.size.y < Lobby.LobbyTheme.touch_minimum(get_window()).y:
				failures.append("Notification control " + key)
	for key in ["NOTICE_CUPS","NOTICE_PROMOS"]:
		var toggle = ui._body.find_child(key,true,false)
		toggle.button_pressed = not toggle.button_pressed
		while ui.members.notices.active:
			await get_tree().process_frame
		if ui.members.notice_status != "NOTICE_SAVED":
			failures.append("Preference save failed")
	_back()
	if not ui.settings_page.opened or ui.settings_page.showing_notices:
		failures.append("Notification back")
		return
	ui._body.find_child("SET_NOTICES",true,false).pressed.emit()
	while ui.members.notices.active:
		await get_tree().process_frame
	if ui.members.notice_values != {"cups": false, "games": true, "friends": true, "promos": false}:
		failures.append("Preferences not restored")
		return
	board._open_notice("bonus|")
	if ui.page != "economy":
		failures.append("Bonus link did not open rewards")
	board._open_notice("vip|")
	if ui.page != "design" or ui.pages.section != "vip":
		failures.append("VIP link did not open VIP plans")
	board._open_notice("news|")
	if not ui.page.is_empty() or ui.tab != Lobby.Tab.PROFILE or board.online.active:
		failures.append("Return link must open home without starting a game")
	GuestIdentity.uid = OS.get_environment("PAQON_TEST_BEARER")
	ui.inbox.open()
	while ui.inbox.api.active:
		await get_tree().process_frame
	if ui.inbox.items.size() != 1 or ui.inbox.count.text != "1":
		failures.append("Missing unread gift")
		return
	var id: String = ui.inbox.items[0].id
	var panel = ui.inbox.rows[id].panel
	ui.inbox.open()
	while ui.inbox.api.active:
		await get_tree().process_frame
	if ui.inbox.rows[id].panel != panel or ui.inbox.delay != 120000:
		failures.append("Unchanged inbox rebuilt its row or skipped backoff")
	var second: Dictionary = ui.inbox.items[0].duplicate(true)
	second.id = "local-row"
	ui.inbox.items.append(second)
	ui.inbox._update_rows()
	var old_row = ui.inbox.rows[second.id].panel
	var updated: Dictionary = second.duplicate(true)
	updated.opened = true
	ui.inbox.items[1] = updated
	ui.inbox._update_rows()
	if ui.inbox.rows[id].panel != panel or ui.inbox.rows[second.id].panel == old_row:
		failures.append("Inbox did not isolate changed rows")
	ui.inbox.items.pop_back()
	ui.inbox._update_rows()
	ui._background = true
	ui.inbox.next_sync = 0
	ui.inbox.sync()
	if ui.inbox.api.active:
		failures.append("Background inbox sync")
	ui._background = false
	board._open_notice("inbox|" + id)
	while ui.inbox.api.active:
		await get_tree().process_frame
	if ui.inbox.count.visible or ui.page != "design" or ui.pages.section != "diamonds":
		failures.append("Gift open did not clear badge or route to balance")
	ui.inbox.reset()
	if not ui.inbox.items.is_empty():
		failures.append("Inbox persisted after account reset")
	print("Preferences verified")
