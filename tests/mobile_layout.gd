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
	if "--table-updates" in OS.get_cmdline_user_args():
		for connection in ui.data_requested.get_connections():
			ui.data_requested.disconnect(connection.callable)
		ui.show()
		ui.select_tab(Lobby.Tab.OPEN, false)
		_check_table_updates()
		for failure in failures:
			push_error(failure)
		print("Table update issues: ", failures.size())
		get_tree().quit(0 if failures.is_empty() else 1)
		return
	if "--remote-lobby" in OS.get_cmdline_user_args():
		await _remote_lobby()
		return
	if "--catalog" in OS.get_cmdline_user_args() or "--diamonds" in OS.get_cmdline_user_args():
		for connection in ui.data_requested.get_connections():
			ui.data_requested.disconnect(connection.callable)
		await get_tree().process_frame
		await get_tree().process_frame
	for lang in Lobby.LANGUAGES:
		TranslationServer.set_locale(lang)
		ui._update_header()
		ui._render_nav()
		ui.select_tab(Lobby.Tab.PROFILE, false)
		if "--catalog" in OS.get_cmdline_user_args():
			await _catalog()
			if "--dynamic" in OS.get_cmdline_user_args():
				await preload("res://tests/dynamic_catalog.gd").new().run(self)
			continue
		if "--diamonds" in OS.get_cmdline_user_args():
			await _diamonds(game.board)
			continue
		await _inspect("home")
		for page in ["account", "friends", "economy", "ranking", "rules", "design"]:
			ui._show_page(page)
			await _inspect(page)
			var buttons: Array = ui._body.get_child(0).find_children("*", "Button", true, false)
			if page == "friends":
				if not buttons.is_empty():
					failures.append("Friends heading must have no buttons")
			elif buttons.size() != 1 or buttons[0].accessibility_name != tr("SET_BACK") or not buttons[0].pressed.is_connected(ui.handle_back):
				failures.append(page + " must have exactly one working back button")
		ui._build_settings()
		await _inspect("settings")
		if not ui._pinned_code.find_child("SettingsBack", true, false):
			failures.append("Settings must return to the previous page")
		for tab in [Lobby.Tab.OPEN, Lobby.Tab.PRIVATE]:
			ui.select_tab(tab)
			await _inspect(str(tab))
			if tab == Lobby.Tab.OPEN:
				var actions := ui._body.get_child(0).find_children("*", "Button", true, false) as Array
				if actions.size() != 1 or actions[0].accessibility_name != tr("SHELL_REFRESH") or not actions[0].pressed.is_connected(ui._fetch_tables):
					failures.append("Open tables heading must have only the refresh action")
			elif not ui._body.get_child(0).find_children("*", "Button", true, false).is_empty():
				failures.append("Room code heading must have no buttons")
		ui._configure_public()
		await _inspect("public")
		if not ui._body.get_child(0).find_children("*", "Button", true, false).is_empty():
			failures.append("Create table heading must have no buttons")
		ui._configure_private()
		await _inspect("private")
		ui._show_filters = true
		ui.select_tab(Lobby.Tab.OPEN, false)
		await _inspect("filters")
		ui._show_filters = false
		ui._configure_practice()
		await _inspect("practice")
		for reaction in game.board.chat.R.FREE + game.board.chat.R.VIP:
			var key: String = "EMOTE_" + reaction.to_upper()
			if tr(key) == key:
				failures.append(lang + ": " + key)
	await _check_wallet()
	ui.select_tab(Lobby.Tab.PROFILE, false)
	ui.show_waiting("ONLINE_WAITING")
	await _inspect("waiting")
	if ui.backdrop_gradient.colors[0] != Lobby.Emerald.bg or ui._body.get_child(-1).get_theme_stylebox("panel").bg_color != Lobby.Emerald.panel:
		failures.append("Waiting screen must retain the lobby palette")
	for failure in failures:
		push_error(failure)
	print("Screens: ", checks, " resolution: ", get_window().size, " issues: ", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)

