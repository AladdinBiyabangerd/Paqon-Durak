extends RefCounted

const Tile = preload("res://scenes/ui/components/ShopTile.gd")
const Sections = preload("res://scenes/ui/components/LobbySections.gd")
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const Style = preload("res://scripts/member_style.gd")
const Design = preload("res://scripts/table_theme.gd")
const PLANS := ["weekly", "monthly", "quarterly", "yearly"]
const GEMS := ["diamonds_55", "diamonds_165", "diamonds_560", "diamonds_1900", "diamonds_6800"]
const PACKS := ["chips_5000", "chips_25000", "chips_100000"]
const MANAGE := "https://play.google.com/store/account/subscriptions?sku=paqon_vip&package=az.paqon.durak"
var section := "vip"
var confirming := ""
var exchange_amount := 1
var slot := "scene"

func store(ui) -> void:
	ui._body.add_theme_constant_override("separation", Design.LOBBY_GAP)
	ui._section_header(tr("SHELL_DESIGN"), ui._glyph(ui.Glyph.CROWN))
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
	if section == "chips" and confirming == "exchange":
		_exchange_panel(ui)
		return
	if section == "vip":
		_vip(ui)
	if section != "vip" or not Style.vip():
		_products(ui)
	if section == "vip":
		ui._selector(ui._body, tr("VIP_MANAGE"), ui.Glyph.GEAR, false, _manage.bind(ui))
	ui._selector(ui._body, tr("SHOP_REFRESH"), ui.Glyph.REFRESH, false, _refresh.bind(ui))

func _vip(ui) -> void:
	var panel = ui._card(ui._body)
	panel.get_parent().add_theme_stylebox_override("panel", ui.LobbyTheme.gradient_box(
		ui.Palette.brand, ui.Palette.deep, ui.LobbyTheme.CARD_RADIUS, Design.LOBBY_PADDING, false, true))
	var row = ui._line(panel)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	ui._label(column, tr("VIP_TITLE"), Design.SHELL_TITLE_SIZE, ui.Palette.panel, ui._bold)
	for perk in [["VIP_DAILY", ui.Glyph.COIN], ["VIP_REWARD", ui.Glyph.BOLT], ["VIP_STYLE", ui.Glyph.CARDS]]:
		var line = ui._line(column)
		var texture = ui._glyph(perk[1])
		if perk[1] != ui.Glyph.COIN:
			texture = ui.IconContrast.tinted(texture, ui.Palette.on_hero)
		line.add_child(ui._icon(texture, ui.Palette.panel, ui.LobbyTheme.SMALL_ICON))
		var label = ui._label(line, tr(perk[0]), Design.SHELL_META_SIZE, ui.Palette.panel)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(Art.illustration(Art.CROWN, Design.SHELL_TILE_HEIGHT))
	if Style.vip():
		var date := Time.get_date_dict_from_unix_time(int(ui._profile.vip_until))
		ui._label(panel, tr("VIP_ACTIVE") % [date.day, date.month, date.year], Design.SHELL_BODY_SIZE, ui.Palette.panel)
	else:
		ui._label(ui._body, tr("VIP_RENEWS"))

func _exchange_panel(ui) -> void:
	var panel = ui._card(ui._body)
	var rate := int(ui._profile.get("chips_per_diamond", 0))
	ui._emblem_title(panel, tr("DIAMOND_COUNT") % ui._amount(ui._diamond_balance), ui.Glyph.ALMAZ, ui.Palette.tint)
	if rate <= 0:
		ui._selector(panel, tr("CANCEL"), ui.Glyph.BACK, false, _tab.bind(ui, section))
		return
	ui._label(panel, tr("DIAMOND_RATE") % ui._amount(rate), Design.SHELL_META_SIZE, ui.Palette.muted)
	var row = ui._line(panel)
	for amount in [1, 5, 10, 50]:
		var choice = ui._selector(row, str(amount), ui.Glyph.ALMAZ, amount == exchange_amount, _choose.bind(ui, amount))
		choice.disabled = ui.members.api.active or amount > ui._diamond_balance
	var give := tr("DIAMOND_COUNT") % str(exchange_amount)
	var receive := tr("SHOP_COUNT") % ui._amount(exchange_amount * rate)
	var title := tr("DIAMOND_CONFIRM") % [give, receive]
	var button = ui._selector(panel, title, ui.Glyph.TRANSFER, true, _exchange.bind(ui))
	button.name = "Exchange"
	button.disabled = ui.members.api.active or exchange_amount > ui._diamond_balance or ui._loading
	ui._selector(ui._body, tr("CANCEL"), ui.Glyph.BACK, false, _tab.bind(ui, section))

