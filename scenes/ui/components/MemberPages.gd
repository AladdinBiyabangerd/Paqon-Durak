extends RefCounted

const Sections = preload("res://scenes/ui/components/LobbySections.gd")
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const Style = preload("res://scripts/member_style.gd")
const Design = preload("res://scripts/table_theme.gd")
const CardBack = preload("res://assets/craft/sebekeli-back.svg")
const PLANS := ["weekly", "monthly", "quarterly", "yearly"]
const GEMS := ["diamonds_55", "diamonds_165", "diamonds_560", "diamonds_1900", "diamonds_6800"]
const PACKS := ["chips_5000", "chips_25000", "chips_100000"]
const MANAGE := "https://play.google.com/store/account/subscriptions?sku=paqon_vip&package=az.paqon.durak"
var section := "vip"
var confirming := ""
var exchange_amount := 1

func store(ui) -> void:
	var tabs = ui._line(ui._body)
	for key in ["vip", "chips", "diamonds", "style"]:
		var icon = {"vip": ui.Glyph.CROWN, "chips": ui.Glyph.COIN, "diamonds": ui.Glyph.ALMAZ, "style": ui.Glyph.CARDS}[key]
		ui._selector(tabs, tr("SHOP_" + key.to_upper()), icon, section == key, _tab.bind(ui, key), true)
	_message(ui)
	if ui._profile.is_empty() and (ui._loading or not ui._data_error.is_empty()):
		if not ui._loading:
			ui._selector(ui._body, tr("ECONOMY_RETRY"), ui.Glyph.REFRESH, false, ui._request_data.bind("profile"))
		return
	if section == "style":
		_cosmetics(ui)
		return
	var panel: VBoxContainer
	if section == "vip":
		Sections.banner(ui, "VIP_TITLE", "VIP_PERKS", Art.CROWN)
		panel = ui._card(ui._body)
		if Style.vip():
			var date := Time.get_date_dict_from_unix_time(int(ui._profile.vip_until))
			ui._label(panel, tr("VIP_ACTIVE") % [date.day, date.month, date.year])
		else:
			ui._label(panel, tr("VIP_RENEWS"), Design.SHELL_META_SIZE, ui.Palette.deep)
	elif section == "diamonds":
		if ui._diamond_balance >= 0:
			_exchange_panel(ui)
		panel = ui._card(ui._body)
		ui._emblem_title(panel, tr("DIAMOND_PACKS"), ui.Glyph.ALMAZ, ui.Palette.tint)
	else:
		panel = ui._card(ui._body)
		if ui._chip_balance >= 0:
			ui._label(panel, tr("SHOP_COUNT") % ui._amount(ui._chip_balance), Design.SHELL_SECTION_SIZE, ui.Palette.brand, ui._bold)
		ui._emblem_title(panel, tr("SHOP_PACKS"), ui.Glyph.COIN, ui.Palette.gold_tint)
	if section != "vip" or not Style.vip():
		_products(ui, panel)
	if section == "vip":
		var actions = ui._body
		ui._selector(actions, tr("VIP_MANAGE"), ui.Glyph.GEAR, false, _manage.bind(ui))
		ui._selector(actions, tr("SHOP_REFRESH"), ui.Glyph.REFRESH, false, _refresh.bind(ui))
	else:
		ui._selector(ui._body, tr("SHOP_REFRESH"), ui.Glyph.REFRESH, false, _refresh.bind(ui))

func _exchange_panel(ui) -> void:
	var panel = ui._card(ui._body)
	var rate := int(ui._profile.get("chips_per_diamond", 0))
	ui._emblem_title(panel, tr("DIAMOND_COUNT") % ui._amount(ui._diamond_balance), ui.Glyph.ALMAZ, ui.Palette.tint)
	if rate <= 0:
		return
	ui._label(panel, tr("DIAMOND_RATE") % ui._amount(rate), Design.SHELL_META_SIZE, ui.Palette.muted)
	var row = ui._line(panel)
	for amount in [1, 5, 10, 50]:
		var choice = ui._selector(row, str(amount), ui.Glyph.ALMAZ, amount == exchange_amount, _choose.bind(ui, amount))
		choice.disabled = ui.members.api.active or amount > ui._diamond_balance
	var title := tr("DIAMOND_EXCHANGE")
	if confirming == "exchange":
		title = tr("DIAMOND_CONFIRM") % [tr("DIAMOND_COUNT") % str(exchange_amount), tr("SHOP_COUNT") % ui._amount(exchange_amount * rate)]
	var button = ui._selector(panel, title, ui.Glyph.TRANSFER, confirming == "exchange", _exchange.bind(ui))
	button.name = "Exchange"
	button.disabled = ui.members.api.active or exchange_amount > ui._diamond_balance or ui._loading

