extends RefCounted

const AvatarRim = preload("res://scenes/ui/components/AvatarFrame.gd")
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const ThemeKit = preload("res://scripts/lobby_theme.gd")
const P = ThemeKit.Palette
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
	var cover = ui._card(ui._body)
	cover.get_parent().add_theme_stylebox_override("panel",ThemeKit.gradient_box(P.panel,P.hero_end,20,18,false,true))
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel",ThemeKit.raised(P.panel,66,5))
	cover.add_child(frame)
	preview = ui._icon(ui.portrait.texture(draft),P.panel,120)
	frame.add_child(preview)
	AvatarRim.attach(preview, 60)
	title = ui._single_line(cover,_name(),P.brand)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_override("font",ui._bold)
	title.add_theme_font_size_override("font_size",22)
	var code: String = ui._profile.get("shop",{}).get("code","")
	if not code.is_empty():
		ui._selector(cover,tr("FRIEND_CODE") % code,ui.Glyph.COPY,false,DisplayServer.clipboard_set.bind(code))
	_controls()
	if GuestIdentity.android_available() and GuestIdentity.provider != "google":
		ui._selector(ui._body,tr("GOOGLE_CONTINUE"),ui.Glyph.LOCK,false,ui.account_requested.emit)

func _controls() -> void:
	var form = ui._card(ui._body)
	var row = ui._line(form)
	var locked: bool = ui.portrait.api.active or not ui.portrait.loaded
	var index := int(draft.get("avatar",-2))
	for i in 5:
		var tile = ui._button(row,"",_choose.bind("",i))
		tile.disabled = locked
		tile.name = "Avatar%d" % i
		tile.accessibility_name = tr("PROFILE_AVATAR") + " " + str(i+1)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ui._set_icon(tile,Art.portrait(i),42)
		if index == i or (index == -2 and not ui.portrait.google and i == 0):
			tile.add_theme_stylebox_override("normal",ThemeKit.raised(P.accent,22))
	ui._selector(form,tr("PROFILE_PICK"),ui.Glyph.PLUS,false,ui.portrait.pick).disabled = locked
	if ui.portrait.google:
		ui._selector(form,tr("PROFILE_GOOGLE_PIC"),ui.Glyph.AVATAR,index == -2,_choose.bind("",-2)).disabled = locked
	var field := LineEdit.new()
	field.name = "PlayerName"
	field.text = draft.get("display_name","")
	field.placeholder_text = tr("PROFILE_NAME")
	field.accessibility_name = tr("PROFILE_NAME")
	field.editable = not locked
	field.max_length = 18
	field.custom_minimum_size.y = ui.Design.TOUCH
	field.right_icon = ui._fit_icon(ui._glyph(ui.Glyph.AVATAR),24)
	field.text_changed.connect(_edit)
	field.text_submitted.connect(func(_text): field.release_focus())
	ui.bind_keyboard(field)
	form.add_child(field)
	if not notice.is_empty():
		ui._label(form,tr(notice))
	var saving: bool = ui.portrait.api.active
	var submit = ui._button(ui._body,tr("MEMBER_WAIT" if saving else "PROFILE_SAVE"),_save,true)
	submit.name = "SavePortrait"
	submit.disabled = locked
	ui._set_icon(submit,ui._glyph(ui.Glyph.ENTER),24,P.panel)
	if not ui.portrait.loaded and not ui._data_error.is_empty():
		ui._selector(ui._body,tr("ECONOMY_RETRY"),ui.Glyph.REFRESH,false,ui._request_data.bind("profile"))
