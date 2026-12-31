extends PanelContainer

const Motion = preload("res://scenes/ui/components/UiMotion.gd")
signal requested(kind: String, options: Dictionary)
signal practice_requested(deck: int, speed: String, mode: String)
signal account_requested
signal profile_invalidated
signal data_requested(kind: String)
signal entering_home
signal room_left
signal queue_cancelled
signal cup_command(action: String, slots: Array)

const Design = preload("res://scripts/table_theme.gd")
const LobbyTheme = preload("res://scripts/lobby_theme.gd")
const Palette = LobbyTheme.Palette
static var Emerald = LobbyTheme.Emerald
var inbox := preload("res://scenes/ui/components/NoticeInbox.gd").new()
const EMERALD_PAGES := ["inbox", "tournament", "design", "economy", "ranking", "account", "friends", "rules"]
const TableStyle = preload("res://scenes/ui/components/TableLobbyStyle.gd")
const ChipIcon = preload("res://assets/lobby/chip.png")
const GemIcon = preload("res://assets/lobby/gem.png")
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
const Themes = preload("res://scripts/remote_ui/theme_manager.gd")
var home_theme := "default"
var analytics := preload("res://scripts/remote_ui/analytics.gd").new()
var campaigns := preload("res://scripts/remote_ui/campaign_controller.gd").new()
var remote_config := preload("res://scripts/remote_ui/remote_ui_defaults.gd").config()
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
signal resumed_play
signal fps_changed
var fps_profile := 60
var _background := false
var _fullscreen := false
var _suspended := false
var _previous_mute := false
var _previous_pause := false
var _previous_render := true
var _entry_tiers: Array = Fees
var _chip_balance := -1
var _diamond_balance := -1
var _tables: Array = []
const VirtualList = preload("res://scenes/ui/components/VirtualList.gd")
var _table_list_view: VirtualList
var _table_cards: Dictionary:
	get:
		return _table_list_view.cards if _table_list_view else {}
var _opening_page := false
var _table_refresh: Button
var _table_filters: VBoxContainer
var _auto_fill := false
const TABLE_POLL_MIN := 10
const TABLE_POLL_MAX := 15
var _poll_seconds := TABLE_POLL_MIN
var _tables_at := -TABLE_POLL_MAX * 1000
var _automatic_poll := false
var table_cursor := ""
var _next_cursor := ""
var _last_open := -350
var _tables_timer := Timer.new()
var _keyboard_timer := Timer.new()
var _loading := false
var _data_error := ""
var _room_error := ""
var _weekly := true
var _show_invites := false
var portrait := preload("res://scripts/player_portrait.gd").new()
var profile_page := preload("res://scenes/ui/components/ProfilePage.gd").new()
var _nickname := ""
var _layout := VBoxContainer.new()
var _fit_player_row := Callable()
var _header := HBoxContainer.new()
var backdrop_gradient := Gradient.new()
var _emerald := false
var _wallet := PanelContainer.new()
var _home_row := MarginContainer.new()
var home_art: TextureRect
var _buy_gems: Button
const WALLET_ICON := 20
const WALLET_GAP := 2
var _amounts := BoxContainer.new()
var _chip_icon: TextureRect
var _gem_icon: TextureRect
var _keyboard_settings := false
var settings_page := preload("res://scenes/ui/components/SettingsPage.gd").new()
var reactions_enabled := true
var motion_preference := false
var reduced_motion: bool:
	get: return motion_preference or Motion.system_reduced
	set(value):
		motion_preference = value
		Motion.reduced = value
var _pinned_code := VBoxContainer.new()
var _nav := HBoxContainer.new()
var _nav_active := -1
var _width_state := []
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
	Design.read_text_scale()
	add_child(analytics)
	add_child(campaigns)
	set_process(false)
	add_child(_tables_timer)
	_tables_timer.one_shot = true
	_tables_timer.timeout.connect(_refresh_open_tables)
	_scroll.get_v_scroll_bar().value_changed.connect(_near_end)
	add_child(_keyboard_timer)
	_keyboard_timer.wait_time = 0.1
	_keyboard_timer.timeout.connect(_check_keyboard)
	visibility_changed.connect(_sync_polling)
	if OS.has_feature("mobile"):
		get_viewport().gui_focus_changed.connect(_focus_changed)
	add_child(feedback)
	add_child(portrait)
	add_child(members)
	members.changed.connect(_member_changed)
	members.refresh_profile.connect(_member_refresh)
	add_child(rewards)
	rewards.changed.connect(_reward_changed)
	rewards.fullscreen.connect(_ad_visibility)
	visibility_changed.connect(_sync_ad_placement)
	rewards.refresh_requested.connect(_refresh_reward)
	Motion.refresh_system()
	_load_preferences()
	apply_fps_profile()
	_bold = LobbyTheme.embolden(ThemeDB.fallback_font)
	theme = _make_theme()
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(_layout)
	_layout.add_theme_constant_override("separation", 0)
	_add_bar(_header, SIDE_BOTTOM)
	_build_header()
	_layout.add_child(_home_row)
	_home_row.hide()
	_header.get_parent().draw.connect(Home.draw_header.bind(self))
	_home_row.resized.connect(_header.get_parent().queue_redraw)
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
	_profile_uid = GuestIdentity.uid
	_nickname = GuestIdentity.nickname
	resized.connect(_fit_width)
	get_viewport().size_changed.connect(_fit_width)
	get_viewport().size_changed.connect(_fit_touch_targets)
	add_child(settings_page)
	settings_page.setup(self)
	_fit_width()
	select_tab(Tab.PROFILE, false)
	_sync_ad_placement.call_deferred()

func _sync_ad_placement() -> void:
	if not is_node_ready():
		return
	var eligible := is_visible_in_tree() and not _suspended and not settings_page.opened and _room.is_empty() and _waiting.is_empty()
	rewards.set_eligible(eligible and (page == "economy" or (page.is_empty() and tab == Tab.PROFILE)))

func _ad_visibility(active: bool) -> void:
	_fullscreen = active
	_sync_suspension()

func _sync_suspension() -> void:
	var suspend := _background or _fullscreen
	if suspend == _suspended:
		return
	_suspended = suspend
	if suspend:
		_previous_mute = AudioServer.is_bus_mute(0)
		_previous_pause = get_tree().paused
		_previous_render = RenderingServer.is_render_loop_enabled()
		AudioServer.set_bus_mute(0, true)
		get_tree().paused = true
		RenderingServer.set_render_loop_enabled(false)
	else:
		AudioServer.set_bus_mute(0, _previous_mute)
		get_tree().paused = _previous_pause
		RenderingServer.set_render_loop_enabled(_previous_render)
		apply_fps_profile()
		resumed_play.emit()
	_sync_polling()
	_sync_ad_placement()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_background = true
		_sync_suspension()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_background = false
		_sync_suspension()
		Motion.refresh_system()
		if settings_page.opened and settings_page.showing_notices:
			members.sync_notices()

func _sync_polling() -> void:
	if not is_node_ready():
		return
	if _auto_fill and _can_refresh_tables() and not _loading and table_cursor.is_empty():
		if _tables_timer.is_stopped():
			var age := (Time.get_ticks_msec() - _tables_at) / 1000.0
			var wait := maxf(0.1, _poll_seconds - age)
			_tables_timer.start(wait if _data_error.is_empty() else TABLE_POLL_MAX)
	else:
		_tables_timer.stop()
		if not _can_refresh_tables():
			_automatic_poll = false
			table_cursor = ""
	if OS.has_feature("mobile"):
		_check_keyboard.call_deferred()

func _can_refresh_tables() -> bool:
	return is_visible_in_tree() and not _suspended and tab == Tab.OPEN and not settings_page.opened and _waiting.is_empty()

func _refresh_open_tables() -> void:
	if not _auto_fill or not _can_refresh_tables():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if (focused and _body.is_ancestor_of(focused)) or _loading or not _expanded_filter.is_empty() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_tables_timer.start(0.5)
		return
	_loading = true
	_automatic_poll = true
	data_requested.emit("tables")

func _focus_changed(_control: Control) -> void:
	_check_keyboard.call_deferred()

func _check_keyboard() -> void:
	if not is_inside_tree():
		return
	var field := get_viewport().gui_get_focus_owner() as LineEdit
	if _suspended or not is_visible_in_tree() or not field or not _body.is_ancestor_of(field):
		_keyboard_timer.stop()
		_fit_keyboard(null, 0)
		return
	# IME height can change asynchronously after focus, including when dismissed by Back.
	if _keyboard_timer.is_stopped():
		_keyboard_timer.start()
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
	_tables_at = -TABLE_POLL_MAX * 1000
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