func _choose(ui, amount: int) -> void:
	exchange_amount = amount
	confirming = ""
	ui._render(false)

func _exchange(ui) -> void:
	if confirming == "exchange":
		confirming = ""
		ui.members.exchange(exchange_amount)
	else:
		confirming = "exchange"
		ui._render(false)

func _tab(ui, key: String) -> void:
	section = key
	confirming = ""
	ui.members.status = ""
	ui._render()

func _refresh(ui) -> void:
	ui.members.status = ""
	ui.members.restore()
	ui._request_data("profile")

func _manage(ui) -> void:
	if OS.shell_open(MANAGE) != OK:
		ui.members.status = "SHOP_UNAVAILABLE"
		ui._render(false)

func _products(ui, panel) -> void:
	var service = ui.members
	if GuestIdentity.provider != "google":
		ui._selector(panel, tr("GOOGLE_CONTINUE"), ui.Glyph.AVATAR, false, ui.account_requested.emit)
	var catalog: Dictionary = ui._profile.get("products", {})
	var grid := GridContainer.new()
	grid.columns = 2 if section == "vip" else 1
	grid.add_theme_constant_override("h_separation", Design.LOBBY_GAP)
	grid.add_theme_constant_override("v_separation", Design.LOBBY_GAP)
	panel.add_child(grid)
	var items := PLANS if section == "vip" else (GEMS if section == "diamonds" else PACKS)
	var count_key := "DIAMOND_COUNT" if section == "diamonds" else "SHOP_COUNT"
	for key in items:
		var plan: bool = key in PLANS
		var title := tr("VIP_" + key.to_upper()) if plan else tr(count_key) % ui._amount(int(catalog.get(key, key.get_slice("_", 1))))
		var ready: bool = catalog.has("paqon_vip" if plan else key) and service.prices.has(key)
		if ready:
			title += "  ·  " + str(service.prices[key])
		var icon = ui.Glyph.CROWN if plan else (ui.Glyph.ALMAZ if section == "diamonds" else ui.Glyph.COIN)
		var button = ui._selector(grid, title, icon, false, service.buy.bind(key))
		if title.length() > 15:
			grid.columns = 1
		button.disabled = not ready or service.billing.active or service.is_checking_out or GuestIdentity.provider != "google"
	if service.is_checking_out or service.billing.active:
		ui._status_card(tr("SHOP_PENDING"), ui.Glyph.CLOCK)
	elif not items.any(func(id): return service.prices.has(id) and catalog.has("paqon_vip" if section == "vip" else id)):
		ui._label(panel, tr("SHOP_PRICE_HINT"), Design.SHELL_META_SIZE)
	elif GuestIdentity.provider != "google":
		ui._label(panel, tr("SHOP_LOGIN_HINT"), Design.SHELL_META_SIZE)

func _message(ui) -> void:
	var key: String = ui.members.status if ui._data_error.is_empty() else ui._data_error
	if not key.is_empty():
		ui._status_card(tr(key), ui.Glyph.REFRESH)
	elif ui._loading:
		ui._status_card(tr("SHELL_TABLES_LOADING"), ui.Glyph.CLOCK)

func _cosmetics(ui) -> void:
	var shop: Dictionary = ui._profile.get("shop", {})
	if not shop.has("items"):
		ui._selector(ui._body, tr("SHOP_REFRESH"), ui.Glyph.REFRESH, false, _refresh.bind(ui))
		return
	if GuestIdentity.provider != "google":
		ui._selector(ui._body, tr("GOOGLE_CONTINUE"), ui.Glyph.AVATAR, false, ui.account_requested.emit)
	for slot in ["scene", "back", "table", "frame"]:
		var panel = ui._card(ui._body)
		var glyph = {"scene": ui.Glyph.CARDS, "back": ui.Glyph.CARDS, "table": ui.Glyph.CARDS, "frame": ui.Glyph.AVATAR}[slot]
		ui._emblem_title(panel, tr("STYLE_" + slot.to_upper()), glyph, ui.Palette.tint)
		if slot in ["scene", "back"]:
			_default(ui, panel, slot, glyph)
			for city in ["goygol", "seki", "istanbul", "venesiya"]:
				var id: String = slot + "_" + city
				if shop.items.has(id):
					_item(ui, panel, id, shop, glyph)
		for name in ["star", "royal"]:
			var key: String = slot + "_" + name
			if shop.items.has(key):
				_item(ui, panel, key, shop, glyph)

