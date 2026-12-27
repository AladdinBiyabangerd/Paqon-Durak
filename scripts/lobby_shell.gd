extends PanelContainer

const Motion = preload("res://scenes/ui/components/UiMotion.gd")
signal requested(kind: String, options: Dictionary)
signal practice_requested(deck: int, speed: String, mode: String)
signal account_requested
signal data_requested(kind: String)
signal room_left
signal queue_cancelled
signal cup_command(action: String, slots: Array)

const Design = preload("res://scripts/table_theme.gd")
const LobbyTheme = preload("res://scripts/lobby_theme.gd")
const Palette = LobbyTheme.Palette
const InterfaceIcons = preload("res://assets/lobby/interface.svg")
const GameIcons = preload("res://assets/lobby/game-icons.svg")
const BrandFont = preload("res://assets/Fraunces.ttf")
const AvatarRim = preload("res://scenes/ui/components/AvatarFrame.gd")
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const Sections = preload("res://scenes/ui/components/LobbySections.gd")
const IconChoicePill = preload("res://scenes/ui/components/IconChoicePill.gd")
const IconContrast = preload("res://scenes/ui/components/IconContrast.gd")
const AdAction = preload("res://scenes/ui/components/GameActionButton.gd")
const BetStepper = preload("res://scenes/ui/components/BetStepper.gd")
enum Glyph { AVATAR, COIN, BOT, RANK, PEOPLE, CARDS, BOOK, GEAR, GLOBE, LOCK,
	CLOCK, BOLT, THROW, TRANSFER, CROWN, ADJACENT, PLAY, ENTER, EYE, REFRESH, KEY, TICKET, ANY, HOME, BACK, AUDIO, VIBRATE, PLUS, COPY, EXIT, SEARCH, REMOVE, ALMAZ }
const HeroArt = preload("res://assets/qiz-qalasi.jpg")
const TabIcons := [
	preload("res://assets/lobby/club.svg"), preload("res://assets/lobby/heart.svg"),
	preload("res://assets/lobby/spade.svg"), preload("res://assets/lobby/diamond.svg"),
]
const Home = preload("res://scenes/ui/components/CasualHome.gd")
const TabKeys := ["SHELL_PROFILE", "SHELL_OPEN", "SHELL_CREATE", "SHELL_PRIVATE", "SHELL_FRIENDS"]
const Fees := BetStepper.TIERS
const LANGUAGES := {"az": "Azərbaycan", "en": "English", "ru": "Русский", "tr": "Türkçe"}
const PreferencesPath := "user://lobby.cfg"

enum Tab { PROFILE, OPEN, PRIVATE, CREATE }

var preferences_path := PreferencesPath
var tab := Tab.PROFILE
var page := ""
var _history: Array[Dictionary] = []
var room_code := ""
var vibration := true
var feedback := preload("res://scripts/game_feedback.gd").new()
var _settings := {"players": 2, "deck": 36, "speed": "normal", "mode": "podkidnoy",
	"throw": "all", "entry": 0}
var _advanced_table := false
var _show_filters := false
var _expanded_filter := ""
var _filters := {"mode": "", "players": 0, "entry": -1}
var _room_type := "public_create"
var _room := {}
var _profile := {}
const Style = preload("res://scripts/member_style.gd")
var members := preload("res://scripts/member_service.gd").new()
var cup_notice := ""
var cup := preload("res://scenes/ui/components/TournamentPage.gd").new()
var pages := preload("res://scenes/ui/components/MemberPages.gd").new()
var rewards := preload("res://scripts/rewarded_ads.gd").new()
var _profile_uid := ""
var _checking_reward := false
var _entry_tiers: Array = Fees
var _chip_balance := -1
var _diamond_balance := -1
var _tables: Array = []
var _auto_fill := false
var _next_tables_ms := 0
var _loading := false
var _data_error := ""
var _room_error := ""
var _weekly := true
var _show_invites := false
var portrait := preload("res://scripts/player_portrait.gd").new()
var profile_page := preload("res://scenes/ui/components/ProfilePage.gd").new()
var _nickname := ""
var _layout := VBoxContainer.new()
var _header := HBoxContainer.new()
var _keyboard_settings := false
var settings_page := preload("res://scenes/ui/components/SettingsPage.gd").new()
var motion_preference := false
var reduced_motion: bool:
	get: return motion_preference or Motion.system_reduced
	set(value):
		motion_preference = value
		Motion.reduced = value
var _pinned_code := VBoxContainer.new()
var _nav := HBoxContainer.new()
var _content := MarginContainer.new()
var _bar_insets: Array[PanelContainer] = []
var _bold: FontVariation
var _game_glyphs := {}
var _scroll := ScrollContainer.new()
var _keyboard_overlap := 0
var _scroll_before_keyboard := 0
var _editing_field: LineEdit
var _body := VBoxContainer.new()
var _footer := VBoxContainer.new()
var _balance := Label.new()
var _gems := Label.new()
var _name := Motion.TouchButton.new()
var _join_code := ""
var _code_error: Label
var _waiting := ""