func refresh_balance(initial := false) -> void:
	if is_visible_in_tree() and tab != Tab.OPEN and page != "economy":
		data_requested.emit("cached" if initial else "profile")

func _member_refresh() -> void:
	profile_invalidated.emit()
	if tab == Tab.OPEN and is_visible_in_tree():
		_fetch_tables()
	else:
		_request_data("profile")

func _member_changed() -> void:
	if not _opening_page and page == "friends" and pages.update_friends(self):
		return
	if page in ["friends", "design"] or (tab == Tab.PRIVATE and not _room.is_empty()):
		_render(false)

func identity_changed(nickname: String) -> void:
	if nickname != _nickname or _profile_uid != GuestIdentity.uid:
		profile_invalidated.emit()
		_profile_uid = GuestIdentity.uid
		_checking_reward = false
		members.reset()
		inbox.reset()
		rewards.reset()
		cup_notice = ""
		_profile.clear()
		_entry_tiers = Fees
		_chip_balance = -1
		_diamond_balance = -1
		_update_header()
		_tables_at = -TABLE_POLL_MAX * 1000
		_tables.clear()
		_next_cursor = ""
		table_cursor = ""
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
	if tab == Tab.OPEN and fetch and _waiting.is_empty() and Time.get_ticks_msec() - _tables_at >= _poll_seconds * 1000:
		_opening_page = true
		_fetch_tables()
		_opening_page = false
	_render()
	_scroll.set_deferred("scroll_vertical", 0)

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
	var had_error := not _data_error.is_empty()
	var previous_tiers := _entry_tiers
	var previous_fill := _auto_fill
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
	var rows_changed := false
	if view.has("tables"):
		rows_changed = _accept_tables(view)
	else:
		_diamond_balance = int(view.get("diamonds", -1))
		_profile = view.duplicate()
		get_tree().call_group("bonus_indicator", "queue_redraw")
		_profile.erase("portrait")
		if view.has("portrait") and not portrait.api.active:
			portrait.loaded = true
			portrait.apply(view.portrait)
		Style.update(view)
		rewards.update_profile(view.get("rewarded_ad"))
		if _checking_reward and page == "economy" and is_visible_in_tree():
			_checking_reward = false
			rewards.watch()
	if not view.has("tables") or previous_balance != _chip_balance:
		_update_header()
		if previous_balance >= 0 and _chip_balance > previous_balance:
			Motion.pop(_balance)
	if view.has("tables") and not _opening_page and _table_refresh and _can_refresh_tables():
		if previous_balance != _chip_balance:
			_fit_width()
		var filters_changed := previous_fill != _auto_fill or previous_tiers != _entry_tiers
		_table_refresh.disabled = false
		_sync_polling()
		# A loading screen has no rows or empty-state controls yet.
		if filters_changed or rows_changed or had_error or _body.get_child(-1) == _table_filters:
			_refresh_rows(filters_changed)
		elif _table_cards.is_empty() and not _next_cursor.is_empty():
			_more_tables.call_deferred()
		return
	if page == "friends" and not _opening_page and pages.update_friends(self):
		return
	if settings_page.opened or tab in [Tab.OPEN, Tab.CREATE] or page in ["economy", "ranking", "design", "friends", "tournament"]:
		_render(false)

func _accept_tables(view: Dictionary) -> bool:
	_auto_fill = view.get("auto_fill", false)
	_tables_timer.stop()
	_next_cursor = view.get("next", "")
	# Churn in bot seats or IDs changes the ETag, but not the polling cadence.
	if table_cursor.is_empty():
		_tables_at = Time.get_ticks_msec()
		var stable_size: bool = _tables.size() == view.tables.size() and _next_cursor.is_empty()
		_poll_seconds = TABLE_POLL_MAX if _automatic_poll and stable_size else TABLE_POLL_MIN
	_automatic_poll = false
	if not table_cursor.is_empty():
		_tables.append_array(view.tables)
		return not view.tables.is_empty()
	# A cached first page may replace a longer, paginated directory.
	if _tables == view.tables:
		return false
	_tables = view.tables.duplicate()
	return true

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
	var state := [width, get_window().size, tab == Tab.CREATE, _keyboard_overlap, _emerald, _home_row.visible]
	if state == _width_state:
		return
	_width_state = state
	var inset := Design.LOBBY_PADDING + roundi(maxf(0, width - Design.SHELL_MAX_WIDTH) / 2)
	for side in ["left", "right"]:
		_content.add_theme_constant_override("margin_" + side, inset)
	for side in ["top", "bottom"]:
		var padding := LobbyTheme.CONTROL_PADDING if tab == Tab.CREATE else Design.LOBBY_PADDING
		_content.add_theme_constant_override("margin_" + side, padding + (_keyboard_overlap if side == "bottom" else 0))
	for side in ["left", "right"]:
		_home_row.add_theme_constant_override("margin_" + side, inset + Design.LOBBY_GAP)
	var bar_inset := inset - Design.LOBBY_PADDING + LobbyTheme.CONTROL_PADDING if _emerald else inset
	for bar in _bar_insets:
		var surface := bar.get_theme_stylebox("panel")
		var wide := bar in [_footer.get_parent(), _pinned_code.get_parent()] or (bar == _header.get_parent() and _home_row.visible)
		var side := inset if wide else bar_inset
		surface.set_content_margin(SIDE_LEFT, side)
		surface.set_content_margin(SIDE_RIGHT, side)
	_fit_balance(width - 2 * bar_inset)

func _build_header() -> void:
	var avatar := _button(_header, "", _show_page.bind("account"))
	_set_icon(avatar, Art.portrait(0), 46)
	avatar.custom_minimum_size.x = Design.LOBBY_CONTROL_HEIGHT
	avatar.accessibility_name = tr("ACCOUNT")
	AvatarRim.attach(avatar, 23)
	avatar.draw.connect(func():
		if _emerald and Style.choice("frame").is_empty():
			avatar.draw_arc(avatar.size * 0.5, 23, 0, TAU, 64, Emerald.gold, 1.5, true))
	_header.add_child(_name)
	Motion.bind_button(_name)
	_name.flat = true
	_name.clip_text = true
	_name.custom_minimum_size.x = Design.TOUCH
	_name.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
	_name.add_theme_font_override("font", _bold)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.pressed.connect(_tap_feedback)
	_name.pressed.connect(_show_page.bind("account"))
	_build_wallet()
	add_child(inbox)
	inbox.setup(self)
	var settings := _button(_header, "", _build_settings)
	settings.name = "Settings"
	settings.gui_input.connect(func(event: InputEvent):
		if event.is_pressed():
			_keyboard_settings = event is InputEventKey or event is InputEventJoypadButton)
	settings.accessibility_name = tr("SHELL_SETTINGS")
	settings.custom_minimum_size = Vector2.ONE * LobbyTheme.BADGE_SIZE
	settings.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for control in [avatar, _name, inbox.bell, settings]:
		control.custom_minimum_size.x = LobbyTheme.MIN_TOUCH_DP
	_header.resized.connect(func(): _fit_balance(_header.size.x))

func _build_wallet() -> void:
	_wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_header.add_child(_wallet)
	var row := _line(_wallet)
	row.add_theme_constant_override("separation", LobbyTheme.CONTROL_PADDING)
	_amounts.vertical = true
	_amounts.add_theme_constant_override("separation", 0)
	_amounts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_amounts)
	_amounts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chip_icon = _icon(_glyph(Glyph.COIN), Color.WHITE, WALLET_ICON)
	_gem_icon = _icon(_glyph(Glyph.ALMAZ), Color.WHITE, WALLET_ICON)
	for label: Label in [_balance, _gems]:
		var line := _line(_amounts)
		line.add_theme_constant_override("separation", WALLET_GAP)
		line.add_child(_chip_icon if label == _balance else _gem_icon)
		label.add_theme_font_override("font", _bold)
		label.add_theme_font_size_override("font_size", Design.type_size(Design.SHELL_META_SIZE, true))
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(label)
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.draw.connect(_wallet_capsule.bind(line))
	var plus := _button(row, "", _show_page.bind("design", "chips"))
	plus.name = "BuyChips"
	plus.custom_minimum_size = Vector2.ONE * LobbyTheme.MIN_TOUCH_DP
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.tooltip_text = tr("SHOP_PACKS")
	plus.accessibility_name = tr("SHOP_PACKS")
	_buy_gems = _button(_gems.get_parent(), "", _show_page.bind("design", "diamonds"))
	_buy_gems.name = "BuyDiamonds"
	_buy_gems.custom_minimum_size = Vector2.ONE * LobbyTheme.MIN_TOUCH_DP
	_buy_gems.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_buy_gems.hide()
	_wallet.resized.connect(func():
		if _home_row.visible:
			_fit_balance(_header.size.x))

