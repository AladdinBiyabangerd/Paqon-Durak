extends Node

const Motion = preload("res://scenes/ui/components/UiMotion.gd")
const LobbyTheme = preload("res://scripts/lobby_theme.gd")
const Design = preload("res://scripts/table_theme.gd")
const P = LobbyTheme.Palette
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
		dialog.present(tr("ACCOUNT"),tr(key),dialog.ACCOUNT)
		dialog.add_action(tr("CLOSE"),dialog.BACK)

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
	var top = ui._line(ui._pinned_code)
	var back = ui._button(top,"",close)
	back.name = "SettingsBack"
	back.accessibility_name = tr("SET_BACK")
	back.custom_minimum_size = Vector2.ONE * LobbyTheme.BADGE_SIZE
	ui._set_icon(back,ui._glyph(ui.Glyph.BACK),24)
	var heading = ui._label(top,tr("SET_NOTICES" if showing_notices else "SHELL_SETTINGS"),Design.SHELL_SECTION_SIZE,P.brand,ui._bold)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if ui._keyboard_settings:
		back.grab_focus.call_deferred()
	if not message.is_empty():
		ui._label(ui._pinned_code,tr(message),Design.SHELL_META_SIZE,P.deep)
	if showing_notices:
		_notifications()
		return
	_account()
	_game()
	_links()
	var version := GuestIdentity.app_version()
	var label = ui._single_line(ui._body,"Paqon Durak · " + tr("SET_VERSION") % version,P.muted)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _section(key: String, icon: int) -> VBoxContainer:
	var box = ui._card(ui._body)
	ui._emblem_title(box,tr(key),icon,P.tint)
	return box

func _action(box: Container,key: String,icon: int,callable: Callable) -> Button:
	var button = ui._selector(box,tr(key),icon,false,callable)
	button.toggle_mode = false
	button.name = key
	return button

func _account() -> void:
	var box = _section("ACCOUNT",ui.Glyph.AVATAR)
	var row = ui._line(box)
	row.add_child(ui._icon(ui.portrait.face,P.panel,LobbyTheme.BADGE_SIZE))
	var name_label = ui._single_line(row,ui._name.text,P.brand)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action(row,"PROFILE_TITLE",ui.Glyph.AVATAR,ui._show_page.bind("account"))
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
	var box = ui._card(ui._body)
	ui._label(box,tr("NOTICE_SYNC"),Design.SHELL_BODY_SIZE,P.brand,ui._bold)
	if not member.notice_values.is_empty():
		var icons := {"cups": ui.Glyph.RANK, "games": ui.Glyph.CARDS, "friends": ui.Glyph.PEOPLE, "promos": ui.Glyph.TICKET}
		for item in icons:
			_toggle(box,"NOTICE_" + item.to_upper(),icons[item],member.notice_values[item])
		ui._label(box,tr("NOTICE_QUIET"),Design.SHELL_META_SIZE,P.muted)
	if not member.notice_status.is_empty():
		ui._label(box,tr(member.notice_status),Design.SHELL_META_SIZE,P.deep)
	if member.notice_status == "NOTICE_FAILED":
		_action(box,"RETRY",ui.Glyph.REFRESH,member.sync_notices)

func _game() -> void:
	var box = _section("SET_PLAY",ui.Glyph.CARDS)
	_toggle(box,"SHELL_SOUND",ui.Glyph.AUDIO,not AudioServer.is_bus_mute(0))
	_toggle(box,"SHELL_VIBRATION",ui.Glyph.VIBRATE,ui.vibration)
	_toggle(box,"SET_MOTION",ui.Glyph.BOLT,ui.motion_preference)
	ui._emblem_title(box,tr("SHELL_LANGUAGE"),ui.Glyph.GLOBE,P.tint)
	var grid := GridContainer.new()
	grid.columns = 2
	for axis in ["h_separation","v_separation"]:
		grid.add_theme_constant_override(axis,Design.LOBBY_GAP)
	box.add_child(grid)
	for code in ui.LANGUAGES:
		var choice = ui._selector(grid,ui.LANGUAGES[code],ui.Glyph.GLOBE,TranslationServer.get_locale() == code,ui._switch_language.bind(code))
		choice.name = "Language_" + code
		choice.glyph.custom_minimum_size = Vector2.ONE * LobbyTheme.SMALL_ICON

