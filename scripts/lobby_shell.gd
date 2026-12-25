extends PanelContainer

signal requested(kind: String, options: Dictionary)
signal start_requested(fill_with_bots: bool)
signal practice_requested(deck: int, speed: String, mode: String)
signal account_requested
signal data_requested(kind: String)
signal room_left

const Design = preload("res://scripts/table_theme.gd")
const LobbyTheme = preload("res://scripts/lobby_theme.gd")
const Palette = LobbyTheme.Palette
const InterfaceIcons = preload("res://assets/lobby/interface.svg")
const GameIcons = preload("res://assets/lobby/game-icons.svg")
const BrandFont = preload("res://assets/Fraunces.ttf")
const Aces = preload("res://assets/lobby/hero-aces.svg")
const IconChoicePill = preload("res://scenes/ui/components/IconChoicePill.gd")
const IconContrast = preload("res://scenes/ui/components/IconContrast.gd")
const AdAction = preload("res://scenes/ui/components/GameActionButton.gd")
const BetStepper = preload("res://scenes/ui/components/BetStepper.gd")
enum Glyph { AVATAR, COIN, BOT, RANK, PEOPLE, CARDS, BOOK, GEAR, GLOBE, LOCK,
	CLOCK, BOLT, THROW, TRANSFER, CROWN, ADJACENT, PLAY, ENTER, EYE, REFRESH, KEY, TICKET, ANY }
const HeroArt = preload("res://assets/qiz-qalasi.jpg")
const TabIcons := [
	preload("res://assets/lobby/club.svg"), preload("res://assets/lobby/heart.svg"),
	preload("res://assets/lobby/spade.svg"), preload("res://assets/lobby/diamond.svg"),
]
const TabKeys := ["SHELL_PROFILE", "SHELL_OPEN", "SHELL_PRIVATE", "SHELL_CREATE"]
const Fees := BetStepper.TIERS
const PreferencesPath := "user://lobby.cfg"

enum Tab { PROFILE, OPEN, PRIVATE, CREATE }

var tab := Tab.PROFILE
var page := ""
var room_code := ""
var vibration := true
var _settings := {"players": 2, "deck": 36, "speed": "normal", "mode": "podkidnoy",
	"throw": "all", "entry": 0}
var _expanded_filter := ""
var _filters := {"mode": "", "players": 0, "entry": -1}
var _room_type := "public_create"
var _room := {}
var _profile := {}
const Style = preload("res://scripts/member_style.gd")
var members := preload("res://scripts/member_service.gd").new()
var pages := preload("res://scenes/ui/components/MemberPages.gd").new()
var rewards := preload("res://scripts/rewarded_ads.gd").new()
var _profile_uid := ""
var _checking_reward := false
var _chip_balance := -1
var _tables: Array = []
var _loading := false
var _data_error := ""
var _room_error := ""
var _weekly := true
var _copied := false
var _nickname := ""
var _layout := VBoxContainer.new()
var _header := HBoxContainer.new()
var _nav := HBoxContainer.new()
var _content := MarginContainer.new()
var _bar_insets: Array[PanelContainer] = []
var _bold: FontVariation
var _game_glyphs := {}
var _scroll := ScrollContainer.new()
var _body := VBoxContainer.new()
var _footer := VBoxContainer.new()
var _balance := Label.new()
var _name := Button.new()
var _join_code := ""
var _code_error: Label
var _starting_room := false
var _waiting := ""

func _ready() -> void:
	add_child(members)
	members.changed.connect(_member_changed)
	members.refresh_profile.connect(_member_refresh)
	add_child(rewards)
	rewards.changed.connect(_reward_changed)
	rewards.refresh_requested.connect(_refresh_reward)
	_load_preferences()
	_bold = LobbyTheme.embolden(ThemeDB.fallback_font)
	theme = _make_theme()
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(_layout)
	_layout.add_theme_constant_override("separation", 0)
	_add_bar(_header, SIDE_BOTTOM)
	_build_header()
	_layout.add_child(_scroll)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.follow_focus = true
	_scroll.add_child(_content)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(_body)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", Design.LOBBY_PADDING)
	_add_bar(_footer, SIDE_TOP)
	_footer.add_theme_constant_override("separation", Design.LOBBY_GAP)
	_add_bar(_nav, SIDE_TOP)
	_nav.add_theme_constant_override("separation", Design.LOBBY_GAP)
	_nickname = GuestIdentity.nickname
	resized.connect(_fit_width)
	_fit_width()
	select_tab(Tab.PROFILE, false)

func open() -> void:
	show()
	_room.clear()
	_starting_room = false
	_waiting = ""
	_room_error = ""
	room_code = ""
	select_tab(tab)
	refresh_balance()

func refresh_balance() -> void:
	if is_visible_in_tree() and tab != Tab.OPEN and page != "economy":
		data_requested.emit("profile")

func _member_refresh() -> void:
	if tab == Tab.OPEN and is_visible_in_tree():
		_fetch_tables()
	else:
		_request_data("profile")

func _member_changed() -> void:
	if page in ["friends", "design"] or (tab == Tab.PRIVATE and not _room.is_empty()):
		_render(false)

func identity_changed(nickname: String) -> void:
	if nickname != _nickname or _profile_uid != GuestIdentity.uid:
		_profile_uid = GuestIdentity.uid
		_checking_reward = false
		members.reset()
		rewards.reset()
		_profile.clear()
		_chip_balance = -1
		_tables.clear()
	elif GuestIdentity.provider == "google":
		members.restore()
	_nickname = nickname
	_update_header()
	if tab == Tab.OPEN:
		_fetch_tables()
	elif page == "economy":
		_request_data("profile")
	else:
		refresh_balance()

func select_tab(next: int, fetch := true) -> void:
	_checking_reward = false
	tab = next
	_expanded_filter = ""
	page = ""
	_data_error = ""
	_room_error = ""
	_render_nav()
	_render()
	_scroll.set_deferred("scroll_vertical", 0)
	if tab == Tab.OPEN and fetch and _waiting.is_empty():
		_fetch_tables()

func show_room(view: Dictionary) -> void:
	_waiting = ""
	_starting_room = false
	var first_view := _room.is_empty()
	_room = view
	if first_view:
		_copied = false
		room_code = str(view.room_code)
		select_tab(Tab.PRIVATE, false)
		if view.host:
			members.request("list")
	elif tab == Tab.PRIVATE:
		_render(false)
	show()