func _home_header(enabled: bool) -> void:
	if enabled == _home_row.visible:
		return
	_home_row.visible = enabled
	_buy_gems.visible = enabled
	_wallet.reparent(_home_row if enabled else _header, false)
	if not enabled:
		_header.move_child(_wallet, 2)
	for label in [_balance, _gems]:
		label.get_parent().add_theme_constant_override("separation", LobbyTheme.CONTROL_PADDING if enabled else WALLET_GAP)
		label.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL if enabled else Control.SIZE_FILL
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL if enabled else Control.SIZE_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if enabled else HORIZONTAL_ALIGNMENT_LEFT
	_header.get_parent().queue_redraw()
	_style_wallet()

func _wallet_capsule(line: HBoxContainer) -> void:
	if not _emerald or _amounts.vertical:
		return
	var height := LobbyTheme.SMALL_ICON + 4 * LobbyTheme.CONTROL_PADDING
	var rect := Rect2(-LobbyTheme.CONTROL_PADDING, (line.size.y - height) * 0.5,
		line.size.x + 2 * LobbyTheme.CONTROL_PADDING, height)
	var capsule := LobbyTheme.glass(LobbyTheme.CHIP_RADIUS)
	if _home_row.visible:
		rect.position.x -= LobbyTheme.CONTROL_PADDING
		rect.size.x += LobbyTheme.CONTROL_PADDING
		rect = rect.grow(LobbyTheme.CONTROL_PADDING)
		capsule.bg_color = Color(Emerald.bg.darkened(0.24), 0.9)
	line.draw_style_box(capsule, rect)

# Keep the waiting screen's existing margins, bevels and touch geometry.
func _waiting_surface(surface: StyleBoxFlat, fill: Color = Emerald.panel) -> StyleBoxFlat:
	surface.bg_color = fill
	surface.border_color = Emerald.edge
	surface.shadow_color = Emerald.shadow
	return surface

func _waiting_button(button: Button, states: Array) -> void:
	for state in states:
		var skin := theme.get_stylebox(state, "Button").duplicate() as StyleBoxFlat
		skin.bg_color = Emerald.panel if state == "normal" else Emerald.selected
		button.add_theme_stylebox_override(state, skin)

func _style_header() -> void:
	_header.add_theme_constant_override("separation", WALLET_GAP if _emerald else LobbyTheme.CONTROL_PADDING * 2)
	var avatar: Button = _header.get_child(0)
	var settings: Button = _header.get_node("Settings")
	var ring := LobbyTheme.box(Color.TRANSPARENT, LobbyTheme.CHIP_RADIUS)
	ring.set_border_width_all(2)
	ring.border_color = Emerald.rim
	_set_icon(settings, _glyph(Glyph.GEAR), 26)
	settings.icon = IconContrast.tinted(settings.icon, Emerald.text, true, Emerald.bg)
	for button in [avatar, settings, _name]:
		button.add_theme_stylebox_override("focus", ring)
		if _emerald:
			for state in ["normal", "hover", "pressed"]:
				var fill: Color = Color.TRANSPARENT if state == "normal" else Emerald.panel
				var surface := LobbyTheme.box(fill, LobbyTheme.CHIP_RADIUS)
				if button == _name:
					surface.set_content_margin(SIDE_RIGHT, LobbyTheme.CONTROL_PADDING * 2)
				button.add_theme_stylebox_override(state, surface)
		else:
			_waiting_button(button, ["hover", "pressed"])
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_name.add_theme_color_override(state, Emerald.text)
	if not _emerald:
		settings.add_theme_stylebox_override("normal", _waiting_surface(LobbyTheme.raised(Emerald.panel, 24)))
		_name.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		_style_avatar(avatar)
	inbox.style()
	for button in [settings, inbox.bell]:
		for state in ["normal", "hover", "pressed"]:
			var disc := LobbyTheme.glass(LobbyTheme.CHIP_RADIUS, state != "normal")
			disc.set_expand_margin_all(-LobbyTheme.CONTROL_PADDING)
			button.add_theme_stylebox_override(state, disc)
		button.custom_minimum_size.y = LobbyTheme.MIN_TOUCH_DP
	_style_wallet()
	_update_header()

func _style_avatar(avatar: Button) -> void:
	for state in ["normal", "hover", "pressed"]:
		var frame := _waiting_surface(LobbyTheme.card(), Emerald.panel if state == "normal" else Emerald.selected)
		frame.set_corner_radius_all(LobbyTheme.CHIP_RADIUS)
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			frame.set_content_margin(side, LobbyTheme.CONTROL_PADDING)
		avatar.add_theme_stylebox_override(state, frame)

func _style_wallet() -> void:
	var surface := _waiting_surface(LobbyTheme.raised(Emerald.panel, LobbyTheme.CHIP_RADIUS, 0))
	surface.set_content_margin(SIDE_LEFT, LobbyTheme.BAR_PADDING)
	_wallet.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if _emerald else surface)
	_chip_icon.texture = ChipIcon if _emerald else _glyph(Glyph.COIN)
	_gem_icon.texture = GemIcon if _emerald else IconContrast.tinted(_glyph(Glyph.ALMAZ), Emerald.text, true, Emerald.gold)
	for plus: Button in [_wallet.find_child("BuyChips", true, false), _buy_gems]:
		_style_add(plus)

func _style_add(plus: Button) -> void:
	_set_icon(plus, _glyph(Glyph.PLUS), WALLET_ICON if _home_row.visible else LobbyTheme.SMALL_ICON, Emerald.ink)
	plus.add_theme_stylebox_override("focus", LobbyTheme.emerald_focus())
	for state in ["normal", "hover", "pressed"]:
		# Inset the visible disc while keeping the full touch target.
		if _emerald:
			var add := LobbyTheme.glass(LobbyTheme.CHIP_RADIUS, state == "pressed")
			add.bg_color = LobbyTheme.home_gold().lightened(0.45) if _home_row.visible and plus != _buy_gems else Emerald.rim
			var diameter := LobbyTheme.SMALL_ICON + (LobbyTheme.CONTROL_PADDING if _home_row.visible else 0)
			add.set_expand_margin_all((diameter - maxf(LobbyTheme.MIN_TOUCH_DP, LobbyTheme.touch_minimum(get_window()).x)) * 0.5)
			add.set_corner_radius_all(LobbyTheme.CHIP_RADIUS)
			plus.add_theme_stylebox_override(state, add)
			continue
		var disc := LobbyTheme.gradient_box(Emerald.rim, Emerald.gold if state == "normal" else Emerald.accent,
			LobbyTheme.SMALL_ICON, LobbyTheme.CONTROL_PADDING, true, true)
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
			avatar.add_theme_constant_override("icon_max_width", 46)
			avatar.icon = face
	_name.tooltip_text = _nickname
	_name.text = _nickname.trim_prefix("Paqon_") if not _nickname.is_empty() else tr("SHELL_GUEST")
	if not display.is_empty():
		_name.text = display
		_name.tooltip_text = display
	if Style.vip():
		_set_icon(_name, _glyph(Glyph.CROWN), LobbyTheme.SMALL_ICON, Emerald.gold)
	else:
		_name.icon = null
	_gems.add_theme_color_override("font_color", Emerald.text if _diamond_balance >= 0 else Emerald.muted)
	_gems.tooltip_text = tr("DIAMOND_COUNT") % _amount(_diamond_balance) if _diamond_balance >= 0 else tr("SHOP_DIAMONDS")
	_gems.accessibility_name = _gems.tooltip_text
	_buy_gems.tooltip_text = tr("SHOP_DIAMONDS")
	_buy_gems.accessibility_name = _buy_gems.tooltip_text
	_fit_balance(_header.size.x)
	_balance.add_theme_color_override("font_color", Emerald.text if _chip_balance >= 0 else Emerald.muted)
	_balance.tooltip_text = tr("SHOP_COUNT") % _amount(_chip_balance) if _chip_balance >= 0 else tr("SHELL_BALANCE_PENDING")
	_balance.accessibility_name = _balance.tooltip_text