func _ready() -> void:
	add_child(feedback)
	add_child(portrait)
	add_child(members)
	members.changed.connect(_member_changed)
	members.refresh_profile.connect(_member_refresh)
	add_child(rewards)
	rewards.changed.connect(_reward_changed)
	rewards.refresh_requested.connect(_refresh_reward)
	Motion.refresh_system()
	_load_preferences()
	_bold = LobbyTheme.embolden(ThemeDB.fallback_font)
	theme = _make_theme()
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(_layout)
	_layout.add_theme_constant_override("separation", 0)
	_add_bar(_header, SIDE_BOTTOM)
	_build_header()
	profile_page.setup(self)
	_add_bar(_pinned_code, SIDE_BOTTOM)
	_pinned_code.get_parent().hide()
	_pinned_code.hide()
	_layout.add_child(_scroll)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.follow_focus = true
	_scroll.add_child(_content)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(_body)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", Design.LOBBY_PADDING)
	_add_bar(_footer, SIDE_TOP)
	_footer.add_theme_constant_override("separation", Design.LOBBY_GAP)
	_add_bar(_nav, SIDE_TOP)
	_nav.add_theme_constant_override("separation", Design.LOBBY_GAP)
	_nickname = GuestIdentity.nickname
	resized.connect(_fit_width)
	get_viewport().size_changed.connect(_fit_width)
	get_viewport().size_changed.connect(_fit_touch_targets)
	add_child(settings_page)
	settings_page.setup(self)
	_fit_width()
	select_tab(Tab.PROFILE, false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		Motion.refresh_system()
		if settings_page.opened and settings_page.showing_notices:
			members.sync_notices()

func _refresh_open_tables() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused and _body.is_ancestor_of(focused):
		return
	if is_visible_in_tree() and not settings_page.opened \
			and not _loading and _waiting.is_empty() and _expanded_filter.is_empty() \
			and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_next_tables_ms = Time.get_ticks_msec() + 5000
		_loading = true
		data_requested.emit("tables")

func _process(_delta: float) -> void:
	if _auto_fill and tab == Tab.OPEN and Time.get_ticks_msec() >= _next_tables_ms:
		_refresh_open_tables()
	if not OS.has_feature("mobile"):
		return
	var field := get_viewport().gui_get_focus_owner() as LineEdit
	if not is_visible_in_tree() or not field or not _body.is_ancestor_of(field):
		_fit_keyboard(null, 0)
		return
	var keyboard := DisplayServer.virtual_keyboard_get_height()
	# The lobby uses canvas units. Android reports IME height in window pixels.
	var transform := get_window().get_stretch_transform() * _scroll.get_global_transform_with_canvas()
	var bottom := (transform * Vector2(0, _scroll.size.y)).y
	var top := get_window().size.y - keyboard
	var overlap := ceili(maxf(0, bottom - top) / transform.get_scale().y) if keyboard > 0 else 0
	_fit_keyboard(field, overlap)

func _fit_keyboard(field: LineEdit, overlap: int) -> void:
	if overlap == _keyboard_overlap and (overlap == 0 or field == _editing_field):
		return
	if _keyboard_overlap == 0:
		_scroll_before_keyboard = _scroll.scroll_vertical
	_keyboard_overlap = overlap
	_editing_field = field if overlap > 0 else null
	var padding := LobbyTheme.CONTROL_PADDING if tab == Tab.CREATE else Design.LOBBY_PADDING
	_content.add_theme_constant_override("margin_bottom", padding + overlap)
	if overlap == 0:
		_scroll.set_deferred("scroll_vertical", _scroll_before_keyboard)
		return
	# Wait for the MarginContainer to extend the scroll range before moving it.
	await get_tree().process_frame
	if not is_instance_valid(field) or field != _editing_field or overlap != _keyboard_overlap:
		return
	var pos := _scroll.get_global_transform().affine_inverse() * field.global_position
	var available := _scroll.size.y - overlap
	var actions := maxi(Design.LOBBY_CONTROL_HEIGHT, ceili(LobbyTheme.touch_minimum(get_window()).y)) + Design.LOBBY_PADDING
	var save := _body.find_child("SavePortrait", true, false) as Control
	if save:
		var button_at := _scroll.get_global_transform().affine_inverse() * save.global_position
		actions = ceili(button_at.y + save.size.y - pos.y - field.size.y) + Design.LOBBY_GAP
	var shift := minf(pos.y - Design.LOBBY_GAP, pos.y + field.size.y + actions - available)
	_scroll.scroll_vertical += ceili(maxf(0, shift))

func open() -> void:
	cup.event = {}
	settings_page.opened = false
	_layout.process_mode = Node.PROCESS_MODE_INHERIT
	_show_invites = false
	show()
	_room.clear()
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
		cup_notice = ""
		_profile.clear()
		_entry_tiers = Fees
		_chip_balance = -1
		_diamond_balance = -1
		_update_header()
		_tables.clear()
	elif GuestIdentity.provider == "google":
		members.restore()
	_nickname = nickname
	profile_page.dirty = false
	portrait.reset()
	profile_page.begin()
	if settings_page.opened:
		if settings_page.showing_notices:
			members.sync_notices()
		_render(false)
	if tab == Tab.OPEN:
		_fetch_tables()
	elif page == "economy":
		_request_data("profile")
	else:
		refresh_balance()

func select_tab(next: int, fetch := true) -> void:
	cup_notice = ""
	_history.clear()
	settings_page.opened = false
	_checking_reward = false
	tab = next
	_advanced_table = false
	_show_invites = false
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
	var first_view := _room.is_empty() or room_code != str(view.room_code)
	_room_error = ""
	_room = view
	if first_view:
		_show_invites = false
		room_code = str(view.room_code)
		select_tab(Tab.PRIVATE, false)
		if view.host:
			members.request("list")
	elif tab == Tab.PRIVATE:
		_render(false)
	show()

func show_cup(view: Dictionary, waiting := "") -> void:
	_history.clear()
	cup.event = view
	tab = Tab.PROFILE
	page = "tournament"
	_waiting = waiting
	show()
	_render_nav()
	_render()

func show_waiting(key: String) -> void:
	settings_page.opened = false
	if key == "ONLINE_RECONNECTING":
		_room.clear()
		room_code = ""
		_show_invites = false
	_waiting = key
	_render_nav()
	_render(false)

func show_error(key: String) -> void:
	_room_error = key
	_render(false)

func accept_data(view: Dictionary) -> void:
	_loading = false
	_data_error = ""
	var previous_balance := _chip_balance
	_chip_balance = int(view.get("balance", _chip_balance))
	if view.has("entry_tiers"):
		_entry_tiers = Fees.filter(func(fee): return fee == 0 or view.entry_tiers.has(fee) or view.entry_tiers.has(float(fee)))
		if _settings.entry not in _entry_tiers:
			_settings.entry = 0
		if _filters.entry not in _entry_tiers:
			_filters.entry = -1
	if view.has("tables"):
		_auto_fill = view.get("auto_fill", false)
		_next_tables_ms = Time.get_ticks_msec() + 5000
		_tables = view.tables
	else:
		_diamond_balance = int(view.get("diamonds", -1))
		_profile = view.duplicate()
		_profile.erase("portrait")
		if view.has("portrait") and not portrait.api.active:
			portrait.loaded = true
			portrait.apply(view.portrait)
		Style.update(view)
		rewards.update_profile(view.get("rewarded_ad"))
		if _checking_reward and page == "economy" and is_visible_in_tree():
			_checking_reward = false
			rewards.watch()
	_update_header()
	if previous_balance >= 0 and _chip_balance > previous_balance:
		Motion.pop(_balance)
	if settings_page.opened or tab in [Tab.OPEN, Tab.CREATE] or page in ["economy", "ranking", "design", "friends", "tournament"]:
		_render(false)

func reject_data(key: String) -> void:
	_checking_reward = false
	_loading = false
	_data_error = key
	if tab == Tab.OPEN or page in ["account", "economy", "ranking", "design", "friends", "tournament"]:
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
	var width := minf(size.x, get_viewport_rect().size.x)
	var inset := Design.LOBBY_PADDING + roundi(maxf(0, width - Design.SHELL_MAX_WIDTH) / 2)
	for side in ["left", "right"]:
		_content.add_theme_constant_override("margin_" + side, inset)
	for side in ["top", "bottom"]:
		var padding := LobbyTheme.CONTROL_PADDING if tab == Tab.CREATE else Design.LOBBY_PADDING
		_content.add_theme_constant_override("margin_" + side, padding + (_keyboard_overlap if side == "bottom" else 0))
	for bar in _bar_insets:
		var surface := bar.get_theme_stylebox("panel")
		surface.set_content_margin(SIDE_LEFT, inset)
		surface.set_content_margin(SIDE_RIGHT, inset)
	_fit_balance(width - 2 * inset)

func _build_header() -> void:
	_header.add_theme_constant_override("separation", LobbyTheme.CONTROL_PADDING * 2)
	var avatar := _button(_header, "", _show_page.bind("account"))
	_set_icon(avatar, Art.portrait(0), 46)
	avatar.custom_minimum_size.x = Design.LOBBY_CONTROL_HEIGHT
	avatar.accessibility_name = tr("ACCOUNT")
	AvatarRim.attach(avatar, 23)
	for state in ["normal", "hover", "pressed"]:
		var frame := LobbyTheme.card()
		frame.set_corner_radius_all(LobbyTheme.CHIP_RADIUS)
		frame.bg_color = Palette.tint if state != "normal" else Palette.panel
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			frame.set_content_margin(side, LobbyTheme.CONTROL_PADDING)
		avatar.add_theme_stylebox_override(state, frame)
	_header.add_child(_name)
	Motion.bind_button(_name)
	_name.flat = true
	_name.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_name.custom_minimum_size.x = Design.TOUCH
	_name.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
	_name.add_theme_font_override("font", _bold)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.pressed.connect(_tap_feedback)
	_name.pressed.connect(_show_page.bind("account"))
	_build_wallet()
	var settings := _button(_header, "", _build_settings)
	settings.name = "Settings"
	settings.gui_input.connect(func(event: InputEvent):
		if event.is_pressed():
			_keyboard_settings = event is InputEventKey or event is InputEventJoypadButton)
	var ring := LobbyTheme.box(Color.TRANSPARENT, LobbyTheme.CHIP_RADIUS)
	ring.set_border_width_all(2)
	ring.border_color = Palette.accent
	settings.add_theme_stylebox_override("focus", ring)
	settings.accessibility_name = tr("SHELL_SETTINGS")
	settings.custom_minimum_size = Vector2.ONE * LobbyTheme.BADGE_SIZE
	settings.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_set_icon(settings, _glyph(Glyph.GEAR), 26)
	settings.add_theme_stylebox_override("normal", LobbyTheme.raised(Palette.panel, 24))
	_update_header()

func _build_wallet() -> void:
	var pill := PanelContainer.new()
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var surface := LobbyTheme.raised(Palette.panel, LobbyTheme.CHIP_RADIUS, 0)
	surface.set_content_margin(SIDE_LEFT, LobbyTheme.BAR_PADDING)
	pill.add_theme_stylebox_override("panel", surface)
	_header.add_child(pill)
	var row := _line(pill)
	row.add_theme_constant_override("separation", LobbyTheme.CONTROL_PADDING)
	var amounts := VBoxContainer.new()
	amounts.add_theme_constant_override("separation", 0)
	amounts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(amounts)
	for label: Label in [_balance, _gems]:
		var line := _line(amounts)
		line.add_theme_constant_override("separation", LobbyTheme.CONTROL_PADDING)
		line.add_child(_icon(_glyph(Glyph.COIN if label == _balance else Glyph.ALMAZ), Palette.panel, LobbyTheme.SMALL_ICON))
		label.add_theme_font_override("font", _bold)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(label)
	var plus := _button(row, "", _show_page.bind("design", "chips"))
	plus.name = "BuyChips"
	plus.tooltip_text = tr("SHOP_PACKS")
	plus.accessibility_name = tr("SHOP_PACKS")
	_set_icon(plus, _glyph(Glyph.PLUS), LobbyTheme.SMALL_ICON, Palette.panel)
	for state in ["normal", "hover", "pressed"]:
		var disc := LobbyTheme.gradient_box(Palette.accent, Palette.deep if state == "normal" else Palette.bevel,
			LobbyTheme.SMALL_ICON, LobbyTheme.CONTROL_PADDING, true)
		# Inset the visible disc while keeping the full touch target.
		disc.set_expand_margin_all(-LobbyTheme.CONTROL_PADDING * 2)
		plus.add_theme_stylebox_override(state, disc)

func _update_header() -> void:
	_header.get_child(0).get_node("EquippedFrame").queue_redraw()
	var display: String = portrait.current.get("display_name","")
	var face: Texture2D = portrait.face
	if face:
		var avatar := _header.get_child(0) as Button
		if not avatar.has_meta("portrait") or avatar.get_meta("portrait") != face:
			avatar.set_meta("portrait", face)
			avatar.icon = _sized_texture(face, 46)
	_name.tooltip_text = _nickname
	_name.text = _nickname.trim_prefix("Paqon_") if not _nickname.is_empty() else tr("SHELL_GUEST")
	if not display.is_empty():
		_name.text = display
		_name.tooltip_text = display
	if Style.vip():
		_set_icon(_name, _glyph(Glyph.CROWN), LobbyTheme.SMALL_ICON, Palette.deep)
	else:
		_name.icon = null
	_gems.add_theme_color_override("font_color", Palette.deep if _diamond_balance >= 0 else Palette.muted)
	_gems.tooltip_text = tr("DIAMOND_COUNT") % _amount(_diamond_balance) if _diamond_balance >= 0 else tr("SHOP_DIAMONDS")
	_gems.accessibility_name = _gems.tooltip_text
	_fit_balance(_header.size.x)
	_balance.add_theme_color_override("font_color", Palette.ink if _chip_balance >= 0 else Palette.muted)
	_balance.tooltip_text = tr("SHOP_COUNT") % _amount(_chip_balance) if _chip_balance >= 0 else tr("SHELL_BALANCE_PENDING")
	_balance.accessibility_name = _balance.tooltip_text

func _fit_balance(width: float) -> void:
	var current := maxf(_balance.get_combined_minimum_size().x, _gems.get_combined_minimum_size().x)
	var available := width - _header.get_combined_minimum_size().x + current
	_balance.text = _wallet_text(_chip_balance, available)
	_gems.text = _wallet_text(_diamond_balance, available)

func _wallet_text(value: int, available: float) -> String:
	if value < 0:
		return "—"
	var font_size := _balance.get_theme_font_size("font_size")
	var amount := _amount(value)
	if _bold.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available:
		amount = _compact_amount(value, true)
		if _bold.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available:
			amount = _compact_amount(value)
		if TranslationServer.get_locale().get_slice("_", 0) in ["az", "tr", "ru"]:
			amount = amount.replace(".", ",")
	return amount

func _navigate(index: int) -> void:
	if index == 4:
		_show_page("friends")
	elif index == 2 and not _room.is_empty():
		select_tab(Tab.PRIVATE, false)
	else:
		if index == 2:
			_room_type = "public_create"
		select_tab([Tab.PROFILE, Tab.OPEN, Tab.CREATE, Tab.PRIVATE][index])

func _render_nav() -> void:
	_clear(_nav)
	for i in TabKeys.size():
		var label := tr(TabKeys[i])
		if i == 0:
			label = tr("NAV_HOME")
		elif i == 3:
			label = tr("NAV_CODE")
		var button := _button(_nav, label, _navigate.bind(i))
		button.accessibility_name = tr(TabKeys[i])
		button.toggle_mode = true
		button.disabled = not _waiting.is_empty()
		button.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
		var active: bool = i == (4 if page == "friends" else [0, 1, 3, 2][tab])
		var ink: Color = Palette.deep if active else Palette.muted
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var fill: Color = Palette.tint if active or state == "hover" else Palette.panel
			button.add_theme_stylebox_override(state, LobbyTheme.box(fill, LobbyTheme.CARD_RADIUS, 2))
		for color in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(color, ink)
		if active:
			button.add_theme_font_override("font", _bold)
		button.set_pressed_no_signal(active)
		button.custom_minimum_size.y = Design.SHELL_NAV_HEIGHT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		if i == 2:
			_set_icon(button, _glyph(Glyph.PLUS), 26, Palette.panel)
			button.draw.connect(func():
				var center := Vector2(button.size.x / 2, 15)
				button.draw_circle(center, 29, Palette.panel, true, -1, true)
				button.draw_circle(center, 26, Palette.deep, true, -1, true)
				button.draw_circle(center - Vector2(0, 2), 24, Palette.accent, true, -1, true)
				button.draw_texture(button.icon, center - Vector2(13, 15)))
		else:
			_set_icon(button, _glyph([Glyph.HOME, Glyph.CARDS, Glyph.PLUS, Glyph.KEY, Glyph.PEOPLE][i]), 26)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _tap_feedback() -> void:
	feedback.play(feedback.tap, 30 if vibration else 0)

func _fit_touch_targets() -> void:
	var minimum := LobbyTheme.touch_minimum(get_window())
	# Keep authored sizes so returning from a short window restores the original layout.
	var inputs := _layout.find_children("*", "BaseButton", true, false)
	inputs.append_array(_layout.find_children("*", "LineEdit", true, false))
	for control: Control in inputs:
		var base: Vector2 = control.get_meta(&"lobby_minimum", control.custom_minimum_size)
		var target := base.max(minimum)
		if target != control.custom_minimum_size:
			control.set_meta(&"lobby_minimum", base)
			control.custom_minimum_size = target

func _finish_scroll(offset: int) -> void:
	_fit_touch_targets()
	# A swipe can start on a button or on the panel that contains it.
	for control: Control in _body.find_children("*", "Control", true, false):
		if control.mouse_filter == Control.MOUSE_FILTER_STOP and not control is LineEdit:
			control.mouse_filter = Control.MOUSE_FILTER_PASS
	if offset == 0 and _animate_page:
		for item in _body.get_children():
			if item is Control:
				Motion.enter(item, item.get_index())
	_animate_page = false
	_scroll.set_deferred("scroll_vertical", offset)

var _animate_page := false

func _render(reset_scroll := true) -> void:
	_animate_page = reset_scroll
	_fit_keyboard(null, 0)
	_fit_width()
	_body.add_theme_constant_override("separation", Design.LOBBY_PADDING)
	var previous := _scroll.scroll_vertical
	_clear(_body)
	_clear(_pinned_code)
	_pinned_code.hide()
	_pinned_code.get_parent().hide()
	_body.alignment = BoxContainer.ALIGNMENT_BEGIN
	_clear(_footer)
	_footer.get_parent().hide()
	var in_cup: bool = page == "tournament" and (not _waiting.is_empty() or cup.event.get("state") == "champion")
	_header.get_parent().visible = not settings_page.opened and not in_cup
	_nav.get_parent().visible = not in_cup
	if settings_page.opened:
		settings_page.build()
		_finish_scroll(0 if reset_scroll else previous)
		return
	if not _waiting.is_empty() and not in_cup:
		_section_header(tr("ONLINE"), _glyph(Glyph.GLOBE))
		Sections.spotlight(self, Art.ROOM, LobbyTheme.ART_WIDTH)
		_status_card(tr(_waiting), Glyph.CLOCK)
		_footer.get_parent().show()
		var cancel := _button(_footer, tr("CANCEL"), func(): room_left.emit())
		_set_icon(cancel, _glyph(Glyph.BACK))
		_finish_scroll(0)
		return
	if not _room_error.is_empty():
		_status_card(tr(_room_error), Glyph.REFRESH)
	match tab:
		Tab.PROFILE: _build_profile()
		Tab.OPEN: _build_open()
		Tab.PRIVATE: _build_private()
		Tab.CREATE: _build_configurator()
	_finish_scroll(0 if reset_scroll else previous)

func _build_profile() -> void:
	match page:
		"tournament":
			cup.build(self)
		"friends":
			pages.friends(self)
		"account":
			_section_header(tr("PROFILE_TITLE"), _glyph(Glyph.AVATAR))
			profile_page.build()
		"economy":
			_section_header(tr("ECONOMY_TITLE"), Home.Gift)
			_build_economy()
		"ranking":
			_section_header(tr("GAME_RATING"), _glyph(Glyph.RANK))
			_build_economy()
		"design":
			pages.store(self)
		"rules":
			_section_header(tr("SHELL_RULES"), _glyph(Glyph.BOOK))
			Sections.rules(self)
		_:
			if not cup_notice.is_empty():
				_status_card(cup_notice, Glyph.RANK)
			Home.build(self)

func _build_open() -> void:
	var title_row := _section_header(tr("SHELL_OPEN_TITLE"), _glyph(Glyph.CARDS))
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
	var strip := _line(filter_card)
	_selector(strip, tr("FIND_FILTERS"), Glyph.ANY, _show_filters, func():
		_show_filters = not _show_filters
		_expanded_filter = ""
		_render(false), true)
	_filter_choices(strip, filter_card, "players", Glyph.PEOPLE,
		[0, 2, 3, 4, 5, 6], [tr("SHELL_PLAYERS"), "2", "3", "4", "5", "6"])
	_filter_choices(strip, filter_card, "entry", Glyph.COIN,
		[-1] + _entry_tiers, [tr("SHELL_ANY")] + _fee_labels())
	if _show_filters:
		_extra_filters(filter_card)
	if _auto_fill:
		_label(filter_card, tr("AUTO_RIVALS"), Design.SHELL_META_SIZE, Palette.muted).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_table_list()

func _extra_filters(filter_card: Container) -> void:
	_label(filter_card, tr("TABLE_MODE"), Design.SHELL_META_SIZE, Palette.muted, _bold)
	var mode := _line(filter_card)
	_selector(mode, tr("SHELL_ANY"), Glyph.ANY, _filters.mode == "", _filter.bind("mode", ""), true)
	_selector(mode, tr("PODKIDNOY"), Glyph.THROW, _filters.mode == "podkidnoy", _filter.bind("mode", "podkidnoy"), true)
	_selector(mode, tr("TRANSFER_SHORT"), Glyph.TRANSFER, _filters.mode == "perevodnoy", _filter.bind("mode", "perevodnoy"), true)
	_label(filter_card, tr("TABLE_THROW"), Design.SHELL_META_SIZE, Palette.muted, _bold)
	var throw_rules := _line(filter_card)
	_selector(throw_rules, tr("FIND_ANY"), Glyph.ANY, _filters.get("throw", "") == "", _filter.bind("throw", ""), true)
	_selector(throw_rules, tr("LOBBY_NEIGHBORS"), Glyph.ADJACENT,
		_filters.get("throw", "") == "neighbors", _filter.bind("throw", "neighbors"), true)
	_selector(throw_rules, tr("LOBBY_ALL"), Glyph.CROWN,
		_filters.get("throw", "") == "all", _filter.bind("throw", "all"), true)

func _status_card(message: String, glyph: int) -> void:
	var row := _line(_card(_body))
	row.add_child(_icon(_glyph(glyph), Palette.panel, Design.SHELL_ICON_SIZE))
	var label := _label(row, message, Design.SHELL_BODY_SIZE, Palette.brand, _bold)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _table_list() -> void:
	if _loading and _tables.is_empty():
		_status_card(tr("SHELL_TABLES_LOADING"), Glyph.CLOCK)
	elif not _data_error.is_empty():
		_status_card(tr(_data_error), Glyph.REFRESH)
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
	if shown == 0 and not _loading and _data_error.is_empty():
		var filtered: bool = _filters.mode != "" or _filters.players != 0 or _filters.entry >= 0 or _filters.get("throw", "") != ""
		if _show_filters or not _expanded_filter.is_empty():
			if not filtered:
				_body.add_child(Art.illustration(Art.ROOM, Design.TOUCH))
		else:
			Sections.spotlight(self, Art.ROOM, 264)
		_label(_body, tr("SHELL_NO_TABLES"), Design.SHELL_SECTION_SIZE, Palette.brand, _bold).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if filtered:
			var reset := _button(_body, tr("CLEAR_FILTERS"), _reset_filters, true)
			_set_icon(reset, _glyph(Glyph.REFRESH), 22, Palette.panel)
		var create := _button(_body, tr("TABLE_NEW"), _configure_public, not filtered)
		_set_icon(create, _glyph(Glyph.CARDS), 22, Palette.deep if filtered else Palette.panel)

func _reset_filters() -> void:
	_filters = {"mode": "", "players": 0, "entry": -1}
	_show_filters = false
	_expanded_filter = ""
	_render()

func _configure_public() -> void:
	_room_type = "public_create"
	select_tab(Tab.CREATE, false)

func _room_item(table: Dictionary) -> void:
	var options: Dictionary = table.options
	var panel := _card(_body)
	var row := _line(panel)
	_badge(row, _glyph(Glyph.AVATAR))
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	var host := _label(details, str(table.host).trim_prefix("Paqon_"), Design.SHELL_BODY_SIZE, Palette.brand, _bold)
	host.autowrap_mode = TextServer.AUTOWRAP_OFF
	host.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label(details, "%s · %s" % [_mode_name(options.mode), _throw_name(options.throw)], Design.SHELL_BODY_SIZE)
	var join := _button(row, tr("LOBBY_JOIN"), _send.bind("public_join", str(table.get("id", ""))), true)
	_set_icon(join, _glyph(Glyph.ENTER), LobbyTheme.SMALL_ICON, Palette.panel)
	join.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	join.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if int(options.entry) > 0:
		_label(panel, tr("TABLE_FEE"), Design.SHELL_META_SIZE, Palette.brand)
	var specs := _line(panel)
	_stat(specs, _amount(int(options.entry)), Glyph.COIN, Palette.gold_tint, Palette.gold_ink)
	_stat(specs, str(options.deck), Glyph.CARDS, Palette.tint, Palette.brand)
	var seats := _line(specs)
	seats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seats.alignment = BoxContainer.ALIGNMENT_END
	_stat(seats, "%d/%d" % [int(table.occupied), int(options.players)], Glyph.PEOPLE, Palette.tint, Palette.brand)

func _build_private() -> void:
	if not _room.is_empty() and (not _room.host or not _room.occupied.has(false)):
		_show_invites = false
	if _show_invites:
		_section_header(tr("FRIEND_INVITE"), _glyph(Glyph.PEOPLE))
	else:
		_section_header(tr("ROOM_WAIT" if not _room.is_empty() else "SHELL_PRIVATE_TITLE"), _glyph(Glyph.LOCK))
	if not _room.is_empty():
		_build_room()
		return
	Sections.spotlight(self, Art.INVITE, 284)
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
	_footer.get_parent().show()
	_set_icon(_button(_footer, tr("SHELL_CREATE_ROOM"), _configure_private, true),
		_glyph(Glyph.PLUS), LobbyTheme.SMALL_ICON, Palette.panel)

func _build_room() -> void:
	_body.add_theme_constant_override("separation", Design.LOBBY_GAP)
	var pin: bool = _show_invites and bool(_room.host) and _room.occupied.has(false)
	_pinned_code.visible = pin
	_pinned_code.get_parent().visible = pin
	var panel := _card(_pinned_code if pin else _body)
	var code_row := _line(panel)
	var code := _single_line(code_row, room_code, Palette.accent)
	code.accessibility_name = tr("LOBBY_CODE") + " " + room_code
	code.add_theme_font_override("font", _bold)
	code.add_theme_font_size_override("font_size", LobbyTheme.CODE_SIZE)
	code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var options: Dictionary = _room.options
	_label(panel, _match_summary(options))
	if int(options.entry) > 0:
		_label(panel, tr("TABLE_FEE"), Design.SHELL_META_SIZE, Palette.brand)
	_label(panel, "%s %s  ·  %s" % [_amount(int(options.entry)), tr("LOBBY_CHIPS"),
		_throw_name(options.throw)], Design.SHELL_META_SIZE)
	if pin:
		_selector(_pinned_code, tr("ROOM_WAIT"), Glyph.BACK, false, _toggle_invites)
		pages.friends(self, true)
		return
	var occupied := Sections.seats(self, _room)
	if occupied < _room.occupied.size():
		_label(_body, tr("REPLAY_WAIT"), Design.SHELL_META_SIZE, Palette.muted)
	var actions := _line(_body)
	var leave := _button(actions, tr("ROOM_EXIT"), func(): room_left.emit())
	leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_icon(leave, _glyph(Glyph.EXIT))
	for action in actions.get_children():
		action.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	if _room.host and occupied < _room.occupied.size():
		_selector(_body, tr("FRIEND_INVITE"), Glyph.PEOPLE, false, _toggle_invites)

func _toggle_invites() -> void:
	_show_invites = not _show_invites
	_render()

func _build_configurator() -> void:
	var compact := LobbyTheme.touch_minimum(get_window()).y > Design.TOUCH
	_body.add_theme_constant_override("separation", Design.ACTION_GAP if compact else Design.LOBBY_GAP)
	_section_header(tr("PRACTICE" if _room_type == "practice" else "TABLE_NEW"), _glyph(Glyph.BOT if _room_type == "practice" else Glyph.CARDS))
	var room_types := _line(_body)
	_selector(room_types, tr("TABLE_PUBLIC"), Glyph.GLOBE, _room_type == "public_create", _change_room_type.bind("public_create"), true)
	_selector(room_types, tr("TABLE_PRIVATE"), Glyph.LOCK, _room_type == "create", _change_room_type.bind("create"), true)
	_selector(room_types, tr("SHELL_TRAINING_SHORT"), Glyph.BOT, _room_type == "practice", _change_room_type.bind("practice"), true)
	if _room_type == "practice":
		var deck_preview := Home.new()
		deck_preview.compact = true
		_body.add_child(deck_preview)
		if compact:
			deck_preview.custom_minimum_size.y = Design.SHELL_TILE_HEIGHT
	var form := _card(_body)
	var panel: StyleBox = form.get_parent().get_theme_stylebox("panel")
	panel.set_content_margin_all(Design.LOBBY_GAP)
	if compact:
		panel.set_content_margin(SIDE_TOP, Design.ACTION_GAP)
		panel.set_content_margin(SIDE_BOTTOM, Design.ACTION_GAP)
	var local := _room_type == "practice"
	if not local:
		form.add_theme_constant_override("separation", Design.ACTION_GAP)
		_label(form, tr("SHELL_BET") + (" · " + tr("TABLE_FEE") if _settings.entry > 0 else ""), Design.SHELL_META_SIZE, Palette.brand, _bold)
		_bet_selector(form)
		_label(form, tr("SHELL_PLAYERS"), Design.SHELL_META_SIZE, Palette.brand, _bold)
		var players := _line(form)
		for count in range(2, 7):
			_selector(players, str(count), Glyph.PEOPLE, _settings.players == count, _change.bind("players", count))
	if local:
		_speed_choices(form)
	var mode_header: Container = _line(form) if compact and not local and not _advanced_table else form
	_single_line(mode_header, tr("TABLE_MODE"), Palette.brand).add_theme_font_override("font", _bold)
	var mode := _line(form)
	_selector(mode, tr("PODKIDNOY"), Glyph.THROW, _settings.mode == "podkidnoy", _change.bind("mode", "podkidnoy"))
	_selector(mode, tr("TRANSFER_SHORT"), Glyph.TRANSFER, _settings.mode == "perevodnoy", _change.bind("mode", "perevodnoy"))
	if not local:
		var more := _selector(form, tr("TABLE_LESS" if _advanced_table else "TABLE_MORE"), Glyph.GEAR,
			_advanced_table, _toggle_advanced)
		more.name = "AdvancedTable"
		if _advanced_table:
			_speed_choices(form)
		else:
			var summary := "%s  ·  %s  ·  %s" % [tr("SHELL_SECONDS") % (12 if _settings.speed == "fast" else 18),
				tr("SHELL_CARD_COUNT") % int(_online_options().deck), _throw_name(_settings.throw)]
			var details := _label(mode_header, summary)
			details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			details.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if compact else HORIZONTAL_ALIGNMENT_CENTER
	if local or _advanced_table:
		_deck_choices(form, local)
	_footer.get_parent().show()
	var title := tr("TABLE_NEW" if _room_type == "public_create" else "SHELL_CREATE_ROOM")
	var cost := "%s · %s" % [title, tr("SHOP_COUNT") % _amount(int(_settings.entry))]
	var start := _button(_footer, tr("TABLE_PRACTICE") if local else cost, _launch, true)
	start.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
	_set_icon(start, _glyph(Glyph.PLAY), LobbyTheme.SMALL_ICON, Palette.panel)
	if not local and _chip_balance >= 0 and _settings.entry > _chip_balance:
		start.disabled = true
		_label(form, tr("SHELL_LOW_BALANCE"), Design.SHELL_META_SIZE, Palette.muted)

func _toggle_advanced() -> void:
	_advanced_table = not _advanced_table
	_render(false)
	if _advanced_table:
		await get_tree().process_frame
		await get_tree().process_frame
		if tab == Tab.CREATE and _advanced_table and not settings_page.opened:
			_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)

