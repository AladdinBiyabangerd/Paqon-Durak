extends Node

const Motion = preload("res://scenes/ui/components/UiMotion.gd")
const LobbyTheme = preload("res://scripts/lobby_theme.gd")
const Design = preload("res://scripts/table_theme.gd")
static var E = LobbyTheme.Emerald
const WEB = "https://appsbackend.up.railway.app/apps/paqon-durak/"
const PLAY = "https://play.google.com/store/account/subscriptions?sku=paqon_vip&package=az.paqon.durak"
const EMAIL = "mailto:aladdinbiyabangerd@gmail.com?subject="
var ui
var opened := false
var showing_notices := false
var previous_scroll := 0
var message := ""
var dialog := preload("res://scenes/ui/components/GameDialog.gd").new()

func setup(shell) -> void:
	ui = shell
	ui.members.notices_changed.connect(_refresh_notices)
	add_child(dialog)
	GuestIdentity.account_status.connect(_status)
	GuestIdentity.signed_out.connect(_clear_account)

func _clear_account() -> void:
	ui._room.clear()
	ui.room_code = ""
	ui.select_tab(ui.Tab.PROFILE, false)
	ui.identity_changed("")
	open()

func _status(key: String) -> void:
	message = key
	if opened:
		ui._render(false)
	elif not key.is_empty() and key != "MEMBER_WAIT":
		dialog.present(tr("ACCOUNT"), tr(key), dialog.ACCOUNT, false, true)
		dialog.add_action(tr("CLOSE"), dialog.BACK, Callable(), true)

func open() -> void:
	if opened:
		return
	showing_notices = false
	previous_scroll = ui._scroll.scroll_vertical
	opened = true
	message = ""
	ui._render()

func close() -> void:
	if showing_notices:
		showing_notices = false
		ui._render()
		if ui._keyboard_settings:
			ui._body.find_child("SET_NOTICES", true, false).grab_focus.call_deferred()
		return
	opened = false
	ui._render()
	ui._scroll.set_deferred("scroll_vertical",previous_scroll)
	if ui._keyboard_settings:
		ui._header.get_node("Settings").grab_focus()

func build() -> void:
	ui._pinned_code.get_parent().show()
	ui._pinned_code.show()
	var key := "SET_NOTICES" if showing_notices else "SHELL_SETTINGS"
	var glyph: Texture2D = ui._glyph(ui.Glyph.VIBRATE if showing_notices else ui.Glyph.GEAR)
	var top: HBoxContainer = ui.TableStyle.heading(ui, tr(key), glyph, false, true)
	var back := top.get_child(0) as Button
	back.name = "SettingsBack"
	if ui._keyboard_settings:
		back.grab_focus.call_deferred()
	if not message.is_empty():
		ui._label(ui._pinned_code, tr(message), Design.SHELL_META_SIZE, E.accent).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if showing_notices:
		_notifications()
		return
	_account()
	_game()
	_links()
	var version := GuestIdentity.app_version()
	var label = ui._single_line(ui._body,"Paqon Durak · " + tr("SET_VERSION") % version, E.muted)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _section(key: String) -> VBoxContainer:
	var box: VBoxContainer = ui._card(ui._body)
	box.add_theme_constant_override("separation", 0)
	ui._label(box, tr(key), Design.SHELL_SECTION_SIZE, E.accent, ui.BrandFont)
	return box

func _row(button: Button, divider: bool) -> void:
	button.custom_minimum_size.y = LobbyTheme.MIN_TOUCH_DP
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var active: bool = state in ["hover", "hover_pressed"] or (state == "pressed" and not button is CheckButton)
		var surface := LobbyTheme.box(Color(E.bg, 0.45) if active else Color.TRANSPARENT, LobbyTheme.CONTROL_PADDING)
		surface.set_content_margin_all(LobbyTheme.CONTROL_PADDING)
		button.add_theme_stylebox_override(state, surface)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var ink: Color = E.muted if state == "disabled" else E.text
		button.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", ink)
	button.add_theme_stylebox_override("focus", LobbyTheme.emerald_focus(LobbyTheme.CONTROL_PADDING))
	button.add_theme_constant_override("h_separation", Design.LOBBY_GAP)
	button.add_theme_font_override("font", ui._bold)
	if divider:
		button.draw.connect(func():
			button.draw_line(Vector2.ZERO, Vector2(button.size.x, 0), Color(E.edge, 0.65)))

