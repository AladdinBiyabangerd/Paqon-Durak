extends Node

# Run the actual game scene at the requested desktop window resolution.
const Game = preload("res://table.tscn")
const Lobby = preload("res://scripts/lobby_shell.gd")
var ui
var failures := PackedStringArray()
var checks := 0

func _ready() -> void:
	if not OS.is_debug_build() or OS.has_feature("mobile"):
		get_tree().quit(1)
		return
	for font in [ThemeDB.fallback_font, Lobby.BrandFont]:
		var glyphs := TextServerManager.get_primary_interface().font_get_supported_chars(font.get_rids()[0])
		for letter in "əşıçğöüİƏŞIÇĞÖÜi":
			if not glyphs.contains(letter):
				failures.append(font.get_font_name() + " missing " + letter)
	var game := Game.instantiate()
	add_child(game)
	ui = game.board.lobby
	for lang in Lobby.LANGUAGES:
		TranslationServer.set_locale(lang)
		ui._update_header()
		ui._render_nav()
		ui.select_tab(Lobby.Tab.PROFILE, false)
		if "--diamonds" in OS.get_cmdline_user_args():
			await _diamonds(game.board)
			continue
		await _inspect("home")
		for page in ["account", "friends", "economy", "ranking", "rules", "design"]:
			ui._show_page(page)
			await _inspect(page)
			if not ui._body.get_child(0).find_children("*", "Button", true, false).is_empty():
				failures.append(page + " still has a redundant home button")
		ui._build_settings()
		await _inspect("settings")
		if not ui._pinned_code.find_child("SettingsBack", true, false):
			failures.append("Settings must return to the previous page")
		for tab in [Lobby.Tab.OPEN, Lobby.Tab.PRIVATE]:
			ui.select_tab(tab)
			await _inspect(str(tab))
		ui._configure_public()
		await _inspect("public")
		ui._configure_private()
		await _inspect("private")
		ui._show_filters = true
		ui.select_tab(Lobby.Tab.OPEN, false)
		await _inspect("filters")
		ui._show_filters = false
		ui._configure_practice()
		await _inspect("practice")
		for reaction in game.board.chat.PHRASES:
			for suffix in ["", "2", "3"]:
				var key: String = "CHAT_" + reaction.to_upper() + suffix
				if tr(key) == key:
					failures.append(lang + ": " + key)
	await _check_wallet()
	for failure in failures:
		push_error(failure)
	print("Screens: ", checks, " resolution: ", get_window().size, " issues: ", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)

func _diamonds(board) -> void:
	var profile := {"balance": 1250000, "diamonds": 12550, "chips_per_diamond": 1000,
		"tournament": {"entry": 10, "size": 8, "fee": 8, "prize": 72, "active": false},
		"products": {}, "vip": true, "vip_until": 3600, "server_time": 0}
	ui._nickname = "Paqon_PX78RGMC"
	ui.accept_data(profile)
	await _inspect("dual")
	if ui._gems.text != "12 550":
		failures.append("Diamond amount lost precision")
	ui._body.find_child("Tournament", true, false).pressed.emit()
	ui.accept_data(profile)
	await _inspect("cup")
	if ui._footer.get_node("TournamentAction").disabled:
		failures.append("Entry should be available")
	board._tournament_event({"state": "queue", "count": 6})
	await _inspect("queue")
	board._tournament_event({"state": "advanced", "round": 2})
	await _inspect("advanced")
	if ui._footer.get_parent().visible:
		failures.append("Cannot cancel a funded tournament")
	board._tournament_event({"state": "champion", "round": 3, "prize": 72})
	ui.accept_data(profile)
	await _inspect("champion")
	profile.diamonds = 0
	ui._show_page("tournament")
	ui.accept_data(profile)
	ui._footer.get_node("TournamentAction").pressed.emit()
	if ui.pages.section != "diamonds":
		failures.append("Insufficient funds must lead to diamonds")
	profile.diamonds = 12550
	ui.accept_data(profile)
	await _inspect("diamonds")
	ui._body.find_child("Exchange", true, false).pressed.emit()
	await _inspect("confirm")
	if ui.pages.confirming != "exchange" or ui.members.api.active:
		failures.append("Exchange skipped confirmation")
	ui.pages.confirming = ""
	board._reset()