func _speed_choices(form: Container) -> void:
	var speed := _setting_row(form, "TABLE_TIME", Glyph.CLOCK)
	_selector(speed, tr("SHELL_SECONDS") % 18, Glyph.CLOCK, _settings.speed == "normal", _change.bind("speed", "normal"))
	_selector(speed, tr("SHELL_SECONDS") % 12, Glyph.BOLT, _settings.speed == "fast", _change.bind("speed", "fast"))

func _deck_choices(form: Container, local: bool) -> void:
	if not local:
		_label(form, tr("TABLE_THROW"), Design.SHELL_META_SIZE, Palette.brand, _bold)
		var rules := _line(form)
		_selector(rules, tr("LOBBY_ALL"), Glyph.CROWN, _settings.throw == "all", _change.bind("throw", "all"))
		_selector(rules, tr("LOBBY_NEIGHBORS"), Glyph.ADJACENT, _settings.throw == "neighbors", _change.bind("throw", "neighbors"))
	var decks := _line(form) if local else _setting_row(form, "TABLE_DECK", Glyph.CARDS)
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

func _setting_row(form: Container, title: String, icon: int) -> HBoxContainer:
	var row := _line(form)
	row.add_child(_icon(_glyph(icon), Palette.panel, 20))
	var label := _label(row, tr(title), Design.SHELL_META_SIZE, Palette.brand, _bold)
	label.custom_minimum_size.x = 80
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return row