func _choose(ui, amount: int) -> void:
	exchange_amount = amount
	ui._render(false)

func _exchange(ui) -> void:
	if confirming == "exchange":
		confirming = ""
		ui.members.exchange(exchange_amount)
	else:
		exchange_amount = 1
		confirming = "exchange"
		ui._render()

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

func _products(ui) -> void:
	var service = ui.members
	if GuestIdentity.provider != "google":
		ui._selector(ui._body, tr("GOOGLE_CONTINUE"), ui.Glyph.AVATAR, true, ui.account_requested.emit)
	var items := PLANS if section == "vip" else (GEMS if section == "diamonds" else PACKS)
	var parent = Tile.grid(ui._body) if section == "vip" else ui._body
	var pending: bool = service.is_checking_out or service.billing.active
	var missing := false
	for index in items.size():
		var key: String = items[index]
		var price := _price(ui, key)
		missing = missing or price.is_empty()
		var amount := 0 if section == "vip" else int(ui._profile.get("products", {}).get(key, key.get_slice("_", 1)))
		var title := tr("VIP_" + key.to_upper()) if section == "vip" else (
			tr("DIAMOND_COUNT" if section == "diamonds" else "SHOP_COUNT") % ui._amount(amount))
		Tile.product(ui, parent, key, title, price, "", index,
			not price.is_empty() and not pending and GuestIdentity.provider == "google")
	if pending and service.status != "SHOP_PENDING":
		ui._status_card(tr("SHOP_PENDING"), ui.Glyph.CLOCK)
	elif missing and not pending and not ui._loading:
		ui._label(ui._body, tr("SHOP_PRICE_HINT"))
	if section == "chips" and ui._diamond_balance >= 0 and int(ui._profile.get("chips_per_diamond", 0)) > 0:
		var button = ui._selector(ui._body, tr("DIAMOND_EXCHANGE"), ui.Glyph.ALMAZ, false, _exchange.bind(ui))
		button.name = "Exchange"
		button.disabled = ui.members.api.active or ui._diamond_balance < 1 or ui._loading

func _price(ui, key: String) -> String:
	if not ui._profile.get("products", {}).has("paqon_vip" if key in PLANS else key):
		return ""
	return str(ui.members.prices.get(key, ""))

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
	var tabs = ui._line(ui._body)
	for type in ["scene", "back", "frame"]:
		var glyph = {"scene":ui.Glyph.GLOBE, "back":ui.Glyph.CARDS, "frame":ui.Glyph.AVATAR}[type]
		var tab = ui._selector(tabs, tr("GALLERY_" + type.to_upper()), glyph, slot == type, _category.bind(ui, type))
		tab.name = "Category_" + type
	var grid := Tile.grid(ui._body)
	var current := Style.choice(slot)
	if slot != "frame":
		var title := tr("STYLE_BAKI" if slot == "scene" else "STYLE_INDIGO")
		Tile.style(ui, grid, slot, title, tr("STYLE_ACTIVE" if current.is_empty() else "STYLE_FREE"),
			ui.Glyph.CARDS, _equip.bind(ui, "reset", current), current.is_empty(), ui.members.api.active or current.is_empty())
	for suffix in ["goygol", "seki", "istanbul", "venesiya", "star", "royal"]:
		var key: String = slot + "_" + suffix
		if shop.items.has(key):
			_item(ui, grid, key, shop)

func _category(ui, value: String) -> void:
	slot = value
	confirming = ""
	ui._render()