func show_waiting(key: String) -> void:
	_waiting = key
	_render_nav()
	_render(false)

func show_error(key: String) -> void:
	_starting_room = false
	_room_error = key
	_render(false)

func accept_data(view: Dictionary) -> void:
	_loading = false
	_data_error = ""
	_chip_balance = int(view.get("balance", _chip_balance))
	if view.has("tables"):
		_tables = view.tables
	else:
		_profile = view
		Style.update(view)
		rewards.update_profile(view.get("rewarded_ad"))
		if _checking_reward and page == "economy" and is_visible_in_tree():
			_checking_reward = false
			rewards.watch()
	_update_header()
	if tab in [Tab.OPEN, Tab.CREATE] or page in ["economy", "design", "friends"]:
		_render(false)

func reject_data(key: String) -> void:
	_checking_reward = false
	_loading = false
	_data_error = key
	if tab == Tab.OPEN or page in ["economy", "design", "friends"]:
		_render(false)

func _add_bar(content: Control, edge: Side) -> void:
	var bar := PanelContainer.new()
	var surface := LobbyTheme.box(Palette.chrome if edge == SIDE_BOTTOM else Palette.panel, 0, LobbyTheme.BAR_PADDING)
	surface.border_color = Palette.divider
	surface.set_border_width(edge, 1)
	bar.add_theme_stylebox_override("panel", surface)
	bar.add_child(content)
	_layout.add_child(bar)
	_bar_insets.append(bar)

func _fit_width() -> void:
	var inset := Design.LOBBY_PADDING + roundi(maxf(0, size.x - Design.SHELL_MAX_WIDTH) / 2)
	for side in ["left", "right"]:
		_content.add_theme_constant_override("margin_" + side, inset)
	for side in ["top", "bottom"]:
		_content.add_theme_constant_override("margin_" + side,
			Design.LOBBY_GAP if tab == Tab.CREATE else Design.LOBBY_PADDING)
	for bar in _bar_insets:
		var surface := bar.get_theme_stylebox("panel")
		surface.set_content_margin(SIDE_LEFT, inset)
		surface.set_content_margin(SIDE_RIGHT, inset)

func _build_header() -> void:
	_header.add_theme_constant_override("separation", Design.LOBBY_GAP)
	var avatar := _button(_header, "", func(): account_requested.emit())
	_set_icon(avatar, _glyph(Glyph.AVATAR))
	avatar.custom_minimum_size.x = Design.LOBBY_CONTROL_HEIGHT
	avatar.accessibility_name = tr("ACCOUNT")
	for state in ["normal", "hover", "pressed"]:
		var frame := LobbyTheme.card()
		frame.set_corner_radius_all(LobbyTheme.CHIP_RADIUS)
		frame.bg_color = Palette.tint if state != "normal" else Palette.panel
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			frame.set_content_margin(side, LobbyTheme.CONTROL_PADDING)
		avatar.add_theme_stylebox_override(state, frame)
	_header.add_child(_name)
	_name.flat = true
	_name.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
	_name.add_theme_font_override("font", _bold)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.pressed.connect(func(): account_requested.emit())
	var pill := PanelContainer.new()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", LobbyTheme.box(Palette.tint, LobbyTheme.CHIP_RADIUS, 4))
	_header.add_child(pill)
	var row := _line(pill)
	row.add_child(_icon(_glyph(Glyph.COIN), Color.WHITE))
	_balance.add_theme_color_override("font_color", Palette.ink)
	_balance.add_theme_font_override("font", _bold)
	_balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_balance)
	var plus := _button(row, "+", _show_page.bind("economy"), true)
	for state in ["normal", "hover", "pressed"]:
		plus.add_theme_stylebox_override(state, LobbyTheme.gradient_box(
			Palette.accent, Palette.deep if state == "normal" else Palette.bevel,
			LobbyTheme.BADGE_SIZE / 2, Design.LOBBY_GAP, true))
	plus.custom_minimum_size = Vector2.ONE * LobbyTheme.BADGE_SIZE
	plus.custom_minimum_size.y = LobbyTheme.BADGE_SIZE
	plus.accessibility_name = tr("ECONOMY_TITLE")
	_update_header()

func _update_header() -> void:
	_name.text = _nickname if not _nickname.is_empty() else tr("SHELL_GUEST")
	if Style.vip():
		_set_icon(_name, _glyph(Glyph.CROWN), LobbyTheme.SMALL_ICON, Palette.deep)
	else:
		_name.icon = null
	_balance.text = _amount(maxi(_chip_balance, 0))
	_balance.add_theme_color_override("font_color", Palette.ink if _chip_balance >= 0 else Palette.nav)
	_balance.accessibility_name = tr("LOBBY_CHIPS") if _chip_balance >= 0 else tr("SHELL_BALANCE_PENDING")
	_balance.tooltip_text = tr("LOBBY_CHIPS") if _chip_balance >= 0 else tr("SHELL_BALANCE_PENDING")


func _render_nav() -> void:
	_clear(_nav)
	for i in TabKeys.size():
		var button := _button(_nav, tr(TabKeys[i]), select_tab.bind(i))
		button.toggle_mode = true
		button.disabled = not _waiting.is_empty()
		button.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
		var active := i == tab
		var ink: Color = Palette.accent if active else Palette.nav
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var fill: Color = Palette.tint if active or state == "hover" else Palette.panel
			button.add_theme_stylebox_override(state, LobbyTheme.box(fill, LobbyTheme.CARD_RADIUS, 6))
		for color in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(color, ink)
		if active:
			button.add_theme_font_override("font", _bold)
		button.set_pressed_no_signal(active)
		button.custom_minimum_size.y = Design.SHELL_NAV_HEIGHT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		_set_icon(button, TabIcons[i])
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tint_icon(button, ink)

func _render(reset_scroll := true) -> void:
	_fit_width()
	_body.add_theme_constant_override("separation", Design.LOBBY_PADDING)
	var previous := _scroll.scroll_vertical
	_clear(_body)
	_clear(_footer)
	_footer.get_parent().hide()
	if not _waiting.is_empty():
		_title(_body, "ONLINE")
		_label(_body, tr(_waiting))
		_button(_body, tr("CANCEL"), func(): room_left.emit())
		return
	if not _room_error.is_empty():
		_label(_body, tr(_room_error), Design.SHELL_META_SIZE, Palette.accent)
	match tab:
		Tab.PROFILE: _build_profile()
		Tab.OPEN: _build_open()
		Tab.PRIVATE: _build_private()
		Tab.CREATE: _build_configurator()
	_scroll.set_deferred("scroll_vertical", 0 if reset_scroll else previous)

