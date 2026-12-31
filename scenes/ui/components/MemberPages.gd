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
const FriendList = preload("res://scenes/ui/components/FriendList.gd")
var friend_list: FriendList
var stickers := preload("res://scenes/ui/components/StickerShop.gd").new()
var _covers := {}
var _cover_host: Control
var _warming := false
var section := "vip"
var confirming := ""
var exchange_amount := 1
var slot := "scene"
var confirmed_cost := 0

func store(ui) -> void:
	ui._body.add_theme_constant_override("separation", Design.LOBBY_GAP)
	ui.TableStyle.heading(ui, tr("SHELL_DESIGN"), ui._glyph(ui.Glyph.CROWN))
	Tile.tabs(ui, section, _tab)
	_message(ui)
	if ui._profile.get("shop", {}).get("disabled", false):
		Tile.note(ui, tr("SHOP_EMPTY"), Tile.E.muted)
		ui._selector(ui._body, tr("SHOP_REFRESH"), ui.Glyph.REFRESH, false, _refresh.bind(ui))
		return
	if ui._profile.is_empty() and (ui._loading or not ui._data_error.is_empty()):
		if not ui._loading:
			ui._selector(ui._body, tr("ECONOMY_RETRY"), ui.Glyph.REFRESH, false, ui._request_data.bind("shop_refresh"))
		return
	_cover_host = ui._body.get_child(-1)
	_cover_host.tree_exited.connect(_release_covers, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	_cover_host.visibility_changed.connect(_release_covers, CONNECT_DEFERRED)
	if not _warming and _covers.size() < stickers.S.PACKS.size():
		_warm_covers(ui.get_tree())
	if section == "stickers":
		stickers.render(ui, self)
		return
	var entry = ui._selector(ui._body, tr("SHOP_STICKERS"), ui.Glyph.CARDS, false, _tab.bind(ui, "stickers"))
	entry.glyph.texture = preload("res://assets/stickers/baku_0.webp")
	entry.glyph.material = null
	entry.glyph.custom_minimum_size = Vector2.ONE * Design.SHELL_SPACING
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

# Keep references across shop tab rebuilds so S.art() uses Godot's resource cache.
func _shop_visible() -> bool:
	return is_instance_valid(_cover_host) and _cover_host.is_visible_in_tree()

func _release_covers() -> void:
	if not _shop_visible():
		_covers.clear()

func _warm_covers(tree: SceneTree) -> void:
	_warming = true
	await tree.process_frame
	for pack in stickers.S.PACKS:
		if not _shop_visible():
			break
		if _covers.has(pack):
			continue
		var path := "res://assets/stickers/%s_0.webp" % pack.trim_prefix("sticker_")
		if ResourceLoader.has_cached(path):
			_covers[pack] = stickers.S.art(pack, 0)
			continue
		if ResourceLoader.load_threaded_request(path, "Texture2D") != OK:
			push_warning("Could not queue sticker cover " + path)
			continue
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await tree.process_frame
		# Always collect the pending request, even after leaving the shop.
		var texture := ResourceLoader.load_threaded_get(path)
		if not texture:
			push_warning("Could not load sticker cover " + path)
		elif _shop_visible():
			_covers[pack] = texture
	_warming = false

func _vip(ui) -> void:
	Tile.banner(ui, tr("VIP_TITLE"), Design.SHELL_TILE_HEIGHT)
	Tile.note(ui, tr("VIP_DAILY") + " · " + tr("VIP_REWARD") + "\n" + tr("VIP_STYLE"), ui.Emerald.text)
	if Style.vip():
		var date := Time.get_date_dict_from_unix_time(int(ui._profile.vip_until))
		Tile.note(ui, tr("VIP_ACTIVE") % [date.day, date.month, date.year], ui.Emerald.accent)
	else:
		Tile.note(ui, tr("VIP_RENEWS"), ui.Emerald.muted)

func _exchange_panel(ui) -> void:
	Tile.banner(ui, tr("DIAMOND_COUNT") % ui._amount(ui._diamond_balance), Design.SHELL_NAV_HEIGHT * 2)
	var panel = ui._card(ui._body)
	var rate := int(ui._profile.get("chips_per_diamond", 0))
	if rate <= 0:
		ui._selector(panel, tr("CANCEL"), ui.Glyph.BACK, false, _tab.bind(ui, section))
		return
	ui._label(panel, tr("DIAMOND_RATE") % ui._amount(rate), Design.SHELL_BODY_SIZE, ui.Emerald.accent, ui._bold)
	var row = ui._line(panel)
	for amount in [1, 5, 10, 50]:
		var choice = ui._selector(row, str(amount), ui.Glyph.ALMAZ, amount == exchange_amount, _choose.bind(ui, amount))
		choice.glyph.texture = ui.GemIcon
		choice.disabled = ui.members.api.active or amount > ui._diamond_balance
	var give := tr("DIAMOND_COUNT") % str(exchange_amount)
	var receive := tr("SHOP_COUNT") % ui._amount(exchange_amount * rate)
	var title := tr("DIAMOND_CONFIRM") % [give, receive]
	var button = ui._selector(panel, title, ui.Glyph.TRANSFER, true, _exchange.bind(ui))
	button.use_champagne()
	button.custom_minimum_size.y = Design.TOUCH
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
	stickers.selected = ""
	stickers.quote = 0
	section = key
	confirming = ""
	ui.members.status = ""
	ui._render()

func _refresh(ui) -> void:
	if GuestIdentity.provider != "google" or not ui.members.plugin:
		ui.members.status = "RESTORE_LOGIN" if GuestIdentity.provider != "google" else "RESTORE_PLAY"
		ui._render()
		return
	ui.members.status = ""
	ui.members.restore()
	ui._request_data("shop_refresh")

func _manage(ui) -> void:
	if OS.shell_open(MANAGE) != OK:
		ui.members.status = "SHOP_UNAVAILABLE"
		ui._render(false)

func _products(ui) -> void:
	var service = ui.members
	if GuestIdentity.provider != "google":
		ui._selector(ui._body, tr("GOOGLE_CONTINUE"), ui.Glyph.AVATAR, false, ui.account_requested.emit)
	var show_art: bool = service.status.is_empty() and ui._data_error.is_empty() and not ui._loading
	if section == "chips" and show_art and not service.prices.is_empty():
		Tile.banner(ui, "", Design.SHELL_NAV_HEIGHT * 2)
	var items := PLANS if section == "vip" else (GEMS if section == "diamonds" else PACKS)
	var parent = Tile.grid(ui._body) if section == "vip" else Tile.pack_list(ui)
	var pending: bool = service.is_checking_out or service.billing.active
	var missing := false
	for index in items.size():
		var key: String = items[index]
		var price := _price(ui, key)
		missing = missing or price.is_empty()
		var amount := 0 if section == "vip" else int(ui._profile.get("products", {}).get(key, key.get_slice("_", 1)))
		var title := tr("VIP_" + key.to_upper()) if section == "vip" else (
			tr("DIAMOND_COUNT" if section == "diamonds" else "SHOP_COUNT") % ui._amount(amount))
		Tile.product(ui, parent, key, title, price, index,
			not price.is_empty() and not pending and GuestIdentity.provider == "google")
	if pending and service.status != "SHOP_PENDING":
		ui._status_card(tr("SHOP_PENDING"), ui.Glyph.CLOCK)
	elif missing and not pending and not ui._loading:
		ui._label(ui._body, tr("SHOP_PRICE_HINT"))
	if section == "chips" and ui._diamond_balance >= 0 and int(ui._profile.get("chips_per_diamond", 0)) > 0:
		var button = ui._selector(ui._body, tr("DIAMOND_EXCHANGE"), ui.Glyph.ALMAZ, false, _exchange.bind(ui))
		button.use_champagne()
		button.glyph.texture = ui.GemIcon
		button.caption.add_theme_font_size_override("font_size", Design.SHELL_SECTION_SIZE)
		button.custom_minimum_size.y = Design.TOUCH
		button.name = "Exchange"
		button.disabled = ui.members.api.active or ui._diamond_balance < 1 or ui._loading

func _price(ui, key: String) -> String:
	if not ui._profile.get("products", {}).has("paqon_vip" if key in PLANS else key):
		return ""
	return str(ui.members.prices.get(key, ""))

func _message(ui) -> void:
	var key: String = ui.members.status if ui._data_error.is_empty() else ui._data_error
	if ui.page == "friends" and key == "MEMBER_WAIT" and ui.members.action == "list":
		return
	if not key.is_empty():
		var icon = {"RESTORE_LOGIN":ui.Glyph.AVATAR, "RESTORE_PLAY":ui.Glyph.LOCK,
			"SHELL_COPIED":ui.Glyph.COPY}.get(key, ui.Glyph.REFRESH)
		ui._status_card(tr(key), icon)

func _cosmetics(ui) -> void:
	var shop: Dictionary = ui._profile.get("shop", {})
	if not shop.has("items"):
		ui._selector(ui._body, tr("SHOP_REFRESH"), ui.Glyph.REFRESH, false, _refresh.bind(ui))
		return
	if GuestIdentity.provider != "google":
		ui._selector(ui._body, tr("GOOGLE_CONTINUE"), ui.Glyph.AVATAR, false, ui.account_requested.emit)
	var categories: Array = shop.get("categories", ["scene", "back", "frame"])
	if categories.is_empty():
		Tile.note(ui, tr("SHOP_EMPTY"), Tile.E.muted)
		ui._selector(ui._body, tr("ECONOMY_RETRY"), ui.Glyph.REFRESH, false, ui._request_data.bind("shop_refresh"))
		return
	if slot not in categories:
		slot = categories[0]
	var tabs = ui._line(ui._body)
	for type in categories:
		var glyph = {"scene":ui.Glyph.GLOBE, "back":ui.Glyph.CARDS, "frame":ui.Glyph.AVATAR}[type]
		var tab = ui._selector(tabs, tr("GALLERY_" + type.to_upper()), glyph, slot == type, _category.bind(ui, type))
		tab.name = "Category_" + type
	var grid := Tile.grid(ui._body)
	var current := Style.choice(slot)
	if slot != "frame":
		var title := tr("STYLE_BAKI" if slot == "scene" else "STYLE_INDIGO")
		Tile.style(ui, grid, slot, title, tr("STYLE_ACTIVE" if current.is_empty() else "STYLE_FREE"),
			ui.Glyph.CARDS, _equip.bind(ui, "reset", current), current.is_empty(), ui.members.api.active or current.is_empty())
	var order: Array = shop.get("order", [])
	if not shop.has("order"):
		for suffix in ["goygol", "seki", "istanbul", "venesiya", "star", "royal"]:
			order.append(slot + "_" + suffix)
	for key in order:
		if shop.items.has(key) and shop.items[key].slot == slot:
			_item(ui, grid, key, shop)

func _category(ui, value: String) -> void:
	slot = value
	confirming = ""
	ui._render()

func _item(ui, grid: Container, key: String, shop: Dictionary) -> void:
	var item: Dictionary = shop.items[key]
	var title := str(item.get("name", ""))
	if title.is_empty():
		title = tr("STYLE_" + key.get_slice("_", 1).to_upper())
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
		if item.has("regular"):
			var percent := floori(100.0 * (int(item.regular) - int(item.cost)) / int(item.regular))
			if percent > 0:
				title += " · −%d%%" % percent
		action = "buy" if confirming == key and confirmed_cost == int(item.cost) else "confirm"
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
		confirmed_cost = int(ui._profile.shop.items[item].cost)
		ui._render(false)
		return
	confirming = ""
	ui.members.request(action, "", item, "", confirmed_cost)

func update_friends(ui) -> bool:
	return friend_list != null and not ui.settings_page.opened and friend_list.refresh()

func friends(ui, inviting := false) -> void:
	var service = ui.members
	if inviting:
		_invite_list(ui)
	else:
		ui.TableStyle.heading(ui, tr("SHELL_FRIENDS"), ui._glyph(ui.Glyph.PEOPLE))
		_search_form(ui)
		_message(ui)
		if not service.friends.is_empty():
			friend_list = FriendList.new()
			ui._body.add_child(friend_list)
			friend_list.mount(ui)
		if service.friends.is_empty() and service.found.is_empty() and not service.api.active \
				and not ui._loading and ui._data_error.is_empty() and service.status in ["", "SHELL_COPIED"]:
			ui.TableStyle.scene(ui._body, Design.SHELL_HERO_HEIGHT)
			Sections.center_message(ui, tr("FRIEND_EMPTY"), tr("FRIEND_FIRST"))
	var refresh: Button = ui._button(ui._body, tr("FRIEND_REFRESH"), service.refresh_friends)
	refresh.custom_minimum_size.y = ui.LobbyTheme.MIN_TOUCH_DP
	ui._set_icon(refresh, ui._glyph(ui.Glyph.REFRESH), ui.LobbyTheme.SMALL_ICON)

func _search_form(ui) -> void:
	var service = ui.members
	var code := str(ui._profile.get("shop", {}).get("code", ""))
	if not code.is_empty():
		ui._selector(ui._body, tr("FRIEND_CODE") % code, ui.Glyph.COPY, false, _copy.bind(ui, code))
	var search: HBoxContainer = ui._line(ui._body)
	var field := LineEdit.new()
	field.placeholder_text = tr("FRIEND_HINT")
	field.accessibility_name = field.placeholder_text
	field.max_length = 12
	field.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
	field.text = service.search
	field.text_changed.connect(func(value: String): service.search = value.strip_edges().to_upper())
	field.text_submitted.connect(func(_value: String): _search(ui))
	ui.bind_keyboard(field)
	ui.TableStyle.code_field(field)
	field.add_theme_font_override("font", ui._bold)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.add_child(field)
	var find = ui._selector(search, tr("FRIEND_SEARCH"), ui.Glyph.SEARCH, false, _search.bind(ui))
	_fit_action(find)
	if not service.found.is_empty():
		var add = ui._selector(ui._body, tr("FRIEND_ADD") % service.found, ui.Glyph.PEOPLE,
			false, service.request.bind("request", service.found))
		add.use_champagne()

func _fit_action(button) -> void:
	button.use_champagne()
	button.size_flags_horizontal = Control.SIZE_FILL
	var caption: Label = button.caption
	var font := caption.get_theme_font("font")
	var width := font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption.get_theme_font_size("font_size")).x
	button.custom_minimum_size.x = ceilf(width) + button.glyph.custom_minimum_size.x + Design.LOBBY_PADDING * 2