func _check_table_updates() -> void:
	var a := {"id":"a", "host":"A", "options":ui._settings.duplicate(), "occupied":1}
	var b := a.duplicate(true)
	b.id = "b"
	b.host = "B"
	a.options.players = 2
	b.options.players = 4
	var first := {"tables":[a, b], "auto_fill":true, "next":"b", "balance":500}
	ui.accept_data(first)
	var card_a = ui._table_cards.a
	var card_b = ui._table_cards.b
	var filters = ui._table_filters
	ui._refresh_open_tables()
	var cached := first.duplicate(true)
	cached.unchanged = true
	ui.accept_data(cached)
	if ui._table_cards.a != card_a or ui._table_filters != filters or ui._poll_seconds != 10 or ui._tables_timer.is_stopped():
		failures.append("Cached poll rebuilt controls or lost the polling timer")
	ui._more_tables()
	if not ui._table_refresh.disabled or ui._table_cards.b != card_b:
		failures.append("Pagination replaced cards while loading")
	var c := b.duplicate(true)
	c.id = "c"
	ui.accept_data({"tables":[c], "auto_fill":true})
	if ui._table_cards.keys() != ["a","b","c"] or ui._table_cards.a != card_a or ui._table_cards.b != card_b:
		failures.append("Pagination failed to append in place")
	ui._fetch_tables()
	ui.accept_data(cached)
	if ui._table_cards.has("c") or ui._table_refresh.disabled:
		failures.append("Cached first page retained stale rows")
	_check_table_changes(first, card_a, card_b)

func _check_table_changes(first: Dictionary, card_a: Control, card_b: Control) -> void:
	var changed := first.duplicate(true)
	changed.tables.reverse()
	changed.tables[0].occupied = 2
	changed.balance = 400
	changed.next = ""
	ui.accept_data(changed)
	if ui._table_cards.a != card_a or ui._table_cards.b == card_b or ui._table_list_view.get_child(2) != card_a or ui._chip_balance != 400:
		failures.append("Row replacement, order or balance mismatch")
	ui._filter("players", 2)
	if ui._table_cards.keys() != ["a"] or ui._table_cards.a != card_a:
		failures.append("Filtering replaced a matching row")
	ui._reset_filters()
	ui.reject_data("ONLINE_OFFLINE")
	ui._fetch_tables()
	ui.accept_data(changed)
	if not ui._data_error.is_empty() or ui._table_refresh.disabled or ui._table_cards.size() != 2:
		failures.append("Retry did not restore the directory")
	ui.accept_data({"tables":[]})
	if not ui._table_cards.is_empty() or ui._body.get_child_count() <= 2:
		failures.append("Empty state missing")
	ui.select_tab(Lobby.Tab.PRIVATE, false)
	if not ui._table_cards.is_empty() or ui._table_refresh != null:
		failures.append("Directory controls retained after leaving")

func _catalog_fixture() -> void:
	var prices := {"weekly":"1,69", "monthly":"4,29", "quarterly":"11,99", "yearly":"39,99",
		"chips_5000":"1,69", "chips_25000":"6,79", "chips_100000":"19,99",
		"diamonds_55":"1,69", "diamonds_165":"4,29", "diamonds_560":"13,59",
		"diamonds_1900":"42,49", "diamonds_6800":"135,99", "scene_venesiya":"3,49", "back_venesiya":"2,49"}
	var shop := {"code":"PQ7K4M2R8X3A", "items":{}, "owned":["scene_goygol","back_seki","frame_goygol"],
		"equipped":{"scene":"scene_goygol","back":"back_seki","frame":"frame_goygol"}}
	var costs := {"scene":[15000,25000,35000,0], "back":[12000,18000,25000,0], "frame":[5000,10000,15000,25000]}
	for slot in costs:
		var cities := ["goygol","seki","istanbul","venesiya"]
		for i in cities.size():
			shop.items[slot + "_" + cities[i]] = {"slot":slot, "cost":costs[slot][i], "vip":false}
	for slot in ["frame","back"]:
		shop.items[slot + "_royal"] = {"slot":slot, "cost":0, "vip":true}
	shop.items.frame_star = {"slot":"frame", "cost":300, "vip":false}
	var products := {"paqon_vip":true}
	for key in prices:
		ui.members.prices[key] = prices[key] + " ₼"
		if key.contains("_"):
			products[key] = int(key.get_slice("_", 1))
	ui._nickname = "Aysel"
	ui.accept_data({"balance":35000, "diamonds":55, "chips_per_diamond":50, "shop":shop,
		"products":products, "tournament":{"entry":10, "size":8, "fee":8, "prize":72, "active":false}})