func _build_profile() -> void:
	if not page.is_empty():
		if page in ["economy", "friends", "design"]:
			_selector(_body, tr("SHELL_PROFILE"), Glyph.AVATAR, false, _show_page.bind(""))
		else:
			_button(_body, "‹  " + tr("SHELL_PROFILE"), _show_page.bind(""))
		match page:
			"economy": _build_economy()
			"friends": pages.friends(self)
			"design": pages.store(self)
			"rules":
				_title(_body, "SHELL_RULES")
				_label(_body, tr("MATCH_RULES_BODY"))
			"settings": _build_settings()
		return
	_section_header("Paqon Durak", TabIcons[0], BrandFont)
	var backing := PanelContainer.new()
	var glow := LobbyTheme.box(Palette.deep, LobbyTheme.CARD_RADIUS)
	glow.shadow_color = Palette.glow
	glow.shadow_size = 12
	glow.shadow_offset = Vector2(0, 4)
	backing.add_theme_stylebox_override("panel", glow)
	_body.add_child(backing)
	var hero := PanelContainer.new()
	hero.custom_minimum_size.y = Design.SHELL_HERO_HEIGHT
	hero.add_theme_stylebox_override("panel", LobbyTheme.gradient_box(
		Palette.bright, Palette.deep, LobbyTheme.CARD_RADIUS, Design.LOBBY_PADDING))
	backing.add_child(hero)
	var content := _line(hero)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", Design.LOBBY_GAP)
	content.add_child(column)
	_label(column, tr("SHELL_QUICK"), Design.SHELL_SECTION_SIZE + 4, Palette.panel, _bold)
	_label(column, tr("SHELL_QUICK_INFO"), Design.SHELL_META_SIZE, Palette.panel)
	var play := _button(column, tr("SHELL_START"), _quick_match, true)
	play.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	play.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	_set_icon(play, _glyph(Glyph.PLAY), LobbyTheme.SMALL_ICON, Palette.panel)
	play.add_theme_stylebox_override("normal", LobbyTheme.gradient_box(
		Color(Palette.bevel, 0.50), Color(Palette.bevel, 0.72), LobbyTheme.CHIP_RADIUS, Design.LOBBY_GAP, true))
	var art := _icon(Aces, Color.WHITE, LobbyTheme.ART_WIDTH)
	content.add_child(art)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", Design.LOBBY_GAP)
	grid.add_theme_constant_override("v_separation", Design.LOBBY_GAP)
	_body.add_child(grid)
	_tile(grid, "PRACTICE", _glyph(Glyph.BOT), _practice)
	_tile(grid, "ECONOMY_TITLE", _glyph(Glyph.RANK), _show_page.bind("economy"))
	_tile(grid, "SHELL_FRIENDS", _glyph(Glyph.PEOPLE), _show_page.bind("friends"))
	_tile(grid, "SHELL_DESIGN", _glyph(Glyph.CARDS), _show_page.bind("design"))
	_tile(grid, "SHELL_RULES", _glyph(Glyph.BOOK), _show_page.bind("rules"))
	_tile(grid, "SHELL_SETTINGS", _glyph(Glyph.GEAR), _show_page.bind("settings"))

func _build_open() -> void:
	var title_row := _section_header(tr("SHELL_OPEN_TITLE"), TabIcons[1])
	var refresh := _button(title_row, "", _fetch_tables)
	_set_icon(refresh, _glyph(Glyph.REFRESH))
	refresh.accessibility_name = tr("SHELL_REFRESH")
	refresh.tooltip_text = tr("SHELL_REFRESH")
	refresh.custom_minimum_size = Vector2.ONE * LobbyTheme.BADGE_SIZE
	for state in ["normal", "hover", "pressed", "disabled"]:
		refresh.add_theme_stylebox_override(state, LobbyTheme.raised(
			Palette.panel if state == "normal" else Palette.tint, LobbyTheme.CHIP_RADIUS))
	refresh.disabled = _loading
	var filter_card := _card(_body)
	var mode := _line(filter_card)
	_selector(mode, tr("SHELL_ANY"), Glyph.ANY, _filters.mode == "", _filter.bind("mode", ""))
	_selector(mode, tr("PODKIDNOY"), Glyph.THROW, _filters.mode == "podkidnoy", _filter.bind("mode", "podkidnoy"))
	_selector(mode, tr("TRANSFER_SHORT"), Glyph.TRANSFER, _filters.mode == "perevodnoy", _filter.bind("mode", "perevodnoy"))
	var filters := _line(filter_card)
	_filter_choices(filters, filter_card, "players", Glyph.PEOPLE,
		[0, 2, 3, 4, 5, 6], [tr("SHELL_ALL_PLAYERS"), "2", "3", "4", "5", "6"])
	_filter_choices(filters, filter_card, "entry", Glyph.COIN,
		[-1] + Fees, [tr("SHELL_BET") + " · " + tr("SHELL_ANY")] + _fee_labels())
	var throw_rules := _line(filter_card)
	_selector(throw_rules, tr("SHELL_ANY"), Glyph.ANY, _filters.get("throw", "") == "", _filter.bind("throw", ""))
	_selector(throw_rules, tr("LOBBY_NEIGHBORS"), Glyph.ADJACENT,
		_filters.get("throw", "") == "neighbors", _filter.bind("throw", "neighbors"))
	_selector(throw_rules, tr("LOBBY_ALL"), Glyph.CROWN,
		_filters.get("throw", "") == "all", _filter.bind("throw", "all"))
	if _loading and _tables.is_empty():
		_label(_body, tr("SHELL_TABLES_LOADING"))
	elif not _data_error.is_empty():
		_label(_body, tr(_data_error), Design.SHELL_BODY_SIZE, Palette.accent)
	var shown := 0
	for table: Dictionary in _tables:
		var options: Dictionary = table.options
		if _filters.mode != "" and _filters.mode != options.mode:
			continue
		if _filters.get("throw", "") != "" and _filters.throw != options.throw:
			continue
		if _filters.players != 0 and _filters.players != int(options.players):
			continue
		if _filters.entry >= 0 and _filters.entry != int(options.entry):
			continue
		shown += 1
		_room_item(table)
	if shown == 0 and not _loading:
		if _data_error.is_empty():
			_label(_body, tr("SHELL_NO_TABLES"))
		_room_item({"host": tr("SHELL_ROOM_PREVIEW"), "occupied": 2,
			"options": {"entry": 100, "players": 4, "deck": 36, "mode": "podkidnoy", "throw": "all"}}, true)

