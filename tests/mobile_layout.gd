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
		await _inspect("home")
		for page in ["account", "friends", "economy", "ranking", "rules", "design"]:
			ui._show_page(page)
			await _inspect(page)
		ui._build_settings()
		await _inspect("settings")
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
	for failure in failures:
		push_error(failure)
	print("Screens: ", checks, " resolution: ", get_window().size, " issues: ", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)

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