func _toggle(box: Container,key: String,icon: int,value: bool) -> void:
	var toggle := Motion.TouchSwitch.new()
	toggle.name = key
	toggle.text = tr(key)
	toggle.accessibility_name = toggle.text
	toggle.icon = ui._fit_icon(ui._glyph(icon),24)
	toggle.add_theme_constant_override("h_separation",Design.LOBBY_GAP)
	toggle.button_pressed = value
	Motion.bind_button(toggle)
	for state in ["normal","hover","pressed","hover_pressed"]:
		toggle.add_theme_stylebox_override(state,LobbyTheme.raised(P.chrome,LobbyTheme.CONTROL_RADIUS,Design.LOBBY_GAP))
	toggle.custom_minimum_size.y = Design.LOBBY_CONTROL_HEIGHT
	if key.begins_with("NOTICE_"):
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
			"SET_MOTION": ui.reduced_motion = enabled
		ui._tap_feedback()
		if not ui.save_preferences():
			_status("LANG_ERROR"))
	box.add_child(toggle)

func _links() -> void:
	var shop = _section("SET_PURCHASES",ui.Glyph.CROWN)
	if ui.members.plugin and GuestIdentity.provider == "google":
		_action(shop,"SET_RESTORE",ui.Glyph.REFRESH,_restore)
	_action(shop,"SET_VIP",ui.Glyph.CROWN,_link.bind(PLAY))
	var legal = _section("SET_LEGAL",ui.Glyph.LOCK)
	_action(legal,"SET_PRIVACY",ui.Glyph.LOCK,_document.bind("privacy"))
	_action(legal,"SET_TERMS",ui.Glyph.BOOK,_document.bind("terms"))
	if ui.rewards.privacy_required():
		_action(legal,"AD_PRIVACY",ui.Glyph.GEAR,ui.rewards.plugin.privacyOptions)
	var help = _section("SET_SUPPORT",ui.Glyph.PEOPLE)
	for key in ["SET_CONTACT","SET_REPORT"]:
		_action(help,key,ui.Glyph.PEOPLE if key == "SET_CONTACT" else ui.Glyph.BOLT,
			_link.bind(EMAIL + ("Paqon Durak · " + tr(key)).uri_encode()))
	var remove = ui._button(ui._body,tr("SET_DELETE"),_confirm.bind(true))
	remove.name = "SET_DELETE"
	remove.add_theme_color_override("font_color",Design.RED_CARD)
	ui._set_icon(remove,ui._glyph(ui.Glyph.REMOVE),LobbyTheme.SMALL_ICON,Design.RED_CARD)
	remove.add_theme_stylebox_override("normal",LobbyTheme.raised(P.panel,LobbyTheme.CONTROL_RADIUS))
	remove.disabled = GuestIdentity.changing

func _restore() -> void:
	ui.members.restore()
	dialog.present(tr("SET_RESTORE"),tr("SET_RESTORING"),dialog.ACCOUNT)
	dialog.add_action(tr("CLOSE"),dialog.BACK)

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
	dialog.present(tr("SET_DELETE" if delete else "SET_LOGOUT"),note,dialog.ACCOUNT,true)
	dialog.add_action(tr("CANCEL"),dialog.BACK,Callable(),true)
	if delete:
		dialog.add_action(tr("SET_DELETE_WEB"),dialog.RULES,_document.bind("delete-account"))
		if not ui._profile.get("account_deletion",false):
			dialog.add_action(tr("SET_EMAIL"),dialog.ACCOUNT,_link.bind(EMAIL + "Delete my Paqon Durak account".uri_encode()))
			return
	if GuestIdentity.android_available() and not GuestIdentity.uid.is_empty():
		dialog.add_action(tr("SET_DELETE" if delete else "SET_LEAVE"),dialog.EXIT,GuestIdentity.change_account.bind(delete))
