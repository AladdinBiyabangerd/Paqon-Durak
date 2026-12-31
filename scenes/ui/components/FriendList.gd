extends "res://scenes/ui/components/VirtualList.gd"

var _ui
var _header: Array

func mount(ui) -> void:
	_ui = ui
	_header = _header_state()
	setup(ui._scroll, "code", _variant, _person, ui._prepare_card)
	set_rows(ui.members.friends)

func _header_state() -> Array:
	var service = _ui.members
	var status: String = service.status
	if status == "MEMBER_WAIT" and service.action == "list":
		status = ""
	return [_ui._profile.get("shop", {}).get("code", ""), service.found, status, _ui._data_error]

func refresh() -> bool:
	if _ui.members.friends.is_empty() or _header != _header_state():
		return false
	set_rows(_ui.members.friends)
	return true

func _variant(person: Dictionary) -> int:
	return int(person.state == "received") * 2 + int(not person.room.is_empty())

func _person(parent: Container, person: Dictionary) -> Control:
	var panel: VBoxContainer = _ui._card(parent)
	var card := panel.get_parent() as PanelContainer
	var identity: Callable = _ui.pages._identity(_ui, _ui._line(panel), person)
	var received: bool = person.state == "received"
	var actions = _ui._line(panel) if received or not person.room.is_empty() else panel
	var buttons: Array[Button] = []
	if received:
		var accept = _ui._selector(actions, tr("FRIEND_ACCEPT"), _ui.Glyph.PEOPLE, false,
			func(): _ui.members.request("accept", card.get_meta(&"item").code))
		accept.use_champagne()
		buttons.append(accept)
	if not person.room.is_empty():
		var join = _ui._selector(panel if received else actions, tr("LOBBY_JOIN"), _ui.Glyph.ENTER, false,
			func(): _ui._send("invite", card.get_meta(&"item").room))
		join.use_champagne()
		buttons.append(join)
	var remove = _ui._selector(actions, tr("FRIEND_DECLINE" if received else "FRIEND_REMOVE"),
		_ui.Glyph.REMOVE, false, func(): _ui.members.request("remove", card.get_meta(&"item").code))
	buttons.append(remove)
	card.set_meta(&"bind_item", func(item: Dictionary):
		identity.call(item)
		for button in buttons:
			button.set_pressed_no_signal(false)
			button.accessibility_description = _ui.pages._friend_name(item))
	return card

func mount_invites(ui, accepted: Array) -> void:
	_ui = ui
	setup(ui._scroll, "code", func(_item): return 0, _invite, ui._prepare_card)
	set_rows(accepted)

func _invite(parent: Container, person: Dictionary) -> Control:
	var row: HBoxContainer = _ui._line(parent)
	var identity: Callable = _ui.pages._identity(_ui, row, person)
	var invite = _ui._selector(row, tr("FRIEND_SEND"), _ui.Glyph.PEOPLE, false, func():
		_ui.members.request("invite", row.get_meta(&"item").code, "", _ui._room.get("match_id", _ui.room_code)))
	_ui.pages._fit_action(invite)
	row.draw.connect(func():
		if row.get_meta(&"item").code != _rows[0].code:
			var y := -floorf(_ui.Design.LOBBY_GAP * 0.5)
			row.draw_line(Vector2(0, y), Vector2(row.size.x, y), _ui.Emerald.edge))
	row.set_meta(&"bind_item", func(item: Dictionary):
		identity.call(item)
		invite.set_pressed_no_signal(false)
		invite.accessibility_name = tr("FRIEND_SEND") + " · " + _ui.pages._friend_name(item)
		row.queue_redraw())
	return row
