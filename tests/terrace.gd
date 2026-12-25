extends Node

const Game = preload("res://table.tscn")
const Match = preload("res://scripts/online_match.gd")
const Lobby = preload("res://scripts/lobby_shell.gd")
var board
var ui
var failures: Array[String] = []
var output := OS.get_environment("PAQON_CAPTURE_DIR")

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
	await _check_lobby()
	await _check_tables()
	if FileAccess.file_exists(ui.preferences_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ui.preferences_path))
	for message in failures:
		push_error(message)
	print("Terrace layout ", get_viewport().get_visible_rect().size, " failures: ", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)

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
	ui._header.get_node("Settings").pressed.emit()
	await _capture("settings")
	if not ui.settings_page.opened or ui._body.has_node("CasualDeck"):
		failures.append("Settings must replace home")
	for key in ["SET_PRIVACY","SET_TERMS","SET_DELETE","SET_CONTACT","SET_VIP"]:
		if not ui._body.find_child(key,true,false):
			failures.append("Missing setting " + key)
	if ui._pinned_code.get_child(0).size.y > 72:
		failures.append("Settings header wrapped")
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
	ui.settings_page.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	if ui.settings_page.dialog.visible or not ui.settings_page.opened:
		failures.append("Back did not cancel deletion")
	if not GuestIdentity.android_available():
		await _check_google_settings()
	ui.settings_page.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await get_tree().process_frame
	if ui.settings_page.opened or not ui._body.has_node("CasualDeck"):
		failures.append("Back did not restore home")
	if ui._header.get_node("Settings").has_focus():
		failures.append("Pointer dismissal left a focus ring")
	ui._body.get_node("Practice").pressed.emit()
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
	ui._settings.merge({"entry": 100, "players": 4, "deck": 36}, true)
	ui._room_type = "public_create"
	ui.select_tab(Lobby.Tab.CREATE, false)
	await _capture("04-create")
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
	ui._body.find_child("SET_DELETE",true,false).pressed.emit()
	await _capture("settings-confirm")
	if ui.settings_page.dialog.actions.get_child_count() != 3:
		failures.append("Account deletion confirmation incomplete")
	ui.settings_page.dialog.actions.get_child(0).pressed.emit()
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

func _check_tables() -> void:
	ui.hide()
	for total in [2, 4, 6]:
		var sample := Match.new()
		sample.hand.assign(["6♣","9♠","7♥","Q♦","K♣","A♠"])
		sample.center.assign(["6♥"])
		sample.legal.assign(["7♥"])
		sample.remote_stock = 36 - 6 * total
		sample.trump = "♦" if total == 6 else "9♦"
		sample.active_seat = 0
		sample.phase = Match.Phase.DEFEND
		sample.entry = 100
		sample.chat_enabled = true
		for i in total:
			var attacker: bool = i == total - 1
			sample.seats.append({"seat": i, "nickname": ["Siz","Aysel","Paqon_VQ15Z1A2","Murad","Əli","Nərgiz"][i], "role": "attacker" if attacker else ("defender" if i == 0 else "waiting"),
				"card_count": 5 if attacker else 6})
		board.selected = ""
		board.state = sample
		board.deal_progress = 1.0
		board.turn_deadline = Time.get_ticks_msec() + 18000
		board._sync_buttons()
		await _capture("11-table-%d" % total)
		for i in total:
			for j in i:
				var delta: Vector2 = (board._online_seat_origin(i) - board._online_seat_origin(j)).abs()
				if delta.x < board.Design.ONLINE_SEAT_SIZE.x and delta.y < board.Design.ONLINE_SEAT_SIZE.y:
					failures.append("Seats overlap %d and %d" % [i, j])
		var point: Vector2 = board._hand_pose(2, "7♥").origin
		if board._card_at(point) != "7♥":
			failures.append("Card touch mismatch")
		sample.mode = "perevodnoy"
		sample.transfers.assign(["6♣"])
		board._sync_buttons()
		await _capture("11-disabled-%d" % total)
		if not board.buttons.ONLINE_TRANSFER.disabled:
			failures.append("Transfer enabled without a selected card")
		board.selected = "6♣"
		board.turn_deadline = Time.get_ticks_msec() + 5000
		board.clock_layer.queue_redraw()
		board._sync_buttons()
		await _capture("11-transfer-%d" % total)
		if not board.buttons.ONLINE_TRANSFER.visible or board.buttons.ONLINE_TRANSFER.disabled:
			failures.append("Transfer unavailable for selected card")
		var take: Rect2 = board.buttons.TAKE.get_rect()
		var transfer: Rect2 = board.buttons.ONLINE_TRANSFER.get_rect()
		var seat := Rect2(board._online_seat_origin(0) - board.Design.ONLINE_SEAT_SIZE / 2, board.Design.ONLINE_SEAT_SIZE)
		if seat.position.x + board.side_space < board.Design.LOBBY_GAP - 0.5:
			failures.append("Local seat too close to screen edge")
		if seat.intersects(take) or take.intersects(transfer) or transfer.intersects(board.buttons.CHAT.get_rect()):
			failures.append("Transfer controls overlap")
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