func _bet_selector(form: Container) -> void:
	var stepper := BetStepper.new()
	stepper.set_state(_settings.entry, _chip_balance, _entry_tiers)
	stepper.value_changed.connect(func(amount: int): _change("entry", amount))
	form.add_child(stepper)
	if _chip_balance >= 0:
		var suggested := BetStepper.recommended(_chip_balance, _entry_tiers)
		var text := tr("SHOP_COUNT") % _amount(suggested) if suggested else tr("STYLE_FREE")
		_label(form, tr("BET_SUGGESTED") % text, Design.SHELL_META_SIZE, Palette.deep, _bold)

func _build_economy() -> void:
	if not _data_error.is_empty():
		_status_card(tr(_data_error), Glyph.REFRESH)
		_selector(_body, tr("ECONOMY_RETRY"), Glyph.REFRESH, false, _request_data.bind("profile"))
		if _data_error == "ONLINE_OFFLINE":
			_selector(_body, tr("PRACTICE"), Glyph.BOT, false, _configure_practice)
	if _profile.is_empty():
		if _loading:
			_status_card(tr("SHELL_TABLES_LOADING"), Glyph.CLOCK)
		return
	if page != "ranking":
		var panel := _card(_body)
		var wallet := _line(panel)
		var balance := _label(wallet, tr("SHOP_COUNT") % _amount(int(_profile.balance)), 24, Palette.brand, _bold)
		balance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		wallet.add_child(Art.illustration(Art.COINS, 80))
		var label := tr("ECONOMY_CLAIMED") if _profile.daily_claimed else tr("ECONOMY_BONUS") % int(_profile.daily_chips)
		if _profile.get("first_daily_diamond", false) and not _profile.daily_claimed:
			label = tr("FIRST_BONUS") % int(_profile.daily_chips)
		var bonus := _selector(panel, label, Glyph.COIN, false, _request_data.bind("bonus"))
		bonus.disabled = _profile.daily_claimed or _loading
		bonus.custom_minimum_size.y = Design.action_height(self)
		if not bonus.disabled:
			Motion.pulse(bonus.surface)
		_build_reward(panel)
		_selector(_body, tr("GAME_RATING"), Glyph.RANK, false, _show_page.bind("ranking"))
		return
	var filters := _line(_body)
	_selector(filters, tr("ECONOMY_WEEKLY"), Glyph.CLOCK, _weekly, _rank_period.bind(true))
	_selector(filters, tr("ECONOMY_OVERALL"), Glyph.CROWN, not _weekly, _rank_period.bind(false))
	var ranks: Array = _profile.weekly if _weekly else _profile.overall
	Sections.ranks(self, ranks)