func _room_item(table: Dictionary, example := false) -> void:
	var options: Dictionary = table.options
	var panel := _card(_body)
	var row := _line(panel)
	_badge(row, _glyph(Glyph.AVATAR))
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	var host := _label(details, str(table.host), Design.SHELL_BODY_SIZE, Palette.brand, _bold)
	host.autowrap_mode = TextServer.AUTOWRAP_OFF
	host.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label(details, "%s · %s" % [_mode_name(options.mode), _throw_name(options.throw)], Design.SHELL_META_SIZE)
	var join := _button(row, tr("LOBBY_JOIN"), _send.bind("public_join", str(table.get("id", ""))), true)
	_set_icon(join, _glyph(Glyph.ENTER), LobbyTheme.SMALL_ICON,
		Palette.nav if example else Palette.panel)
	if example:
		join.add_theme_color_override("icon_disabled_color", Color.WHITE)
	join.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	join.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	join.disabled = example
	var specs := _line(panel)
	_stat(specs, _amount(int(options.entry)), Glyph.COIN, Palette.gold_tint, Palette.gold_ink)
	_stat(specs, str(options.deck), Glyph.CARDS, Palette.tint, Palette.brand)
	var seats := _line(specs)
	seats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seats.alignment = BoxContainer.ALIGNMENT_END
	var dots := HBoxContainer.new()
	dots.alignment = BoxContainer.ALIGNMENT_END
	seats.add_child(dots)
	for i in int(options.players):
		_single_line(dots, "●" if i < int(table.occupied) else "○", Palette.accent)
	_single_line(seats, "%d/%d" % [int(table.occupied), int(options.players)], Palette.muted)

func _build_private() -> void:
	_section_header(tr("SHELL_PRIVATE_TITLE"), TabIcons[2])
	if not _room.is_empty():
		_build_room()
		return
	var join := _card(_body)
	_emblem_title(join, tr("SHELL_JOIN_CODE"), Glyph.KEY, Palette.tint)
	_code_field(join)
	var join_actions := _line(join)
	var enter := _button(join_actions, tr("LOBBY_JOIN"), _submit_code.bind("join"), true)
	enter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_icon(enter, _glyph(Glyph.ENTER), LobbyTheme.SMALL_ICON, Palette.panel)
	var watch := _button(join_actions, tr("LOBBY_WATCH"), _submit_code.bind("watch"))
	watch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_icon(watch, _glyph(Glyph.EYE), LobbyTheme.SMALL_ICON, Palette.accent)
	_code_error = _label(join, "", Design.SHELL_META_SIZE, Palette.accent)
	_code_error.hide()
	var create := _card(_body)
	_emblem_title(create, tr("LOBBY_CREATE"), Glyph.TICKET, Palette.gold_tint)
	_label(create, tr("SHELL_PRIVATE_HINT"), Design.SHELL_META_SIZE)
	_set_icon(_button(create, tr("SHELL_SETUP_ROOM"), _configure_private, true),
		_glyph(Glyph.TICKET), LobbyTheme.SMALL_ICON, Palette.panel)

func _build_room() -> void:
	var panel := _card(_body)
	_label(panel, tr("LOBBY_CODE"), Design.SHELL_META_SIZE)
	_label(panel, room_code, Design.SHELL_TITLE_SIZE, Palette.accent, _bold)
	_button(panel, tr("SHELL_COPIED" if _copied else "LOBBY_COPY"), func():
		DisplayServer.clipboard_set(room_code)
		_copied = true
		_render(false))
	var options: Dictionary = _room.options
	_label(panel, _match_summary(options))
	_label(panel, "%s %s  ·  %s" % [_amount(int(options.entry)), tr("LOBBY_CHIPS"),
		_throw_name(options.throw)], Design.SHELL_META_SIZE)
	var occupied := 0
	for i in _room.occupied.size():
		var filled: bool = _room.occupied[i]
		occupied += int(filled)
		var status := "YOU" if i == int(_room.seat) else ("LOBBY_OCCUPIED" if filled else "LOBBY_EMPTY")
		_label(_body, "%s  ·  %s" % [tr("LOBBY_SEAT") % (i + 1), tr(status)])
	if _room.host:
		if occupied < 2:
			_label(_body, tr("SHELL_WAIT_FOR_PLAYER"), Design.SHELL_META_SIZE, Palette.muted)
		_button(_body, tr("SHELL_START"), _start_private.bind(false), true).disabled = occupied < 2 or _starting_room
		if occupied < _room.occupied.size():
			_button(_body, tr("LOBBY_BOTS"), _start_private.bind(true)).disabled = occupied < 2 or _starting_room
	else:
		_label(_body, tr("LOBBY_WAIT_HOST"))
	_button(_body, tr("EXIT"), func(): room_left.emit())
	if _room.host and occupied < _room.occupied.size():
		pages.friends(self, true)

func _start_private(bots: bool) -> void:
	_room_error = ""
	_starting_room = true
	_render(false)
	start_requested.emit(bots)

