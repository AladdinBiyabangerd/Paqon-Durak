extends RefCounted

const Style = preload("res://scripts/member_style.gd")
const Design = preload("res://scripts/table_theme.gd")
const PLANS := ["weekly", "monthly", "quarterly", "yearly"]
const PACKS := ["chips_5000", "chips_25000", "chips_100000"]
const MANAGE := "https://play.google.com/store/account/subscriptions?sku=paqon_vip&package=az.paqon.durak"
var section := "vip"
var confirming := ""

func store(ui) -> void:
	var tabs = ui._line(ui._body)
	for key in ["vip", "chips", "style"]:
		var icon = {"vip": ui.Glyph.CROWN, "chips": ui.Glyph.COIN, "style": ui.Glyph.CARDS}[key]
		ui._selector(tabs, tr("SHOP_" + key.to_upper()), icon, section == key, _tab.bind(ui, key))
	_message(ui)
	if section == "style":
		_cosmetics(ui)
		return
	var panel = ui._card(ui._body)
	if section == "vip":
		ui._emblem_title(panel, tr("VIP_TITLE"), ui.Glyph.CROWN, ui.Palette.tint)
		ui._label(panel, tr("VIP_PERKS"))
		if Style.vip():
			var date := Time.get_date_dict_from_unix_time(int(ui._profile.vip_until))
			ui._label(panel, tr("VIP_ACTIVE") % [date.day, date.month, date.year])
		else:
			ui._label(panel, tr("VIP_RENEWS"), Design.SHELL_META_SIZE, ui.Palette.deep)
	else:
		ui._emblem_title(panel, tr("SHOP_PACKS"), ui.Glyph.COIN, ui.Palette.gold_tint)
	if section != "vip" or not Style.vip():
		_products(ui, panel)
	if section == "vip":
		ui._selector(ui._body, tr("VIP_MANAGE"), ui.Glyph.GEAR, false, _manage.bind(ui))
	ui._selector(ui._body, tr("SHOP_REFRESH"), ui.Glyph.REFRESH, false, _refresh.bind(ui))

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
	for key in PLANS if section == "vip" else PACKS:
		var plan: bool = key in PLANS
		var title := tr("VIP_" + key.to_upper()) if plan else tr("SHOP_COUNT") % ui._amount(int(catalog.get(key, key.get_slice("_", 1))))
		var ready: bool = catalog.has("paqon_vip" if plan else key) and service.prices.has(key)
		if ready:
			title += "  ·  " + str(service.prices[key])
		var icon = ui.Glyph.CROWN if plan else ui.Glyph.COIN
		var button = ui._selector(panel, title, icon, false, service.buy.bind(key))
		button.disabled = not ready or service.billing.active or service.is_checking_out or GuestIdentity.provider != "google"
	if service.prices.is_empty() or catalog.is_empty():
		ui._label(panel, tr("SHOP_PRICE_HINT"), Design.SHELL_META_SIZE)

func _message(ui) -> void:
	var key: String = ui.members.status if ui._data_error.is_empty() else ui._data_error
	if not key.is_empty():
		ui._label(ui._body, tr(key), Design.SHELL_META_SIZE, ui.Palette.deep)

func _cosmetics(ui) -> void:
	var shop: Dictionary = ui._profile.get("shop", {})
	if shop.is_empty():
		ui._selector(ui._body, tr("SHOP_REFRESH"), ui.Glyph.REFRESH, false, _refresh.bind(ui))
		return
	for slot in ["back", "table", "frame"]:
		var panel = ui._card(ui._body)
		var glyph = {"back": ui.Glyph.CARDS, "table": ui.Glyph.PLAY, "frame": ui.Glyph.AVATAR}[slot]
		ui._emblem_title(panel, tr("STYLE_" + slot.to_upper()), glyph, ui.Palette.tint)
		for name in ["star", "royal"]:
			var key: String = slot + "_" + name
			if shop.items.has(key):
				_item(ui, panel, key, shop, glyph)

