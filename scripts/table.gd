extends Node2D

const MemberStyle = preload("res://scripts/member_style.gd")
const Design = preload("res://scripts/table_theme.gd")
const ActionButton = preload("res://scenes/ui/components/GameActionButton.gd")
const AvatarFrame = preload("res://scenes/ui/components/AvatarFrame.gd")
const ChipBadge = preload("res://scenes/ui/components/ChipBadge.gd")
const ModalShell = preload("res://scenes/ui/components/ModalShell.gd")
const COLLECT_ICON = preload("res://assets/craft/hud-collect.svg")
const PASS_ICON = preload("res://assets/craft/hud-pass.svg")
const SWORD_ICON = preload("res://assets/craft/hud-sword.svg")
const SHIELD_ICON = preload("res://assets/craft/hud-shield.svg")
const TIMER_ICON = preload("res://assets/craft/hud-hourglass.svg")
const CARD_COUNT_ICON = preload("res://assets/rule-cards.svg")
const Props = preload("res://scripts/table_props.gd")
const Craft = preload("res://scripts/table_craft.gd")
const Deck = preload("res://scripts/deck.gd")
const Scenario = preload("res://scripts/scenario.gd")
const Phase = Scenario.Phase
const Podkidnoy = preload("res://scripts/podkidnoy.gd")
const OnlineMatch = preload("res://scripts/online_match.gd")
const LobbyShell = preload("res://scripts/lobby_shell.gd")
const OnlineConnection = preload("res://scripts/online_connection.gd")
const RULE_MONEY = preload("res://assets/rule-money.svg")
const RULE_TOKEN = preload("res://assets/rule-token.svg")
const RULE_CARDS = preload("res://assets/rule-cards.svg")
const RULE_PLAY = preload("res://assets/rule-play.svg")
const RULE_FAST = preload("res://assets/rule-fast.svg")
const VELVET_SHADER = preload("res://scripts/velvet_background.gdshader")
const VELVET_ART_PATH := "res://assets/baku-terrace.jpg"
const DISPLAY_FONT = preload("res://assets/Fraunces.ttf")
const TURN_TIMES_MS := {"NORMAL": 18_000, "FAST": 12_000}
const ENTRY_FEES := {"ENTRY_1": 1, "ENTRY_2": 2, "ENTRY_5": 5}
const TURN_VIBRATION_MS := 75
const CARD_TRAVEL := 0.22
const SELECT_TIME := 0.12
const DEMO_MANAT := 10
const DEMO_TOKENS := 5
const UNDO_TOKENS := 1
const REPLY_DELAY := 3.0

var preview := ""
@onready var props: Props = $TableProps
var state: Scenario = Scenario.new()
var online := OnlineConnection.new()
var online_status := ""
var lobby := LobbyShell.new()
var dialog := preload("res://scenes/ui/components/GameDialog.gd").new()
var result_modal := ModalShell.new()
var lobby_api := OnlineConnection.new()
var online_flights: Dictionary = {}
var online_move_origin := Vector2.ZERO
var google_prompt_pending := false
var match_random := RandomNumberGenerator.new()
var deck_option := "DECK_36"
var scenario_mode := false
var manat := DEMO_MANAT
var tokens := DEMO_TOKENS
var previous_turn_deadline := 0
var dense := false
var entry_option := "ENTRY_1"
var speed_option := "NORMAL"
var match_mode_option := "podkidnoy"
var free_practice := false
const PALETTE = Design.PALETTE
const LAYOUT = Design.LAYOUT
var buttons: Dictionary = {}
var header_icons := HBoxContainer.new()
var font: Font = ThemeDB.fallback_font
var selected := ""
var hand_width := Design.WIDTH
var chat := preload("res://scenes/ui/components/QuickChatPanel.gd").new()
var extra_height := 0.0
var selected_mix := 0.0
var pointer_start := Vector2.ZERO
var pointer := Vector2.ZERO
var held := ""
var second_tap := false
var dragging := false
var hint_override := ""
var current_animation: Tween
var flying_card := ""
var flight := Vector2.ZERO
var flight_scale := 1.0
var pickup_origin: Array[Vector2] = []
var pickup_progress := 1.0
var deal_progress := 1.0
var turn_deadline := 0
var timed_out := false
var timeline := AnimationPlayer.new()
var velvet_background := ColorRect.new()
var velvet_material := ShaderMaterial.new()
var low_fps_duration := 0.0
var animate_velvet := true
var next_clock_draw := 0
var clock_layer := Node2D.new()

func _ready() -> void:
	TranslationServer.set_locale("az")
	var args := OS.get_cmdline_user_args()
	scenario_mode = "--verify" in args or "--capture" in args
	match_random.randomize()
	Deck.prepare_surfaces()
	_build_velvet_background()
	_build_timeline()
	add_child(clock_layer)
	clock_layer.draw.connect(_draw_clocks)
	add_child(online)
	online.snapshot_received.connect(_apply_online_snapshot)
	online.status_changed.connect(_set_online_status)
	online.move_rejected.connect(func(): hint_override = "ONLINE_BAD_MOVE")
	online.lobby_received.connect(_show_private_lobby)
	online.request_failed.connect(_online_request_failed)
	for option in ENTRY_FEES:
		_add_button(option, _select_rule.bind(option))
	for option in TURN_TIMES_MS:
		_add_button(option, _select_rule.bind(option))
	for deck_size in Podkidnoy.DECK_SIZES:
		var option := "DECK_%d" % deck_size
		_add_button(option, _select_rule.bind(option))
	_add_button("DEAL", _deal_or_restart)
	GuestIdentity.google_sign_in_status.connect(_show_google_status)
	GuestIdentity.ready_for_online_play.connect(_on_account_ready)
	GuestIdentity.unavailable.connect(func(_error: String):
		if google_prompt_pending:
			_show_google_status("google_failed"))
	_add_button("TAKE", _take)
	_add_button("PASS", _pass_attack)
	_add_button("EXIT", _confirm_exit)
	_add_button("SOUND", _toggle_sound)
	_add_button("RULES", _show_rules)
	_add_button("CHAT", chat.open)
	chat.chosen.connect(_send_chat)
	online.chat_received.connect(_receive_chat)
	_add_button("BACK_SETUP", _reset)
	_add_button("UNDO", _undo_card)
	_add_button("ONLINE_TRANSFER", _transfer_selected)
	_build_header_icons()
	add_child(lobby)
	lobby.visibility_changed.connect(queue_redraw)
	lobby.visibility_changed.connect(clock_layer.queue_redraw)
	lobby.z_index = 10
	add_child(chat)
	add_child(result_modal)
	add_child(dialog)
	result_modal.z_index = 20
	result_modal.replay_requested.connect(_deal_or_restart)
	result_modal.lobby_requested.connect(_reset)
	lobby.requested.connect(_start_online)
	lobby.room_left.connect(_reset)
	lobby.start_requested.connect(online.start_room)
	lobby.account_requested.connect(_show_account)
	add_child(lobby_api)
	lobby.data_requested.connect(func(kind: String): lobby_api.start(kind, {}))
	lobby_api.economy_received.connect(lobby.accept_data)
	lobby_api.economy_failed.connect(lobby.reject_data)
	lobby.practice_requested.connect(_start_practice)
	if scenario_mode:
		lobby.hide()
	else:
		lobby.refresh_balance.call_deferred()
	for mode in ["attack", "defend", "full"]:
		if "--preview-" + mode in args:
			_start_preview(mode)
			return
	for result_kind in ["win", "loss", "draw"]:
		if "--preview-result-" + result_kind in args:
			_preview_result(result_kind)
			return
	for lobby_preview in ["practice", "open", "create", "private"]:
		if "--preview-lobby-" + lobby_preview in args:
			_preview_lobby(lobby_preview)
			return
	get_window().title = tr("VELVET")
	_sync_buttons()
	if "--setup-image" in args:
		_capture_setup_and_quit.call_deferred()
		return
	if "--capture" in args or "--verify" in args:
		_run_checks.call_deferred()

func _process(delta: float) -> void:
	_check_turn_deadline()
	_check_background_performance(delta)
	if buttons.UNDO.visible and not _can_undo():
		_sync_buttons()
	var now := Time.get_ticks_msec()
	var previous_mix := selected_mix
	selected_mix = move_toward(selected_mix, 0.0 if selected.is_empty() else 1.0, delta / SELECT_TIME)
	var moving := dragging or not flying_card.is_empty() or timeline.is_playing()
	if state is OnlineMatch:
		if not online_flights.is_empty():
			moving = true
			for card in online_flights.keys():
				if now >= online_flights[card].end:
					online_flights.erase(card)
		var transfer: Button = buttons.ONLINE_TRANSFER
		if transfer.visible:
			transfer.disabled = online.pending or selected not in (state as OnlineMatch).transfers
	elif state is Podkidnoy and buttons.ONLINE_TRANSFER.visible:
		buttons.ONLINE_TRANSFER.disabled = not (state as Podkidnoy).can_transfer(selected, Podkidnoy.PLAYER)
	if next_clock_draw > 0 and now >= next_clock_draw:
		clock_layer.queue_redraw()
	if moving or previous_mix != selected_mix:
		queue_redraw()

func _add_button(key: String, action: Callable) -> void:
	var button: Button
	if key in ["TAKE", "PASS"]:
		button = ActionButton.new()
	else:
		button = Button.new()
		button.text = tr(key)
		_style_button(button, key)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	add_child(button)
	buttons[key] = button
	if Design.SETUP_CONTROLS.has(key):
		button.draw.connect(_draw_rule_button.bind(button, key))
	elif key in ["EXIT", "SOUND", "CHAT", "RULES"]:
		button.draw.connect(_draw_hud_icon.bind(button, key))