func _check_wallet() -> void:
	TranslationServer.set_locale("az")
	ui.select_tab(Lobby.Tab.PROFILE, false)
	ui._nickname = "Paqon_PX78RGMC"
	ui._show_page("account")
	var buy: Button = ui._header.find_child("BuyChips", true, false)
	if not buy.text.is_empty() or not buy.icon or buy.icon_alignment != HORIZONTAL_ALIGNMENT_CENTER:
		failures.append("Buy control must show a centered plus only")
	for value in [1000, 1250000, 9876543210123456, 0, 123456789]:
		ui.accept_data({"balance": value, "daily_claimed": true, "daily_chips": 100,
			"vip": true, "vip_until": 3600, "server_time": 0})
		await _inspect("wallet-" + str(value))
		var amount: String = ui._balance.text
		var full: String = ui._amount(value)
		if value <= 1000 and amount != full:
			failures.append("Small balance unnecessarily abbreviated")
		if value == 1250000:
			var space: float = ui._header.size.x - ui._header.get_combined_minimum_size().x + ui._balance.size.x
			var fits: bool = ui._bold.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, ui._balance.get_theme_font_size("font_size")).x <= space
			if amount != (full if fits else "1,25M"):
				failures.append("Unexpected balance %s at width %s" % [amount, ui._header.size.x])
		if ui._balance.accessibility_name != tr("SHOP_COUNT") % full:
			failures.append("Accessible balance lost digits")
		if ui._header.get_combined_minimum_size().x > ui._header.size.x or ui._header.get_global_rect().end.x > ui.size.x:
			failures.append("Wallet overflow at " + amount)
	buy.pressed.emit()
	if ui.page != "design" or ui.pages.section != "chips":
		failures.append("Plus did not open chip packs")
	ui._show_page("economy")
	ui.accept_data({"balance": 123456789, "daily_claimed": true, "daily_chips": 100})
	await _inspect("wallet-full")
	var expected := tr("SHOP_COUNT") % "123 456 789"
	if not ui._body.find_children("*", "Label", true, false).any(func(label): return label.text == expected):
		failures.append("Balance page lost the full amount")

func _inspect(page: String) -> void:
	for frame in 8:
		await get_tree().process_frame
	var capture := OS.get_environment("PAQON_SCREENSHOTS")
	if not capture.is_empty():
		await get_tree().create_timer(0.32).timeout
		await RenderingServer.frame_post_draw
		var file := "%s-%s-%s.png" % [get_window().size.x, TranslationServer.get_locale(), page]
		if get_viewport().get_texture().get_image().save_png(capture.path_join(file)) != OK:
			failures.append("Screenshot failed " + file)
	checks += 1
	var key := TranslationServer.get_locale() + "/" + page
	var overflow: float = ui._content.get_combined_minimum_size().x - ui._scroll.size.x
	if overflow > 0.5:
		failures.append("%s horizontal overflow %.1f" % [key, overflow])
	var scale := get_window().get_stretch_transform().get_scale()
	for button in ui.find_children("*", "BaseButton", true, false):
		if not button.is_visible_in_tree():
			continue
		var extent: Vector2 = button.size * scale
		if extent.x < 47.99 or extent.y < 47.99:
			failures.append("%s small %s %s" % [key, button.name, extent])
		if button is Lobby.IconChoicePill:
			var row: Control = button.caption.get_parent()
			if row.size.x > button.size.x + 1 or row.size.y > button.size.y + 1:
				failures.append("%s clipped %s %s / %s" % [key, button.caption.text, row.size, button.size])