func _fit_balance(width: float) -> void:
	if width <= 0 or not _wallet.is_inside_tree():
		return
	var plus := _wallet.find_child("BuyChips", true, false) as Button
	if not plus:
		return
	var touch := LobbyTheme.touch_minimum(get_window()).x
	if _home_row.visible:
		_fit_home_wallet(plus, touch)
		return
	var room := width - 4 * _header.get_theme_constant("separation") - maxf(touch, plus.custom_minimum_size.x)
	for control: Control in [_header.get_child(0), _name, inbox.bell, _header.get_node("Settings")]:
		room -= maxf(touch, control.get_combined_minimum_size().x)
	var icon_width := WALLET_ICON + WALLET_GAP
	var font_size := _balance.get_theme_font_size("font_size")
	var needed := 2 * icon_width + Design.LOBBY_GAP + WALLET_GAP
	for amount in [_chip_balance, _diamond_balance]:
		var value := _amount(amount) if amount >= 0 else "—"
		needed += ceili(_bold.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	_amounts.vertical = not _emerald or needed > room
	var target := _amounts.get_parent() if _amounts.vertical else _balance.get_parent()
	if plus.get_parent() != target:
		plus.reparent(target, false)
	_amounts.add_theme_constant_override("separation", 0 if _amounts.vertical else Design.LOBBY_GAP)
	for line in _amounts.get_children():
		line.queue_redraw()
	var available := room - icon_width - LobbyTheme.CONTROL_PADDING
	_balance.text = _wallet_text(_chip_balance, available)
	_gems.text = _wallet_text(_diamond_balance, available)

func _fit_home_wallet(plus: Button, touch: float) -> void:
	_amounts.vertical = false
	if plus.get_parent() != _balance.get_parent():
		plus.reparent(_balance.get_parent(), false)
	var gap := Design.LOBBY_GAP + 4 * LobbyTheme.CONTROL_PADDING
	_amounts.add_theme_constant_override("separation", gap)
	var inset := _home_row.get_theme_constant("margin_left")
	var width := minf(size.x, get_viewport_rect().size.x) - 2 * inset
	var fixed := WALLET_ICON + 2 * LobbyTheme.CONTROL_PADDING + maxf(touch, plus.custom_minimum_size.x)
	var budget := width - gap - 2 * fixed
	# Reserve space for the longer amount's compact form before fitting the shorter one.
	var small := mini(_chip_balance, _diamond_balance)
	var large := maxi(_chip_balance, _diamond_balance)
	var reserved := _wallet_width(_wallet_text(large, floorf(budget * 0.5)))
	var short_text := _wallet_text(small, budget - reserved)
	var long_text := _wallet_text(large, budget - _wallet_width(short_text))
	_balance.text = short_text if _chip_balance <= _diamond_balance else long_text
	_gems.text = long_text if _chip_balance <= _diamond_balance else short_text
	for line in _amounts.get_children():
		line.queue_redraw()

func _wallet_width(value: String) -> float:
	var point := _balance.get_theme_font_size("font_size")
	return ceilf(_bold.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x)

func _wallet_text(value: int, available: float) -> String:
	if value < 0:
		return "—"
	var amount := _amount(value)
	if _wallet_width(amount) > available:
		amount = _compact_amount(value, true)
		if _wallet_width(amount) > available:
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
	_sync_chrome()
	var initial := _nav.get_child_count() == 0
	var selected := 4 if page == "friends" else int([0, 1, 3, 2][tab])
	for i in TabKeys.size():
		var button := _create_nav_button(i) if initial else _nav.get_child(i) as Button
		var label := tr(TabKeys[i])
		button.text = tr("NAV_HOME") if i == 0 else (tr("NAV_CODE") if i == 3 else label)
		button.accessibility_name = label
		button.disabled = not _waiting.is_empty()
		# A toggle has already flipped by the time its pressed signal reaches us.
		button.set_pressed_no_signal(i == selected)
		if not initial and selected != _nav_active and i in [selected, _nav_active]:
			_style_nav_selection(button, i)
	_nav_active = selected
	if initial:
		_style_nav()

func _create_nav_button(i: int) -> Button:
	var button := _button(_nav, "", _navigate.bind(i))
	button.toggle_mode = true
	button.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	button.custom_minimum_size.y = Design.SHELL_NAV_HEIGHT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	if i == 2:
		button.draw.connect(_draw_create.bind(button))
	return button

func _style_nav_selection(button: Button, i: int) -> void:
	if button.button_pressed:
		button.add_theme_font_override("font", _bold)
	elif button.has_theme_font_override("font"):
		button.remove_theme_font_override("font")
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, _nav_surface(i, button.button_pressed, state == "hover"))

func _draw_create(button: Button) -> void:
	var center := Vector2(button.size.x / 2, 15)
	button.draw_circle(center, 29, Emerald.bg, true, -1, true)
	button.draw_circle(center, 26, LobbyTheme.home_gold().lightened(0.45), true, -1, true)
	var offset := 0 if _emerald else 2
	button.draw_circle(center - Vector2(0, offset), 24, LobbyTheme.home_gold(), true, -1, true)
	button.draw_texture(button.icon, center - Vector2(13, 13 + offset))

func _style_nav() -> void:
	var icons := [Glyph.HOME, Glyph.CARDS, Glyph.PLUS, Glyph.KEY, Glyph.PEOPLE]
	for button: Button in _nav.get_children():
		var i := button.get_index()
		var tint: Color = Emerald.ink if i == 2 else Color.TRANSPARENT
		button.add_theme_stylebox_override("focus", LobbyTheme.emerald_focus())
		if not _emerald:
			button.add_theme_color_override("font_disabled_color", Emerald.muted)
		elif button.has_theme_color_override("font_disabled_color"):
			button.remove_theme_color_override("font_disabled_color")
		_style_nav_selection(button, i)
		for color in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(color, Emerald.text)
		_set_icon(button, _glyph(icons[i]), 26, tint)
		if i != 2:
			var colors := Themes.colors(home_theme)
			var rim: Color = Emerald.rim if home_theme == "default" else colors.accent
			button.icon = IconContrast.tinted(button.icon, rim, true, colors.bg)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _nav_surface(index: int, active: bool, hovered: bool) -> StyleBoxFlat:
	if not _emerald:
		return LobbyTheme.box(Emerald.selected if active or hovered else Emerald.bg, LobbyTheme.CARD_RADIUS, 2)
	var surface := LobbyTheme.box(Color.TRANSPARENT, LobbyTheme.CONTROL_RADIUS)
	if active and index != 2:
		surface.set_corner_radius_all(0)
		surface.border_width_top = 2
		surface.border_color = Emerald.text
	elif hovered:
		surface = LobbyTheme.emerald_surface(active)
		if home_theme != "default":
			var colors := Themes.colors(home_theme)
			surface.bg_color = colors.bg.lerp(colors.accent, 0.2)
			surface.border_color = colors.accent
	if index != 2:
		surface.set_content_margin(SIDE_TOP, LobbyTheme.CONTROL_PADDING + 2)
		surface.set_content_margin(SIDE_BOTTOM, LobbyTheme.CONTROL_PADDING)
	return surface

func _emerald_page() -> bool:
	return _emerald and (settings_page.opened or page in EMERALD_PAGES or tab != Tab.PROFILE)

func _sync_chrome() -> void:
	var use_emerald := settings_page.opened or page in EMERALD_PAGES or (page.is_empty() and _waiting.is_empty())
	var key := Themes.active(remote_config)
	var changed := LobbyTheme.activate(key, remote_config.get("palette", {}) if remote_config.enabled else {})
	if not changed and use_emerald == _emerald and home_theme == key:
		return
	_width_state.clear()
	_emerald = use_emerald
	home_theme = key
	if changed:
		theme = _make_theme()
	var bg: Color = Themes.colors(key).bg
	backdrop_gradient.colors = PackedColorArray([bg, bg])
	for bar in [_header, _nav, _footer, _pinned_code]:
		var surface: StyleBoxFlat = bar.get_parent().get_theme_stylebox("panel")
		surface.bg_color = bg
		surface.border_color = Emerald.edge
		var padding := LobbyTheme.BAR_PADDING
		if use_emerald:
			surface.border_color = bg if bar in [_footer, _pinned_code] else Emerald.edge
			padding = 0 if bar == _header else 2 * LobbyTheme.CONTROL_PADDING
		surface.set_content_margin(SIDE_TOP, padding)
		surface.set_content_margin(SIDE_BOTTOM, padding)
	_style_header()
	_style_nav()

func _tap_feedback() -> void:
	feedback.play(feedback.tap, 30 if vibration else 0)

func _fit_touch_targets() -> void:
	_fit_inputs(_layout)
	if _fit_player_row.is_valid():
		_fit_player_row.call(LobbyTheme.touch_minimum(get_window()).x)

func _fit_inputs(container: Control) -> void:
	var minimum := LobbyTheme.touch_minimum(get_window())
	# Keep authored sizes so returning from a short window restores the original layout.
	var inputs := container.find_children("*", "BaseButton", true, false)
	inputs.append_array(container.find_children("*", "LineEdit", true, false))
	for control: Control in inputs:
		var base: Vector2 = control.get_meta(&"lobby_minimum", control.custom_minimum_size)
		var target := base.max(minimum)
		if target != control.custom_minimum_size:
			control.set_meta(&"lobby_minimum", base)
			control.custom_minimum_size = target