func _action(box: Container, key: String, icon: int, callable: Callable) -> Button:
	var button: Button = ui._button(box, "", callable)
	button.name = key
	button.accessibility_name = tr(key)
	_row(button, box.get_child_count() > 2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.LOBBY_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var profile := key == "PROFILE_TITLE"
	var face: Texture2D = ui.portrait.face if profile else ui.TableStyle.icon(ui._glyph(icon))
	row.add_child(ui._icon(face, Color.WHITE, LobbyTheme.MIN_TOUCH_DP - Design.ACTION_GAP if profile else LobbyTheme.SMALL_ICON))
	var label: Label = ui._label(row, tr(key), Design.SHELL_BODY_SIZE, E.text, ui._bold)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if profile:
		var nickname: Label = ui._single_line(row, ui._name.text, E.muted)
		nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nickname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nickname.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		nickname.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.accessibility_description = ui._name.text
	var arrow: Texture2D = ui.IconContrast.tinted(ui._glyph(ui.Glyph.ENTER), E.muted, false)
	row.add_child(ui._icon(arrow, Color.WHITE, LobbyTheme.SMALL_ICON))
	return button

func _account() -> void:
	var box = _section("ACCOUNT")
	_action(box, "PROFILE_TITLE", ui.Glyph.AVATAR, ui._show_page.bind("account"))
	if GuestIdentity.android_available():
		if GuestIdentity.provider == "google":
			_action(box,"SET_LOGOUT",ui.Glyph.EXIT,_confirm.bind(false)).disabled = GuestIdentity.changing
		else:
			_action(box,"GOOGLE_CONTINUE",ui.Glyph.LOCK,ui.account_requested.emit).disabled = GuestIdentity.changing

	_action(box,"SET_NOTICES",ui.Glyph.VIBRATE,_open_notices)

func _open_notices() -> void:
	showing_notices = true
	ui.members.sync_notices()
	ui._render()

func _refresh_notices() -> void:
	if not opened or not showing_notices:
		return
	ui._render(false)
	if ui._keyboard_settings and not ui.members.notices.active:
		var key := "RETRY" if ui.members.notice_status == "NOTICE_FAILED" else "NOTICE_" + str(ui.members.notice_item).to_upper()
		var control = ui._body.find_child(key, true, false)
		if control:
			control.grab_focus.call_deferred()

func _notifications() -> void:
	var member = ui.members
	var sync: Label = ui._label(ui._body, tr("NOTICE_SYNC"), Design.SHELL_BODY_SIZE, E.text, ui._bold)
	sync.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not member.notice_values.is_empty():
		var box: VBoxContainer = ui._card(ui._body)
		box.add_theme_constant_override("separation", 0)
		var icons := {"cups": ui.Glyph.RANK, "games": ui.Glyph.CARDS, "friends": ui.Glyph.PEOPLE, "promos": ui.Glyph.TICKET}
		for item in icons:
			_toggle(box,"NOTICE_" + item.to_upper(),icons[item],member.notice_values[item])
		ui._label(ui._body, tr("NOTICE_QUIET"), Design.SHELL_META_SIZE, E.muted).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if member.notice_status == "NOTICE_FAILED":
		var error: VBoxContainer = ui._card(ui._body)
		ui._label(error, tr(member.notice_status), Design.SHELL_META_SIZE, E.text)
		var retry: Button = ui._button(error, tr("RETRY"), member.sync_notices, true)
		retry.name = "RETRY"
		ui._set_icon(retry, ui._glyph(ui.Glyph.REFRESH), LobbyTheme.SMALL_ICON, E.ink)
	elif not member.notice_status.is_empty():
		ui._label(ui._body, tr(member.notice_status), Design.SHELL_META_SIZE, E.accent).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _game() -> void:
	var box = _section("SET_PLAY")
	_toggle(box,"SHELL_SOUND",ui.Glyph.AUDIO,not AudioServer.is_bus_mute(0))
	_toggle(box,"SHELL_VIBRATION",ui.Glyph.VIBRATE,ui.vibration)
	_toggle(box,"SET_MOTION",ui.Glyph.BOLT,ui.motion_preference)
	_toggle(box,"REACTIONS",ui.Glyph.CARDS,ui.reactions_enabled)
	_frame_rates()
	ui._label(ui._body, tr("SHELL_LANGUAGE"), Design.SHELL_SECTION_SIZE, E.accent, ui.BrandFont)
	var grid := GridContainer.new()
	grid.columns = 2
	for axis in ["h_separation","v_separation"]:
		grid.add_theme_constant_override(axis,Design.LOBBY_GAP)
	ui._body.add_child(grid)
	for code in ui.LANGUAGES:
		var choice = ui._selector(grid,ui.LANGUAGES[code],ui.Glyph.GLOBE,TranslationServer.get_locale() == code,ui._switch_language.bind(code))
		choice.name = "Language_" + code
		choice.glyph.custom_minimum_size = Vector2.ONE * LobbyTheme.SMALL_ICON

func _frame_rates() -> void:
	var row: HBoxContainer = ui._line(ui._body)
	var group := ButtonGroup.new()
	for fps in [30, 60, 120]:
		var glyph = {30: ui.Glyph.CLOCK, 60: ui.Glyph.PLAY, 120: ui.Glyph.BOLT}[fps]
		var choice = ui._selector(row, "%d FPS" % fps, glyph, Engine.max_fps == fps, _select_fps.bind(fps))
		choice.name = "FPS_" + str(fps)
		choice.button_group = group
		choice.disabled = fps == 120 and not ui.supports_high_fps()
		choice.glyph.texture = ui.IconContrast.tinted(choice.regular_icon, E.text, false)

func _select_fps(fps: int) -> void:
	ui.fps_profile = fps
	ui.apply_fps_profile()
	if not ui.save_preferences():
		_status("LANG_ERROR")

func _toggle(box: Container,key: String,icon: int,value: bool) -> void:
	var toggle := Motion.TouchSwitch.new()
	toggle.name = key
	toggle.text = tr(key)
	toggle.accessibility_name = toggle.text
	var is_notice := key.begins_with("NOTICE_")
	_row(toggle, box.get_child_count() > (0 if is_notice else 1))
	toggle.icon = ui.TableStyle.icon(ui._fit_icon(ui._glyph(icon), LobbyTheme.SMALL_ICON))
	toggle.button_pressed = value
	Motion.bind_button(toggle)
	if is_notice:
		toggle.disabled = ui.members.notices.active or ui.members.notice_status == "NOTICE_FAILED"
		toggle.toggled.connect(func(enabled: bool):
			ui._tap_feedback()
			ui.members.sync_notices(key.trim_prefix("NOTICE_").to_lower(), enabled))
		box.add_child(toggle)
		return
	toggle.toggled.connect(func(enabled: bool):
		match key:
			"SHELL_SOUND": AudioServer.set_bus_mute(0,not enabled)
			"SHELL_VIBRATION": ui.vibration = enabled
			"REACTIONS": ui.reactions_enabled = enabled
			"SET_MOTION": ui.reduced_motion = enabled
		ui._tap_feedback()
		if not ui.save_preferences():
			_status("LANG_ERROR"))
	box.add_child(toggle)

func _links() -> void:
	var shop = _section("SET_PURCHASES")
	if ui.members.plugin and GuestIdentity.provider == "google":
		_action(shop,"SET_RESTORE",ui.Glyph.REFRESH,_restore)
	_action(shop,"SET_VIP",ui.Glyph.CROWN,_link.bind(PLAY))
	var legal = _section("SET_LEGAL")
	_action(legal,"SET_PRIVACY",ui.Glyph.LOCK,_document.bind("privacy"))
	_action(legal,"SET_TERMS",ui.Glyph.BOOK,_document.bind("terms"))
	if ui.rewards.privacy_required():
		_action(legal,"AD_PRIVACY",ui.Glyph.GEAR,ui.rewards.plugin.privacyOptions)
	var help = _section("SET_SUPPORT")
	for key in ["SET_CONTACT","SET_REPORT"]:
		_action(help,key,ui.Glyph.PEOPLE if key == "SET_CONTACT" else ui.Glyph.BOLT,
			_link.bind(EMAIL + ("Paqon Durak · " + tr(key)).uri_encode()))
	var remove = ui._button(ui._body,tr("SET_DELETE"),_confirm.bind(true))
	remove.name = "SET_DELETE"
	ui._set_icon(remove, ui._glyph(ui.Glyph.REMOVE), LobbyTheme.SMALL_ICON, E.text)
	remove.disabled = GuestIdentity.changing

func _restore() -> void:
	ui.members.restore()
	dialog.present(tr("SET_RESTORE"), tr("SET_RESTORING"), dialog.ACCOUNT, false, true)
	dialog.add_action(tr("CLOSE"), dialog.BACK, Callable(), true)

func _link(url: String) -> void:
	if OS.shell_open(url) != OK:
		_status("SET_LINK_ERROR")

func _document(key: String) -> void:
	_link(WEB + key + "?lang=" + TranslationServer.get_locale().get_slice("_",0))

func _confirm(delete: bool) -> void:
	if not ui._room.is_empty() or not ui._waiting.is_empty() or ui.members.is_checking_out or ui.portrait.api.active:
		_status("SET_ROOM")
		return
	var note := tr("SET_DELETE_NOTE") + "\n\n" + tr("SET_SUB_NOTE") if delete else tr("SET_LOGOUT_NOTE")
	dialog.present(tr("SET_DELETE" if delete else "SET_LOGOUT"), note, dialog.ACCOUNT, true, true)
	dialog.add_action(tr("CANCEL"),dialog.BACK,Callable(),true)
	if delete:
		dialog.add_action(tr("SET_DELETE_WEB"),dialog.RULES,_document.bind("delete-account"))
		if not ui._profile.get("account_deletion",false):
			dialog.add_action(tr("SET_EMAIL"),dialog.ACCOUNT,_link.bind(EMAIL + "Delete my Paqon Durak account".uri_encode()))
			return
	if GuestIdentity.android_available() and not GuestIdentity.uid.is_empty():
		dialog.add_action(tr("SET_DELETE" if delete else "SET_LEAVE"),dialog.EXIT,GuestIdentity.change_account.bind(delete))
