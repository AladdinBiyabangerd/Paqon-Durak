extends Node

const Game = preload("res://table.tscn")
const Defaults = preload("res://scripts/remote_ui/remote_ui_defaults.gd")
const MemberStyle = preload("res://scripts/member_style.gd")
var output := OS.get_environment("PAQON_SCREENSHOTS")
var failures: Array[String] = []

func _ready() -> void:
	if not OS.is_debug_build() or OS.has_feature("mobile"):
		get_tree().quit(1)
		return
	run.call_deferred()

func run() -> void:
	for key in preload("res://scripts/remote_ui/theme_registry.gd").ART:
		await inspect(key)
	print("Theme issues: ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)

func inspect(key: String) -> void:
	var game := Game.instantiate()
	add_child(game)
	var board = game.board
	var ui = board.lobby
	for connection in ui.data_requested.get_connections():
		ui.data_requested.disconnect(connection.callable)
	TranslationServer.set_locale("az")
	ui._update_header()
	var config := Defaults.config()
	config.enabled = true
	config.revision = 1
	config.theme = key
	board.remote_ui._latest = config
	ui.select_tab(ui.Tab.PROFILE, false)
	await capture(key + "-home")
	var play := ui._body.find_child("QuickPlay", true, false) as Button
	if ui.home_theme != key or not play or not play.is_visible_in_tree():
		failures.append("home " + key)
	var custom := preload("res://assets/lobby/courtyard.png")
	if ui.Themes.hero(key, custom) != custom:
		failures.append("custom background " + key)
	if key == "novruz":
		await campaigns(board, ui)
	if key == "winter":
		await check_pages(ui, board, config)
		config.hidden = ["actions"]
		ui.select_tab(ui.Tab.PROFILE, false)
		await capture("trial-home")
		if ui._body.find_child("Practice", true, false) or not ui._body.find_child("QuickPlay", true, false):
			failures.append("visibility")
		config.hidden = []
		ui.select_tab(ui.Tab.PROFILE, false)
	seed(123)
	board._start_preview("attack")
	await capture(key + "-table")
	board.remote_ui._latest = Defaults.config()
	board._sync_artwork()
	if board.season_decor.season != key or board.velvet_material.get_shader_parameter("felt_center") != ui.Themes.felt(key)[0]:
		failures.append("match changed " + key)
	ui.reduced_motion = true
	board._sync_artwork()
	if board.season_decor.is_processing():
		failures.append("reduced motion " + key)
	var previous := MemberStyle.equipped
	MemberStyle.equipped = {"scene":"scene_seki"}
	MemberStyle.DESIGNS.scene_seki = preload("res://assets/styles/scene_seki.png")
	board._sync_artwork()
	if board.season_decor.season != "default" or board.velvet_material.get_shader_parameter("artwork") != MemberStyle.DESIGNS.scene_seki:
		failures.append("equipped scene " + key)
	MemberStyle.equipped = previous
	MemberStyle.DESIGNS.erase("scene_seki")
	game.queue_free()
	await get_tree().process_frame

func check_pages(ui, board, config: Dictionary) -> void:
	for lang in ["az", "en", "ru", "tr"]:
		TranslationServer.set_locale(lang)
		for page in ["account", "design", "friends", "ranking", "economy", "rules", "tournament"]:
			ui._show_page(page)
			if ui.home_theme != "winter" or ui.LobbyTheme.Emerald.bg != Color("#152D50"):
				failures.append(lang + page)
		ui._build_settings()
		if ui.home_theme != "winter":
			failures.append(lang + " settings")
		for tab in [ui.Tab.OPEN, ui.Tab.PRIVATE, ui.Tab.CREATE, ui.Tab.PROFILE]:
			ui.select_tab(tab, false)
			if ui.home_theme != "winter":
				failures.append(lang + " tab " + str(tab))
	TranslationServer.set_locale("az")
	config.palette = {"name":"Şüşə", "colors":{"popup":"#162D50", "surface":"#123355"}}
	ui.remote_config = config.duplicate(true)
	ui._render(false)
	board._confirm_back("APP_EXIT_BODY", func(): pass)
	var panel: StyleBoxFlat = board.dialog._panel.get_theme_stylebox("panel")
	if panel.bg_color != Color("#162D50") or ui.LobbyTheme.Emerald.panel != Color("#123355"):
		failures.append("custom popup")
	board.dialog.dismiss()
	config.erase("palette")
	ui.remote_config = config.duplicate(true)
	ui._render(false)
	await get_tree().process_frame

func capture(key: String) -> void:
	for i in 35:
		await get_tree().process_frame
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var path := output.path_join("%d-%s.png" % [get_window().size.x, key])
	if get_viewport().get_texture().get_image().save_png(path) != OK:
		failures.append("capture " + key)

func campaigns(board, ui) -> void:
	var offer: Dictionary = Defaults.config().layout
	offer.uid = GuestIdentity.uid
	offer.format = "banner"
	offer.copy.az = {"title":"Novruz turniri", "text":"Bayram turnirinə qoşul"}
	offer.end = int(Time.get_unix_time_from_system()) + 3600
	offer.deadline = Time.get_ticks_msec() + 3600000
	offer.texture = preload("res://assets/lobby/cup.png")
	ui.campaigns.present(offer)
	await capture("novruz-banner")
	var banner := ui._body.find_child("CampaignBanner", true, false) as Button
	if not banner:
		failures.append("campaign banner")
		return
	banner.pressed.emit()
	if ui.page != "tournament":
		failures.append("tournament route")
	ui.select_tab(ui.Tab.PROFILE, false)
	await get_tree().process_frame
	ui.campaigns.present(offer)
	offer.deadline = 0
	ui.campaigns._tick()
	if ui._body.find_child("CampaignBanner", true, false):
		failures.append("expired banner")
	offer.deadline = Time.get_ticks_msec() + 3600000
	offer.format = "popup"
	board.online.active = true
	ui.campaigns.present(offer)
	if board.dialog.visible:
		failures.append("popup during match")
	board.online.active = false
	ui.campaigns.present(offer)
	await capture("novruz-popup")
	if not board.dialog.visible:
		failures.append("campaign popup")
	offer.end = 0
	ui.campaigns._tick()
	if board.dialog.visible:
		failures.append("offline expiry")