func _default(ui, panel, slot: String, glyph: int) -> void:
	var current := Style.choice(slot)
	var title := tr("STYLE_BAKI" if slot == "scene" else "STYLE_INDIGO")
	title += " · " + tr("STYLE_FREE")
	var row = _art_row(ui, panel, slot)
	var button = ui._selector(row, title, glyph, current.is_empty(), _equip.bind(ui, "reset", current))
	button.disabled = ui.members.api.active or current.is_empty()

func _paid(ui, panel, key: String, title: String) -> void:
	var service = ui.members
	var ready: bool = ui._profile.get("products", {}).has(key) and service.prices.has(key)
	title += " · " + str(service.prices[key] if ready else "Google Play")
	var row = _art_row(ui, panel, key)
	var button = ui._selector(row, title, ui.Glyph.LOCK, false, service.buy.bind(key))
	button.disabled = not ready or service.billing.active or service.is_checking_out or GuestIdentity.provider != "google"

func _item(ui, panel, key: String, shop: Dictionary, glyph: int) -> void:
	var item: Dictionary = shop.items[key]
	var title := tr("STYLE_ROYAL" if item.vip else "STYLE_STAR")
	if Style.DESIGNS.has(key):
		title = tr("STYLE_" + key.get_slice("_", 1).to_upper())
		if int(item.cost) == 0 and not shop.owned.has(key):
			_paid(ui, panel, key, title)
			return
	var active := Style.choice(item.slot) == key
	var action := "reset" if active else "equip"
	var locked: bool = item.vip and not Style.vip()
	if locked:
		title += " · VIP"
	elif not item.vip and not shop.owned.has(key):
		action = "buy" if confirming == key else "confirm"
		if action == "buy":
			title = tr("STYLE_CONFIRM")
		title += " · " + tr("SHOP_COUNT") % ui._amount(int(item.cost))
	else:
		title += " · " + tr("STYLE_ACTIVE" if active and Style.DESIGNS.has(key) else ("STYLE_RESET" if active else "STYLE_USE"))
	var row = _art_row(ui, panel, key)
	var button = ui._selector(row, title, ui.Glyph.LOCK if locked else glyph, active, _equip.bind(ui, action, key))
	button.disabled = (active and Style.DESIGNS.has(key)) or locked or ui.members.api.active or (action in ["buy", "confirm"] and ui._chip_balance < int(item.cost))

func _art_row(ui, panel, key: String) -> HBoxContainer:
	var row = ui._line(panel)
	var preview := Control.new()
	preview.custom_minimum_size = Vector2.ONE * Design.LOBBY_CONTROL_HEIGHT
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.draw.connect(_preview.bind(preview, key))
	row.add_child(preview)
	return row

func _preview(view: Control, key: String) -> void:
	var center := view.size * 0.5
	match key.get_slice("_", 0):
		"scene":
			var texture: Texture2D = Style.DESIGNS.get(key, Art.TABLE)
			var side := minf(view.size.x, view.size.y)
			view.draw_texture_rect_region(texture, Rect2(center - Vector2.ONE * side / 2, Vector2.ONE * side),
				Rect2(Vector2.ZERO, Vector2.ONE * texture.get_width()))
		"back":
			view.draw_texture_rect(Style.DESIGNS.get(key, CardBack), Rect2(center - Vector2(17, 24), Vector2(34, 48)), false)
			if key in ["back_star", "back_royal"]:
				Style.ornament(view, center, 9, key)
		"table":
			view.draw_set_transform(center, 0, Vector2(1, 0.8))
			view.draw_circle(Vector2.ZERO, 27, Design.VELVET_TABLE_WOOD, true, -1, true)
			view.draw_circle(Vector2.ZERO, 25, Design.PAPER_EDGE, true, -1, true)
			view.draw_circle(Vector2.ZERO, 23, Design.VELVET_TABLE_SURFACE, true, -1, true)
			for i in 12:
				Style.ornament(view, Vector2.RIGHT.rotated(i * TAU / 12) * 19, 3.5, key)
			view.draw_set_transform(Vector2.ZERO)
		"frame":
			view.draw_texture_rect(Art.portrait(0), Rect2(center - Vector2.ONE * 21, Vector2.ONE * 42), false)
			var rim := Design.PAPER_EDGE if key.ends_with("_royal") else Design.CARD_BACK_SHADE
			view.draw_arc(center, 21, 0, TAU, 48, rim, 2.5, true)
			Style.ornament(view, center + Vector2.UP * 21, 7, key)