func _build_configurator() -> void:
	_body.add_theme_constant_override("separation", Design.LOBBY_GAP)
	var room_types := _line(_body)
	_selector(room_types, tr("LOBBY_PUBLIC"), Glyph.GLOBE, _room_type == "public_create", _change_room_type.bind("public_create"), true)
	_selector(room_types, tr("LOBBY_PRIVATE"), Glyph.LOCK, _room_type == "create", _change_room_type.bind("create"), true)
	_selector(room_types, tr("SHELL_TRAINING_SHORT"), Glyph.BOT, _room_type == "practice", _change_room_type.bind("practice"), true)
	var form := _card(_body)
	form.get_parent().get_theme_stylebox("panel").set_content_margin_all(Design.LOBBY_GAP)
	var local := _room_type == "practice"
	if not local:
		_bet_selector(form)
		var players := _line(form)
		for count in range(2, 7):
			_selector(players, str(count), Glyph.PEOPLE, _settings.players == count, _change.bind("players", count))
	var speed := _line(form)
	_selector(speed, tr("NORMAL") % 18, Glyph.CLOCK, _settings.speed == "normal", _change.bind("speed", "normal"))
	_selector(speed, tr("FAST") % 12, Glyph.BOLT, _settings.speed == "fast", _change.bind("speed", "fast"))
	var mode := _line(form)
	_selector(mode, tr("PODKIDNOY"), Glyph.THROW, _settings.mode == "podkidnoy", _change.bind("mode", "podkidnoy"))
	_selector(mode, tr("TRANSFER_SHORT"), Glyph.TRANSFER, _settings.mode == "perevodnoy", _change.bind("mode", "perevodnoy"))
	if not local:
		var rules := _line(form)
		_selector(rules, tr("LOBBY_ALL"), Glyph.CROWN, _settings.throw == "all", _change.bind("throw", "all"))
		_selector(rules, tr("LOBBY_NEIGHBORS"), Glyph.ADJACENT, _settings.throw == "neighbors", _change.bind("throw", "neighbors"))
	var decks := _line(form)
	var locked: bool = not local and _settings.players >= 4
	var small := _selector(decks, tr("SHELL_CARD_COUNT") % 24, Glyph.LOCK if locked else Glyph.CARDS,
		_settings.deck == 24 and not locked, _change.bind("deck", 24))
	small.disabled = locked
	small.tooltip_text = tr("SHELL_24_LIMIT") if locked else ""
	_selector(decks, tr("SHELL_CARD_COUNT") % 36, Glyph.CARDS,
		_settings.deck == 36 if local else _online_options().deck == 36, _change.bind("deck", 36))
	if local:
		_selector(decks, tr("SHELL_CARD_COUNT") % 52, Glyph.CARDS, _settings.deck == 52, _change.bind("deck", 52))
	if locked:
		_label(form, tr("SHELL_24_LIMIT"), Design.SHELL_META_SIZE)
	_footer.get_parent().show()
	var start := _button(_footer, tr("SHELL_START"), _launch, true)
	_set_icon(start, _glyph(Glyph.PLAY), LobbyTheme.SMALL_ICON, Palette.panel)
	if not local and _chip_balance >= 0 and _settings.entry > _chip_balance:
		start.disabled = true
		_label(form, tr("SHELL_LOW_BALANCE"), Design.SHELL_META_SIZE, Palette.muted)

func _bet_selector(form: Container) -> void:
	var stepper := BetStepper.new()
	stepper.set_state(_settings.entry, _chip_balance)
	stepper.value_changed.connect(func(amount: int): _change("entry", amount))
	form.add_child(stepper)

func _build_economy() -> void:
	_emblem_title(_body, tr("ECONOMY_TITLE"), Glyph.RANK, Palette.tint)
	if not _data_error.is_empty():
		_label(_body, tr(_data_error), Design.SHELL_BODY_SIZE, Palette.accent)
		_selector(_body, tr("ECONOMY_RETRY"), Glyph.REFRESH, false, _request_data.bind("profile"))
	if _profile.is_empty():
		if _loading:
			_label(_body, tr("SHELL_TABLES_LOADING"))
		return
	var panel := _card(_body)
	_emblem_title(panel, "%s %s" % [_amount(int(_profile.balance)), tr("LOBBY_CHIPS")], Glyph.COIN, Palette.gold_tint)
	var label := tr("ECONOMY_CLAIMED") if _profile.daily_claimed else tr("ECONOMY_BONUS") % int(_profile.daily_chips)
	var bonus := _selector(panel, label, Glyph.COIN, false, _request_data.bind("bonus"))
	bonus.disabled = _profile.daily_claimed or _loading
	_build_reward(panel)
	var filters := _line(_body)
	_selector(filters, tr("ECONOMY_WEEKLY"), Glyph.CLOCK, _weekly, _rank_period.bind(true))
	_selector(filters, tr("ECONOMY_OVERALL"), Glyph.CROWN, not _weekly, _rank_period.bind(false))
	var ranks: Array = _profile.weekly if _weekly else _profile.overall
	if ranks.is_empty():
		_label(_body, tr("ECONOMY_EMPTY"))
	for i in ranks.size():
		var rank: Dictionary = ranks[i]
		_label(_card(_body), "%d. %s  ·  %s" % [i + 1, rank.name, tr("ECONOMY_WINS") % int(rank.wins)])

func _check_reward() -> void:
	if not _loading and not rewards.busy():
		_checking_reward = true
		_request_data("profile")

func _reward_changed() -> void:
	if page in ["economy", "settings"]:
		_render(false)

func _refresh_reward() -> void:
	if is_visible_in_tree() and not _loading and tab != Tab.OPEN:
		data_requested.emit("profile")

func _build_reward(panel: Container) -> void:
	var offer := rewards.offer
	if offer.is_empty():
		return
	var label := tr("AD_WATCH") % _amount(int(offer.chips))
	if rewards.busy() or rewards.at_limit() or _loading or not _data_error.is_empty():
		_selector(panel, label, Glyph.LOCK, false, _check_reward).disabled = true
	else:
		var button := AdAction.new()
		button.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
		button.set_content(label, _glyph(Glyph.PLAY))
		panel.add_child(button)
		button.caption.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
		button.pressed.connect(_check_reward)
	var remaining := maxi(0, int(offer.limit) - int(offer.used))
	var text := tr("AD_LIMIT") if rewards.at_limit() else tr("AD_REMAINING") % [remaining, int(offer.limit)]
	_label(panel, text, Design.SHELL_META_SIZE)
	if not rewards.status.is_empty():
		_label(panel, tr(rewards.status), Design.SHELL_META_SIZE, Palette.deep)

func _build_settings() -> void:
	if rewards.privacy_required():
		_selector(_body, tr("AD_PRIVACY"), Glyph.LOCK, false, rewards.plugin.privacyOptions)

	_title(_body, "SHELL_SETTINGS")
	_toggle("SHELL_SOUND", not AudioServer.is_bus_mute(0), func(enabled: bool):
		AudioServer.set_bus_mute(0, not enabled)
		save_preferences())
	_toggle("SHELL_VIBRATION", vibration, func(enabled: bool):
		vibration = enabled
		save_preferences())
	_stat(_section("SHELL_LANGUAGE"), "Azərbaycan dili", Glyph.GLOBE, Palette.tint, Palette.brand)