func _catalog() -> void:
	_catalog_fixture()
	GuestIdentity.provider = "google"
	ui.pages.slot = "scene"
	ui.page = "design"
	for section in ["vip", "chips", "diamonds", "style"]:
		ui.pages._tab(ui, section)
		await _inspect(section)
		if section == "diamonds":
			if ui._body.find_child("diamonds_55", true, false).disabled:
				failures.append("Available pack disabled")
			if ui._body.find_child("Exchange", true, false):
				failures.append("Exchange must only be available under chips")
		if section == "chips":
			await _check_pack_states()
			ui._body.find_child("Exchange", true, false).pressed.emit()
			await _inspect("exchange")
			if ui.members.api.active or ui._body.find_child("chips_5000", true, false):
				failures.append("Exchange must show only the confirmation panel")
			ui.pages._choose(ui, 5)
			var caption: String = ui._body.find_child("Exchange", true, false).accessibility_name
			if not caption.contains("250") or ui.members.api.active:
				failures.append("Exchange total incorrect")
			ui._body.get_child(-1).pressed.emit()
			if ui.pages.section != "chips" or not ui._body.find_child("chips_5000", true, false) or ui.members.api.active:
				failures.append("Cancel must return to chip packs without spending diamonds")
	ui._body.find_child("Category_back", true, false).pressed.emit()
	await _inspect("back")
	ui._body.find_child("Category_frame", true, false).pressed.emit()
	await _inspect("frame")
	ui._body.find_child("frame_seki", true, false).pressed.emit()
	await _inspect("confirm-style")
	if not ui._body.find_child("frame_seki", true, false).accessibility_name.contains(tr("STYLE_CONFIRM")):
		failures.append("Purchase confirmation not visible")
	ui._body.find_child("Category_scene", true, false).pressed.emit()
	if not ui.pages.confirming.is_empty() or ui.members.api.active:
		failures.append("Category change retained or submitted a purchase")
	GuestIdentity.provider = ""
	ui.pages._tab(ui, "diamonds")
	await _inspect("guest")
	if not ui._body.find_child("diamonds_55", true, false).disabled:
		failures.append("Guest checkout enabled")
	await preload("res://tests/stickers.gd").new().run(self)
	await _social_and_tables()

func _check_pack_states() -> void:
	var key := "chips_5000"
	var price: String = ui.members.prices[key]
	var pack: Button = ui._body.find_child(key, true, false)
	if pack.disabled or not pack.accessibility_name.contains(price) or not pack.accessibility_name.contains("5 000"):
		failures.append("Chip pack must expose amount and store price")
	pack.grab_focus()
	if not pack.has_focus() or not pack.has_theme_stylebox_override("focus"):
		failures.append("Pack has no keyboard focus indicator")
	ui.members.is_checking_out = true
	ui._render(false)
	await _inspect("payment-pending")
	for product in ui.pages.PACKS:
		if not ui._body.find_child(product, true, false).disabled:
			failures.append("Checkout left a chip pack enabled")
	ui.members.is_checking_out = false
	ui.members.prices.erase(key)
	ui._render(false)
	await _inspect("price-missing")
	if not ui._body.find_child(key, true, false).disabled or ui._body.find_child("chips_25000", true, false).disabled:
		failures.append("Missing price must disable only its own pack")
	ui.members.prices[key] = price
	ui._render(false)

func _social_and_tables() -> void:
	ui.members.friends = [{"code":"AZ7K9B4X6L2P","nickname":"Murad","state":"received","room":""},
		{"code":"TK8F5S7N3M6Z","nickname":"Elçin","state":"friend","room":"A7K9B4"}]
	for page in ["friends", "tournament", "rules"]:
		ui.page = page
		ui._render_nav()
		ui._render()
		await _inspect(page)
	ui._settings.merge({"entry":1000, "players":4, "deck":36, "speed":"normal", "mode":"podkidnoy", "throw":"all"}, true)
	ui._room_type = "public_create"
	ui.select_tab(Lobby.Tab.CREATE, false)
	await _inspect("create")
	var original: Dictionary = ui._online_options()
	ui._body.find_child("AdvancedTable", true, false).pressed.emit()
	await _inspect("advanced-table")
	if not ui._advanced_table or ui._online_options() != original:
		failures.append("Expanding settings changed table options")
	ui._body.find_child("AdvancedTable", true, false).pressed.emit()
	if ui._advanced_table or ui._online_options() != original:
		failures.append("Collapsing settings changed table options")
	ui._show_filters = true
	ui.select_tab(Lobby.Tab.OPEN, false)
	await _inspect("filters")