func _item(ui, grid: Container, key: String, shop: Dictionary) -> void:
	var item: Dictionary = shop.items[key]
	var title := tr("STYLE_" + key.get_slice("_", 1).to_upper())
	var owned: bool = shop.owned.has(key)
	var active := Style.choice(item.slot) == key
	var service = ui.members
	var icon = ui.Glyph.AVATAR if slot == "frame" else ui.Glyph.CARDS
	var disabled: bool = service.api.active
	var action := "reset" if active else "equip"
	var label := tr("STYLE_RESET" if active else "STYLE_USE")
	if active and slot != "frame":
		label = tr("STYLE_ACTIVE")
		disabled = true
	elif item.vip and not Style.vip():
		label = "VIP"
		icon = ui.Glyph.LOCK
		disabled = true
	elif not item.vip and not owned:
		if int(item.cost) == 0:
			var price := _price(ui, key)
			disabled = price.is_empty() or service.billing.active or service.is_checking_out or GuestIdentity.provider != "google"
			Tile.style(ui, grid, key, title, "Google Play" if price.is_empty() else price, ui.Glyph.LOCK if disabled else icon,
				service.buy.bind(key), false, disabled)
			return
		icon = ui.Glyph.COIN
		action = "buy" if confirming == key else "confirm"
		label = tr("SHOP_COUNT") % ui._amount(int(item.cost))
		if action == "buy":
			label = tr("STYLE_CONFIRM") + " · " + label
		if ui._chip_balance < int(item.cost):
			disabled = true
			icon = ui.Glyph.LOCK
	Tile.style(ui, grid, key, title, label, icon, _equip.bind(ui, action, key), active or confirming == key, disabled)

func _equip(ui, action: String, item: String) -> void:
	if action == "confirm":
		confirming = item
		ui._render(false)
		return
	confirming = ""
	ui.members.request(action, "", item)

func friends(ui, inviting := false) -> void:
	var service = ui.members
	if not inviting:
		ui._section_header(tr("SHELL_FRIENDS"), ui._glyph(ui.Glyph.PEOPLE))
	var panel = ui._card(ui._body)
	var bar = panel if inviting else ui._line(panel)
	if not inviting:
		var code := str(ui._profile.get("shop", {}).get("code", ""))
		if not code.is_empty():
			ui._selector(bar, tr("FRIEND_CODE") % code, ui.Glyph.COPY, false, _copy.bind(ui, code))
		var field := LineEdit.new()
		field.placeholder_text = tr("FRIEND_HINT")
		field.max_length = 12
		field.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
		field.text = service.search
		field.text_changed.connect(func(value: String): service.search = value.strip_edges().to_upper())
		field.text_submitted.connect(func(_value: String): _search(ui))
		ui.bind_keyboard(field)
		var search = ui._line(panel)
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		field.size_flags_stretch_ratio = 2.0
		field.accessibility_name = tr("FRIEND_HINT")
		search.add_child(field)
		ui._selector(search, tr("FRIEND_SEARCH"), ui.Glyph.SEARCH, true, _search.bind(ui))
		if not service.found.is_empty():
			ui._selector(panel, tr("FRIEND_ADD") % service.found, ui.Glyph.PEOPLE, false, service.request.bind("request", service.found))
	var full_refresh: bool = inviting or bar.get_child_count() == 0
	var refresh = ui._button(bar, tr("FRIEND_REFRESH") if full_refresh else "", service.request.bind("list"))
	if full_refresh:
		refresh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
				ui._selector(line, tr("FRIEND_SEND"), ui.Glyph.PEOPLE, false, service.request.bind("invite", person.code, "", ui._room.get("match_id", ui.room_code)))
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
	var actions = ui._line(panel) if person.state == "received" or not person.room.is_empty() else panel
	if person.state == "received":
		ui._selector(actions, tr("FRIEND_ACCEPT"), ui.Glyph.PEOPLE, true, ui.members.request.bind("accept", person.code))
	if not person.room.is_empty():
		ui._selector(panel if person.state == "received" else actions, tr("LOBBY_JOIN"), ui.Glyph.ENTER, true, ui._send.bind("invite", person.room))
	ui._selector(actions, tr("FRIEND_DECLINE" if person.state == "received" else "FRIEND_REMOVE"), ui.Glyph.REMOVE, false, ui.members.request.bind("remove", person.code))