func _quick_match() -> void:
	if not _room.is_empty():
		select_tab(Tab.PRIVATE, false)
		return
	var options := {"players": 2, "deck": 36, "speed": "normal", "mode": "podkidnoy",
		"throw": "all", "entry": 0, "quick": true}
	requested.emit("public", options)

func _practice() -> void:
	if not _room.is_empty():
		select_tab(Tab.PRIVATE, false)
		return
	practice_requested.emit(int(_settings.deck), str(_settings.speed), str(_settings.mode))

func _configure_private() -> void:
	_room_type = "create"
	_room_error = ""
	select_tab(Tab.CREATE, false)

func _submit_code(kind: String) -> void:
	var code := _join_code.strip_edges().to_upper()
	if code.length() != 6:
		_code_error.text = tr("LOBBY_INVALID_CODE")
		_code_error.show()
		return
	_send(kind, code)

func _launch() -> void:
	if _room_type == "practice":
		_practice()
	elif _room_type == "public_create":
		_send("public_create")
	else:
		_send(_room_type)

func _send(kind: String, code := "", quick := false) -> void:
	if not _room.is_empty():
		select_tab(Tab.PRIVATE, false)
		return
	var options := _online_options()
	options.code = code
	if quick:
		options.entry = 0
		options.quick = true
	requested.emit(kind, options)

func _online_options() -> Dictionary:
	var options := _settings.duplicate()
	if options.deck == 52 or options.deck == 24 and options.players >= 4:
		options.deck = 36
	return options

func _show_page(next: String) -> void:
	_checking_reward = false
	tab = Tab.PROFILE
	page = next
	_data_error = ""
	_render_nav()
	_render()
	if page in ["economy", "design", "friends"]:
		pages.confirming = ""
		members.status = ""
		_request_data("profile")
	if page == "friends":
		members.request("list")
	elif page == "design":
		members.restore()

func _request_data(kind: String) -> void:
	_loading = true
	_data_error = ""
	_render(false)
	data_requested.emit(kind)

func _fetch_tables() -> void:
	_request_data("tables")

func _rank_period(weekly: bool) -> void:
	_weekly = weekly
	_render(false)

func _filter(key: String, value: Variant) -> void:
	_expanded_filter = ""
	_filters[key] = value
	_render(false)

func _change(key: String, value: Variant) -> void:
	_settings[key] = value
	if _room_type != "practice" and _settings.players >= 4 and _settings.deck == 24:
		_settings.deck = 36
	save_preferences()
	_render(false)

func _change_room_type(kind: String) -> void:
	_room_type = kind
	_room_error = ""
	_render(false)

func _match_summary(options: Dictionary) -> String:
	return "%s  ·  %s  ·  %s" % [_mode_name(options.mode), tr("SHELL_CARD_COUNT") % int(options.deck),
		tr("SHELL_SECONDS") % (12 if options.speed == "fast" else 18)]

func _mode_name(mode: String) -> String:
	return tr("TRANSFER_SHORT" if mode == "perevodnoy" else "PODKIDNOY")

func _throw_name(rule: String) -> String:
	return tr("LOBBY_NEIGHBORS" if rule == "neighbors" else "LOBBY_ALL")

func _fee_labels() -> Array:
	var labels := []
	for amount in Fees:
		labels.append("%s %s" % [_amount(amount), tr("LOBBY_CHIPS")])
	return labels

func _amount(value: int) -> String:
	var digits := str(value)
	for i in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, " ")
	return digits

func _toggle(key: String, enabled: bool, action: Callable) -> void:
	var toggle := CheckButton.new()
	toggle.text = tr(key)
	toggle.button_pressed = enabled
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		toggle.add_theme_stylebox_override(state, LobbyTheme.card())
	toggle.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
	toggle.toggled.connect(action)
	_body.add_child(toggle)

func _section(key: String, parent: Container = null) -> HBoxContainer:
	var group := _card(_body) if parent == null else VBoxContainer.new()
	if parent:
		group.add_theme_constant_override("separation", Design.LOBBY_GAP)
		parent.add_child(group)
	_label(group, tr(key), Design.SHELL_BODY_SIZE, Palette.ink, _bold)
	return _line(group)

func _line(parent: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.LOBBY_GAP)
	parent.add_child(row)
	return row

func _card(parent: Container) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", LobbyTheme.card())
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", Design.LOBBY_GAP)
	panel.add_child(column)
	return column

func _catalog_item(texture: Texture2D, title: String, caption: String) -> void:
	var column := _card(_body)
	var item := TextureRect.new()
	item.texture = texture
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.custom_minimum_size.y = Design.SHELL_TILE_HEIGHT
	column.add_child(item)
	_label(column, title, Design.SHELL_SECTION_SIZE)
	_label(column, caption, Design.SHELL_META_SIZE, Palette.muted)

func _title(parent: Container, key: String) -> void:
	_label(parent, tr(key), Design.SHELL_TITLE_SIZE, Palette.ink, _bold)

func _label(parent: Container, text: String, font_size := Design.SHELL_BODY_SIZE,
		color: Color = Palette.muted, type: Font = null) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if type or font_size == Design.SHELL_SECTION_SIZE:
		label.add_theme_font_override("font", type if type else _bold)
	parent.add_child(label)
	return label