func _prepare_card(card: Control) -> void:
	_fit_inputs(card)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	_allow_swipe(card)

func _allow_swipe(container: Control) -> void:
	# A swipe can start on a button or on the panel that contains it.
	for control: Control in container.find_children("*", "Control", true, false):
		if control.mouse_filter == Control.MOUSE_FILTER_STOP and not control is LineEdit:
			control.mouse_filter = Control.MOUSE_FILTER_PASS

func _finish_scroll(offset: int) -> void:
	_fit_touch_targets()
	_allow_swipe(_body)
	if offset == 0 and _animate_page:
		for item in _body.get_children():
			if item is Control:
				Motion.enter(item, item.get_index())
	_animate_page = false
	_scroll.set_deferred("scroll_vertical", offset)

var _animate_page := false

func can_update_home() -> bool:
	return tab == Tab.PROFILE and page.is_empty() and is_visible_in_tree() and not _suspended \
		and _room.is_empty() and room_code.is_empty() and _waiting.is_empty() \
		and not settings_page.opened and not settings_page.dialog.visible

func refresh_home(config: Dictionary) -> void:
	if remote_config == config:
		return
	var focus := _home_focus()
	remote_config = config
	_render(false)
	_restore_home_focus(focus)

func _render(reset_scroll := true) -> void:
	if _opening_page:
		return
	_sync_polling()
	_sync_ad_placement()
	if page != "design" and page != "economy":
		Style.trim()
	_sync_chrome()
	_animate_page = reset_scroll
	_fit_keyboard(null, 0)
	_home_header(tab == Tab.PROFILE and page.is_empty() and not settings_page.opened and _waiting.is_empty())
	_fit_width()
	_body.add_theme_constant_override("separation", Design.LOBBY_GAP if _emerald_page() else Design.LOBBY_PADDING)
	var previous := _scroll.scroll_vertical
	_fit_player_row = Callable()
	_table_list_view = null
	pages.friend_list = null
	_table_refresh = null
	_table_filters = null
	home_art = null
	_header.get_parent().queue_redraw()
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
		if not _emerald_page():
			_waiting_button(cancel, ["normal", "hover", "pressed"])
			cancel.add_theme_stylebox_override("focus", LobbyTheme.emerald_focus())
			cancel.add_theme_color_override("font_color", Emerald.text)
		_set_icon(cancel, _glyph(Glyph.BACK), Design.SHELL_ICON_SIZE, Emerald.rim)
		_finish_scroll(0)
		return
	if not _room_error.is_empty() and (tab != Tab.PRIVATE or not _room.is_empty()):
		_status_card(tr(_room_error), Glyph.LOCK)
	if reset_scroll and can_update_home():
		entering_home.emit()
		_sync_chrome()
	match tab:
		Tab.PROFILE: _build_profile()
		Tab.OPEN: _build_open()
		Tab.PRIVATE: _build_private()
		Tab.CREATE: _build_configurator()
	_finish_scroll(0 if reset_scroll else previous)

func _build_profile() -> void:
	match page:
		"inbox":
			inbox.build()
		"tournament":
			cup.build(self)
		"friends":
			pages.friends(self)
		"account":
			TableStyle.heading(self, tr("PROFILE_TITLE"), _glyph(Glyph.AVATAR))
			profile_page.build()
		"economy":
			TableStyle.heading(self, tr("ECONOMY_TITLE"), Home.Gift)
			_build_economy()
		"ranking":
			TableStyle.heading(self, tr("GAME_RATING"), _glyph(Glyph.RANK))
			_build_economy()
		"design":
			pages.store(self)
		"rules":
			TableStyle.heading(self, tr("SHELL_RULES"), _glyph(Glyph.BOOK))
			Sections.rules(self)
		_:
			if not cup_notice.is_empty():
				_status_card(cup_notice, Glyph.RANK)
			Home.build(self)

func _build_open() -> void:
	var title_row := TableStyle.heading(self, tr("SHELL_OPEN_TITLE"), _glyph(Glyph.CARDS), true)
	var refresh := _button(title_row, "", _fetch_tables)
	TableStyle.round_icon(self, refresh, Glyph.REFRESH)
	refresh.accessibility_name = tr("SHELL_REFRESH")
	refresh.tooltip_text = tr("SHELL_REFRESH")
	refresh.custom_minimum_size = Vector2.ONE * LobbyTheme.BADGE_SIZE
	refresh.disabled = _loading
	_table_refresh = refresh
	_build_table_filters()
	_table_list()

func _build_table_filters() -> void:
	var filter_card := VBoxContainer.new()
	filter_card.add_theme_constant_override("separation", Design.ACTION_GAP)
	_body.add_child(filter_card)
	_table_filters = filter_card
	var strip := _line(filter_card)
	var count := int(_filters.mode != "") + int(_filters.get("throw", "") != "")
	count += int(_filters.players != 0) + int(_filters.entry >= 0)
	var filter_text := tr("FIND_FILTERS") + (" (%d)" % count if count else "")
	_selector(strip, filter_text, Glyph.ANY, _show_filters or count > 0, func():
		_show_filters = not _show_filters
		_expanded_filter = ""
		_refresh_rows(), true)
	_filter_choices(strip, filter_card, "players", Glyph.PEOPLE,
		[0, 2, 3, 4, 5, 6], [tr("SHELL_PLAYERS"), "2", "3", "4", "5", "6"])
	_filter_choices(strip, filter_card, "entry", Glyph.COIN,
		[-1] + _entry_tiers, [tr("SHELL_ANY")] + _fee_labels())
	if _show_filters:
		_extra_filters(_card(filter_card))
	if _auto_fill:
		_label(filter_card, tr("AUTO_RIVALS"), Design.SHELL_META_SIZE, Palette.muted).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _extra_filters(filter_card: Container) -> void:
	_label(filter_card, tr("TABLE_MODE"), Design.SHELL_META_SIZE, Emerald.accent, BrandFont)
	var mode := _line(filter_card)
	_selector(mode, tr("SHELL_ANY"), Glyph.ANY, _filters.mode == "", _filter.bind("mode", ""), true)
	_selector(mode, tr("PODKIDNOY"), Glyph.THROW, _filters.mode == "podkidnoy", _filter.bind("mode", "podkidnoy"), true)
	_selector(mode, tr("TRANSFER_SHORT"), Glyph.TRANSFER, _filters.mode == "perevodnoy", _filter.bind("mode", "perevodnoy"), true)
	_label(filter_card, tr("TABLE_THROW"), Design.SHELL_META_SIZE, Emerald.accent, BrandFont)
	var throw_rules := _line(filter_card)
	_selector(throw_rules, tr("FIND_ANY"), Glyph.ANY, _filters.get("throw", "") == "", _filter.bind("throw", ""), true)
	_selector(throw_rules, tr("LOBBY_NEIGHBORS"), Glyph.ADJACENT,
		_filters.get("throw", "") == "neighbors", _filter.bind("throw", "neighbors"), true)
	_selector(throw_rules, tr("LOBBY_ALL"), Glyph.CROWN,
		_filters.get("throw", "") == "all", _filter.bind("throw", "all"), true)

func _status_card(message: String, glyph: int) -> void:
	var row := _line(_card(_body))
	var texture := _glyph(glyph) as Texture2D
	texture = TableStyle.icon(texture) if _emerald_page() else IconContrast.tinted(texture, Emerald.accent, true, Emerald.bg)
	row.add_child(_icon(texture, Color.WHITE, Design.SHELL_ICON_SIZE))
	var label := _label(row, message, Design.SHELL_BODY_SIZE, Emerald.text, _bold)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _refresh_rows(rebuild_filters := true) -> void:
	var offset := _scroll.scroll_vertical
	var start := _table_filters.get_index()
	# Keep live cards attached so focus and scroll survive directory updates.
	for child in _body.get_children().slice(start + 1):
		if child != _table_list_view:
			_body.remove_child(child)
			child.queue_free()
	if rebuild_filters:
		_body.remove_child(_table_filters)
		_table_filters.queue_free()
		_build_table_filters()
		_body.move_child(_table_filters, start)
	_table_list()
	_finish_scroll(offset)

func _table_list() -> void:
	var index := _table_filters.get_index() + 1
	if not _data_error.is_empty():
		_status_card(tr(_data_error), Glyph.REFRESH)
		_body.move_child(_body.get_child(-1), index)
		index += 1
	var filtered := {}
	for table: Dictionary in _tables:
		if _matches_filters(table.options):
			filtered[str(table.id)] = table
	if not filtered.is_empty():
		if not _table_list_view:
			_table_list_view = VirtualList.new()
			_body.add_child(_table_list_view)
			_table_list_view.setup(_scroll, "id", _table_variant, _room_item, _prepare_card)
		_body.move_child(_table_list_view, index)
		_table_list_view.set_rows(filtered.values())
		return
	if _table_list_view:
		_body.remove_child(_table_list_view)
		_table_list_view.queue_free()
		_table_list_view = null
	if _data_error.is_empty():
		if not _next_cursor.is_empty():
			_more_tables.call_deferred()
		if not _loading:
			_empty_tables()