func _item(ui, panel, key: String, shop: Dictionary, glyph: int) -> void:
	var item: Dictionary = shop.items[key]
	var title := tr("STYLE_ROYAL" if item.vip else "STYLE_STAR")
	var active := Style.choice(item.slot) == key
	var action := "reset" if active else "equip"
	var locked: bool = item.vip and not Style.vip()
	if locked:
		title += " · VIP"
	elif not item.vip and not shop.owned.has(key):
		action = "buy" if confirming == key else "confirm"
		if action == "buy":
			title = tr("STYLE_CONFIRM")
		title += " · " + tr("SHOP_COUNT") % int(item.cost)
	else:
		title += " · " + tr("STYLE_RESET" if active else "STYLE_USE")
	var row = ui._line(panel)
	var preview := Control.new()
	preview.custom_minimum_size = Vector2.ONE * Design.LOBBY_CONTROL_HEIGHT
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.draw.connect(func(): Style.ornament(preview, preview.size / 2, Design.SHELL_ICON_SIZE, key))
	row.add_child(preview)
	var button = ui._selector(row, title, ui.Glyph.LOCK if locked else glyph, active, _equip.bind(ui, action, key))
	button.disabled = locked or ui.members.api.active or (action in ["buy", "confirm"] and ui._chip_balance < int(item.cost))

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
	ui._emblem_title(panel, tr("FRIEND_INVITE" if inviting else "SHELL_FRIENDS"), ui.Glyph.PEOPLE, ui.Palette.tint)
	if not inviting:
		var code := str(ui._profile.get("shop", {}).get("code", ""))
		if not code.is_empty():
			ui._selector(panel, tr("FRIEND_CODE") % code, ui.Glyph.KEY, false, _copy.bind(ui, code))
		var field := LineEdit.new()
		field.placeholder_text = tr("FRIEND_HINT")
		field.max_length = 12
		field.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
		field.text = service.search
		field.text_changed.connect(func(value: String): service.search = value.strip_edges().to_upper())
		field.text_submitted.connect(func(_value: String): _search(ui))
		panel.add_child(field)
		ui._selector(panel, tr("FRIEND_SEARCH"), ui.Glyph.EYE, false, _search.bind(ui))
		if not service.found.is_empty():
			ui._selector(panel, tr("FRIEND_ADD") % service.found, ui.Glyph.PEOPLE, false, service.request.bind("request", service.found))
	ui._selector(panel, tr("FRIEND_REFRESH"), ui.Glyph.REFRESH, false, service.request.bind("list"))
	_message(ui)
	for person in service.friends:
		if inviting:
			if person.state == "friend":
				ui._selector(panel, person.code, ui.Glyph.ENTER, false, service.request.bind("invite", person.code, "", ui.room_code))
		else:
			_person(ui, person)
	if service.friends.is_empty() and not service.api.active:
		ui._label(panel, tr("FRIEND_EMPTY"), Design.SHELL_META_SIZE)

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

func _person(ui, person: Dictionary) -> void:
	var panel = ui._card(ui._body)
	ui._emblem_title(panel, person.code, ui.Glyph.AVATAR, ui.Palette.tint)
	ui._label(panel, tr("FRIEND_" + str(person.state).to_upper()), Design.SHELL_META_SIZE)
	if person.state == "received":
		ui._selector(panel, tr("FRIEND_ACCEPT"), ui.Glyph.PEOPLE, false, ui.members.request.bind("accept", person.code))
	if not person.room.is_empty():
		ui._selector(panel, tr("LOBBY_JOIN") + " · " + person.room, ui.Glyph.PLAY, false, ui._send.bind("join", person.room))
	ui._selector(panel, tr("FRIEND_REMOVE"), ui.Glyph.LOCK, false, ui.members.request.bind("remove", person.code))