func _button(parent: Container, text: String, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
	button.pressed.connect(action)
	parent.add_child(button)
	if primary:
		_style_primary(button)
	return button

func _style_primary(button: Button) -> void:
	button.add_theme_font_override("font", _bold)
	button.add_theme_font_size_override("font_size", Design.SHELL_SECTION_SIZE)
	button.add_theme_stylebox_override("normal", LobbyTheme.gradient_box(
		Palette.accent, Palette.deep, LobbyTheme.CONTROL_RADIUS, Design.LOBBY_GAP, true))
	button.add_theme_stylebox_override("hover", LobbyTheme.gradient_box(
		Palette.accent, Palette.bevel, LobbyTheme.CONTROL_RADIUS, Design.LOBBY_GAP, true))
	button.add_theme_stylebox_override("pressed", LobbyTheme.raised(Palette.deep, LobbyTheme.CONTROL_RADIUS))
	var glow := LobbyTheme.box(Color.TRANSPARENT, LobbyTheme.CONTROL_RADIUS)
	glow.shadow_color = Palette.glow
	glow.shadow_size = Design.LOBBY_GAP
	glow.shadow_offset = Vector2(0, 3)
	button.draw.connect(func():
		if not button.disabled:
			button.draw_style_box(glow, Rect2(Vector2.ZERO, button.size)))
	for color in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
		button.add_theme_color_override(color, Palette.panel)

func _tile(parent: Container, key: String, icon: Texture2D, action: Callable) -> void:
	var button := _button(parent, "", action)
	button.accessibility_name = tr(key)
	button.custom_minimum_size.y = Design.SHELL_TILE_HEIGHT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "hover", "pressed"]:
		var surface := LobbyTheme.card()
		if state != "normal":
			surface.border_color = Palette.accent
		button.add_theme_stylebox_override(state, surface)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", Design.LOBBY_GAP)
	button.add_child(column)
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2.ONE * LobbyTheme.BADGE_SIZE
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", LobbyTheme.box(Palette.tint, LobbyTheme.CHIP_RADIUS))
	column.add_child(badge)
	badge.add_child(_icon(icon, Color.WHITE))
	var caption := _label(column, tr(key), Design.SHELL_BODY_SIZE, Palette.ink, _bold)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _section_header(title: String, icon: Texture2D, font: Font = null) -> HBoxContainer:
	var row := _line(_body)
	row.custom_minimum_size.y = LobbyTheme.BADGE_SIZE
	_badge(row, icon, Palette.tint, LobbyTheme.SMALL_ICON, 32, Palette.accent)
	var label := _label(row, title, 26 if font else Design.SHELL_SECTION_SIZE, Palette.brand, font if font else _bold)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row

func _emblem_title(parent: Container, title: String, glyph: int, fill: Color) -> void:
	var row := _line(parent)
	_badge(row, _glyph(glyph), fill)
	var caption := _label(row, title, Design.SHELL_SECTION_SIZE, Palette.brand, _bold)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _badge(parent: Container, texture: Texture2D, fill: Color = Palette.tint,
		extent := Design.SHELL_ICON_SIZE, diameter := LobbyTheme.BADGE_SIZE, tint := Color.WHITE) -> void:
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2.ONE * diameter
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", LobbyTheme.box(fill, LobbyTheme.CHIP_RADIUS))
	parent.add_child(badge)
	badge.add_child(_icon(texture, tint, extent))