func _matches_filters(options: Dictionary) -> bool:
	return (_filters.mode == "" or _filters.mode == options.mode) \
		and (_filters.get("throw", "") == "" or _filters.throw == options.throw) \
		and (_filters.players == 0 or _filters.players == int(options.players)) \
		and (_filters.entry < 0 or _filters.entry == int(options.entry))

func _empty_tables() -> void:
	var filtered: bool = _filters.mode != "" or _filters.players != 0 or _filters.entry >= 0 or _filters.get("throw", "") != ""
	var short := _show_filters or not _expanded_filter.is_empty()
	TableStyle.scene(_body, Design.SHELL_TILE_HEIGHT if short else Design.SHELL_HERO_HEIGHT)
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
	_refresh_rows()

func _configure_public() -> void:
	_room_type = "public_create"
	select_tab(Tab.CREATE, false)

func _table_variant(table: Dictionary) -> int:
	return int(int(table.options.entry) > 0)

func _room_item(parent: Container, table: Dictionary) -> PanelContainer:
	var options: Dictionary = table.options
	var panel := _card(parent)
	var card := panel.get_parent() as PanelContainer
	var row := _line(panel)
	var badge := TableStyle.host_badge(row, str(table.host).trim_prefix("Paqon_"))
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	var host := _label(details, str(table.host).trim_prefix("Paqon_"), Design.SHELL_BODY_SIZE, Palette.brand, _bold)
	host.autowrap_mode = TextServer.AUTOWRAP_OFF
	host.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var mode := _label(details, "", Design.SHELL_META_SIZE - 2)
	var join := _button(row, tr("LOBBY_JOIN"), func(): _send("public_join", str(card.get_meta(&"item").id)), true)
	_set_icon(join, _glyph(Glyph.ENTER), LobbyTheme.SMALL_ICON, Palette.panel)
	join.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
	join.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rule := ColorRect.new()
	rule.color = Emerald.edge
	rule.custom_minimum_size.y = 1
	panel.add_child(rule)
	var specs := _line(panel)
	var fee := _table_stat(specs, ChipIcon, BoxContainer.ALIGNMENT_BEGIN)
	var deck := _table_stat(specs, TableStyle.icon(_glyph(Glyph.CARDS)), BoxContainer.ALIGNMENT_CENTER)
	var seats := _table_stat(specs, TableStyle.icon(_glyph(Glyph.PEOPLE)), BoxContainer.ALIGNMENT_END)
	if int(options.entry) > 0:
		_label(panel, tr("TABLE_FEE"), Design.SHELL_META_SIZE - 2)
	card.set_meta(&"bind_item", func(item: Dictionary):
		var rules: Dictionary = item.options
		host.text = str(item.host).trim_prefix("Paqon_")
		badge.text = host.text.left(1).to_upper()
		mode.text = "%s · %s" % [_mode_name(rules.mode), _throw_name(rules.throw)]
		fee.text = _amount(int(rules.entry))
		deck.text = str(int(rules.deck))
		seats.text = "%d/%d" % [int(item.occupied), int(rules.players)]
		join.accessibility_description = host.text)
	return card

func _table_stat(parent: Container, texture: Texture2D, alignment: int) -> Label:
	var group := _line(parent)
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.alignment = alignment
	group.add_child(_icon(texture, Color.WHITE, LobbyTheme.SMALL_ICON))
	var label := _single_line(group, "", Emerald.text)
	label.add_theme_font_override("font", _bold)
	return label

func _build_private() -> void:
	if not _room.is_empty() and (not _room.host or not _room.occupied.has(false)):
		_show_invites = false
	if _show_invites:
		TableStyle.heading(self, tr("FRIEND_INVITE"), _glyph(Glyph.PEOPLE))
	else:
		TableStyle.heading(self, tr("ROOM_WAIT" if not _room.is_empty() else "SHELL_PRIVATE_TITLE"), _glyph(Glyph.LOCK))
	if not _room.is_empty():
		_build_room()
		return
	TableStyle.scene(_body, Design.SHELL_HERO_HEIGHT)
	var join := _card(_body)
	_label(join, tr("SHELL_JOIN_CODE"), Design.SHELL_SECTION_SIZE, Emerald.accent, BrandFont)
	_code_field(join)
	var join_actions := _line(join)
	join_actions.name = "JoinActions"
	var enter := _button(join_actions, tr("LOBBY_JOIN"), _submit_code.bind("join"), true)
	enter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_icon(enter, _glyph(Glyph.ENTER), LobbyTheme.SMALL_ICON, Palette.panel)
	var watch := _button(join_actions, tr("LOBBY_WATCH"), _submit_code.bind("watch"))
	watch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_icon(watch, _glyph(Glyph.EYE), LobbyTheme.SMALL_ICON, Palette.accent)
	_code_error = _label(join, tr(_room_error) if not _room_error.is_empty() else "", Design.SHELL_META_SIZE, Emerald.rim, _bold)
	_code_error.custom_minimum_size.y = _bold.get_height(Design.SHELL_META_SIZE) * 2
	_code_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var options: Dictionary = _room.options
	_label(panel, _match_summary(options))
	if int(options.entry) > 0:
		_label(panel, tr("TABLE_FEE"), Design.SHELL_META_SIZE, Palette.brand)
	_label(panel, "%s %s  ·  %s" % [_amount(int(options.entry)), tr("LOBBY_CHIPS"),
		_throw_name(options.throw)], Design.SHELL_META_SIZE)
	for line in panel.get_children():
		if line is Label:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
		var invite := _selector(_body, tr("FRIEND_INVITE"), Glyph.PEOPLE, false, _toggle_invites)
		invite.use_champagne()

func _toggle_invites() -> void:
	_show_invites = not _show_invites
	_render()