func _check_reward() -> void:
	if not _loading and not rewards.busy():
		_checking_reward = true
		_request_data("profile")

func _reward_changed() -> void:
	if settings_page.opened or page == "economy":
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
		button.custom_minimum_size.y = Design.action_height(self)
		button.set_content(label, _glyph(Glyph.PLAY))
		panel.add_child(button)
		button.caption.add_theme_font_size_override("font_size", Design.SHELL_BODY_SIZE)
		button.pressed.connect(_check_reward)
		Motion.pulse(button.surface)
	var remaining := maxi(0, int(offer.limit) - int(offer.used))
	var text := tr("AD_LIMIT") if rewards.at_limit() else tr("AD_REMAINING") % [remaining, int(offer.limit)]
	_label(panel, text, Design.SHELL_META_SIZE)
	if not rewards.status.is_empty():
		_label(panel, tr(rewards.status), Design.SHELL_META_SIZE, Palette.deep)

func handle_back() -> bool:
	if settings_page.opened:
		settings_page.close()
	elif not _waiting.is_empty():
		return false
	elif _show_invites:
		_toggle_invites()
	elif page == "design" and not pages.confirming.is_empty():
		pages._tab(self, pages.section)
	elif tab == Tab.OPEN and not _expanded_filter.is_empty():
		_expanded_filter = ""
		_render(false)
	elif tab == Tab.OPEN and _show_filters:
		_show_filters = false
		_render(false)
	elif tab == Tab.CREATE and _advanced_table:
		_toggle_advanced()
	elif not _history.is_empty():
		var previous: Dictionary = _history.pop_back()
		if previous.settings:
			page = previous.page
			tab = previous.tab
			_render_nav()
			settings_page.open()
		elif previous.page.is_empty():
			select_tab(previous.tab)
		else:
			_show_page(previous.page, previous.section, false)
		_scroll.set_deferred("scroll_vertical", previous.scroll)
	elif not page.is_empty() or (tab != Tab.PROFILE and (tab != Tab.PRIVATE or _room.is_empty())):
		select_tab(Tab.PROFILE, false)
	else:
		return false
	return true