func _diamonds(board) -> void:
	var profile := {"balance": 1250000, "diamonds": 12550, "chips_per_diamond": 50,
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
	ui._body.find_child("CupRules",true,false).pressed.emit()
	await _inspect("cup-rules")
	ui.handle_back()
	if ui._footer.get_node("TournamentAction").disabled:
		failures.append("Entry should be available")
	board._tournament_event({"state": "queue", "count": 6})
	await _inspect("registered-home")
	if not ui._waiting.is_empty() or not ui.page.is_empty():
		failures.append("Tournament signup blocked the home screen")
	ui._show_page("tournament")
	ui.accept_data(ui._profile.duplicate(true))
	await _inspect("queue")
	if ui._footer.get_node("TournamentAction").accessibility_name != tr("CUP_CANCEL"):
		failures.append("Missing registration cancellation")
	var players := []
	for avatar in [0,1,2,3,4,5,1,4]:
		players.append({"avatar":avatar})
	board._tournament_event({"state": "advanced", "round": 2, "prize":72, "tournament_id":"layout",
		"bracket":{"players":players, "self":0, "winners":[-1,-1,-1,-1,0,-1,5,7]}})
	await _inspect("advanced")
	if not ui._body.find_child("TournamentTree", true, false):
		failures.append("Missing live tournament tree")
	if ui._footer.get_parent().visible:
		failures.append("Cannot cancel a funded tournament")
	await _schedule(board)
	board._tournament_event({"state": "champion", "round": 3, "prize": 72,
		"bracket":{"players":players,"self":0,"winners":[-1,0,0,5,0,2,5,7]}})
	ui.accept_data(profile)
	await _inspect("champion")
	if not ui._body.find_child("Champion", true, false) or not ui._body.find_child("TournamentTree",true,false) or not ui._footer.has_node("CupHome"):
		failures.append("Missing champion or exit action")
	ui._footer.get_node("CupHome").pressed.emit()
	if not ui.page.is_empty():
		failures.append("Champion exit did not return home")
	profile.diamonds = 9
	profile.daily_chips = 100
	profile.first_daily_diamond = true
	profile.daily_claimed = false
	ui._show_page("tournament")
	ui.accept_data(profile)
	await _inspect("first-bonus")
	if ui._footer.get_node("TournamentAction").accessibility_name != tr("FIRST_BONUS") % 100:
		failures.append("First daily bonus unavailable before first tournament")
	profile.first_daily_diamond = false
	profile.diamonds = 0
	ui._show_page("tournament")
	ui.accept_data(profile)
	ui._footer.get_node("TournamentAction").pressed.emit()
	if ui.pages.section != "diamonds":
		failures.append("Insufficient funds must lead to diamonds")
	profile.diamonds = 12550
	var amounts := [55, 165, 560, 1900, 6800]
	var prices := ["1,69", "4,29", "13,59", "42,49", "135,99"]
	for i in amounts.size():
		var key := "diamonds_" + str(amounts[i])
		profile.products[key] = amounts[i]
		ui.members.prices[key] = prices[i] + " ₼"
	ui.accept_data(profile)
	await _inspect("diamonds")
	ui._scroll.scroll_vertical = 9999
	await _inspect("diamond-packs")
	ui.pages._tab(ui, "chips")
	ui._body.find_child("Exchange", true, false).pressed.emit()
	await _inspect("confirm")
	if ui.pages.confirming != "exchange" or ui.members.api.active:
		failures.append("Exchange skipped confirmation")
	ui.pages.confirming = ""
	board._reset()

func _check_wallet() -> void:
	TranslationServer.set_locale("az")
	ui.select_tab(Lobby.Tab.PROFILE, false)
	ui._nickname = "Qarabağlı_1988"
	ui.accept_data({"balance": 12580000, "diamonds": 125800, "daily_claimed": true})
	await _inspect("home-wallet")
	if not ui._home_row.visible or ui._amounts.vertical:
		failures.append("Home wallet should fit both balances in one row")
	if ui.inbox.bell.size != ui._header.get_node("Settings").size:
		failures.append("Header icon targets differ")
	if get_window().size.x >= 360 and (ui._balance.text != "12 580 000" or ui._gems.text != "125 800"):
		failures.append("Home shortened amounts that fit")
	for large_chips in [true, false]:
		var large := 9123456789012345678
		ui.accept_data({"balance": large if large_chips else 12580000, "diamonds": 12580000 if large_chips else large})
		await _inspect("home-large-" + str(large_chips))
		var big: Label = ui._balance if large_chips else ui._gems
		var small: Label = ui._gems if large_chips else ui._balance
		if big.text == ui._amount(large) or small.text != "12 580 000" or not big.accessibility_name.contains(ui._amount(large)):
			failures.append("Home wallet lost precision or shortened the other currency")
		if ui._wallet.get_global_rect().end.x > ui.size.x or ui._balance.get_global_rect().intersects(ui._gems.get_global_rect()):
			failures.append("Home wallet overflow")
	ui._buy_gems.pressed.emit()
	if ui.page != "design" or ui.pages.section != "diamonds" or ui._home_row.visible:
		failures.append("Diamond shop shortcut or header did not switch")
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
	ui.accept_data({"balance": 123456789, "daily_claimed": true, "daily_chips": 100,
		"weekly": [{"name":"Əli","wins":3}, {"name":"İlqar","wins":2}, {"name":"Tural","wins":1}]})
	await _inspect("wallet-full")
	var labels: Array = ui._body.find_children("*", "Label", true, false).map(func(l): return l.text)
	if (tr("SHOP_COUNT") % "123 456 789") not in labels:
		failures.append("Balance page lost the full amount")
	if labels.filter(func(t): return t in ["Əli", "İlqar", "Tural"]) != ["Əli", "İlqar"]:
		failures.append("Bonus preview must show the first two players in server order")

func _inspect(page: String) -> void:
	for frame in 8:
		await get_tree().process_frame
	var capture := OS.get_environment("PAQON_SCREENSHOTS")
	if not capture.is_empty():
		await get_tree().create_timer(1.1 if page in ["champion", "advanced"] else 0.32).timeout
		await RenderingServer.frame_post_draw
		var file := "%s-%s-%s.png" % [get_window().size.x, TranslationServer.get_locale(), page]
		if get_viewport().get_texture().get_image().save_png(capture.path_join(file)) != OK:
			failures.append("Screenshot failed " + file)
	checks += 1
	var key := TranslationServer.get_locale() + "/" + page
	var overflow: float = ui._content.get_combined_minimum_size().x - ui._scroll.size.x
	if overflow > 0.5:
		failures.append("%s horizontal overflow %.1f" % [key, overflow])
	if page in ["home", "practice", "private", "public"] and get_window().size == Vector2i(320, 568):
		var bottom: float = ui._body.get_child(-1).get_global_rect().end.y
		if bottom > ui._scroll.get_global_rect().end.y + 1:
			failures.append("%s last row extends below the scroll viewport" % key)
	var scale := get_window().get_stretch_transform().get_scale()
	for button in ui.find_children("*", "BaseButton", true, false):
		if not button.is_visible_in_tree():
			continue
		var extent: Vector2 = button.size * scale
		if button.name == "QuickPlay":
			for state in ["normal", "hover", "pressed"]:
				var style := button.get_theme_stylebox(state) as StyleBoxTexture
				if not style or style.get_texture_margin(SIDE_TOP) + style.get_texture_margin(SIDE_BOTTOM) > button.size.y:
					failures.append("%s QuickPlay corners overlap in %s" % [key, state])
		if extent.x < 47.99 or extent.y < 47.99:
			failures.append("%s small %s %s" % [key, button.name, extent])
		if button is Lobby.IconChoicePill:
			var row: Control = button.caption.get_parent()
			if row.size.x > button.size.x + 1 or row.size.y > button.size.y + 1:
				failures.append("%s clipped %s %s / %s" % [key, button.caption.text, row.size, button.size])

func _play_now(board, view: Dictionary) -> void:
	view.quick = true
	view.window.automatic = true
	view.window.slots = []
	view.bracket.names = ["Sən","Aysel","Elçin Əliyev","Tural","Orxan","İlqar","Ülvü","Nigar"]
	board._tournament_event(view)
	await _inspect("cup-offline")
	if ui._footer.find_child("PlayNow",true,false):
		failures.append("Offline opponent was offered instant play")
	view.opponent_online = true
	board._tournament_event(view)
	await _inspect("cup-ready")
	if not ui._footer.find_child("PlayNow",true,false):
		failures.append("Missing instant play")
	ui.cup.schedule._mode(ui,"pick")
	await _inspect("cup-change")
	ui.handle_back()
	view.invite_id = "example"
	view.invite_mine = true
	board._tournament_event(view)
	await _inspect("cup-outgoing")
	if ui._footer.find_child("AcceptNow",true,false):
		failures.append("Player could accept own invitation")
	view.invite_mine = false
	board._tournament_event(view)
	await _inspect("cup-incoming")
	if not ui._footer.find_child("AcceptNow",true,false) or not ui._footer.find_child("CancelNow",true,false):
		failures.append("Missing invitation response")

func _schedule(board) -> void:
	var view: Dictionary = ui.cup.event.duplicate(true)
	var now := 1800014400
	view.bracket.winners[5] = 2
	view.merge({"state":"schedule","slot":2,"seat":0,"revision":1,"now":now,"received":Time.get_ticks_msec(),
		"required_players":8,"window":{"round_starts_at":now,"round_ends_at":now+86400,
		"match_scheduled_at":0,"proposer":-1,"slots":[],"joined":[false,false]}},true)
	board._tournament_event(view)
	await _inspect("schedule")
	ui.cup.schedule._mode(ui,"pick")
	ui.cup.schedule._toggle(ui, now + 1800)
	ui.cup.schedule._toggle(ui, now + 5400)
	await _inspect("picker")
	ui.cup.schedule._mode(ui,"")
	view.window.proposer = 2
	view.window.slots = [now+1800,now+3600]
	view.revision = 2
	board._tournament_event(view)
	await _inspect("offers")
	view.window.merge({"match_scheduled_at":now+1800,"grace_ends_at":now+2700,"automatic":false},true)
	view.revision = 3
	board._tournament_event(view)
	await _inspect("locked")
	await _play_now(board, view.duplicate(true))
	ui.cup.schedule._mode(ui,"leave")
	await _inspect("withdraw")
	ui.cup.schedule._mode(ui,"")
	view.now = now+1801
	board._tournament_event(view)
	await _inspect("grace")
	if not ui._body.find_child("JoinTable",true,false):
		failures.append("No table action during grace")

	view.window.joined[0] = true
	board._tournament_event(view)
	await _inspect("table-joined")
	var waiting := tr("CUP_TABLE_JOINED")
	var labels: Array = ui._body.find_children("*", "Label", true, false)
	if waiting == "CUP_TABLE_JOINED" or "%d" in waiting or not labels.any(func(label): return label.text == waiting):
		failures.append("Missing opponent wait message after joining the tournament table")
	view.window.joined[0] = false

	view.tournament_id = "twelve"
	view.required_players = 12
	view.prize = 108
	view.slot = 4
	view.seat = 1
	view.window.round_starts_at = now + 86400
	view.window.round_ends_at = now + 172800
	view.window.match_scheduled_at = 0
	view.window.slots = []
	view.bracket = {"self":2,"leaves":[0,1,2,-2,3,4,5,-2,6,7,8,-2,9,10,11,-2],
		"winners":[-1,-1,-1,-1,-1,-1,-1,-1,-1,2,-1,5,-1,8,-1,11],"players":[]}
	for i in 12:
		view.bracket.players.append({"avatar":i % 6})
	board._tournament_event(view)
	await _inspect("twelve")

func _remote_lobby() -> void:
	var validator := preload("res://scripts/remote_ui/remote_ui_validator.gd")
	var config := validator.parse(FileAccess.get_file_as_string(OS.get_environment("PAQON_TEST_CONFIG")))
	if config.is_empty() or not config.enabled or not config.features.campaign_banner:
		push_error("Expected an enabled schema 3 lobby with a banner")
		get_tree().quit(1)
		return
	if not config.assets.is_empty():
		var assets := preload("res://scripts/remote_ui/assets/asset_manager.gd").new(OS.get_environment("PAQON_TEST_ASSETS"))
		add_child(assets)
		config.textures = assets.local(config.assets)
		if config.textures.size() != config.assets.size():
			push_error("Missing or invalid test images")
			get_tree().quit(1)
			return
	for lang in Lobby.LANGUAGES:
		TranslationServer.set_locale(lang)
		ui._update_header()
		ui._render_nav()
		ui.select_tab(Lobby.Tab.PROFILE, false)
		ui.remote_config = config
		ui._render(false)
		await _inspect("home")
		var banner: Button = ui._body.get_node("CampaignBanner")
		if not banner.accessibility_name.begins_with(config.layout.copy[lang].title):
			failures.append(lang + " campaign translation")
		if ui._body.get_child(-1).get_global_rect().end.y > ui._scroll.get_global_rect().end.y + 1:
			failures.append(lang + " lobby below viewport")
	print("Remote lobby: ", checks, " resolution: ", get_window().size, " failures: ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