func _build_configurator() -> void:
	var compact := LobbyTheme.touch_minimum(get_window()).y > Design.TOUCH
	var local := _room_type == "practice"
	_body.add_theme_constant_override("separation", Design.ACTION_GAP)
	var title_key := "PRACTICE" if local else ("SHELL_CREATE_ROOM" if _room_type == "create" else "TABLE_NEW")
	TableStyle.heading(self, tr(title_key), _glyph(Glyph.BOT if local else Glyph.CARDS))
	var room_types := _line(_body)
	_selector(room_types, tr("TABLE_PUBLIC"), Glyph.GLOBE, _room_type == "public_create", _change_room_type.bind("public_create"), true)
	_selector(room_types, tr("TABLE_PRIVATE"), Glyph.LOCK, _room_type == "create", _change_room_type.bind("create"), true)
	_selector(room_types, tr("PRACTICE_SHORT"), Glyph.BOT, local, _change_room_type.bind("practice"), true)
	if local:
		TableStyle.scene(_body, Design.SHELL_TILE_HEIGHT, true, true)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", LobbyTheme.CONTROL_PADDING if compact else Design.ACTION_GAP)
	_body.add_child(form)
	if not local:
		if not _advanced_table and not compact:
			form.size_flags_vertical = Control.SIZE_EXPAND_FILL
			TableStyle.scene(form, Design.SHELL_NAV_HEIGHT, false, true)
		_bet_selector(form)
		_player_choices(form)
	if local:
		_speed_choices(form)
		_label(form, tr("TABLE_MODE"), Design.SHELL_META_SIZE, Emerald.accent, BrandFont)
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
			var details := _label(form, summary)
			details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if local or _advanced_table:
		_deck_choices(form, local)
	_footer.get_parent().show()
	var title := tr("TABLE_NEW" if _room_type == "public_create" else "SHELL_CREATE_ROOM")
	var cost := "%s · %s" % [title, tr("SHOP_COUNT") % _amount(int(_settings.entry))]
	var start := _button(_footer, tr("TABLE_PRACTICE") if local else cost, _launch, true)
	var point := Design.type_size(Design.SHELL_SECTION_SIZE + 2, true) if local else Design.SHELL_SECTION_SIZE + 2
	var limit := float(Design.WIDTH) - 2 * (Design.LOBBY_PADDING + Design.LOBBY_GAP) - LobbyTheme.SMALL_ICON - Design.LOBBY_GAP
	while not local and point > Design.SHELL_META_SIZE and BrandFont.get_string_size(start.text, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x > limit:
		point -= 1
	start.add_theme_font_size_override("font_size", point)
	_set_icon(start, _glyph(Glyph.PLAY if local else Glyph.CARDS), LobbyTheme.SMALL_ICON, Palette.panel)
	if not local and _chip_balance >= 0 and _settings.entry > _chip_balance:
		start.disabled = true
		_label(form, tr("SHELL_LOW_BALANCE"), Design.SHELL_META_SIZE, Palette.muted)

func _player_choices(form: Container) -> void:
	var group := BoxContainer.new()
	# Never publish a horizontal minimum before the final touch widths are known.
	group.vertical = true
	group.add_theme_constant_override("separation", LobbyTheme.CONTROL_PADDING)
	form.add_child(group)
	var title := _label(group, tr("SHELL_PLAYERS"), Design.SHELL_META_SIZE, Emerald.text, _bold)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.custom_minimum_size.x = Design.SHELL_NAV_HEIGHT + Design.LOBBY_PADDING
	var players := _line(group)
	players.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for count in range(2, 7):
		var choice := _selector(players, str(count), Glyph.PEOPLE, _settings.players == count, _change.bind("players", count))
		choice.custom_minimum_size.x = LobbyTheme.MIN_TOUCH_DP
		choice.glyph.custom_minimum_size = Vector2.ONE * Design.SHELL_SECTION_SIZE
	_fit_player_row = func(touch_width: float):
		players.add_theme_constant_override("separation", ceili(Design.ACTION_GAP * touch_width / LobbyTheme.MIN_TOUCH_DP))
		var width := minf(get_viewport_rect().size.x, Design.SHELL_MAX_WIDTH) - 2 * Design.LOBBY_PADDING
		var needed := players.get_combined_minimum_size().x + title.custom_minimum_size.x + LobbyTheme.CONTROL_PADDING
		group.vertical = needed > width or get_window().size.x <= 430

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
		_label(form, tr("TABLE_THROW"), Design.SHELL_META_SIZE, Emerald.accent, BrandFont)
		var rules := _line(form)
		_selector(rules, tr("LOBBY_ALL"), Glyph.CROWN, _settings.throw == "all", _change.bind("throw", "all"))
		_selector(rules, tr("LOBBY_NEIGHBORS"), Glyph.ADJACENT, _settings.throw == "neighbors", _change.bind("throw", "neighbors"))
	if local:
		_label(form, tr("TABLE_DECK"), Design.SHELL_META_SIZE, Emerald.accent, BrandFont)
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
	row.add_child(_icon(TableStyle.icon(_glyph(icon)), Color.WHITE, 20))
	var label := _label(row, tr(title), Design.SHELL_META_SIZE, Palette.brand, _bold)
	label.custom_minimum_size.x = Design.SHELL_TILE_HEIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return row

func _bet_selector(form: Container) -> void:
	var stepper := BetStepper.new()
	stepper.emerald = true
	stepper.set_state(_settings.entry, _chip_balance, _entry_tiers)
	stepper.value_changed.connect(func(amount: int): _change("entry", amount))
	form.add_child(stepper)
	var notes := PackedStringArray()
	if _settings.entry > 0:
		notes.append(tr("TABLE_FEE"))
	if _chip_balance >= 0:
		var suggested := BetStepper.recommended(_chip_balance, _entry_tiers)
		var text := tr("SHOP_COUNT") % _amount(suggested) if suggested else tr("STYLE_FREE")
		notes.append(tr("BET_SUGGESTED") % text)
	if not notes.is_empty():
		var note := _label(form, "  ·  ".join(notes), Design.SHELL_META_SIZE - 2, Emerald.muted)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _build_economy() -> void:
	var empty := _profile.is_empty()
	if empty and page == "economy":
		pages.Tile.banner(self, "", Design.SHELL_HERO_HEIGHT)
	if not _data_error.is_empty():
		if empty:
			Sections.center_message(self, tr(_data_error))
			_footer.get_parent().show()
		else:
			_status_card(tr(_data_error), Glyph.REFRESH)
		var actions := _footer if empty else _body
		_selector(actions, tr("ECONOMY_RETRY"), Glyph.REFRESH, false, _request_data.bind("profile"))
		if _data_error == "ONLINE_OFFLINE":
			var practice := _selector(actions, tr("PRACTICE"), Glyph.BOT, false, _configure_practice)
			if empty:
				practice.use_champagne()
	if empty:
		return
	if page == "economy":
		_build_bonus()
	var filters := _line(_body)
	_selector(filters, tr("ECONOMY_WEEKLY"), Glyph.CLOCK, _weekly, _rank_period.bind(true))
	_selector(filters, tr("ECONOMY_OVERALL"), Glyph.CROWN, not _weekly, _rank_period.bind(false))
	var ranks: Array = _profile.get("weekly" if _weekly else "overall", [])
	Sections.ranks(self, ranks.slice(0, 2) if page == "economy" else ranks)

func _build_bonus() -> void:
	var compact := LobbyTheme.touch_minimum(get_window()).y > Design.TOUCH
	if compact:
		_body.add_theme_constant_override("separation", LobbyTheme.CONTROL_PADDING)
	var height := Design.SHELL_TILE_HEIGHT if compact else Design.SHELL_HERO_HEIGHT
	pages.Tile.banner(self, tr("SHOP_COUNT") % _amount(int(_profile.balance)), height)
	var label := tr("ECONOMY_CLAIMED") if _profile.daily_claimed else tr("ECONOMY_BONUS") % int(_profile.daily_chips)
	if _profile.get("first_daily_diamond", false) and not _profile.daily_claimed:
		label = tr("FIRST_BONUS") % int(_profile.daily_chips)
	var bonus := _selector(_body, label, Glyph.COIN, false, _request_data.bind("bonus"))
	bonus.name = "DailyBonus"
	bonus.disabled = _profile.daily_claimed or _loading
	bonus.custom_minimum_size.y = Design.action_height(self)
	if not bonus.disabled:
		bonus.use_champagne()
		bonus.glyph.texture = ChipIcon
		Motion.pulse(bonus.surface)
	_build_reward(_body)
	var row := _line(_body)
	var heading := _label(row, tr("GAME_RATING"), Design.SHELL_SECTION_SIZE, Emerald.accent, BrandFont)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var more := _button(row, tr("SHELL_ALL_PLAYERS"), _show_page.bind("ranking"))
	more.custom_minimum_size.y = LobbyTheme.MIN_TOUCH_DP
	_set_icon(more, _glyph(Glyph.PEOPLE), LobbyTheme.SMALL_ICON)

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
		var button := IconChoicePill.new()
		button.set_choice(label, _glyph(Glyph.PLAY), false, false, true)
		button.custom_minimum_size.y = Design.action_height(self)
		panel.add_child(button)
		button.use_emerald()
		button.glyph.texture = IconContrast.tinted(_glyph(Glyph.PLAY), Emerald.text, false)
		button.pressed.connect(_check_reward)
		Motion.pulse(button.surface)
	var remaining := maxi(0, int(offer.limit) - int(offer.used))
	var text := tr("AD_LIMIT") if rewards.at_limit() else tr("AD_REMAINING") % [remaining, int(offer.limit)]
	_label(panel, text, Design.SHELL_META_SIZE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not rewards.status.is_empty():
		var status := _label(panel, tr(rewards.status), Design.SHELL_META_SIZE, Emerald.accent)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func handle_back() -> bool:
	if settings_page.opened:
		settings_page.close()
	elif not _waiting.is_empty():
		return false
	elif _show_invites:
		_toggle_invites()
	elif page == "design" and pages.section == "stickers" and not pages.stickers.selected.is_empty():
		pages._tab(self, "stickers")
	elif page == "design" and not pages.confirming.is_empty():
		pages._tab(self, pages.section)
	elif tab == Tab.OPEN and not _expanded_filter.is_empty():
		_expanded_filter = ""
		_refresh_rows()
	elif tab == Tab.OPEN and _show_filters:
		_show_filters = false
		_refresh_rows()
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
			_restore_home_focus(previous.get("home_focus", ""))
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
	var buy: Button = _wallet.find_child("BuyChips", true, false)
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
	analytics.record("quick")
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
	_room_error = ""
	_code_error.text = ""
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

func _home_focus() -> String:
	var focused := get_viewport().gui_get_focus_owner()
	if focused and _body.is_ancestor_of(focused) and (focused.name == "CampaignBanner" or focused.name.begins_with("Shortcut_")):
		return focused.name
	return ""

func _restore_home_focus(key: String) -> void:
	if key.is_empty():
		return
	var target := _body.find_child(key, true, false) as Button
	if not target:
		target = _body.find_child("QuickPlay", true, false) as Button
	if target:
		target.grab_focus()

func _show_page(next: String, shop_section := "vip", remember := true) -> void:
	var now := Time.get_ticks_msec()
	if next in ["account", "design"] and page == next and not settings_page.opened and (next == "account" or pages.section == shop_section) and now - _last_open < 350:
		return
	_last_open = now
	cup_notice = ""
	if next.is_empty():
		_history.clear()
	elif remember and page != next:
		_history.append({"tab": tab, "page": page, "section": pages.section,
			"home_focus": _home_focus(), "settings": settings_page.opened, "scroll": _scroll.scroll_vertical})
	settings_page.opened = false
	if next == "tournament":
		cup.event = {}
	if next == "account":
		profile_page.begin()
	if next == "design":
		if page != next:
			analytics.record("shop")
		pages.section = shop_section
		pages.slot = "scene"
		pages.confirming = ""
	_checking_reward = false
	tab = Tab.PROFILE
	page = next
	_data_error = ""
	# Cached profile delivery and member signals can complete synchronously.
	_opening_page = true
	if page in ["economy", "ranking", "design", "friends", "tournament"]:
		pages.confirming = ""
		members.status = ""
		_request_data("cached")
	if page == "account":
		_request_data("cached" if portrait.loaded else "profile")
	elif page == "friends":
		members.request("list")
	elif page == "design":
		members.ensure_prices()
	_opening_page = false
	_render_nav()
	_render()

func _request_data(kind: String) -> void:
	_loading = true
	if kind == "tables" and _table_refresh and not _tables.is_empty() and not _table_cards.is_empty() and _data_error.is_empty():
		_table_refresh.disabled = true
		_sync_polling()
	else:
		_data_error = ""
		_render(false)
	data_requested.emit(kind)

func _near_end(value: float) -> void:
	var bar := _scroll.get_v_scroll_bar()
	if value <= 0 or value + bar.page < bar.max_value - 1 or _suspended or not is_visible_in_tree():
		return
	if page == "friends" or _show_invites:
		members.more_friends()
	elif _can_refresh_tables():
		_more_tables.call_deferred()

func _more_tables() -> void:
	if _loading or not _can_refresh_tables() or _next_cursor.is_empty():
		return
	table_cursor = _next_cursor
	_next_cursor = ""
	_request_data("tables")

func _fetch_tables() -> void:
	_automatic_poll = false
	_poll_seconds = TABLE_POLL_MIN
	table_cursor = ""
	_request_data("tables")

func _rank_period(weekly: bool) -> void:
	_weekly = weekly
	_render(false)

func _filter(key: String, value: Variant) -> void:
	_expanded_filter = ""
	_filters[key] = value
	_refresh_rows()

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
	panel.add_theme_stylebox_override("panel", TableStyle.card() if _emerald_page() else _waiting_surface(LobbyTheme.card()))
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
	if _emerald_page():
		if color == Palette.brand or color == Palette.ink:
			color = Emerald.text
		elif color == Palette.muted:
			color = Emerald.muted
		elif color == Palette.accent or color == Palette.deep:
			color = Emerald.accent
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", Design.type_size(font_size, font_size > Design.SHELL_BODY_SIZE))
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
	if _emerald_page() and parent != _nav:
		TableStyle.action(button, primary, parent == _footer)
	elif primary:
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
	if _emerald_page():
		row.add_child(_icon(TableStyle.icon(icon), Color.WHITE, LobbyTheme.SMALL_ICON))
		var text := _label(row, title, Design.SHELL_SECTION_SIZE, Emerald.accent, BrandFont)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return row
	row.custom_minimum_size.y = Design.SHELL_ICON_SIZE + Design.LOBBY_GAP
	_badge(row, TableStyle.icon(icon), Emerald.panel, LobbyTheme.SMALL_ICON, 32)
	var compact := LobbyTheme.touch_minimum(get_window()).y > Design.TOUCH
	var heading := Design.SHELL_TITLE_SIZE if compact else Design.SHELL_SECTION_SIZE
	var label := _label(row, title, 26 if font else heading, Emerald.accent, font if font else _bold)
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
	if _emerald_page() and fill == Palette.tint:
		fill = Emerald.bg
		texture = TableStyle.icon(texture)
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
		_refresh_rows(), true)
	if not expanded:
		return
	var grid := GridContainer.new()
	grid.columns = 3 if key == "players" else 2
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
	if _emerald_page():
		button.use_emerald()
		if glyph == Glyph.COIN:
			button.glyph.texture = ChipIcon
		button.custom_minimum_size.y = LobbyTheme.MIN_TOUCH_DP if not stacked else Design.LOBBY_CONTROL_HEIGHT
	if Design.text_scale > 1.0 and tab == Tab.CREATE and not title.is_valid_int():
		button.caption.add_theme_font_size_override("font_size", Design.type_size(Design.SHELL_META_SIZE, true))
		button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, Design.SHELL_NAV_HEIGHT + (Design.SHELL_ICON_SIZE if stacked else 0))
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
	TableStyle.code_field(code)
	bind_keyboard(code)
	parent.add_child(code)
	code.text_changed.connect(func(value: String):
		var caret := code.caret_column
		_join_code = value.strip_edges().to_upper().left(code.max_length)
		if code.text != _join_code:
			code.text = _join_code
			code.caret_column = mini(caret, code.text.length())
		_room_error = ""
		if is_instance_valid(_code_error):
			_code_error.text = "")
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
func _sized_texture(icon: Texture2D, extent: int) -> Texture2D:
	var image := IconContrast.pixels(icon)
	if image == null:
		return icon
	var fitted := ImageTexture.create_from_image(image)
	fitted.set_meta("icon_pixels", image)
	var ratio := float(extent) / maxi(image.get_width(), image.get_height())
	fitted.set_size_override(Vector2i((Vector2(image.get_size()) * ratio).round()))
	return fitted