func _glyph(glyph: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = GameIcons
	texture.region = Rect2(Vector2(glyph % 8, floori(glyph / 8.0)) * 48 + Vector2(8, 8), Vector2.ONE * 32)
	texture.filter_clip = true
	return texture

func _stat(parent: Container, value: String, glyph: int, fill: Color, ink: Color) -> void:
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", LobbyTheme.box(fill, LobbyTheme.CHIP_RADIUS, LobbyTheme.CONTROL_PADDING))
	parent.add_child(badge)
	var row := _line(badge)
	row.add_child(_icon(_glyph(glyph), Color.WHITE, LobbyTheme.SMALL_ICON))
	_single_line(row, value, ink).add_theme_font_override("font", _bold)

func _single_line(parent: Container, value: String, ink: Color) -> Label:
	var label := _label(parent, value, Design.SHELL_META_SIZE, ink)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

func _filter_choices(row: Container, parent: Container, key: String, glyph: int,
		values: Array, labels: Array) -> void:
	var selected := values.find(_filters[key])
	var expanded := _expanded_filter == key
	_selector(row, labels[selected], glyph, expanded or selected > 0, func():
		_expanded_filter = "" if expanded else key
		_render(false))
	if not expanded:
		return
	var grid := GridContainer.new()
	grid.columns = 2
	for axis in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(axis, Design.LOBBY_GAP)
	parent.add_child(grid)
	for i in values.size():
		_selector(grid, labels[i], glyph, i == selected, _filter.bind(key, values[i]))

func _selector(parent: Container, title: String, glyph: int, active: bool, action: Callable, stacked := false) -> Button:
	var button := IconChoicePill.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.toggle_mode = true
	button.add_theme_font_override("font", _bold)
	button.set_choice(title, _glyph(glyph), active, stacked, true)
	button.pressed.connect(action)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if tab == Tab.CREATE and not stacked:
		button.custom_minimum_size.y = LobbyTheme.BADGE_SIZE
	parent.add_child(button)
	return button

func _code_field(parent: Container) -> void:
	var strip := Control.new()
	strip.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
	parent.add_child(strip)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Menlo", "Roboto Mono", "Droid Sans Mono", "monospace"])
	mono.font_weight = 700
	var tracking := FontVariation.new()
	tracking.base_font = mono
	var code := LineEdit.new()
	code.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	code.accessibility_name = tr("LOBBY_CODE")
	code.max_length = 6
	code.text = _join_code
	code.placeholder_text = "······"
	code.add_theme_font_override("font", tracking)
	code.add_theme_font_size_override("font_size", LobbyTheme.CODE_SIZE)
	code.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	code.add_theme_color_override("font_color", Palette.brand)
	strip.add_child(code)
	var update_spacing := func():
		var step := floori(strip.size.x / code.max_length)
		var width := mono.get_char_size(65, LobbyTheme.CODE_SIZE).x
		tracking.spacing_glyph = maxi(0, step - roundi(width))
		var style := StyleBoxEmpty.new()
		style.set_content_margin(SIDE_LEFT, (step - width) / 2.0)
		code.add_theme_stylebox_override("normal", style)
		strip.queue_redraw()
	strip.resized.connect(update_spacing)
	strip.draw.connect(func():
		var step := floori(strip.size.x / code.max_length)
		var slot := LobbyTheme.raised(Palette.chrome, LobbyTheme.CONTROL_RADIUS)
		for index in code.max_length:
			strip.draw_style_box(slot, Rect2(index * step + 2, 2, step - 4, strip.size.y - 4)))
	code.text_changed.connect(func(value: String):
		var caret := code.caret_column
		_join_code = value.to_upper().left(code.max_length)
		if code.text != _join_code:
			code.text = _join_code
			code.caret_column = caret
		if is_instance_valid(_code_error):
			_code_error.hide())
	code.text_submitted.connect(func(_value: String): _submit_code("join"))

func _interface_icon(column: int, row: int) -> AtlasTexture:
	var icon := AtlasTexture.new()
	icon.atlas = InterfaceIcons
	icon.region = Rect2(column * 48, row * 48, 48 if column < 3 else 24, 48)
	icon.filter_clip = true
	return icon

func _icon(texture: Texture2D, tint: Color, extent := Design.SHELL_ICON_SIZE) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * extent
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.modulate = tint
	return icon

func _tint_icon(button: Button, tint: Color) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_color_override("icon_" + state + "_color", tint)

func _fit_icon(icon: Texture2D, extent: int) -> Texture2D:
	var key := [icon.atlas, icon.region, extent] if icon is AtlasTexture else [icon, extent]
	if not _game_glyphs.has(key):
		var image := icon.get_image()
		image.resize(extent, extent, Image.INTERPOLATE_LANCZOS)
		_game_glyphs[key] = ImageTexture.create_from_image(image)
	return _game_glyphs[key]

func _set_icon(button: Button, icon: Texture2D, extent := Design.SHELL_ICON_SIZE,
		ink := Color.TRANSPARENT) -> void:
	var fitted := _fit_icon(icon, extent)
	button.icon = fitted if ink.a == 0.0 else IconContrast.tinted(fitted, ink)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if not button.text.is_empty() else HORIZONTAL_ALIGNMENT_CENTER

func _inset(parent: MarginContainer, padding: int) -> void:
	for side in ["top", "left", "bottom", "right"]:
		parent.add_theme_constant_override("margin_" + side, padding)

func _clear(parent: Container) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _make_theme() -> Theme:
	var skin := Theme.new()
	skin.default_font_size = Design.SHELL_BODY_SIZE
	for type in ["Button", "LineEdit", "CheckButton", "PopupMenu", "Label"]:
		for color in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			skin.set_color(color, type, Palette.ink)
		skin.set_color("font_disabled_color", type, Palette.nav)
		skin.set_color("font_hover_pressed_color", type, Palette.ink)
	for type in ["Button", "LineEdit"]:
		for state in ["normal", "hover", "pressed", "disabled", "read_only"]:
			var fill: Color = Palette.tint if state in ["hover", "pressed"] else Palette.option
			if type == "LineEdit":
				fill = Palette.chrome
			var box := LobbyTheme.box(fill, LobbyTheme.CONTROL_RADIUS)
			box.set_content_margin(SIDE_LEFT, Design.LOBBY_GAP)
			box.set_content_margin(SIDE_RIGHT, Design.LOBBY_GAP)
			box.set_content_margin(SIDE_TOP, Design.LOBBY_GAP)
			box.set_content_margin(SIDE_BOTTOM, Design.LOBBY_GAP)
			if type == "LineEdit":
				box.set_border_width_all(1)
				box.border_color = Palette.edge
			skin.set_stylebox(state, type, box)
		var focus := LobbyTheme.box(Color.TRANSPARENT, LobbyTheme.CONTROL_RADIUS)
		focus.set_border_width_all(2)
		focus.border_color = Palette.accent
		skin.set_stylebox("focus", type, focus)
	var scrollbar := LobbyTheme.box(Palette.quiet, Design.LOBBY_GAP)
	scrollbar.set_content_margin(SIDE_LEFT, Design.HUD_ICON_GAP)
	scrollbar.set_content_margin(SIDE_RIGHT, Design.HUD_ICON_GAP)
	skin.set_stylebox("scroll", "VScrollBar", LobbyTheme.box(Palette.divider, Design.LOBBY_GAP))
	skin.set_stylebox("grabber", "VScrollBar", scrollbar)
	skin.set_stylebox("grabber_highlight", "VScrollBar", scrollbar)
	skin.set_stylebox("grabber_pressed", "VScrollBar", scrollbar)
	var slider := LobbyTheme.box(Palette.quiet, Design.LOBBY_GAP)
	slider.set_content_margin(SIDE_TOP, LobbyTheme.CONTROL_PADDING)
	slider.set_content_margin(SIDE_BOTTOM, LobbyTheme.CONTROL_PADDING)
	skin.set_stylebox("scroll", "HScrollBar", LobbyTheme.box(Palette.divider, Design.LOBBY_GAP))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		skin.set_stylebox(state, "HScrollBar", slider)
	skin.set_stylebox("panel", "PopupMenu", LobbyTheme.card())
	skin.set_stylebox("hover", "PopupMenu", LobbyTheme.box(Palette.tint, LobbyTheme.CONTROL_RADIUS))
	skin.set_color("font_placeholder_color", "LineEdit", Palette.muted)
	skin.set_color("caret_color", "LineEdit", Palette.accent)
	skin.set_color("font_hover_color", "PopupMenu", Palette.deep)
	skin.set_color("font_separator_color", "PopupMenu", Palette.muted)
	skin.set_color("font_accelerator_color", "PopupMenu", Palette.muted)
	skin.set_icon("checked", "CheckButton", LobbyTheme.switch_icon(true))
	skin.set_icon("unchecked", "CheckButton", LobbyTheme.switch_icon(false))
	return skin

func _load_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(PreferencesPath) != OK:
		return
	_settings.players = clampi(int(config.get_value("table", "players", 2)), 2, 6)
	_settings.deck = int(config.get_value("table", "deck", 36))
	if _settings.deck not in [24, 36, 52]:
		_settings.deck = 36
	_settings.entry = int(config.get_value("table", "entry", 0))
	if not Fees.has(_settings.entry):
		_settings.entry = 0
	_settings.speed = "fast" if config.get_value("table", "speed", "normal") == "fast" else "normal"
	_settings.mode = "perevodnoy" if config.get_value("table", "mode", "podkidnoy") == "perevodnoy" else "podkidnoy"
	_settings.throw = "neighbors" if config.get_value("table", "throw", "all") == "neighbors" else "all"
	vibration = bool(config.get_value("app", "vibration", true))
	AudioServer.set_bus_mute(0, bool(config.get_value("app", "mute", false)))

func save_preferences() -> void:
	var config := ConfigFile.new()
	for key in _settings:
		config.set_value("table", key, _settings[key])
	config.set_value("app", "vibration", vibration)
	config.set_value("app", "mute", AudioServer.is_bus_mute(0))
	config.save(PreferencesPath)