func _build_settings() -> void:
	settings_page.open()

static func load_language(path := PreferencesPath) -> void:
	var config := ConfigFile.new()
	var code := "az"
	if config.load(path) == OK:
		code = str(config.get_value("app", "language", "az"))
	TranslationServer.set_locale(code if code in LANGUAGES else "az")

func _switch_language(code: String) -> void:
	if code not in LANGUAGES:
		return
	var previous := TranslationServer.get_locale()
	TranslationServer.set_locale(code)
	var saved := save_preferences()
	if not saved:
		TranslationServer.set_locale(previous)
	else:
		GuestIdentity.sync_notice_language()
	_update_header()
	_header.get_child(0).accessibility_name = tr("ACCOUNT")
	_header.get_node("Settings").accessibility_name = tr("SHELL_SETTINGS")
	var buy: Button = _header.find_child("BuyChips", true, false)
	buy.tooltip_text = tr("SHOP_PACKS")
	buy.accessibility_name = tr("SHOP_PACKS")
	_render_nav()
	settings_page.message = "" if saved else "LANG_ERROR"
	_render(false)

func _configure_practice() -> void:
	if not _room.is_empty():
		select_tab(Tab.PRIVATE, false)
		return
	_room_type = "practice"
	select_tab(Tab.CREATE, false)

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
	var valid := code.length() == 6
	for character in code:
		if character not in "ABCDEFGHJKLMNPQRSTUVWXYZ23456789":
			valid = false
	if not valid:
		_code_error.text = tr("LOBBY_INVALID_CODE")
		_code_error.show()
		Motion.shake(_code_error)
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

