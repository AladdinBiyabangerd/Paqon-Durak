extends RefCounted

const AvatarRim = preload("res://scenes/ui/components/AvatarFrame.gd")
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const ThemeKit = preload("res://scripts/lobby_theme.gd")
const E = ThemeKit.Emerald
const Design = preload("res://scripts/table_theme.gd")
var ui
var draft := {}
var dirty := false
var notice := ""
var preview: TextureRect
var title: Label

func setup(shell) -> void:
	ui = shell
	ui.portrait.selected.connect(_choose.bind(-1))
	ui.portrait.failed.connect(_error)
	ui.portrait.saved.connect(_saved)
	ui.portrait.changed.connect(_refresh)

func begin() -> void:
	draft = ui.portrait.current.duplicate()
	dirty = false
	notice = ""

func _refresh() -> void:
	ui._update_header()
	if ui.page == "account":
		if not dirty:
			begin()
		ui._render(false)

func _saved() -> void:
	begin()
	if ui.page == "account":
		ui._show_page("")

func _error(key: String) -> void:
	if ui.page == "account":
		notice = key
		ui._render(false)

func _choose(photo: String, index: int) -> void:
	if ui.page != "account" or ui.portrait.api.active:
		return
	dirty = true
	notice = ""
	draft.avatar = index
	draft.erase("photo")
	if index == -1:
		draft.photo = photo
	ui._render(false)

func _edit(value: String) -> void:
	dirty = true
	draft.display_name = value.strip_edges()
	title.text = _name()

func _name() -> String:
	var value: String = draft.get("display_name", "")
	if value.is_empty():
		return ui._nickname if ui._nickname != "" else tr("SHELL_GUEST")
	return value

func _save() -> void:
	if not ui.portrait.loaded or ui.portrait.api.active:
		return
	var value: String = draft.get("display_name", "")
	var valid := RegEx.create_from_string("^[\\p{L}\\p{N}][\\p{L}\\p{N} ._-]{1,17}$")
	if not value.is_empty() and (not valid.search(value) or value.to_lower().begins_with("paqon_")):
		_error("PROFILE_INVALID")
		return
	draft.display_name = value
	draft.avatar = int(draft.get("avatar", -2))
	ui.portrait.save(draft)
	if ui.portrait.api.active:
		ui._render(false)

func build() -> void:
	var compact := ThemeKit.touch_minimum(ui.get_window()).y > Design.TOUCH
	var side := Design.SHELL_NAV_HEIGHT if compact else Design.SHELL_TILE_HEIGHT
	if compact:
		ui._body.add_theme_constant_override("separation", Design.ACTION_GAP)
	preview = ui._icon(ui.portrait.texture(draft), Color.WHITE, side)
	ui._body.add_child(preview)
	preview.draw.connect(func():
		var radius := preview.size.x * 0.5
		preview.draw_arc(preview.size * 0.5, radius, 0, TAU, 64, E.gold, 2, true))
	AvatarRim.attach(preview, side * 0.5)
	title = ui._single_line(ui._body, _name(), E.text)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_override("font", ui.BrandFont)
	title.add_theme_font_size_override("font_size", Design.SHELL_TITLE_SIZE)
	var code: String = ui._profile.get("shop", {}).get("code", "")
	if not code.is_empty():
		ui._selector(ui._body, tr("FRIEND_CODE") % code, ui.Glyph.COPY, false, DisplayServer.clipboard_set.bind(code))
	_controls()
	if GuestIdentity.android_available() and GuestIdentity.provider != "google":
		ui._selector(ui._body, tr("GOOGLE_CONTINUE"), ui.Glyph.LOCK, false, ui.account_requested.emit)

func _avatars(form: VBoxContainer, locked: bool) -> void:
	ui._label(form, tr("PROFILE_AVATAR"), Design.SHELL_SECTION_SIZE, E.accent, ui.BrandFont)
	var row: HBoxContainer = ui._line(form)
	var index := int(draft.get("avatar", -2))
	for i in 5:
		var tile: Button = ui._button(row, "", _choose.bind("", i))
		tile.disabled = locked
		tile.name = "Avatar%d" % i
		tile.accessibility_name = tr("PROFILE_AVATAR") + " " + str(i + 1)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui._set_icon(tile, Art.portrait(i), ThemeKit.MIN_TOUCH_DP)
		var chosen: bool = index == i or (index == -2 and not ui.portrait.google and i == 0)
		for state in ["normal", "hover", "pressed", "disabled"]:
			tile.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		tile.draw.connect(func():
			var center := tile.size * 0.5
			var radius := ThemeKit.MIN_TOUCH_DP * 0.5
			tile.draw_arc(center, radius, 0, TAU, 64, E.gold, 1, true)
			if chosen:
				tile.draw_arc(center, radius + ThemeKit.CONTROL_PADDING, 0, TAU, 64, E.rim, 2, true))
	var choices: HBoxContainer = ui._line(form)
	ui._selector(choices, tr("PROFILE_PICK"), ui.Glyph.PLUS, false, ui.portrait.pick).disabled = locked
	if ui.portrait.google:
		ui._selector(choices, tr("PROFILE_GOOGLE_PIC"), ui.Glyph.AVATAR, index == -2, _choose.bind("", -2)).disabled = locked

func _controls() -> void:
	var form: VBoxContainer = ui._card(ui._body)
	form.add_theme_constant_override("separation", Design.ACTION_GAP)
	var locked: bool = ui.portrait.api.active or not ui.portrait.loaded
	_avatars(form, locked)
	var field := LineEdit.new()
	field.name = "PlayerName"
	field.text = draft.get("display_name", "")
	field.placeholder_text = tr("PROFILE_NAME")
	field.accessibility_name = tr("PROFILE_NAME")
	field.editable = not locked
	field.max_length = 18
	field.custom_minimum_size.y = Design.TOUCH
	ui.TableStyle.code_field(field)
	field.add_theme_stylebox_override("read_only", field.get_theme_stylebox("normal"))
	field.add_theme_color_override("font_uneditable_color", E.muted)
	field.add_theme_font_override("font", ui._bold)
	field.right_icon = ui.TableStyle.icon(ui._fit_icon(ui._glyph(ui.Glyph.AVATAR), ThemeKit.SMALL_ICON))
	field.text_changed.connect(_edit)
	field.text_submitted.connect(func(_text): field.release_focus())
	ui.bind_keyboard(field)
	form.add_child(field)
	if not notice.is_empty():
		ui._label(form, tr(notice), Design.SHELL_META_SIZE, E.accent)
	elif not ui.portrait.loaded:
		var status: String = "SHELL_TABLES_LOADING" if ui._data_error.is_empty() else ui._data_error
		ui._label(form, tr(status), Design.SHELL_META_SIZE, E.muted)
	var saving: bool = ui.portrait.api.active
	var submit: Button = ui._button(form, tr("MEMBER_WAIT" if saving else "PROFILE_SAVE"), _save, true)
	submit.name = "SavePortrait"
	submit.disabled = locked
	ui._set_icon(submit, ui._glyph(ui.Glyph.ENTER), ThemeKit.SMALL_ICON, E.ink)
	if not ui.portrait.loaded and not ui._data_error.is_empty():
		ui._selector(ui._body, tr("ECONOMY_RETRY"), ui.Glyph.REFRESH, false, ui._request_data.bind("profile"))