func _equip(ui, action: String, item: String) -> void:
	if action == "confirm":
		confirming = item
		ui._render(false)
		return
	confirming = ""
	ui.members.request(action, "", item)

func friends(ui, inviting := false) -> void:
	var service = ui.members
	var panel = ui._card(ui._body)
	if not inviting:
		var code := str(ui._profile.get("shop", {}).get("code", ""))
		if not code.is_empty():
			ui._selector(panel, tr("FRIEND_CODE") % code, ui.Glyph.COPY, false, _copy.bind(ui, code))
		var field := LineEdit.new()
		field.placeholder_text = tr("FRIEND_HINT")
		field.max_length = 12
		field.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
		field.text = service.search
		field.text_changed.connect(func(value: String): service.search = value.strip_edges().to_upper())
		field.text_submitted.connect(func(_value: String): _search(ui))
		ui.bind_keyboard(field)
		panel.add_child(field)
		ui._selector(panel, tr("FRIEND_SEARCH"), ui.Glyph.SEARCH, false, _search.bind(ui))
		if not service.found.is_empty():
			ui._selector(panel, tr("FRIEND_ADD") % service.found, ui.Glyph.PEOPLE, false, service.request.bind("request", service.found))
	var bar = panel if inviting else ui._section_header(tr("GAME_FRIENDS"), ui._glyph(ui.Glyph.PEOPLE))
	var refresh = ui._button(bar, tr("FRIEND_REFRESH") if inviting else "", service.request.bind("list"))
	refresh.accessibility_name = tr("FRIEND_REFRESH")
	refresh.tooltip_text = tr("FRIEND_REFRESH")
	refresh.custom_minimum_size = Vector2.ONE * ui.LobbyTheme.BADGE_SIZE
	ui._set_icon(refresh, ui._glyph(ui.Glyph.REFRESH))
	_message(ui)
	var available := 0
	for person in service.friends:
		if inviting:
			if person.state == "friend":
				available += 1
				var line = ui._line(panel)
				var friend = ui._single_line(line, _friend_name(person), ui.Palette.brand)
				friend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				friend.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				ui._selector(line, tr("FRIEND_SEND"), ui.Glyph.PEOPLE, false, service.request.bind("invite", person.code, "", ui.room_code))
		else:
			_person(ui, person)
	if inviting and available == 0 and not service.api.active:
		ui._label(panel, tr("FRIEND_NONE"), Design.SHELL_META_SIZE)
	elif service.friends.is_empty() and not service.api.active and ui._data_error.is_empty():
		Sections.banner(ui, "FRIEND_EMPTY", "FRIEND_FIRST", Art.ROOM)

func _search(ui) -> void:
	if ui.members.search.length() == 12:
		ui.members.request("search", ui.members.search)
	else:
		ui.members.status = "FRIEND_HINT"
		ui.members.found = ""
		ui._render(false)

func _copy(ui, code: String) -> void:
	DisplayServer.clipboard_set(code)
	ui.members.status = "SHELL_COPIED"
	ui._render(false)

func _friend_name(person: Dictionary) -> String:
	for key in ["nickname", "name"]:
		var value := str(person.get(key, "")).strip_edges()
		if not value.is_empty():
			return value
	return str(person.code)

func _person(ui, person: Dictionary) -> void:
	var panel = ui._card(ui._body)
	var row = ui._line(panel)
	row.add_child(ui._icon(Art.portrait(1 + posmod(str(person.code).hash(), 5)), Color.WHITE, 46))
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	var status := tr("FRIEND_" + str(person.state).to_upper())
	var display := _friend_name(person)
	var has_name: bool = display != person.code
	var title = ui._single_line(details, display if has_name else status, ui.Palette.brand)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
	title.add_theme_font_override("font", ui._bold)
	ui._label(details, status if has_name else str(person.code), Design.SHELL_META_SIZE)
	var actions = panel
	if person.state == "received":
		ui._selector(actions, tr("FRIEND_ACCEPT"), ui.Glyph.PEOPLE, false, ui.members.request.bind("accept", person.code))
	if not person.room.is_empty():
		ui._selector(actions, tr("LOBBY_JOIN") + " · " + person.room, ui.Glyph.KEY, false, ui._send.bind("join", person.room))
	ui._selector(actions, tr("FRIEND_DECLINE" if person.state == "received" else "FRIEND_REMOVE"), ui.Glyph.REMOVE, false, ui.members.request.bind("remove", person.code))