func _style_button(button: Button, key: String) -> void:
	var foreground: Color = Color.WHITE if key in ["DEAL", "PASS", "TAKE", "UNDO"] else PALETTE.ink
	button.add_theme_constant_override("h_separation", 3)
	for style_name in ["normal", "hover", "pressed", "disabled"]:
		var style := Craft.panel(key in ["DEAL", "PASS", "TAKE", "UNDO"], style_name)
		if key == "EXIT":
			style = style.duplicate()
			style.content_margin_left = 17
		button.add_theme_stylebox_override(style_name, style)
	var title_size := 16
	if key == "UNDO":
		title_size = 14
	button.add_theme_font_size_override("font_size", title_size)
	if key == "EXIT":
		button.add_theme_font_override("font", DISPLAY_FONT)
	var focus := Deck.box(Color.TRANSPARENT, LAYOUT.radius)
	focus.set_border_width_all(2)
	focus.border_color = foreground
	button.add_theme_stylebox_override("focus", focus)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, foreground)
	button.add_theme_color_override("font_disabled_color", Color.WHITE if key in ["DEAL", "PASS", "TAKE", "UNDO"] else PALETTE.muted)
	for color_name in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(color_name, foreground)

func _build_header_icons() -> void:
	header_icons.name = "HeaderIconButtons"
	header_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_icons.add_theme_constant_override("separation", 10)
	header_icons.position = Vector2(12, 12)
	header_icons.size = Vector2(98, 44)
	add_child(header_icons)
	for key in ["EXIT", "SOUND"]:
		var button: Button = buttons[key]
		remove_child(button)
		header_icons.add_child(button)
		button.custom_minimum_size = Vector2(44, 44)
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER

func _rule_button_content(key: String) -> Dictionary:
	if key == "DEAL":
		return {"icon": RULE_MONEY, "text": tr("PAY_FEE_SHORT") % _entry_fee(),
			"name": tr("DEAL_FEE") % _entry_fee()}
	if ENTRY_FEES.has(key):
		return {"icon": RULE_MONEY, "text": str(ENTRY_FEES[key]),
			"name": tr("MANAT_BALANCE") % ENTRY_FEES[key]}
	if TURN_TIMES_MS.has(key):
		var seconds: int = TURN_TIMES_MS[key] / 1000
		return {"icon": RULE_PLAY if key == "NORMAL" else RULE_FAST, "text": tr("SECONDS") % seconds,
			"name": tr(key) % seconds}
	var size := key.get_slice("_", 1).to_int()
	return {"icon": RULE_CARDS, "text": str(size), "name": tr("COUNT") % size}