func _invite_list(ui) -> void:
	var service = ui.members
	_message(ui)
	var accepted: Array = service.friends.filter(func(person): return person.state == "friend")
	if not accepted.is_empty():
		var panel = ui._card(ui._body)
		var invites := FriendList.new()
		panel.add_child(invites)
		invites.mount_invites(ui, accepted)
	elif not service.api.active and service.status.is_empty() and ui._data_error.is_empty():
		ui._label(ui._body, tr("FRIEND_NONE")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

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

func friend_portrait_id(code: String) -> int:
	return 1 + posmod(code.hash(), 5)

func friend_portrait(person: Dictionary) -> Texture2D:
	return Art.portrait(friend_portrait_id(str(person.code)))

func _identity(ui, row: HBoxContainer, person: Dictionary) -> Callable:
	var avatar := friend_portrait(person)
	var portrait: TextureRect = ui._icon(avatar, Color.WHITE, ui.LobbyTheme.MIN_TOUCH_DP)
	row.add_child(portrait)
	portrait.draw.connect(func():
		portrait.draw_arc(portrait.size * 0.5, portrait.size.x * 0.5, 0, TAU, 64, ui.Emerald.gold, 2, true))
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	var status := tr("FRIEND_" + str(person.state).to_upper())
	var display := _friend_name(person)
	var title = ui._single_line(details, display, ui.Emerald.text)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
	title.add_theme_font_override("font", ui._bold)
	var state = ui._label(details, status, Design.SHELL_META_SIZE)
	return func(item: Dictionary):
		portrait.texture = friend_portrait(item)
		title.text = _friend_name(item)
		state.text = tr("FRIEND_" + str(item.state).to_upper())