func _set_icon(button: Button, icon: Texture2D, extent := Design.SHELL_ICON_SIZE,
		ink := Color.TRANSPARENT) -> void:
	var fitted := _fit_icon(icon, extent)
	if _emerald_page() and not button.text.is_empty() and button != _name and button.get_parent() != _nav:
		ink = button.get_theme_color("font_color")
		if ink == Emerald.text:
			fitted = TableStyle.icon(fitted)
			ink = Color.TRANSPARENT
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
	var disabled_ink: Color = Emerald.muted if _emerald_page() else Palette.muted
	var muted := IconContrast.tinted(original, disabled_ink, false)
	button.draw.connect(func():
		var color: Color = disabled_ink if button.disabled else ink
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
	skin.default_font_size = Design.type_size(Design.SHELL_BODY_SIZE, true)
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
	if LobbyTheme.themed():
		var popup := LobbyTheme.emerald_surface()
		popup.bg_color = LobbyTheme.tokens.popup
		skin.set_stylebox("panel", "PopupMenu", popup)
		skin.set_stylebox("hover", "PopupMenu", LobbyTheme.emerald_surface())
		for state in ["font_color", "font_hover_color"]:
			skin.set_color(state, "PopupMenu", Emerald.text)
	skin.set_icon("checked", "CheckButton", LobbyTheme.switch_icon(true))
	skin.set_icon("unchecked", "CheckButton", LobbyTheme.switch_icon(false))
	for state in ["checked", "unchecked"]:
		skin.set_icon(state + "_disabled", "CheckButton", skin.get_icon(state, "CheckButton"))
	return skin

func supports_high_fps() -> bool:
	return DisplayServer.screen_get_refresh_rate() >= 119.0

func apply_fps_profile() -> void:
	var target := 60 if fps_profile == 120 and not supports_high_fps() else fps_profile
	if Engine.max_fps != target:
		Engine.max_fps = target
		fps_changed.emit()

func _load_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(preferences_path) != OK:
		return
	var saved_fps := int(config.get_value("app", "fps", 60))
	fps_profile = saved_fps if saved_fps in [30, 60, 120] else 60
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
	reactions_enabled = bool(config.get_value("app", "reactions", true))
	reduced_motion = bool(config.get_value("app","reduced_motion",false))
	vibration = bool(config.get_value("app", "vibration", true))
	AudioServer.set_bus_mute(0, bool(config.get_value("app", "mute", false)))

func save_preferences() -> bool:
	var config := ConfigFile.new()
	for key in _settings:
		config.set_value("table", key, _settings[key])
	config.set_value("app", "fps", fps_profile)
	config.set_value("app", "reactions", reactions_enabled)
	config.set_value("app","reduced_motion",motion_preference)
	config.set_value("app", "vibration", vibration)
	config.set_value("app", "mute", _previous_mute if _suspended else AudioServer.is_bus_mute(0))
	config.set_value("app", "language", TranslationServer.get_locale())
	var error := config.save(preferences_path)
	if error != OK:
		push_error("Could not save lobby preferences: " + error_string(error))
	return error == OK