func _show_page(next: String, shop_section := "vip", remember := true) -> void:
	cup_notice = ""
	if next.is_empty():
		_history.clear()
	elif remember and page != next:
		_history.append({"tab": tab, "page": page, "section": pages.section,
			"settings": settings_page.opened, "scroll": _scroll.scroll_vertical})
	settings_page.opened = false
	if next == "tournament":
		cup.event = {}
	if next == "account":
		profile_page.begin()
	if next == "design":
		pages.section = shop_section
		pages.slot = "scene"
		pages.confirming = ""
	_checking_reward = false
	tab = Tab.PROFILE
	page = next
	_data_error = ""
	_render_nav()
	_render()
	if page in ["economy", "ranking", "design", "friends", "tournament"]:
		pages.confirming = ""
		members.status = ""
		_request_data("profile")
	if page == "account" and not portrait.loaded:
		_request_data("profile")
	elif page == "friends":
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
	for amount in _entry_tiers:
		labels.append("%s %s" % [_amount(amount), tr("LOBBY_CHIPS")])
	return labels

func _compact_amount(value: int, precise := false) -> String:
	var amount := float(value)
	var units := ["", "K", "M", "B", "T", "Q", "Qi"]
	var unit := 0
	while amount >= (999.995 if precise else 999.95) and unit < units.size() - 1:
		amount /= 1000.0
		unit += 1
	if precise:
		return ("%.2f" % amount).trim_suffix("0").trim_suffix("0").trim_suffix(".") + units[unit]
	return ("%.1f" % amount).trim_suffix(".0") + units[unit]

func _amount(value: int) -> String:
	var digits := str(value)
	for i in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, " ")
	return digits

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
	var button := Motion.TouchButton.new()
	button.text = text
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(Design.TOUCH, Design.action_height(self) if primary else Design.TOUCH)
	Motion.bind_button(button)
	button.pressed.connect(_tap_feedback)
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