func _draw_rule_button(button: Button, key: String) -> void:
	if state.phase != Phase.READY:
		return
	var content := _rule_button_content(key)
	var text_value: String = content.text
	var icon: Texture2D = content.icon
	var ink := button.get_theme_color("font_disabled_color" if button.disabled else "font_color")
	var text_width := font.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var icon_width := icon.get_width() / Design.ART_DENSITY
	var left := (button.size.x - icon_width - 8 - text_width) / 2.0
	var middle := button.size.y / 2.0
	var icon_size := icon.get_size() / Design.ART_DENSITY
	button.draw_texture_rect(icon, Rect2(Vector2(left, middle - icon_size.y / 2.0), icon_size), false, ink)
	button.draw_string(font, Vector2(left + icon_width + 8, middle + 6), text_value,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
	if _rule_selected(key):
		var mark := Vector2(button.size.x - 18, middle)
		button.draw_polyline(PackedVector2Array([mark + Vector2(-5, 0), mark + Vector2(-1, 4),
			mark + Vector2(6, -4)]), ink, 2, true)

func _rule_selected(key: String) -> bool:
	return key in [entry_option, speed_option, deck_option]

func _select_rule(option: String) -> void:
	if state.phase != Phase.READY:
		return
	if ENTRY_FEES.has(option):
		entry_option = option
	elif TURN_TIMES_MS.has(option):
		speed_option = option
	else:
		deck_option = option
	_sync_buttons()

func _entry_fee() -> int:
	return 0 if free_practice else ENTRY_FEES[entry_option]

func _turn_limit_ms() -> int:
	return TURN_TIMES_MS[speed_option]

func _sync_buttons() -> void:
	queue_redraw()
	clock_layer.queue_redraw()
	chat.size = Vector2(Design.WIDTH, Design.HEIGHT + extra_height)
	var can_chat := state is OnlineMatch and (state as OnlineMatch).chat_enabled and state.phase != Phase.COMPLETE
	if not can_chat:
		chat.clear_chat()
	var has_transfer := state.phase == Phase.DEFEND and _has_transfer()
	var setup := state.phase == Phase.READY
	var watching := state is OnlineMatch and (state as OnlineMatch).seat < 0
	velvet_background.visible = not setup
	props.visible = not setup
	var completed := state.phase == Phase.COMPLETE and pickup_progress >= 1.0
	if completed:
		if dialog.visible:
			dialog.dismiss()
		if state is Podkidnoy:
			var result_key := "MATCH_LOST_TIME"
			if not timed_out:
				result_key = ["MATCH_WIN", "MATCH_LOSS", "MATCH_DRAW"][(state as Podkidnoy).winner]
			result_modal.present(result_key)
		elif state is OnlineMatch and not (state as OnlineMatch).result.is_empty():
			result_modal.present({"win": "MATCH_WIN", "loss": "MATCH_LOSS", "draw": "MATCH_DRAW"}.get((state as OnlineMatch).result, "ONLINE_UNAVAILABLE"))
	else:
		result_modal.dismiss()
	var result_controls_visible := completed and not watching
	buttons.BACK_SETUP.visible = result_controls_visible and not result_modal.visible
	buttons.DEAL.visible = result_controls_visible and not result_modal.visible
	for key in buttons:
		var button: Button = buttons[key]
		button.visible = (
			(setup and scenario_mode and not lobby.visible and Design.SETUP_CONTROLS.has(key))
			or (result_controls_visible and not result_modal.visible and (key == "BACK_SETUP" or key == "DEAL"))
			or (not setup and not lobby.visible and key in ["EXIT", "SOUND", "RULES"])
			or (can_chat and not lobby.visible and key == "CHAT")
			or (key == "TAKE" and state.phase in [Phase.DEFEND, Phase.TAKE])
			or (key == "PASS" and (_can_pass() or preview == "full"))
			or (key == "UNDO" and _can_undo())
			or (key == "ONLINE_TRANSFER" and has_transfer)
		)
		if not button.visible:
			continue
		var rect: Rect2
		if setup:
			rect = Design.SETUP_CONTROLS[key]
		elif key in ["BACK_SETUP", "DEAL"]:
			rect = Design.END_CONTROLS[0 if key == "BACK_SETUP" else 1]
		elif key == "ONLINE_TRANSFER":
			rect = Design.ONLINE_TRANSFER_RECT
		elif key == "TAKE" and has_transfer:
			rect = Design.ONLINE_TAKE_RECT
		else:
			rect = Design.LIVE_CONTROLS[key]
		if key == "CHAT" or key in ["DEAL", "BACK_SETUP"]:
			rect.position.y += extra_height
		elif key in ["PASS", "TAKE", "UNDO", "ONLINE_TRANSFER"]:
			rect.position.y += extra_height * 0.22
		if key not in ["EXIT", "SOUND"]:
			button.position = rect.position
		button.disabled = (key == "DEAL" and not state is OnlineMatch and manat < _entry_fee()) or (key == "PASS" and preview == "full")
		if state is OnlineMatch and key in ["PASS", "TAKE"]:
			button.disabled = online.pending
		if button is ActionButton:
			button.set_content(tr(key), COLLECT_ICON if key == "TAKE" else PASS_ICON)
			button.size = rect.size
			continue
		if setup:
			button.text = ""
			button.accessibility_name = _rule_button_content(key).name
		elif key == "DEAL":
			button.text = tr("RESTART_FEE_SHORT") % _entry_fee()
			button.accessibility_name = tr("RESTART_FEE") % _entry_fee()
			if state is OnlineMatch:
				button.text = tr("RETRY" if (state as OnlineMatch).result.is_empty() else "RESTART")
				button.accessibility_name = button.text
			elif free_practice:
				button.text = tr("RESTART")
				button.accessibility_name = button.text
		elif key == "UNDO":
			button.text = tr("UNDO") % UNDO_TOKENS
			button.tooltip_text = button.text
			button.accessibility_name = button.tooltip_text
		elif key in ["SOUND", "CHAT", "RULES"]:
			button.text = ""
			button.tooltip_text = tr(_sound_label() if key == "SOUND" else key)
			button.accessibility_name = button.tooltip_text
		else:
			button.text = tr(key)
			button.accessibility_name = button.text
		if key not in ["EXIT", "SOUND"]:
			button.size = rect.size
		button.queue_redraw()

func _reset(show_shell := true) -> void:
	dialog.dismiss()
	chat.next_send = 0
	result_modal.dismiss()
	free_practice = false
	online.stop()
	lobby_api.stop()
	lobby.hide()
	lobby.room_code = ""
	online_flights.clear()
	online_status = ""
	if state is OnlineMatch:
		state = Scenario.new()
	if current_animation:
		current_animation.kill()
	timeline.stop()
	state.reset()
	preview = ""
	previous_turn_deadline = 0
	turn_deadline = 0
	timed_out = false
	selected = ""
	held = ""
	dragging = false
	selected_mix = 0.0
	flying_card = ""
	pickup_origin.clear()
	pickup_progress = 1.0
	hint_override = ""
	if show_shell and not scenario_mode:
		lobby.open()
	_sync_buttons()

func _build_timeline() -> void:
	add_child(timeline)
	var library := AnimationLibrary.new()
	for action in ["deal", "pickup"]:
		var clip := Animation.new()
		clip.length = 0.70 if action == "deal" else 0.43
		var track := clip.add_track(Animation.TYPE_VALUE)
		clip.track_set_path(track, NodePath(".:" + action + "_progress"))
		clip.track_insert_key(track, 0.0, 0.0)
		clip.track_insert_key(track, clip.length, 1.0)
		library.add_animation(action, clip)
	timeline.add_animation_library("", library)
	timeline.animation_finished.connect(func(action: StringName):
		if action == &"deal":
			if state is Podkidnoy:
				_sync_match_turn()
			else:
				_set_phase(Phase.ATTACK)
		else:
			pickup_origin.clear()
			_sync_buttons())

func _deal_or_restart() -> void:
	if state is OnlineMatch:
		_open_online_lobby()
		return
	if state.phase not in [Phase.READY, Phase.COMPLETE] or pickup_progress < 1.0 or manat < _entry_fee():
		return
	manat -= _entry_fee()
	var practice := free_practice
	_reset(false)
	free_practice = practice
	if scenario_mode:
		state.deal(dense, 2)
	else:
		var match_state := Podkidnoy.new()
		match_state.start_with_options(deck_option.get_slice("_", 1).to_int(), match_mode_option,
			_turn_limit_ms() / 1000, match_random)
		state = match_state
	props.reroll()
	deal_progress = 0.0
	timeline.play("deal")
	_sync_buttons()

func _open_online_lobby() -> void:
	_reset()

func _start_practice(deck: int, speed: String, mode: String) -> void:
	deck_option = "DECK_%d" % deck
	speed_option = "FAST" if speed == "fast" else "NORMAL"
	match_mode_option = mode
	free_practice = true
	_deal_or_restart()

func _start_online(kind: String, options: Dictionary) -> void:
	_reset(false)
	lobby.room_code = options.code if kind in ["join", "watch"] else ""
	if kind in ["create", "join", "watch"]:
		lobby.select_tab(LobbyShell.Tab.PRIVATE, false)
	state = OnlineMatch.new()
	state.phase = Phase.RIVAL
	props.reroll()
	deal_progress = 1.0
	lobby.show()
	online.start(kind, options)

func _show_private_lobby(view: Dictionary) -> void:
	lobby.show_room(view)
	_sync_buttons()

func _online_request_failed(code: String) -> void:
	if code == "entry_unavailable" and online.active and lobby.visible:
		lobby.show_error("LOBBY_ENTRY_UNAVAILABLE")
		return
	_reset()
	lobby.show_error("LOBBY_ENTRY_UNAVAILABLE" if code == "entry_unavailable" else "LOBBY_ROOM_UNAVAILABLE")

func _apply_online_snapshot(view: Dictionary) -> void:
	if not state is OnlineMatch:
		return
	lobby.hide()
	var match_state := state as OnlineMatch
	var was_your_turn := _your_turn()
	var initial := match_state.match_id.is_empty()
	var previous_center := state.center.duplicate()
	var previous_hand := state.hand.duplicate()
	var previous_seats := match_state.seats
	var previous_stock := match_state.remote_stock
	var previous_discard := match_state.remote_discard
	match_state.apply_snapshot(view)
	selected = ""
	held = ""
	dragging = false
	hint_override = ""
	online_status = ""
	var remaining := maxi(0, int(view.remaining_ms) - roundi(online.timing.rtt_ms * 0.5))
	turn_deadline = match_state.received_ms + remaining if view.deadline_ms > 0 else 0
	if _your_turn() and not was_your_turn and OS.has_feature("mobile") and lobby.vibration:
		Input.vibrate_handheld(TURN_VIBRATION_MS)
	if state.phase != Phase.COMPLETE:
		_animate_online_snapshot(match_state, previous_center, previous_hand,
			previous_stock, previous_discard, previous_seats, initial)
	_sync_buttons()

func _animate_online_snapshot(match_state: OnlineMatch, old_center: Array, old_hand: Array,
		old_stock: int, old_discard: int, old_seats: Array, initial: bool) -> void:
	for i in state.center.size():
		var card := state.center[i]
		if card.is_empty() or card in old_center or initial:
			continue
		var source := int(match_state.sources[i]) if i < match_state.sources.size() else -1
		var from := online_move_origin if card in old_hand else _online_seat_origin(source)
		_online_flight(card, from, _table_position(i), _hand_scale() if card in old_hand else 0.5,
			_played_card_scale())
	for i in state.hand.size():
		var card := state.hand[i]
		if card in old_hand:
			continue
		var previous_slot := old_center.find(card)
		var from: Vector2 = LAYOUT.stock if previous_slot < 0 else _table_position(previous_slot)
		_online_flight(card, from, _hand_pose(i, card).origin,
			0.75 if previous_slot < 0 else _played_card_scale(), _hand_scale(), i * 24 if initial else 0)
	if state.center.is_empty() and not old_center.is_empty():
		var target := Design.DISCARD_AT
		if match_state.remote_discard == old_discard:
			for public_seat in old_seats:
				if public_seat.role == "defender":
					target = _online_seat_origin(int(public_seat.seat))
					break
		for i in old_center.size():
			var card: String = old_center[i]
			if card.is_empty() or online_flights.has(card):
				continue
			_online_flight(card, _table_position(i), target, _played_card_scale(), 0.36)
	if initial or match_state.remote_stock < old_stock:
		for public_seat in match_state.seats:
			var seat := int(public_seat.seat)
			var old_count := int(old_seats[seat].card_count) if seat < old_seats.size() else 0
			if seat != match_state.seat and int(public_seat.card_count) > old_count:
				_online_flight("@%d" % seat, LAYOUT.stock, _online_seat_origin(seat), 0.75, 0.42, seat * 24)

func _online_flight(card: String, from: Vector2, to: Vector2, from_scale: float,
		to_scale: float, delay := 0) -> void:
	var start := Time.get_ticks_msec() + delay
	online_flights[card] = {"from": from, "to": to, "from_scale": from_scale, "to_scale": to_scale,
		"start": start, "end": start + int(CARD_TRAVEL * 1000)}

func _has_transfer() -> bool:
	if state is OnlineMatch:
		return not (state as OnlineMatch).transfers.is_empty()
	if state is Podkidnoy:
		for card in state.hand:
			if (state as Podkidnoy).can_transfer(card, Podkidnoy.PLAYER):
				return true
	return false

func _transfer_selected() -> void:
	if state is Podkidnoy and (state as Podkidnoy).can_transfer(selected, Podkidnoy.PLAYER):
		_play_selected(true)
		return
	if state is OnlineMatch and selected in (state as OnlineMatch).transfers:
		online_move_origin = _hand_pose(state.hand.find(selected), selected).origin
		_send_online_action("transfer", selected)

func _set_online_status(status: String) -> void:
	if not state is OnlineMatch:
		return
	if lobby.visible and (state as OnlineMatch).match_id.is_empty():
		if online.active:
			lobby.show_waiting(status)
		else:
			_reset()
			lobby.show_error(status)
		return
	(state as OnlineMatch).chat_enabled = false
	online_status = status
	turn_deadline = 0
	selected = ""
	held = ""
	dragging = false
	state.phase = Phase.RIVAL if online.active else Phase.COMPLETE
	_sync_buttons()

func _send_chat(reaction: String) -> void:
	if not state is OnlineMatch or not (state as OnlineMatch).chat_enabled or state.phase == Phase.COMPLETE:
		return
	if online.send_chat((state as OnlineMatch).match_id, reaction):
		chat.next_send = Time.get_ticks_msec() + 3000
	else:
		hint_override = "ONLINE_UNAVAILABLE"

func _receive_chat(event: Dictionary) -> void:
	if not state is OnlineMatch or state.phase == Phase.COMPLETE:
		return
	var current := state as OnlineMatch
	var seat := int(event.get("seat", -1))
	if not current.chat_enabled or event.get("match_id") != current.match_id or seat < 0 or seat >= current.seats.size():
		return
	chat.display(seat, str(event.get("reaction", "")), _online_seat_origin(seat), seat == current.seat)

func _send_online_action(action: String, card := "") -> void:
	if online.send_command(state, action, card):
		hint_override = ""
		_sync_buttons()

func _set_phase(phase: int) -> void:
	var was_your_turn := _your_turn()
	state.phase = phase
	turn_deadline = 0
	if _your_turn() or phase == Phase.RIVAL:
		turn_deadline = Time.get_ticks_msec() + _turn_limit_ms()
	if _your_turn() and not was_your_turn and OS.has_feature("mobile") and lobby.vibration:
		Input.vibrate_handheld(TURN_VIBRATION_MS)
	_sync_buttons()

func _check_turn_deadline() -> void:
	if state is OnlineMatch:
		return
	if turn_deadline == 0 or Time.get_ticks_msec() < turn_deadline:
		return
	turn_deadline = 0
	if state is Podkidnoy and state.phase == Phase.RIVAL:
		if current_animation:
			current_animation.kill()
		var match_state := state as Podkidnoy
		if match_state.defending():
			match_state.take_round(Podkidnoy.BOT)
		else:
			match_state.pass_round(Podkidnoy.BOT)
		_sync_match_turn()
		return
	timed_out = true
	if current_animation:
		current_animation.kill()
	flying_card = ""
	held = ""
	selected = ""
	dragging = false
	hint_override = ""
	state.phase = Phase.COMPLETE
	_sync_buttons()

func _can_pass() -> bool:
	if state is OnlineMatch:
		return state.phase == Phase.ATTACK and (state as OnlineMatch).can_pass
	if state is Podkidnoy:
		var match_state := state as Podkidnoy
		return state.phase == Phase.ATTACK and match_state.can_pass_round(Podkidnoy.PLAYER)
	return state.phase == Phase.ATTACK and not state.center.is_empty()

func _pass_attack() -> void:
	if not _can_pass():
		return
	selected = ""
	if state is OnlineMatch:
		_send_online_action("pass")
		return
	if state is Podkidnoy:
		(state as Podkidnoy).pass_round(Podkidnoy.PLAYER)
		_sync_match_turn()
		return
	_set_phase(Phase.RIVAL)
	_rival_move(Phase.ATTACK)

func _take() -> void:
	if state.phase not in [Phase.DEFEND, Phase.TAKE]:
		return
	selected = ""
	if state is OnlineMatch:
		_send_online_action("take")
		return
	if state is Podkidnoy:
		(state as Podkidnoy).take_round(Podkidnoy.PLAYER)
		_sync_match_turn()
		return
	pickup_origin.clear()
	for i in state.center.size():
		pickup_origin.append(_table_position(i))
	pickup_progress = 0.0
	state.take()
	turn_deadline = 0
	timeline.play("pickup")
	_sync_buttons()

func set_playfield(playfield_size: Vector2) -> void:
	hand_width = minf(playfield_size.x, Design.WIDTH)
	var next_extra := maxf(0.0, playfield_size.y - Design.HEIGHT)
	if not is_equal_approx(next_extra, extra_height):
		extra_height = next_extra
		result_modal.fit_playfield(Design.HEIGHT + extra_height)
		_sync_buttons()

func _hand_pose(index: int, card: String) -> Transform2D:
	var count := state.hand.size()
	var lift := 9.0 if state.can_play(card) else 0.0
	if card == selected:
		lift += 16.0 * selected_mix
	var centered := index - (count - 1) * 0.5
	var footprint := Deck.SURFACE_BOUNDS.size
	var card_bounds := footprint.x * cos(Design.HAND_TILT) + footprint.y * sin(Design.HAND_TILT)
	var span := hand_width - card_bounds * _hand_scale() - 2 * Design.HAND_SIDE_CLEARANCE
	var gap := minf(Deck.SIZE.x, span / maxf(1, count - 1))
	var spread := centered / maxf(1.0, (count - 1) * 0.5)
	var at := Design.HAND_CENTER + Vector2(gap * centered, 14.0 * spread * spread + extra_height * 0.55 - lift)
	return Transform2D(spread * Design.HAND_TILT, Vector2.ONE * _hand_scale(), 0.0, at)

func _hand_scale() -> float:
	return lerpf(1.0, Design.HAND_MIN_SCALE, smoothstep(6.0, 15.0, float(state.hand.size())))

func _input(event: InputEvent) -> void:
	if dialog.visible:
		return
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R and state.phase != Phase.READY:
			props.preview_next()
			get_viewport().set_input_as_handled()
			return
	if chat.visible or lobby.visible or state is OnlineMatch and online.pending:
		return
	if event is InputEventMouseButton and event.pressed and buttons.CHAT.visible and buttons.CHAT.get_rect().has_point(to_local(event.position)):
		return
	if state.phase not in [Phase.ATTACK, Phase.DEFEND, Phase.TAKE, Phase.COMPLETE] or pickup_progress < 1.0:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		queue_redraw()
		if event.pressed:
			held = _card_at(to_local(event.position))
			if not held.is_empty():
				pointer = to_local(event.position)
				pointer_start = pointer
				second_tap = selected == held
				if not second_tap:
					selected_mix = 0.0
				selected = held
				hint_override = ""
		elif not held.is_empty():
			var drop_zone := _drop_zone()
			if (dragging and drop_zone.has_point(to_local(event.position))) or (not dragging and second_tap):
				_play_selected()
			elif dragging:
				hint_override = "BAD_DROP"
				var home := _hand_pose(state.hand.find(held), held).origin
				_animate_card(held, pointer, home, _hand_scale(), _hand_scale())
			held = ""
			dragging = false
	elif event is InputEventMouseMotion and not held.is_empty():
		pointer = to_local(event.position)
		dragging = dragging or pointer.distance_to(pointer_start) > 8.0

func _card_at(at: Vector2) -> String:
	var card_rect := Rect2(-Deck.SIZE / 2, Deck.SIZE)
	if selected in state.hand and card_rect.has_point(_hand_pose(state.hand.find(selected), selected).affine_inverse() * at):
		return selected
	for index in range(state.hand.size() - 1, -1, -1):
		var card := state.hand[index]
		if card_rect.has_point(_hand_pose(index, card).affine_inverse() * at):
			return card
	return ""

func _drop_zone() -> Rect2:
	var target: Rect2 = LAYOUT.drop
	if state.phase == Phase.DEFEND:
		var size := Deck.SIZE * _played_card_scale()
		var attack_index := state.center.size() - 1
		var gap := state.center.find("")
		if gap > 0:
			attack_index = gap - 1
		var attack_area := Rect2(_table_position(attack_index) - size / 2, size)
		var cover_area := Rect2(_table_position(attack_index + 1) - size / 2, size)
		return attack_area.merge(cover_area).grow(8)
	return target

func _table_position(index: int) -> Vector2:
	var pair := index >> 1
	var row := 0 if pair < 3 else 1
	var slot := Vector2(((pair + 1) % 3 - 1) * Design.BATTLE_COLUMN_GAP, row * Design.BATTLE_ROW_GAP)
	var attack_at: Vector2 = LAYOUT.play + slot + Design.ATTACK_CARD_OFFSET
	return attack_at if index % 2 == 0 else attack_at + Design.COVER_CARD_OFFSET

func _played_card_scale() -> float:
	return Design.VELVET_PLAYED_CARD_SCALE

func _animate_card(card: String, from: Vector2, to: Vector2,
		from_scale: float, to_scale: float) -> void:
	if current_animation:
		current_animation.kill()
	flying_card = card
	flight = from
	flight_scale = from_scale
	current_animation = create_tween()
	current_animation.tween_property(self, "flight", to, CARD_TRAVEL).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	current_animation.parallel().tween_property(self, "flight_scale", to_scale, CARD_TRAVEL).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	current_animation.tween_callback(func():
		flying_card = ""
		queue_redraw())

func _play_selected(transfer := false) -> void:
	var phase := state.phase
	if phase not in [Phase.ATTACK, Phase.DEFEND] or not flying_card.is_empty():
		return
	var origin := pointer if dragging else _hand_pose(state.hand.find(selected), selected).origin
	var card := selected
	if state is OnlineMatch:
		online_move_origin = origin
		if card in (state as OnlineMatch).legal:
			_send_online_action("play", card)
		elif card in (state as OnlineMatch).transfers:
			_send_online_action("transfer", card)
		else:
			hint_override = "MATCH_BAD_ATTACK" if phase == Phase.ATTACK else "MATCH_BAD_BEAT"
		return
	if transfer:
		(state as Podkidnoy).opponent_transfer(card, Podkidnoy.PLAYER)
	elif not state.play(card):
		hint_override = "MATCH_BAD_ATTACK" if phase == Phase.ATTACK else "MATCH_BAD_BEAT"
		if not state is Podkidnoy:
			hint_override = "BAD_ATTACK" if phase == Phase.ATTACK else "BAD_BEAT"
		if dragging:
			_animate_card(card, origin, _hand_pose(state.hand.find(card), card).origin, _hand_scale(), _hand_scale())
		return
	selected = ""
	previous_turn_deadline = turn_deadline
	_set_phase(Phase.RIVAL)
	_animate_card(card, origin, _table_position(state.center.find(card)), _hand_scale(), _played_card_scale())
	current_animation.tween_interval(REPLY_DELAY)
	if state is Podkidnoy:
		current_animation.tween_callback(func():
			state.pending_hand_index = -1
			_sync_match_turn())
		return
	current_animation.tween_callback(func():
		if phase == Phase.ATTACK:
			_rival_cover()
		else:
			_rival_move(Phase.DEFEND))

func _can_undo() -> bool:
	return state.phase == Phase.RIVAL and state.pending_hand_index >= 0 and (
		tokens >= UNDO_TOKENS and Time.get_ticks_msec() < previous_turn_deadline)

func _undo_card() -> void:
	if not _can_undo():
		return
	var card_index := state.center.size() - 1
	if state.center[card_index].is_empty():
		card_index -= 1
	if state is Podkidnoy:
		card_index = (state as Podkidnoy).pending_slot
	var origin := flight if not flying_card.is_empty() else _table_position(card_index)
	var origin_scale := flight_scale if not flying_card.is_empty() else _played_card_scale()
	var card := state.undo_play()
	tokens -= UNDO_TOKENS
	turn_deadline = previous_turn_deadline
	previous_turn_deadline = 0
	_sync_buttons()
	_animate_card(card, origin, _hand_pose(state.hand.find(card), card).origin, origin_scale, _hand_scale())

func _sync_match_turn() -> void:
	var match_state := state as Podkidnoy
	if match_state.can_pass_round(match_state.attacker) and match_state.cards_at(match_state.attacker).is_empty():
		match_state.pass_round(match_state.attacker)
	held = ""
	dragging = false
	hint_override = ""
	_set_phase(match_state.turn_phase())
	if state.phase == Phase.RIVAL:
		current_animation = create_tween()
		current_animation.tween_interval(CARD_TRAVEL)
		current_animation.tween_callback(_run_bot_turn)

func _run_bot_turn() -> void:
	var match_state := state as Podkidnoy
	if match_state.defending():
		var transfer := match_state.choose_bot_transfer()
		if not transfer.is_empty() and match_state.play_bot_card(transfer):
			_animate_card(transfer, LAYOUT.rival_cards, _table_position(state.center.find(transfer)), 0.55, _played_card_scale())
			current_animation.tween_callback(_sync_match_turn)
			return
	var card := match_state.choose_bot_card()
	if not card.is_empty() and match_state.play_bot(card):
		_animate_card(card, LAYOUT.rival_cards, _table_position(state.center.find(card)), 0.55, _played_card_scale())
		current_animation.tween_callback(_sync_match_turn)
		return
	if not match_state.take_round(Podkidnoy.BOT):
		match_state.pass_round(Podkidnoy.BOT)
	_sync_match_turn()

func _rival_cover() -> void:
	state.cover_attack()
	_sync_buttons()
	_animate_card(Scenario.RIVAL_COVER, LAYOUT.rival_cards, _table_position(1), 0.55, _played_card_scale())
	current_animation.tween_callback(func(): _set_phase(Phase.ATTACK))

func _rival_move(previous: int) -> void:
	var attack := previous == Phase.ATTACK
	var card: String = Scenario.RIVAL_ATTACK if attack else Scenario.RIVAL_LAST
	state.rival_attack(card)
	_sync_buttons()
	_animate_card(card, LAYOUT.rival_cards, _table_position(0), 0.55, _played_card_scale())
	current_animation.tween_callback(func(): _set_phase(Phase.DEFEND if attack else Phase.TAKE))

func _build_velvet_background() -> void:
	var arena := Design.VELVET_ARENA.grow(-8)
	velvet_background.position = arena.position
	velvet_background.size = arena.size
	velvet_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	velvet_background.z_index = -2
	velvet_background.hide()
	animate_velvet = "--static-background" not in OS.get_cmdline_user_args()
	velvet_material.shader = VELVET_SHADER
	velvet_material.set_shader_parameter("artwork", load(VELVET_ART_PATH))
	velvet_material.set_shader_parameter("felt", Color("#EEF1F6"))
	velvet_material.set_shader_parameter("panel_size", arena.size)
	velvet_material.set_shader_parameter("table_center", Design.VELVET_TABLE_CENTER)
	velvet_material.set_shader_parameter("table_radii", Design.VELVET_TABLE_RADII)
	velvet_material.set_shader_parameter("wood", Design.VELVET_TABLE_WOOD)
	velvet_material.set_shader_parameter("rim", Design.VELVET_TABLE_RIM)
	velvet_material.set_shader_parameter("velvet", Color("#F7F4EE"))
	velvet_material.set_shader_parameter("animate_light", animate_velvet)
	props.animate_steam = animate_velvet
	velvet_background.material = velvet_material
	add_child(velvet_background)

func _check_background_performance(delta: float) -> void:
	if not animate_velvet or not velvet_background.visible:
		return
	if Engine.get_frames_per_second() >= 50:
		low_fps_duration = 0.0
		return
	low_fps_duration += delta
	if low_fps_duration >= 3.0:
		animate_velvet = false
		velvet_material.set_shader_parameter("animate_light", false)
		props.animate_steam = false

func _box(rect: Rect2, color: Color, radius: int) -> void:
	draw_style_box(Deck.box(color, radius), rect)

func _outline(rect: Rect2, color: Color, radius: int, width: int = 1) -> void:
	var style := Deck.box(Color.TRANSPARENT, radius)
	style.set_border_width_all(width)
	style.border_color = color
	draw_style_box(style, rect)

func _label(value: String, at: Vector2, size: int, color: Color, centered := false, type: Font = font) -> void:
	var bearing := type.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0 if centered else 0.0
	draw_string(type, at - Vector2(bearing, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw() -> void:
	if lobby.visible:
		draw_rect(Rect2(Vector2.ZERO, Vector2(Design.WIDTH, Design.HEIGHT + extra_height)), PALETTE.bg)
		return
	if state.phase == Phase.READY:
		_draw_setup()
		return
	_draw_velvet()
	if state.phase != Phase.COMPLETE and not state is OnlineMatch:
		_draw_tokens()
	_draw_stock()
	_draw_discard()
	_draw_center()
	if not state is OnlineMatch or (state as OnlineMatch).seat >= 0:
		_draw_hand()
	_draw_online_flights()

func _draw_online_flights() -> void:
	var now := Time.get_ticks_msec()
	for card in online_flights:
		var motion: Dictionary = online_flights[card]
		var elapsed := clampf(float(now - motion.start) / (motion.end - motion.start), 0.0, 1.0)
		var progress := 1.0 - pow(1.0 - elapsed, 3.0)
		var face: String = "" if card.begins_with("@") else card
		Deck.draw_card(self, face, motion.from.lerp(motion.to, progress), 0.0,
			lerpf(motion.from_scale, motion.to_scale, progress))

func _draw_setup() -> void:
	_label(tr("VELVET"), Vector2(28, 39), 15, PALETTE.accent)
	_label(tr("GAME_SETTINGS"), Vector2(28, 81), 36, PALETTE.ink, false, DISPLAY_FONT)
	var balances := Design.SETUP_BALANCE
	var middle := balances.get_center()
	_box(balances, PALETTE.panel, LAYOUT.radius)
	draw_line(middle - Vector2(0, 12), middle + Vector2(0, 12), PALETTE.rim, 1, true)
	_draw_icon_value(RULE_MONEY, str(manat), middle + Vector2(-94, 0), PALETTE.ink)
	_draw_icon_value(RULE_TOKEN, str(tokens), middle + Vector2(94, 0), PALETTE.ink)

	_label(tr("OFFLINE_ENTRY"), Vector2(28, 183), 15, PALETTE.ink)
	var demo := tr("DEMO_WALLET")
	var demo_width := font.get_string_size(demo, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	_label(demo, Vector2(404 - demo_width, 90), 11, PALETTE.muted)

	_label(tr("GAME_SPEED"), Vector2(28, 382), 15, PALETTE.ink)
	_label(tr("GAME_MODE"), Vector2(28, 478), 15, PALETTE.ink)

	_label(tr("DECK_SIZE"), Vector2(28, 632), 15, PALETTE.ink)
	if manat < _entry_fee():
		_label(tr("LOW_MANAT"), Design.LOW_BALANCE_LABEL, 14, PALETTE.ink, true)

func _draw_rule_icon(icon: Texture2D, at: Vector2, ink: Color) -> void:
	draw_texture_rect(icon, Rect2(at, icon.get_size() / Design.ART_DENSITY), false, ink)

func _draw_icon_value(icon: Texture2D, value: String, center: Vector2, ink: Color) -> void:
	var value_width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var left := center.x - (30 + value_width) / 2.0
	_draw_rule_icon(icon, Vector2(left, center.y - 12), ink)
	_label(value, Vector2(left + 30, center.y + 6), 18, ink)

func _draw_tokens() -> void:
	var frame := Design.LIVE_TOKEN_BADGE
	frame.position.y += extra_height
	ChipBadge.draw_badge(self, frame, tokens)

func _draw_velvet() -> void:
	MemberStyle.table(self)
	var badge := Design.TOP_BET
	draw_style_box(Craft.panel(false), badge)
	var center := badge.get_center()
	var mode := match_mode_option
	var entry := _entry_fee()
	if state is OnlineMatch:
		mode = (state as OnlineMatch).mode
		entry = (state as OnlineMatch).entry
	var table_title := "%d · %s" % [entry, tr("TRANSFER_SHORT" if mode == "perevodnoy" else "PODKIDNOY")]
	if state is OnlineMatch and (state as OnlineMatch).is_watching():
		table_title = tr("ONLINE_SPECTATOR")
	elif not lobby.room_code.is_empty():
		table_title = lobby.room_code
	elif entry >= 1000:
		table_title = "%s · %s" % [lobby._amount(entry), tr("LOBBY_CHIPS")]
	var coin: Texture2D = Craft.ICONS.CHIP
	draw_texture_rect(coin, Rect2(center + Vector2(-70, -10), Vector2(19, 19)), false, PALETTE.fiş)
	_label(table_title, center + Vector2(8, 5), 13, PALETTE.ink, true, DISPLAY_FONT)
	var arena := Design.VELVET_ARENA
	_outline(arena, Color("#D6C29F"), 44)
	_outline(arena.grow(-8), Color("#FFFFFF", 0.8), 36)
	if state is OnlineMatch and not (state as OnlineMatch).seats.is_empty():
		for seat_view in (state as OnlineMatch).seats:
			_draw_online_seat(seat_view)
	else:
		_draw_profile(LAYOUT.rival_profile, false)
		_draw_profile(LAYOUT.your_profile, true)
		_draw_rival_cards()

func _online_seat_origin(seat: int) -> Vector2:
	var match_state := state as OnlineMatch
	if seat < 0 or match_state.seats.is_empty():
		return LAYOUT.rival_cards
	if seat == match_state.seat:
		return Vector2(Design.WIDTH / 2.0, Design.ONLINE_LOCAL_SEAT_Y + extra_height * 0.22)
	var remote_count := match_state.seats.size() - int(match_state.seat >= 0)
	var relative := seat if match_state.seat < 0 else posmod(seat - match_state.seat - 1, match_state.seats.size())
	var rows := 1 if remote_count <= 3 else 2
	var first_row := ceili(float(remote_count) / rows)
	var row := int(relative >= first_row)
	var count := first_row if row == 0 else remote_count - first_row
	var column := relative - row * first_row
	return Vector2(Design.WIDTH * 0.5 + (column - (count - 1) * 0.5) * Design.ONLINE_SEAT_GAP,
		Design.ONLINE_SEAT_ROWS[row])

# Online clocks show whole seconds. Schedule only the earliest visible change.
func _clock_seconds(deadline: int) -> int:
	var remaining := maxi(0, deadline - Time.get_ticks_msec())
	var seconds := ceili(remaining / 1000.0)
	if seconds > 0:
		var boundary := deadline - (seconds - 1) * 1000
		if next_clock_draw == 0 or boundary < next_clock_draw:
			next_clock_draw = boundary
	return seconds

func _draw_online_seat(view: Dictionary) -> void:
	var match_state := state as OnlineMatch
	var seat := int(view.seat)
	var at := _online_seat_origin(seat)
	var active := match_state.active_seat == seat and state.phase != Phase.COMPLETE
	var area := Rect2(at - Design.ONLINE_SEAT_SIZE / 2.0, Design.ONLINE_SEAT_SIZE)
	_box(area, PALETTE.primary if active else PALETTE.panel, LAYOUT.radius)
	var ink: Color = Color.WHITE if active else PALETTE.ink
	var name := tr("YOU") if seat == match_state.seat else tr("LOBBY_SEAT") % (seat + 1)
	if view.get("bot", false):
		name = tr("ONLINE_BOT") % (seat + 1)
	if seat == match_state.seat:
		AvatarFrame.decorate(self, at + Vector2(-42, -8), 15)
	var seat_icon := "YOU" if seat == match_state.seat else "OPPONENT"
	Craft.icon(self, seat_icon, at + Vector2(-42, -8), Design.ACTION_ICON_SIZE)
	_label(name, at + Vector2(-10, -3), Design.TIMER_FONT_SIZE, ink, true)
	draw_texture_rect(RULE_CARDS, Rect2(at + Vector2(15, -17), Vector2.ONE * Design.PHASE_ICON_SIZE), false, ink)
	_label(str(view.card_count), at + Vector2(42, -3), Design.TIMER_FONT_SIZE, ink, true)

func _draw_clocks() -> void:
	next_clock_draw = 0
	if lobby.visible or state.phase == Phase.READY:
		return
	if state is OnlineMatch and not (state as OnlineMatch).seats.is_empty():
		for view in (state as OnlineMatch).seats:
			_draw_online_clock(view)
	elif turn_deadline > 0 and (_your_turn() or state.phase == Phase.RIVAL):
		_draw_profile_clock(_your_turn())

func _clock_label(value: String, at: Vector2, size: int, ink: Color) -> void:
	var half_width := font.get_string_size(value, 0, -1, size).x * 0.5
	clock_layer.draw_string(font, at - Vector2(half_width, 0), value, 0, -1, size, ink)

func _draw_online_clock(view: Dictionary) -> void:
	var match_state := state as OnlineMatch
	var seat := int(view.seat)
	var at := _online_seat_origin(seat)
	var active := match_state.active_seat == seat and state.phase != Phase.COMPLETE
	var ink: Color = Color.WHITE if active else PALETTE.ink
	var role := str(view.role)
	var role_label := tr({"attacker": "ATTACK", "defender": "DEFEND", "thrower": "ONLINE_THROWER",
		"finished": "ONLINE_FINISHED", "empty": "LOBBY_EMPTY"}.get(role, "ONLINE_WAITING_SEAT"))
	var deadline := int(view.get("disconnect_deadline_ms", 0))
	if deadline > 0:
		var local_deadline := match_state.received_ms + deadline - match_state.server_time_ms
		role_label = "%s · %d" % [tr("ONLINE_DISCONNECT"), _clock_seconds(local_deadline)]
	if active and turn_deadline > 0 and deadline == 0:
		var seconds := _clock_seconds(turn_deadline)
		clock_layer.draw_texture_rect(TIMER_ICON, Rect2(at + Vector2(-45, 3), Vector2.ONE * Design.TIMER_ICON_SIZE), false)
		role_label = "%s · %d" % [tr("DEFEND" if role == "defender" else "ATTACK"), seconds]
		_clock_label(role_label, at + Vector2(8, 15), 12, ink)
	else:
		_clock_label(role_label, at + Vector2(0, 15), 11, ink)

func _your_turn() -> bool:
	return state.phase in [Phase.ATTACK, Phase.DEFEND, Phase.TAKE]

func _draw_rival_cards() -> void:
	var rival_count := (state as OnlineMatch).remote_rival if state is OnlineMatch else state.rival_count
	var count := mini(rival_count, 6)
	var appear := clampf(deal_progress * 1.5 - 0.10, 0.0, 1.0)
	for i in count:
		var at: Vector2 = LAYOUT.rival_cards + Vector2((i - (count - 1) * 0.5) * 14, 0)
		Deck.draw_card(self, "", LAYOUT.stock.lerp(at, appear), 0.0, 0.55)

func _draw_profile(at: Vector2, yours: bool) -> void:
	var active := _your_turn() if yours else state.phase == Phase.RIVAL
	var name_key := "YOU" if yours else "OPPONENT"
	var halo := Color(PALETTE.accent, 0.20) if active else Design.SHADOW
	draw_circle(at, 19, halo, true, -1, true)
	Craft.icon(self, name_key, at, 40)
	var avatar := Rect2(at - Vector2(22, 22), Vector2(44, 44))
	AvatarFrame.draw_frame(self, avatar, yours)
	_label(tr(name_key), at + Vector2(27, 5), 14, PALETTE.ink)
	if not yours:
		var rival_count := (state as OnlineMatch).remote_rival if state is OnlineMatch else state.rival_count
		var count_rect := Rect2(at + Vector2(27, -16), Vector2(43, 22))
		draw_style_box(Design.pearl_panel(), count_rect)
		draw_texture_rect(RULE_CARDS, Rect2(count_rect.position + Vector2(4, 4), Vector2(14, 14)), false, PALETTE.accent)
		_label(str(rival_count), count_rect.position + Vector2(35, 15), 12, PALETTE.ink, true)

func _draw_profile_clock(yours: bool) -> void:
	var at: Vector2 = LAYOUT.your_profile if yours else LAYOUT.rival_profile
	var name_key := "YOU" if yours else "OPPONENT"
	var remaining := clampi(turn_deadline - Time.get_ticks_msec(), 0, _turn_limit_ms())
	if remaining > 0:
		next_clock_draw = mini(turn_deadline, Time.get_ticks_msec() + 50)
	var fraction := float(remaining) / _turn_limit_ms()
	clock_layer.draw_arc(at, 24, -PI / 2, -PI / 2 + TAU * fraction, 48, PALETTE.accent, 2.5, true)
	var position := at + Vector2(26 + font.get_string_size(tr(name_key), 0, -1, 15).x + 10, -11)
	var time_text := tr("SECONDS") % ceili(remaining / 1000.0)
	var text_width := DISPLAY_FONT.get_string_size(time_text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		Design.TIMER_FONT_SIZE).x
	var width := ceilf(text_width) + 2 * Design.TIMER_PADDING + Design.TIMER_ICON_SIZE + Design.HUD_ICON_GAP
	Craft.draw_timer_pill(clock_layer, Rect2(position, Vector2(width, Design.TIMER_HEIGHT)))
	var icon_at := position + Vector2(Design.TIMER_PADDING, (Design.TIMER_HEIGHT - Design.TIMER_ICON_SIZE) / 2.0)
	clock_layer.draw_texture_rect(TIMER_ICON, Rect2(icon_at, Vector2.ONE * Design.TIMER_ICON_SIZE), false, PALETTE.accent)
	var label_x := Design.TIMER_PADDING + Design.TIMER_ICON_SIZE + Design.HUD_ICON_GAP
	clock_layer.draw_string(DISPLAY_FONT, position + Vector2(label_x, Design.TIMER_BASELINE),
		time_text, HORIZONTAL_ALIGNMENT_LEFT, -1, Design.TIMER_FONT_SIZE, PALETTE.ink)

func _sound_label() -> String:
	return "SOUND_OFF" if AudioServer.is_bus_mute(0) else "SOUND_ON"

func _toggle_sound() -> void:
	AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
	lobby.save_preferences()
	_sync_buttons()

func _confirm_exit() -> void:
	if state is OnlineMatch and ((state as OnlineMatch).is_watching() or (state as OnlineMatch).match_id.is_empty()
			or state.phase == Phase.COMPLETE):
		_reset()
		return
	dialog.present(tr("SURRENDER"), tr("SURRENDER_BODY"), dialog.EXIT)
	dialog.add_action(tr("CANCEL"), dialog.BACK)
	dialog.add_action(tr("EXIT"), dialog.EXIT, _leave_table, true)

func _leave_table() -> void:
	if state is OnlineMatch and online.active and state.phase != Phase.COMPLETE \
			and not (state as OnlineMatch).is_watching() and not (state as OnlineMatch).match_id.is_empty():
		if online.send_command(state, "leave"):
			return
	_reset()

func _show_account() -> void:
	if GuestIdentity.provider == "google":
		dialog.present(tr("ACCOUNT"), tr("ACCOUNT_GOOGLE") % GuestIdentity.nickname, dialog.ACCOUNT)
		dialog.add_action(tr("CLOSE"), dialog.BACK, Callable(), true)
		return
	var account_name := GuestIdentity.nickname
	var message := tr("ACCOUNT_GUEST") if account_name.is_empty() else tr("ACCOUNT_NICKNAME") % account_name
	if not GuestIdentity.android_available():
		message = tr("ACCOUNT_ANDROID_ONLY")
	dialog.present(tr("ACCOUNT"), message, dialog.ACCOUNT, true)
	dialog.add_action(tr("GUEST_CONTINUE"), dialog.ACCOUNT, GuestIdentity.ensure_identity, true)
	dialog.add_action(tr("GOOGLE_CONTINUE"), dialog.ACCOUNT, _google_sign_in, false, not GuestIdentity.android_available())
	dialog.add_action(tr("CLOSE"), dialog.BACK)

func _google_sign_in() -> void:
	google_prompt_pending = true
	GuestIdentity.continue_with_google()

func _show_google_status(status: String) -> void:
	google_prompt_pending = false
	if status == "google_cancelled":
		return
	if status == "google_conflict":
		dialog.present(tr("ACCOUNT"), tr("GOOGLE_CONFLICT"), dialog.ACCOUNT, true)
		dialog.cancel_action = GuestIdentity.resolve_google_conflict.bind(false)
		dialog.add_action(tr("CANCEL"), dialog.BACK, dialog.cancel_action)
		dialog.add_action(tr("GOOGLE_SWITCH"), dialog.ACCOUNT, _switch_account, true)
		return
	dialog.present(tr("ACCOUNT"), tr(status.to_upper()), dialog.ACCOUNT)
	dialog.add_action(tr("CLOSE"), dialog.BACK, Callable(), true)

func _switch_account() -> void:
	google_prompt_pending = true
	GuestIdentity.resolve_google_conflict(true)

func _on_account_ready(_uid: String, account_name: String) -> void:
	lobby.identity_changed(account_name)
	if google_prompt_pending and GuestIdentity.provider == "google":
		google_prompt_pending = false
		if state.phase == Phase.READY:
			_show_account()

func _show_rules() -> void:
	var message := tr("RULES_BODY" if scenario_mode or not preview.is_empty() else "MATCH_RULES_BODY")
	dialog.present(tr("RULES"), message, dialog.RULES)
	dialog.add_action(tr("CLOSE"), dialog.BACK, Callable(), true)

func _draw_hud_icon(button: Button, key: String) -> void:
	var icon := "MUTE" if key == "SOUND" and AudioServer.is_bus_mute(0) else key
	var center := button.size / 2.0 - Vector2(0, 1)
	if button.button_pressed:
		center.y += 1.0
	button.draw_style_box(Design.pearl_panel("pressed" if button.button_pressed else "normal"),
		Rect2(Vector2.ZERO, button.size))
	Craft.icon(button, icon, center, 27)

func _draw_discard() -> void:
	var at := Design.DISCARD_AT
	var zone := Rect2(at - Vector2(38, 43), Vector2(76, 86))
	draw_style_box(Design.pearl_panel(), zone)
	draw_texture_rect(Craft.BITO, Rect2(at - Vector2(24, 32), Vector2(48, 64)), false)
	var discard_count := (state as OnlineMatch).remote_discard if state is OnlineMatch else state.discard.size()
	for i in mini(discard_count, 3):
		Deck.draw_card(self, "", at + Vector2(0, 2 - i * 3), 0.09, 0.59)
	var count := "" if discard_count == 0 else " · %d" % discard_count
	_label(tr("BITO") + count, at + Vector2(0, 54), 13, PALETTE.ink, true, DISPLAY_FONT)

func _draw_stock() -> void:
	var trump := Scenario.TRUMP
	var count := state.draw_count
	if state is OnlineMatch:
		var match_state := state as OnlineMatch
		trump = match_state.trump
		count = match_state.remote_stock
	elif state is Podkidnoy:
		trump = (state as Podkidnoy).trump
	if trump.is_empty():
		return
	if count == 0:
		_label(tr("TRUMP") + " " + trump.right(1), LAYOUT.stock, 14, PALETTE.ink, true)
		return
	if count == 1 and (state is OnlineMatch or state is Podkidnoy):
		Deck.draw_card(self, trump, LAYOUT.stock, Design.VELVET_STOCK_ANGLE, Design.VELVET_STOCK_SCALE)
	else:
		Deck.draw_stock(self, trump, count, LAYOUT.stock, Design.VELVET_STOCK_ANGLE, Design.VELVET_STOCK_SCALE)
	var count_rect := Rect2(LAYOUT.stock + Vector2(-22, -62), Vector2(44, 23))
	draw_style_box(Design.action_panel(), count_rect)
	_label(str(count), count_rect.get_center() + Vector2(0, 5), 13, Color.WHITE, true)

func _draw_phase_badge(key: String) -> void:
	var rect := Rect2(LAYOUT.phase - Vector2(19, 19), Vector2(38, 38))
	draw_style_box(Design.pearl_panel(), rect)
	var icon_at := rect.position + Vector2(7, 7)
	draw_texture_rect(SWORD_ICON if key == "ATTACK" else SHIELD_ICON,
		Rect2(icon_at, Vector2.ONE * 24.0), false, PALETTE.accent)

func _draw_center() -> void:
	var phase := state.phase
	if phase in [Phase.ATTACK, Phase.DEFEND, Phase.TAKE]:
		var key := "ATTACK" if phase == Phase.ATTACK else "DEFEND"
		_draw_phase_badge(key)
	var result := online_status
	if result.is_empty() and phase == Phase.COMPLETE:
		result = "TIMEOUT" if timed_out else "DONE"
		if state is Podkidnoy:
			result = "MATCH_LOST_TIME" if timed_out else ["MATCH_WIN", "MATCH_LOSS", "MATCH_DRAW"][(state as Podkidnoy).winner]
		elif state is OnlineMatch:
			result = {"win": "MATCH_WIN", "loss": "MATCH_LOSS", "draw": "MATCH_DRAW"}.get((state as OnlineMatch).result, "ONLINE_UNAVAILABLE")
	if not result.is_empty() and not result_modal.visible:
		var title := tr(result)
		if state is OnlineMatch and (state as OnlineMatch).seat < 0 and online_status.is_empty():
			var match_state := state as OnlineMatch
			title = tr("MATCH_DRAW") if match_state.result == "draw" else tr("ONLINE_WATCH_LOSER") % (match_state.loser + 1)
		var at: Vector2 = LAYOUT.phase
		var width := font.get_string_size(title, 0, -1, 14).x + 28
		_box(Rect2(at.x - width / 2, at.y - 17, width, 25), PALETTE.bg, 12)
		_label(title, at, 14, PALETTE.ink, true)
	for i in state.center.size():
		var card := state.center[i]
		if not card.is_empty() and flying_card != card and not online_flights.has(card):
			Deck.draw_card(self, card, _table_position(i), -0.06 if i % 2 == 0 else 0.07, _played_card_scale())

func _draw_hand() -> void:
	var phase := state.phase
	var card_count := state.hand.size()
	if not hint_override.is_empty():
		_label(tr(hint_override), LAYOUT.hint + Vector2(0, extra_height * 0.72), 14, PALETTE.ink, true)
	if not state is OnlineMatch or (state as OnlineMatch).seats.is_empty():
		var count_text := tr("COUNT") % card_count
		var badge := Design.HAND_COUNT_BADGE
		badge.position.y += extra_height * 0.55
		draw_style_box(Design.pearl_panel(), badge)
		draw_texture_rect(CARD_COUNT_ICON, Rect2(badge.position + Vector2(7, 7), Vector2.ONE * 18), false, PALETTE.accent)
		_label(count_text, badge.position + Vector2(31, 20), 13, PALETTE.ink)
	for i in card_count:
		var card := state.hand[i]
		if card == selected or card == flying_card or online_flights.has(card):
			continue
		var pose := _hand_pose(i, card)
		var origin := pose.origin
		if phase == Phase.DEALING:
			var progress := clampf(deal_progress * 1.8 - i * 0.65 / card_count, 0.0, 1.0)
			origin = LAYOUT.stock.lerp(origin, ease(progress, 0.5))
		var pickup_index := i - (card_count - pickup_origin.size())
		var card_scale := _hand_scale()
		if pickup_index >= 0:
			var progress := ease(pickup_progress, 0.55)
			origin = pickup_origin[pickup_index].lerp(origin, progress)
			card_scale = lerpf(_played_card_scale(), card_scale, progress)
		Deck.draw_card(self, card, origin, pose.get_rotation(), card_scale,
			Color(PALETTE.accent, 0.76) if state.can_play(card) else Color.TRANSPARENT)
	if not selected.is_empty() and selected != flying_card:
		var pose := _hand_pose(state.hand.find(selected), selected)
		var legal := state.can_play(selected)
		Deck.draw_card(self, selected, pointer if dragging else pose.origin,
			0.0 if dragging else pose.get_rotation(), _hand_scale(), PALETTE.accent if legal else PALETTE.rim)
	if not flying_card.is_empty():
		Deck.draw_card(self, flying_card, flight, 0.0, flight_scale)

func _send_pointer(at: Vector2, pressed: bool) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position = to_global(at)
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = pressed
	_input(mouse)

func _test_tap(at: Vector2) -> void:
	_send_pointer(at, true)
	_send_pointer(at, false)

func _test_drag(from: Vector2, to: Vector2) -> void:
	_send_pointer(from, true)
	for step in range(1, 11):
		var motion := InputEventMouseMotion.new()
		motion.position = to_global(from.lerp(to, step / 10.0))
		_input(motion)
		await get_tree().create_timer(0.028).timeout
	_send_pointer(to, false)

func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		get_tree().quit(1)
	return condition

func _run_checks() -> void:
	var args := OS.get_cmdline_user_args()
	var capture := "--capture" in args
	var compact := "--short-hand" in args
	var output := OS.get_environment("PAQON_CAPTURE_DIR")
	if not _verify_podkidnoy_models() or not _verify_match_controls():
		return
	if not capture:
		_confirm_exit()
		if not _expect(dialog.visible and dialog.actions.get_child_count() == 2, "Exit confirmation"):
			return
		dialog.actions.get_child(0).pressed.emit()
		if not _expect(not dialog.visible and not lobby.visible, "Cancel must stay at the table"):
			return
		_show_rules()
		dialog.actions.get_child(0).pressed.emit()
		if not _expect(not dialog.visible, "Close rules"):
			return
	_check_deal_sizes()
	dense = not compact
	if "--alternate-rules" in args:
		_select_rule("ENTRY_2")
		_select_rule("FAST")
		if not _expect(_entry_fee() == 2 and _turn_limit_ms() == 12_000, "Selected house rules"):
			return
	var before_entry := manat
	_deal_or_restart()
	if not _expect(manat == before_entry - _entry_fee(), "Manat entry"):
		return
	if not _expect(not buttons.DEAL.visible and not buttons.DECK_52.visible, "Live controls"):
		return
	await get_tree().create_timer(0.85).timeout
	if not _expect(state.phase == Phase.ATTACK and state.hand.size() == (6 if compact else 12) and state.draw_count == (24 if compact else 18), "Deal"):
		return
	if not _expect(turn_deadline > Time.get_ticks_msec() and
			turn_deadline - Time.get_ticks_msec() <= _turn_limit_ms(), "Selected turn limit"):
		return
	await _test_drag(_hand_pose(0, state.hand[0]).origin - Vector2(22, 22), Vector2(18, 310))
	if not _expect(hint_override == "BAD_DROP" and state.hand.size() == (6 if compact else 12), "Invalid drop"):
		return
	await get_tree().create_timer(0.30).timeout
	selected = ""
	selected_mix = 0.0
	var wrong := _hand_pose(1, state.hand[1]).origin + Vector2(-20, -15)
	_test_tap(wrong)
	_test_tap(wrong)
	if not _expect(hint_override == "BAD_ATTACK" and state.hand.size() == (6 if compact else 12), "Invalid card"):
		return
	_test_tap(_hand_pose(0, state.hand[0]).origin - Vector2(22, 22))
	if not _expect(selected == Scenario.ATTACK_CARD, "Select"):
		return
	await get_tree().create_timer(0.22).timeout
	_test_tap(_hand_pose(0, state.hand[0]).origin)
	await get_tree().create_timer(0.30).timeout
	if not _expect(buttons.UNDO.visible, "Undo offered before reply"):
		return
	var before_tokens := tokens
	var original_deadline := previous_turn_deadline
	_undo_card()
	_undo_card()
	if not _expect(tokens == before_tokens - UNDO_TOKENS and turn_deadline == original_deadline
			and state.hand[0] == Scenario.ATTACK_CARD and state.center.is_empty(), "Paid undo restores card once"):
		return
	await get_tree().create_timer(0.30).timeout
	_test_tap(_hand_pose(0, state.hand[0]).origin - Vector2(22, 22))
	_test_tap(_hand_pose(0, state.hand[0]).origin)
	await get_tree().create_timer(0.30).timeout
	if capture:
		_capture_comparison(output.path_join("masa.png"))
	await get_tree().create_timer(3.45).timeout
	if not _expect(buttons.PASS.visible and state.center == [Scenario.ATTACK_CARD, Scenario.RIVAL_COVER], "Pass offered after cover"):
		return
	_pass_attack()
	await get_tree().create_timer(0.30).timeout
	if not _expect(state.phase == Phase.DEFEND and state.center == [Scenario.RIVAL_ATTACK] and not buttons.UNDO.visible, "Tap attack"):
		return
	var defense_index := state.hand.find(Scenario.DEFENSE_CARD)
	var defense_at := _hand_pose(defense_index, Scenario.DEFENSE_CARD).origin - Vector2(22, 22)
	await _test_drag(defense_at, _table_position(0))
	if not _expect(state.center == [Scenario.RIVAL_ATTACK, Scenario.DEFENSE_CARD], "Drag to beat"):
		return
	if capture:
		await get_tree().create_timer(0.30).timeout
		_capture_comparison(output.path_join("beat.png"))
	await get_tree().create_timer(3.65).timeout
	if not _expect(state.phase == Phase.TAKE and state.center == [Scenario.RIVAL_LAST], "Rival follow-up"):
		return
	if not _expect(buttons.TAKE.visible, "Take button"):
		return
	if capture:
		_capture_comparison(output.path_join("take.png"))
		await get_tree().create_timer(0.25).timeout
	_take()
	await get_tree().create_timer(0.90).timeout
	if not _expect(state.phase == Phase.COMPLETE and state.hand.has(Scenario.RIVAL_LAST) and state.center.is_empty(), "Take"):
		return
	_deal_or_restart()
	if not _expect(state.hand.size() == (6 if compact else 12) and state.hand[0] == Scenario.ATTACK_CARD, "Restart"):
		return
	_set_phase(Phase.ATTACK)
	turn_deadline = Time.get_ticks_msec() - 1
	_check_turn_deadline()
	if not _expect(timed_out and buttons.BACK_SETUP.visible and not buttons.TAKE.visible, "Turn expires"):
		return
	var balance_before_rejection := manat
	manat = 0
	_deal_or_restart()
	if not _expect(state.phase == Phase.COMPLETE and manat == 0, "Cannot play with empty manat balance"):
		return
	manat = balance_before_rejection
	print("PAQON: attack, beat, take, invalid moves and restart passed; turn expiry passed")
	get_tree().quit()

func _verify_match_controls() -> bool:
	var stake := LobbyShell.BetStepper.new()
	add_child(stake)
	stake.set_state(0, 1000)
	stake.plus.pressed.emit()
	stake.plus.pressed.emit()
	var limit_ok := stake.value == 1000 and stake.plus.disabled
	stake.set_state(1000000, 10000000)
	stake.plus.pressed.emit()
	limit_ok = limit_ok and stake.value == 10000000 and stake.plus.disabled
	stake.minus.pressed.emit()
	stake.queue_free()
	if not _expect(limit_ok and stake.value == 1000000, "Stake tiers and balance limit"):
		return false
	if not _expect(result_modal.replay.glyph.texture != null and result_modal.lobby.glyph.texture != null,
			"Result actions keep icons after initialization"):
		return false
	chat.next_send = Time.get_ticks_msec() + 3000
	chat.open()
	if not _expect(chat.choices.size() == 20 and not chat.choices[16].visible and chat.choices[0].disabled, "Chat cooldown"):
		return false
	MemberStyle.update({"vip": true, "server_time": 10, "vip_until": 70})
	chat.open()
	var vip_ok := chat.choices[19].visible and chat.choices[19].disabled
	MemberStyle.update({"vip": true, "server_time": 70, "vip_until": 70})
	chat.open()
	if not _expect(vip_ok and not chat.choices[19].visible, "VIP emoji expiry and cooldown"):
		return false
	chat.next_send = 0
	chat.mute.pressed.emit()
	chat.display(0, "hello", Vector2.ZERO, true)
	if not _expect(chat.muted and chat.bubbles.is_empty(), "Muted chat"):
		return false
	chat.open()
	chat.mute.pressed.emit()
	chat.open()
	var ready := not chat.choices[0].disabled and not chat.muted
	chat.clear_chat()
	return _expect(ready, "Chat enabled after unmuting")

func _verify_podkidnoy_models() -> bool:
	for deck_size in Podkidnoy.DECK_SIZES:
		for mode in ["podkidnoy", "perevodnoy"]:
			var sample := Podkidnoy.new()
			sample.start_with_options(deck_size, mode, 12, match_random)
			if not _expect(sample.hand.size() == 6 and sample.opponent.size() == 6
					and sample.draw_count == deck_size - 12 and sample.transfer_mode == (mode == "perevodnoy")
					and sample.turn_seconds == 12, "Offline option combination %d/%s" % [deck_size, mode]):
				return false
	var transfer := Podkidnoy.new()
	transfer.hand.assign(["9♦"])
	transfer.opponent.assign(["8♣"])
	transfer.center.assign(["9♥"])
	transfer.attacker = Podkidnoy.BOT
	transfer.round_limit = 6
	transfer.transfer_mode = true
	transfer.phase = Phase.DEFEND
	if not _expect(not transfer.can_transfer("9♦", Podkidnoy.PLAYER), "Cannot transfer to one card"):
		return false
	transfer.opponent.assign(["10♥", "10♦"])
	if not _expect(transfer.play("9♦") and transfer.center == ["9♥", "", "9♦"]
			and transfer.attacker == Podkidnoy.PLAYER, "Offline transfer action"):
		return false
	if not _expect(transfer.play_bot_card("10♥") and transfer.defending()
			and not transfer.can_pass_round(Podkidnoy.PLAYER) and transfer.play_bot_card("10♦")
			and transfer.center == ["9♥", "10♥", "9♦", "10♦"], "Cover each transferred attack"):
		return false
	var bot_transfer := Podkidnoy.new()
	bot_transfer.hand.assign(["8♣", "10♣"])
	bot_transfer.opponent.assign(["9♦"])
	bot_transfer.center.assign(["9♥"])
	bot_transfer.attacker = Podkidnoy.PLAYER
	bot_transfer.round_limit = 6
	bot_transfer.transfer_mode = true
	if not _expect(bot_transfer.choose_bot_transfer() == "9♦"
			and bot_transfer.play_bot_card("9♦")
			and bot_transfer.center == ["9♥", "", "9♦"]
			and bot_transfer.attacker == Podkidnoy.BOT, "Bot transfer decision"):
		return false
	bot_transfer.trump = "6♣"
	bot_transfer.hand.assign(["10♥", "10♦"])
	bot_transfer.phase = Phase.DEFEND
	if not _expect(bot_transfer.play("10♥") and bot_transfer.undo_play() == "10♥"
			and bot_transfer.center == ["9♥", "", "9♦"], "Undo first transferred cover"):
		return false
	var pickup := Podkidnoy.new()
	pickup.opponent.assign(["6♦"])
	pickup.center.assign(["6♣"])
	pickup.stock.assign(["2♣"])
	pickup.attacker = Podkidnoy.BOT
	pickup.round_limit = 6
	if not _expect(pickup.take_round(Podkidnoy.PLAYER)
			and pickup.legal("6♦", Podkidnoy.BOT)
			and pickup.play_bot_card("6♦")
			and pickup.pass_round(Podkidnoy.BOT)
			and pickup.hand.has("6♣") and pickup.hand.has("6♦")
			and pickup.stock.is_empty() and pickup.opponent == ["2♣"], "Bot throw-in after pickup"):
		return false
	var draw := Podkidnoy.new()
	draw.stock.clear()
	draw.hand.clear()
	draw.opponent.clear()
	draw.center.assign(["6♣", "7♣"])
	draw.attacker = Podkidnoy.PLAYER
	if not _expect(draw.pass_round(Podkidnoy.PLAYER) and draw.winner == Podkidnoy.DRAW,
			"Offline final covered cards draw"):
		return false
	return true

func _start_preview(mode: String) -> void:
	lobby.hide()
	preview = mode
	props.reroll()
	state.deal(mode == "full", 2)
	deal_progress = 1.0
	state.phase = Phase.ATTACK
	if mode == "attack":
		state.play(Scenario.ATTACK_CARD)
		state.cover_attack()
		state.phase = Phase.ATTACK
	elif mode == "defend":
		state.rival_attack(Scenario.RIVAL_ATTACK)
		state.phase = Phase.DEFEND
	else:
		state.center.assign(["6♦", "7♦", "6♥", "7♥", "6♣", "8♣",
			"8♠", "9♠", "10♠", "J♠", "Q♥", "K♥"])
		state.discard.assign(["A♥", "K♦"])
		var available := state.hand + state.opponent + state.stock
		for card in state.center + state.discard + [Scenario.TRUMP]:
			available.erase(card)
		state.hand.assign(available.slice(0, 15))
		state.opponent.assign(available.slice(15))
		state.stock.assign([Scenario.TRUMP])
	_sync_buttons()
	if "--preview-image" in OS.get_cmdline_user_args():
		_capture_preview.call_deferred()

func _preview_result(kind: String) -> void:
	lobby.hide()
	state = Podkidnoy.new()
	state.phase = Phase.COMPLETE
	state.winner = {"win": Podkidnoy.PLAYER, "loss": Podkidnoy.BOT, "draw": Podkidnoy.DRAW}[kind]
	deal_progress = 1.0
	_sync_buttons()
	if "--preview-image" in OS.get_cmdline_user_args():
		_capture_result_preview.call_deferred(kind)

func _capture_result_preview(kind: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(
		OS.get_environment("PAQON_CAPTURE_DIR").path_join("result-" + kind + ".png"))
	get_tree().quit()

func _preview_lobby(kind: String) -> void:
	lobby._room_type = {"practice": "practice", "private": "create"}.get(kind, "public_create")
	lobby.show()
	lobby.select_tab(LobbyShell.Tab.OPEN if kind == "open" else LobbyShell.Tab.CREATE, false)
	_sync_buttons()
	if "--preview-image" in OS.get_cmdline_user_args():
		_capture_lobby_preview.call_deferred(kind)

func _capture_lobby_preview(kind: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(
		OS.get_environment("PAQON_CAPTURE_DIR").path_join("lobby-" + kind + ".png"))
	get_tree().quit()

func _capture_preview() -> void:
	var path := OS.get_environment("PAQON_CAPTURE_DIR").path_join(preview + ".png")
	await _capture_comparison(path)
	get_tree().quit()

func _capture_setup_and_quit() -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("PAQON_CAPTURE_DIR").path_join("setup.png"))
	get_tree().quit()

func _capture_comparison(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _check_deal_sizes() -> void:
	var sample := Scenario.new()
	for people in [2, 4]:
		for crowded in [false, true]:
			sample.reset()
			sample.deal(crowded, people)
			_expect(sample.hand.size() == (12 if crowded else 6) and (
				sample.draw_count + sample.hand.size() + sample.rival_count * (people - 1) == 36), "Deck count")