func _section_header(title: String, icon: Texture2D, font: Font = null) -> HBoxContainer:
	var row := _line(_body)
	row.custom_minimum_size.y = Design.SHELL_ICON_SIZE + Design.LOBBY_GAP
	_badge(row, icon, Palette.tint, LobbyTheme.SMALL_ICON, 32, Palette.accent)
	var compact := LobbyTheme.touch_minimum(get_window()).y > Design.TOUCH
	var heading := Design.SHELL_TITLE_SIZE if compact else Design.SHELL_SECTION_SIZE
	var label := _label(row, title, 26 if font else heading, Palette.brand, font if font else _bold)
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
	if _game_glyphs.has(glyph):
		return _game_glyphs[glyph]
	var texture := AtlasTexture.new()
	_game_glyphs[glyph] = texture
	if glyph == Glyph.ALMAZ:
		texture.atlas = preload("res://assets/lobby/almaz.svg")
		texture.region = Rect2(Vector2.ZERO, texture.atlas.get_size())
		return texture
	texture.atlas = GameIcons
	var density := GameIcons.get_width() / 384.0
	var origin := Vector2(glyph % 8, floori(glyph / 8.0)) * 48 + Vector2(8, 8)
	texture.region = Rect2(origin * density, Vector2.ONE * 32 * density)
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
	var caption: String = labels[selected]
	if key == "entry":
		caption = _compact_amount(values[selected]) if selected > 0 else tr("ENTRY_FEE")
	_selector(row, caption, glyph, expanded or selected > 0, func():
		_expanded_filter = "" if expanded else key
		_render(false), true)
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
	button.custom_minimum_size.x = Design.TOUCH
	button.pressed.connect(_tap_feedback)
	button.pressed.connect(action)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if tab == Tab.CREATE and not stacked:
		button.custom_minimum_size.y = LobbyTheme.BADGE_SIZE
	parent.add_child(button)
	if stacked:
		# Reserve one line for each caption before distributing the remaining space.
		var font := button.caption.get_theme_font("font")
		var point := button.caption.get_theme_font_size("font_size")
		var text_width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
		button.custom_minimum_size.x = maxi(Design.TOUCH, ceili(text_width) + 2 * LobbyTheme.CONTROL_PADDING)
	if tab in [Tab.CREATE, Tab.OPEN]:
		button.glyph.custom_minimum_size = Vector2.ONE * LobbyTheme.SMALL_ICON
	return button

func bind_keyboard(field: LineEdit) -> void:
	field.virtual_keyboard_enabled = true
	field.editing_toggled.connect(func(editing: bool):
		if editing and OS.has_feature("mobile"):
			_ensure_keyboard.call_deferred(field))

func _ensure_keyboard(field: LineEdit) -> void:
	# A physical keyboard can suppress the IME when a field first gets focus.
	if not is_instance_valid(field) or not field.has_focus() or not field.is_editing():
		return
	if DisplayServer.virtual_keyboard_get_height() <= 0:
		DisplayServer.virtual_keyboard_show(field.text, field.get_global_rect(),
			DisplayServer.KEYBOARD_TYPE_DEFAULT, field.max_length, field.caret_column, field.caret_column)

func _code_field(parent: Container) -> void:
	var code := LineEdit.new()
	code.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
	code.accessibility_name = tr("LOBBY_CODE")
	code.max_length = 6
	code.text = _join_code
	code.placeholder_text = "— — — — — —"
	code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code.add_theme_font_override("font", _bold)
	code.add_theme_font_size_override("font_size", LobbyTheme.CODE_SIZE)
	code.add_theme_color_override("font_color", Palette.brand)
	bind_keyboard(code)
	parent.add_child(code)
	code.text_changed.connect(func(value: String):
		var caret := code.caret_column
		_join_code = value.strip_edges().to_upper().left(code.max_length)
		if code.text != _join_code:
			code.text = _join_code
			code.caret_column = mini(caret, code.text.length())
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
		_game_glyphs[key] = _sized_texture(icon, extent)
	return _game_glyphs[key]

# Keep the original pixels for high-density displays. Only resize the layout box.
func _sized_texture(icon: Texture2D, extent: int) -> ImageTexture:
	var image := icon.get_image()
	var fitted := ImageTexture.create_from_image(image)
	var ratio := float(extent) / maxi(image.get_width(), image.get_height())
	fitted.set_size_override(Vector2i((Vector2(image.get_size()) * ratio).round()))
	return fitted

func _set_icon(button: Button, icon: Texture2D, extent := Design.SHELL_ICON_SIZE,
		ink := Color.TRANSPARENT) -> void:
	var fitted := _fit_icon(icon, extent)
	button.icon = fitted if ink.a == 0.0 else IconContrast.tinted(fitted, ink, ink != Color.WHITE)
	if button.text.is_empty() or button == _name or button.get_parent() == _nav:
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if button.text.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
		return
	_center_action(button, extent)

func _center_action(button: Button, extent: int) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", Design.LOBBY_GAP)
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_child(_icon(button.icon, Palette.panel, extent))
	var caption := _single_line(row, button.text, button.get_theme_color("font_color"))
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.accessibility_name = button.text
	button.text = ""
	button.icon = null
	var fit := func():
		caption.add_theme_font_override("font", button.get_theme_font("font"))
		caption.add_theme_font_size_override("font_size", button.get_theme_font_size("font_size"))
		button.custom_minimum_size.x = maxf(Design.TOUCH, row.get_combined_minimum_size().x + 2 * Design.LOBBY_GAP)
	button.theme_changed.connect(fit)
	fit.call()
	var ink := button.get_theme_color("font_color")
	var glyph := row.get_child(0) as TextureRect
	var original := glyph.texture
	var muted := IconContrast.tinted(original, Palette.muted, false)
	button.draw.connect(func():
		var color: Color = Palette.muted if button.disabled else ink
		if caption.get_theme_color("font_color") != color:
			caption.add_theme_color_override("font_color", color)
		var texture := muted if button.disabled else original
		if glyph.texture != texture:
			glyph.texture = texture)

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
		skin.set_color("font_disabled_color", type, Palette.muted)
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
			if type == "LineEdit" or state == "disabled":
				box.set_border_width_all(1)
				box.border_color = Palette.edge
			skin.set_stylebox(state, type, box)
		var focus := LobbyTheme.box(Color.TRANSPARENT, LobbyTheme.CONTROL_RADIUS)
		focus.set_border_width_all(2)
		focus.border_color = Palette.accent
		skin.set_stylebox("focus", type, focus)
	var scrollbar := LobbyTheme.box(Palette.muted, Design.LOBBY_GAP)
	scrollbar.set_content_margin(SIDE_LEFT, Design.HUD_ICON_GAP)
	scrollbar.set_content_margin(SIDE_RIGHT, Design.HUD_ICON_GAP)
	skin.set_stylebox("scroll", "VScrollBar", LobbyTheme.box(Palette.divider, Design.LOBBY_GAP))
	skin.set_stylebox("grabber", "VScrollBar", scrollbar)
	skin.set_stylebox("grabber_highlight", "VScrollBar", scrollbar)
	skin.set_stylebox("grabber_pressed", "VScrollBar", scrollbar)
	var slider := LobbyTheme.box(Palette.muted, Design.LOBBY_GAP)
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
	if config.load(preferences_path) != OK:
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
	reduced_motion = bool(config.get_value("app","reduced_motion",false))
	vibration = bool(config.get_value("app", "vibration", true))
	AudioServer.set_bus_mute(0, bool(config.get_value("app", "mute", false)))

func save_preferences() -> bool:
	var config := ConfigFile.new()
	for key in _settings:
		config.set_value("table", key, _settings[key])
	config.set_value("app","reduced_motion",motion_preference)
	config.set_value("app", "vibration", vibration)
	config.set_value("app", "mute", AudioServer.is_bus_mute(0))
	config.set_value("app", "language", TranslationServer.get_locale())
	var error := config.save(preferences_path)
	if error != OK:
		push_error("Could not save lobby preferences: " + error_string(error))
	return error == OK
