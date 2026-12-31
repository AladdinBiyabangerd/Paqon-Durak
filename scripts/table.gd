extends Node2D

const MatchMenu = preload("res://scenes/ui/components/MatchMenu.gd")
var match_menu := MatchMenu.new()
const Motion = preload("res://scenes/ui/components/UiMotion.gd")
const MemberStyle = preload("res://scripts/member_style.gd")
const Design = preload("res://scripts/table_theme.gd")
static var Emerald = Design.E
const TOOLS := ["EXIT", "SOUND"]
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
const Terrace = preload("res://scripts/terrace_hud.gd")
const MatchSeats = preload("res://scenes/ui/components/MatchSeats.gd")
const Art = preload("res://scenes/ui/components/TerraceArt.gd")
const DISPLAY_FONT = preload("res://assets/Fraunces.ttf")
const TURN_TIMES_MS := {"NORMAL": 18_000, "FAST": 12_000}
const ENTRY_FEES := {"ENTRY_1": 1, "ENTRY_2": 2, "ENTRY_5": 5}
const TURN_VIBRATION_MS := 75
const CARD_TRAVEL := 0.22
const SELECT_TIME := 0.12
const DEMO_MANAT := 10
const DEMO_TOKENS := 5
const UNDO_TOKENS := 1
const REPLY_DELAY := 0.36

var preview := ""
@onready var props: Props = $TableProps
var state: Scenario = Scenario.new()
var seat_faces := {}
var profiles := preload("res://scenes/ui/components/PlayerProfiles.gd").new()
var online := OnlineConnection.new()
var online_status := ""
const RemoteUI = preload("res://scripts/remote_ui/remote_ui_manager.gd")
var remote_ui := RemoteUI.new()
var lobby := LobbyShell.new()
var dialog := preload("res://scenes/ui/components/GameDialog.gd").new()
var back_at_result := false
var initial_wait := false
var replay_button := ActionButton.new()
var seat_controls := preload("res://scenes/ui/components/TableWaiting.gd").new()
var result_modal := ModalShell.new()
var notice_pending := true
var cup_alert := ""
var cup_open := false
var cup_announced := ""
var cup_next_check := 0
var cup_round := 0
var cup_size := 8
var lobby_api := preload("res://scripts/lobby_connection.gd").new()
var online_flights: Dictionary = {}
var live_seats := MatchSeats.new()
var hand_offsets: Dictionary = {}
var hand_span := 0.0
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
var table_badge := Design.TOP_BET
var _badge_style := Design.hud()
var _hud_tokens := {}
var _badge_text := ""
var _badge_icon: Texture2D
var _badge_width := 0.0
var header_icons := HBoxContainer.new()
var font: Font = ThemeDB.fallback_font
var selected := ""
var hand_width := Design.WIDTH
var hand_center_y := Design.HAND_CENTER.y
var hand_base_scale := Design.HAND_SCALE
var side_space := 0.0
var chat := preload("res://scenes/ui/components/QuickChatPanel.gd").new()
var extra_height := 0.0
var selected_mix := 0.0
var control_fades := {}
var press_ms := 0
var lift_by_card := {}
var lift_targets := {}
var lifting := false
var landed: Array[String] = []
var legal_state := []
class MessageLayer extends Node2D:
	var hand_width: float:
		get: return get_parent().hand_width
	var font: Font:
		get: return get_parent().font

var center_layer := MessageLayer.new()
var flight_layer := Node2D.new()
var hand_layer := MessageLayer.new()
var drag_layer := Node2D.new()
var refill_start := 0
var phase_mix := 0.0
var last_phase := -1
var pointer_start := Vector2.ZERO
var pointer := Vector2.ZERO
var held := ""
var second_tap := false
var dragging := false
var drag_mix := 0.0
var scanning := false
var online_turn_length := 0
var online_deadline := 0
var warned_turn := false
var next_thought := 0
var hint_override := ""
var current_animation: Tween
var flying_card := ""
var flight := Vector2.ZERO
var flight_scale := 1.0
var pickup_origin: Array[Vector2] = []
var pickup_progress := 1.0
var deal_progress := 1.0
var opening_order: Array[int] = []
var opening_frame := -1
var turn_deadline := 0
var timed_out := false
var timeline := AnimationPlayer.new()
var season_decor := preload("res://scenes/ui/remote/SeasonDecor.gd").new()
var velvet_background := ColorRect.new()
var velvet_material := ShaderMaterial.new()
var frame_budget_ms := 16.6
var pressure_seconds := 0.0
var recovery_seconds := 0.0
var effects_limited := false
var animate_velvet := true
var next_clock_draw := 0
var clock_layer := Node2D.new()

func _ready() -> void:
	LobbyShell.load_language()
	GuestIdentity.sync_notice_language()
	var args := OS.get_cmdline_user_args()
	scenario_mode = "--verify" in args or "--capture" in args
	match_random.randomize()
	_build_velvet_background()
	_build_timeline()
	# Preserve the original painter order below the clock and interactive controls.
	for layer in [center_layer, flight_layer, hand_layer, drag_layer]:
		add_child(layer)
	center_layer.draw.connect(func(): _draw_center(_display_center()))
	flight_layer.draw.connect(func(): _draw_online_flights(_display_center()))
	hand_layer.draw.connect(_draw_hand)
	drag_layer.draw.connect(_draw_drag)
	add_child(clock_layer)
	clock_layer.draw.connect(_draw_clocks)
	add_child(online)
	online.portrait_received.connect(_receive_portrait)
	online.snapshot_received.connect(_apply_online_snapshot)
	online.status_changed.connect(_set_online_status)
	online.move_rejected.connect(func():
		if state is OnlineMatch:
			_cancel_queued_cards()
			_reject_feedback(false)
			_sync_buttons()
		hint_override = "ONLINE_BAD_MOVE")
	online.rematch_received.connect(_show_rematch)
	online.tournament_received.connect(_tournament_event)
	online.lobby_received.connect(_show_waiting_table)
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
	GuestIdentity.notice_available.connect(func(): notice_pending = true)
	GuestIdentity.unavailable.connect(func(_error: String):
		if google_prompt_pending:
			_show_google_status("google_failed"))
	_add_button("TAKE", _take)
	_add_button("PASS", _pass_attack)
	_add_button("EXIT", _handle_back)
	_add_button("SOUND", _toggle_sound)
	chat.chosen.connect(_send_chat)
	chat.faces_changed.connect(queue_redraw)
	online.chat_received.connect(_receive_chat)
	_add_button("BACK_SETUP", _reset)
	_add_button("UNDO", _undo_card)
	_build_header_icons()
	add_child(remote_ui)
	if Engine.has_singleton("PaqonUpdate") and not scenario_mode:
		var version: int = Engine.get_singleton("PaqonUpdate").installedCode()
		remote_ui.start(version, RemoteUI.Client.new(), RemoteUI.Cache.new(version))
		lobby.remote_config = remote_ui.current()
	add_child(lobby)
	if remote_ui.trial:
		lobby.analytics.start(remote_ui.trial.version)
		remote_ui.refresh_failed.connect(lobby.analytics.record.bind("error"))
	lobby.entering_home.connect(_apply_home_config)
	GuestIdentity.signed_out.connect(_clear_trial)
	lobby.resumed_play.connect(_resume_play)
	lobby.fps_changed.connect(_refresh_budget)
	lobby.visibility_changed.connect(queue_redraw)
	lobby.visibility_changed.connect(clock_layer.queue_redraw)
	lobby.z_index = 10
	add_child(chat.trigger)
	chat.trigger.pressed.connect(lobby._tap_feedback)
	add_child(chat)
	replay_button.emerald = true
	add_child(replay_button)
	replay_button.hide()
	replay_button.pressed.connect(_confirm_replay)
	add_child(result_modal)
	add_child(dialog)
	lobby.campaigns.start(self, GuestIdentity.android_available() and not scenario_mode)
	add_child(seat_controls)
	add_child(profiles)
	lobby.members.invitation.connect(_receive_invite)
	result_modal.z_index = 20
	result_modal.format_amount = lobby._amount
	result_modal.coin_landed.connect(func(): lobby.feedback.play(lobby.feedback.chips))
	result_modal.replay_requested.connect(_deal_or_restart)
	result_modal.leave.pressed.connect(lobby._tap_feedback)
	result_modal.leave.pressed.connect(_confirm_exit)
	lobby.requested.connect(_start_online)
	lobby.room_left.connect(_reset)
	lobby.queue_cancelled.connect(_cancel_signup)
	lobby.members.cup_notification.connect(_cup_notification)
	lobby.cup_command.connect(func(action: String, slots: Array): online.cup_command(lobby.cup.event, action, slots))
	lobby.account_requested.connect(_google_sign_in)
	add_child(lobby_api)
	lobby_api.shop_visible = func(): return lobby.is_visible_in_tree() and lobby.page == "design" and not lobby.settings_page.opened
	lobby.data_requested.connect(func(kind: String):
		lobby_api.request(kind, lobby.page == "design", lobby.table_cursor if kind == "tables" else ""))
	lobby.profile_invalidated.connect(lobby_api.invalidate)
	lobby.portrait.saved.connect(lobby_api.invalidate)
	lobby_api.economy_received.connect(_cup_profile)
	lobby_api.economy_received.connect(lobby.accept_data)
	lobby_api.economy_received.connect(func(view: Dictionary):
		if view.has("balance"):
			result_modal.set_balance(int(view.balance)))
	lobby_api.economy_failed.connect(lobby.reject_data)
	lobby.practice_requested.connect(_start_practice)
	if scenario_mode:
		lobby.hide()
	else:
		lobby.refresh_balance.call_deferred(true)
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
	get_window().title = "Paqon Durak"
	_sync_buttons()
	if "--setup-image" in args:
		_capture_setup_and_quit.call_deferred()
		return
	if "--capture" in args or "--verify" in args:
		_run_checks.call_deferred()

func _process(delta: float) -> void:
	remote_ui.set_match_active(online.active or (not lobby.visible and state.phase != Phase.READY))
	if not remote_ui.match_active and remote_ui.change_pending and lobby.can_update_home() and _home_unblocked() \
			and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		lobby.refresh_home(remote_ui.enter_home())
	_check_cup_notice()
	_smooth_table(delta)
	_check_turn_deadline()
	_turn_effects()
	_check_background_performance(delta)
	if buttons.UNDO.visible and not buttons.UNDO.disabled and not _can_undo():
		_sync_buttons()
	var now := match_menu.now()
	if opening_frame >= 0:
		if Engine.get_process_frames() == opening_frame:
			queue_redraw()
			return
		# Initial rendering can be expensive. Start the flights together on the next frame.
		for motion in online_flights.values():
			if motion.get("opening", false):
				motion.start += now
				motion.end += now
		opening_frame = -1
		if state is Podkidnoy and state.phase == Phase.DEALING:
			timeline.play("deal", -1, timeline.get_animation("deal").length * 1000.0 / Design.OPENING_MS)
	var previous_mix := selected_mix
	selected_mix = move_toward(selected_mix, 0.0 if selected.is_empty() else 1.0, delta / SELECT_TIME)
	var flights_active := not online_flights.is_empty()
	if dragging or flights_active:
		var old_mix := drag_mix
		drag_mix = 0.0 if not dragging else (1.0 if lobby.reduced_motion else move_toward(drag_mix, 1.0, delta / SELECT_TIME))
		if flights_active:
			_tick_flights(now)
		if flights_active or old_mix != drag_mix:
			_update_hand_spacing(now)
			hand_layer.queue_redraw()
		if dragging:
			center_layer.queue_redraw()
	if next_clock_draw > 0 and now >= next_clock_draw:
		clock_layer.queue_redraw()
	if timeline.is_playing():
		queue_redraw()
	elif dragging or not flying_card.is_empty() or previous_mix != selected_mix:
		drag_layer.queue_redraw()

func _tick_flights(now: int) -> void:
	# Defer removals so iteration never needs a copy of the dictionary keys.
	for card in online_flights:
		var motion: Dictionary = online_flights[card]
		if motion.get("deal", false) and now >= motion.start:
			motion.deal = false
			queue_redraw()
			lobby.feedback.deal_tick()
		if now >= motion.end:
			if motion.has("recipient") or motion.has("sweep"):
				queue_redraw()
			landed.append(card)
	for card in landed:
		online_flights.erase(card)
	if not landed.is_empty():
		landed.clear()
		center_layer.queue_redraw()
	flight_layer.queue_redraw()

func _smooth_table(delta: float) -> void:
	if state.phase == Phase.READY:
		return
	if state.phase != last_phase:
		last_phase = state.phase
		phase_mix = 1.0 if lobby.reduced_motion else 0.0
	var step := 1.0 if lobby.reduced_motion else delta / Design.CONTROL_FADE
	if phase_mix < 1.0:
		phase_mix = minf(1.0, phase_mix + step)
		clock_layer.queue_redraw()
		center_layer.queue_redraw()
		hand_layer.queue_redraw()
	if not lifting:
		return
	lifting = false
	for card in lift_targets:
		var goal: float = lift_targets[card]
		var old: float = lift_by_card[card]
		if old == goal:
			continue
		var value := goal if lobby.reduced_motion else move_toward(old, goal, Design.DEFENSE_LIFT * step)
		lift_by_card[card] = value
		lifting = lifting or value != goal
		hand_layer.queue_redraw()
		drag_layer.queue_redraw()

func _legal_lift(card: String) -> float:
	if _live_table() and state.phase == Phase.RIVAL:
		return Design.MATCH_THROW_LIFT if state.can_play(card) else 0.0
	return (Design.DEFENSE_LIFT if state.phase == Phase.DEFEND else Design.PLAYABLE_LIFT) if state.can_play(card) else 0.0

func _add_button(key: String, action: Callable) -> void:
	var button: Button
	if key in ["TAKE", "PASS", "UNDO"]:
		button = ActionButton.new()
		button.emerald = true
	else:
		button = Motion.TouchButton.new()
		button.text = tr(key)
		if key in TOOLS:
			Craft.prepare_tool(button, false)
		else:
			_style_button(button, key)
		Motion.bind_button(button)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if key != "SOUND":
		button.pressed.connect(lobby._tap_feedback)
	button.pressed.connect(action)
	add_child(button)
	buttons[key] = button
	if Design.SETUP_CONTROLS.has(key):
		button.draw.connect(_draw_rule_button.bind(button, key))

func _style_button(button: Button, key: String) -> void:
	var foreground: Color = Color.WHITE if key == "DEAL" else PALETTE.ink
	button.add_theme_constant_override("h_separation", 3)
	for style_name in ["normal", "hover", "pressed", "disabled"]:
		var style := Craft.panel(key == "DEAL", style_name)
		button.add_theme_stylebox_override(style_name, style)
	button.add_theme_font_size_override("font_size", 16)
	var focus := Deck.box(Color.TRANSPARENT, LAYOUT.radius)
	focus.set_border_width_all(2)
	focus.border_color = foreground
	button.add_theme_stylebox_override("focus", focus)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, foreground)
	button.add_theme_color_override("font_disabled_color", Color.WHITE if key == "DEAL" else PALETTE.muted)
	for color_name in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(color_name, foreground)

func _build_header_icons() -> void:
	header_icons.name = "HeaderIconButtons"
	header_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_icons.add_theme_constant_override("separation", Design.LOBBY_GAP)
	add_child(header_icons)
	for key in ["EXIT", "SOUND"]:
		var button: Button = buttons[key]
		remove_child(button)
		header_icons.add_child(button)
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

func _live_table() -> bool:
	if state is OnlineMatch:
		return state.in_play()
	return state is Podkidnoy and state.phase not in [Phase.READY, Phase.COMPLETE]

func _show_action(button: Button, show_now: bool) -> void:
	var fading_out := button.mouse_filter == Control.MOUSE_FILTER_IGNORE
	if (not show_now and fading_out and control_fades.has(button)) or (button.visible == show_now and not fading_out):
		return
	if control_fades.has(button):
		control_fades[button].kill()
		control_fades.erase(button)
	button.mouse_filter = Control.MOUSE_FILTER_STOP if show_now else Control.MOUSE_FILTER_IGNORE
	if dragging or lobby.reduced_motion or state.phase in [Phase.READY, Phase.COMPLETE]:
		button.visible = show_now
		button.modulate.a = 1.0
		return
	if not show_now:
		button.disabled = true
		if not button.visible:
			return
	elif not button.visible:
		button.modulate.a = 0.0
		button.show()
	var fade := create_tween()
	control_fades[button] = fade
	fade.tween_property(button, "modulate:a", 1.0 if show_now else 0.0, Design.CONTROL_FADE).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(func():
		control_fades.erase(button)
		button.visible = show_now
		queue_redraw()
		clock_layer.queue_redraw())

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		notice_pending = true
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_badge_text = ""
		queue_redraw()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_handle_back()

func _handle_back() -> void:
	if dialog.visible:
		dialog.cancel()
	elif profiles.panel.visible:
		profiles.dismiss()
	elif lobby.settings_page.dialog.visible:
		lobby.settings_page.dialog.cancel()
	elif chat.visible:
		chat.hide()
	elif lobby.visible:
		if lobby.handle_back():
			return
		if lobby.page == "tournament" and not lobby._waiting.is_empty():
			if lobby.cup.event.get("state") == "schedule":
				_reset()
		elif not lobby._room.is_empty() or not lobby._waiting.is_empty():
			_confirm_back("WAIT_EXIT_BODY", _reset)
		else:
			_confirm_back("APP_EXIT_BODY", get_tree().quit)
	elif _waiting_at_table() and initial_wait:
		_confirm_back("WAIT_EXIT_BODY", _reset)
	elif back_at_result:
		_reset()
	elif state.phase != Phase.READY:
		_confirm_exit()

func _home_unblocked() -> bool:
	return not (online.active or dialog.visible or result_modal.visible or profiles.panel.visible \
		or chat.visible or GuestIdentity.changing)

func _apply_home_config() -> void:
	if not _home_unblocked():
		return
	lobby.remote_config = remote_ui.enter_home()
	lobby.analytics.home(lobby.remote_config)

func _confirm_back(message: String, action: Callable) -> void:
	dialog.present(tr("EXIT"), tr(message), dialog.EXIT, false, true)
	dialog.add_action(tr("CANCEL"), dialog.BACK)
	dialog.add_action(tr("EXIT"), dialog.EXIT, action, true)

func _exit_tree() -> void:
	match_menu.reset(self)

func _waiting_at_table() -> bool:
	return state is OnlineMatch and not (state as OnlineMatch).rematch_id.is_empty()

func _sync_replay() -> void:
	replay_button.hide()
	result_modal.replay.visible = not result_modal.spectator
	if not _waiting_at_table() or lobby.visible:
		return
	var game := state as OnlineMatch
	if game.rematch_ready or game.entry_failed:
		result_modal.dismiss()
	if result_modal.visible:
		result_modal.replay.visible = game.table_full()
		result_modal.replay.disabled = online.pending or not game.table_full()
		result_modal.show_readiness(game.seats)
		return
	if game.table_full() and not game.rematch_ready:
		replay_button.disabled = online.pending
		replay_button.show()

func _confirm_replay() -> void:
	if not _waiting_at_table() or not state.table_full() or state.rematch_ready:
		return
	if Time.get_ticks_msec() < seat_controls.expires and online.confirm_replay(state.rematch_id):
		lobby._tap_feedback()
		_sync_replay()

func _show_rematch(view: Dictionary) -> void:
	if not state is OnlineMatch:
		return
	if not _waiting_at_table():
		state = OnlineMatch.new()
		online_flights.clear()
		hand_offsets.clear()
		lift_by_card.clear()
		legal_state.clear()
		opening_frame = -1
		refill_start = 0
		online_deadline = 0
		online_turn_length = 0
		selected = ""
		held = ""
		dragging = false
		hint_override = ""
	lobby.hide()
	lobby.room_code = view.room_code
	var game := state as OnlineMatch
	var previous := game.seats
	if game.rematch_id != view.match_id or previous.size() != view.seats.size():
		chat.clear_chat()
	else:
		for i in previous.size():
			if previous[i].get("nickname") != view.seats[i].get("nickname") or view.seats[i].role == "empty" and chat.bubbles.has(i):
				chat.clear_chat()
				break
	game.apply_rematch(view)
	replay_button.accessibility_description = tr("AUTO_RIVALS") if game.auto_fill else ""
	initial_wait = view.get("initial", false)
	seat_controls.receive(view)
	for player in game.seats:
		var seat := int(player.seat)
		if player.role == "empty":
			seat_faces.erase(seat)
			profiles.players.erase(seat)
		elif seat < previous.size() and previous[seat].role != player.role:
			lobby.feedback.play(lobby.feedback.turn if previous[seat].role == "empty" else lobby.feedback.tap)
	turn_deadline = 0
	online_status = ""
	_sync_buttons()

func _refresh_legal() -> void:
	# Snapshot only at state transitions, never in the animation loop.
	var key := [state, state.phase, state.hand.duplicate(), state.center.duplicate(), state.pending_hand_index]
	if state is OnlineMatch:
		var game := state as OnlineMatch
		key.append_array([game.trump, game.active_seat, game.revision, game.legal.duplicate(),
			game.moves.duplicate(true), game.transfers.duplicate(), game.covers.duplicate(true)])
	elif state is Podkidnoy:
		var game := state as Podkidnoy
		key.append_array([game.trump, game.attacker, game.round_limit, game.pending_slot,
			game.collecting, game.winner, game.transfer_mode, game.collecting_defender, game.opponent.size()])
	if key == legal_state:
		return
	legal_state = key
	lift_targets.clear()
	var current := {}
	for card in state.hand:
		var goal := _legal_lift(card)
		lift_targets[card] = goal
		current[card] = lift_by_card.get(card, goal)
	lift_by_card = current
	lifting = true

func _sync_buttons() -> void:
	_badge_text = ""
	_refresh_legal()
	if state is Podkidnoy and _live_table():
		live_seats.sync_practice(state, match_menu.now())
	profiles.sync()
	queue_redraw()
	clock_layer.queue_redraw()
	chat.position.x = -side_space
	chat.size = Vector2(hand_width, Design.HEIGHT + extra_height)
	chat.muted = not lobby.reactions_enabled
	var can_chat: bool = state is OnlineMatch and state.chat_enabled and state.seat >= 0 and not lobby.visible \
		and (state.in_play() or (_waiting_at_table() and not result_modal.visible and not state.entry_failed))
	chat.sync_trigger(can_chat, Design.WIDTH + side_space - Design.LOBBY_GAP, Design.TOOLBAR_Y + extra_height)
	var setup := state.phase == Phase.READY
	var watching := state is OnlineMatch and (state as OnlineMatch).seat < 0
	_sync_artwork()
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
			result_modal.present(result_key, tr("SHELL_CARD_COUNT") % int(deck_option.get_slice("_", 1)),
				lobby.portrait.face, 0, lobby.reduced_motion, "", true)
		elif watching and (state as OnlineMatch).result.is_empty() and online_status.is_empty():
			var seat := (state as OnlineMatch).loser
			result_modal.present("ONLINE_WATCH_DONE", tr("ONLINE_WATCH_LOSER") % (seat + 1), lobby.portrait.face)
		elif state is OnlineMatch and not (state as OnlineMatch).result.is_empty():
			var game := state as OnlineMatch
			var gain := game.net_win
			var detail := ""
			if gain != 0:
				detail = ("+" if gain > 0 else "−") + lobby._amount(absi(gain)) + " " + tr("LOBBY_CHIPS")
			var refresh := gain > 0 and not result_modal.visible
			result_modal.present({"win": "MATCH_WIN", "loss": "MATCH_LOSS", "draw": "MATCH_DRAW"}.get(game.result, "ONLINE_UNAVAILABLE"),
				detail, lobby.portrait.face, gain, lobby.reduced_motion, game.result_kind)
			result_modal.replay.disabled = false
			if refresh:
				lobby.data_requested.emit("profile")
	elif not _waiting_at_table():
		result_modal.dismiss()
	_sync_replay()
	seat_controls.sync()
	back_at_result = not lobby.visible and (completed or _waiting_at_table())
	var result_controls_visible := completed and not watching
	var touch := Design.ThemeKit.touch_minimum(get_window())
	buttons.BACK_SETUP.visible = result_controls_visible and not result_modal.visible
	buttons.DEAL.visible = result_controls_visible and not result_modal.visible
	for key in buttons:
		var button: Button = buttons[key]
		var show_now: bool = (
			(setup and scenario_mode and not lobby.visible and Design.SETUP_CONTROLS.has(key))
			or (result_controls_visible and not result_modal.visible and (key == "BACK_SETUP" or key == "DEAL"))
			or (not setup and not lobby.visible and key in TOOLS)
			or (key == "TAKE" and state.phase in [Phase.DEFEND, Phase.TAKE])
			or (key == "PASS" and _can_pass())
			or (key == "UNDO" and _can_undo())
		)
		if key in ["PASS", "TAKE", "UNDO"]:
			show_now = show_now and not dragging
			_show_action(button, show_now)
		else:
			button.visible = show_now
		if not show_now:
			continue
		var rect: Rect2
		if setup:
			rect = Design.SETUP_CONTROLS[key]
		elif key in ["BACK_SETUP", "DEAL"]:
			rect = Design.END_CONTROLS[0 if key == "BACK_SETUP" else 1]
		else:
			rect = Design.LIVE_CONTROLS[key]
		if key in ["PASS", "TAKE", "UNDO", "DEAL", "BACK_SETUP"]:
			rect.size.y = Design.action_height(self)
		if key in ["PASS", "TAKE", "UNDO"] and _live_table():
			rect.size.x = Design.TURN_ACTION_SIZE.x
			rect.size.y = maxf(rect.size.y, touch.y)
			rect.position = Vector2(Design.LOBBY_GAP - side_space, Design.TOOLBAR_Y + extra_height - rect.size.y / 2)
		elif key in ["PASS", "TAKE"]:
			rect.size.y = maxf(rect.size.y, touch.y)
			rect.position = _action_center(rect.size.y) - rect.size / 2.0
		elif key in ["DEAL", "BACK_SETUP"]:
			rect.position.y += extra_height
		elif key == "UNDO":
			rect.position.y += extra_height * 0.55
		if key not in ["EXIT", "SOUND"]:
			button.position = rect.position
		button.disabled = key == "DEAL" and not state is OnlineMatch and manat < _entry_fee()
		if state is OnlineMatch and key in ["PASS", "TAKE"]:
			button.disabled = online.pending
		if button is ActionButton:
			if key == "UNDO":
				var undo_label := tr("UNDO") % UNDO_TOKENS
				button.set_content(undo_label.replace(" · ", "\n"), RULE_TOKEN)
				button.caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				button.caption.add_theme_font_size_override("font_size", Design.SHELL_META_SIZE)
				button.accessibility_name = undo_label
			else:
				var label: String = _decision_label() if key == "PASS" else key
				button.set_content(tr(label), COLLECT_ICON if key == "TAKE" else PASS_ICON)
				button.caption.add_theme_font_size_override("font_size", Design.ACTION_FONT_SIZE)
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
		elif key == "EXIT":
			button.text = ""
			button.accessibility_name = tr("EXIT")
		elif key == "SOUND":
			button.text = ""
			button.tooltip_text = tr(_sound_label())
			button.accessibility_name = button.tooltip_text
		else:
			button.text = tr(key)
			button.accessibility_name = button.text
		if key not in ["EXIT", "SOUND"]:
			button.size = rect.size
		if key in TOOLS:
			_sync_hud_icon(button, key)
		button.queue_redraw()

func _reset(show_shell := true, keep_connection := false) -> void:
	lobby.analytics.quick_at = -1
	lobby.analytics.signup = false
	match_menu.reset(self)
	dialog.dismiss()
	chat.next_send = 0
	result_modal.dismiss()
	free_practice = false
	if not keep_connection:
		online.stop()
		cup_round = 0
	online_deadline = 0
	live_seats.reset()
	seat_faces.clear()
	profiles.reset()
	lobby_api.stop()
	lobby_api.invalidate()
	lobby.hide()
	lobby.room_code = ""
	online_flights.clear()
	lift_by_card.clear()
	legal_state.clear()
	refill_start = 0
	last_phase = -1
	opening_frame = -1
	opening_order.clear()
	hand_offsets.clear()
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
	if _waiting_at_table():
		_confirm_replay()
		return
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
	if state is Podkidnoy:
		opening_order.assign([Podkidnoy.PLAYER, Podkidnoy.BOT])
		_arrange_hand([], [], (state as Podkidnoy).trump)
		_deal_backs(Podkidnoy.BOT, state.opponent.size(), _bot_origin())
	opening_order.clear()
	if opening_frame < 0:
		lobby.feedback.deal_tick()
		timeline.play("deal", -1, 8.0 if lobby.reduced_motion else 1.0)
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
	lobby.analytics.begin(options, kind == "tournament")
	online.start(kind, options, lobby.portrait.thumbnail())

func _cancel_signup() -> void:
	var rules: Dictionary = lobby._profile.get("tournament", {})
	if rules.get("queued", false) and not lobby._loading:
		lobby.cup._join(lobby, rules, true)

func _cup_notification(id: String, opened: bool) -> void:
	if id.is_empty() or (id == cup_announced and not opened):
		return
	cup_alert = id
	cup_open = opened
	cup_next_check = 0

func _cup_profile(view: Dictionary) -> void:
	if not view.has("tournament"):
		return
	var previous: Dictionary = lobby._profile.get("tournament", {})
	var rules: Dictionary = view.tournament
	if previous.get("queued", false) and not rules.get("queued", false):
		lobby.cup_notice = ""
		if lobby.page.is_empty() and lobby.tab == LobbyShell.Tab.PROFILE:
			lobby._render(false)
		if rules.active and previous.get("tournament_id") == rules.get("tournament_id") and cup_alert.is_empty():
			_cup_notification(str(rules.tournament_id), false)
	if not cup_alert.is_empty() and rules.get("tournament_id", "") != cup_alert:
		cup_alert = ""

func _open_notice(route: String) -> void:
	var target := route.get_slice("|", 1)
	match route.get_slice("|", 0):
		"inbox", "received":
			lobby.inbox.event(target, route.begins_with("inbox|"))
		"friends":
			lobby.members.invalidate_friends()
			lobby._show_page("friends")
		"bonus":
			lobby._show_page("economy")
		"vip":
			lobby._show_page("design", "vip")
		"news":
			lobby.select_tab(LobbyShell.Tab.PROFILE, false)
		"invite":
			if target.length() == 36:
				_receive_invite(target, "")
		"balance":
			lobby._show_page("design", "diamonds")
		"cup_open":
			if target.length() == 36:
				lobby._show_page("tournament")
				_cup_notification(target, true)
		"resume":
			if target.length() == 32 and target.is_valid_hex_number():
				var options := lobby._online_options()
				options.resume_only = true
				options.match_id = target
				_start_online("public", options)

func _check_cup_notice() -> void:
	if not lobby.visible or online.active or dialog.visible or GuestIdentity.changing or lobby_api.active \
			or not lobby._room.is_empty() or not lobby._waiting.is_empty() or lobby._loading:
		return
	if lobby._background or lobby._fullscreen:
		return
	if GuestIdentity.android_available() and not GuestIdentity.uid.is_empty():
		if notice_pending:
			var route := GuestIdentity.consume_notice()
			notice_pending = not route.is_empty()
			if notice_pending:
				_open_notice(route)
				return
		if lobby.inbox.gift_pending or Time.get_ticks_msec() >= lobby.inbox.next_sync:
			lobby.inbox.sync()
	var rules: Dictionary = lobby._profile.get("tournament", {})
	if not cup_alert.is_empty() and rules.get("tournament_id", "") == cup_alert and not rules.get("queued", false):
		cup_announced = cup_alert
		cup_alert = ""
		if cup_open:
			lobby.cup._join(lobby, rules)
		else:
			dialog.present(tr("CUP_STARTED"), tr("CUP_SEE_TIME"), lobby._glyph(lobby.Glyph.RANK), false, true)
			dialog.add_action(tr("CUP_LATER"), dialog.BACK)
			dialog.add_action(tr("CUP_RETURN"), ModalShell.PLAY_ICON, lobby.cup._join.bind(lobby, rules), true)
		return
	if cup_alert.is_empty() and not rules.get("queued", false):
		return
	if cup_alert.is_empty() and (lobby.settings_page.opened or lobby.page not in ["", "tournament"] \
			or lobby.tab != LobbyShell.Tab.PROFILE):
		return
	if Time.get_ticks_msec() >= cup_next_check:
		cup_next_check = Time.get_ticks_msec() + 15000
		lobby.data_requested.emit("profile")

func _tournament_event(view: Dictionary) -> void:
	if view.state in ["queue", "starting", "schedule", "playing"]:
		lobby.analytics.registered()
	if view.state == "queue":
		if online._options.get("cancel_queue", false):
			if online._options.get("cancel_sent", false):
				_reset()
				lobby.show_error("CUP_UNAVAILABLE")
				return
			online._options.cancel_sent = true
			online.cancel_queue()
			return
		var total := int(view.get("required_players", 8))
		var rules: Dictionary = lobby._profile.get("tournament", {}).duplicate()
		rules.merge({"active": true, "queued": true, "count": view.count,
			"tournament_id": view.get("tournament_id", ""), "required_players": total}, true)
		lobby._profile.tournament = rules
		cup_next_check = Time.get_ticks_msec() + 15000
		_reset()
		lobby.cup_notice = tr("CUP_SIGNED_UP") % total
		lobby._render(false)
		return
	if view.state in ["starting", "schedule", "playing"]:
		cup_announced = str(view.get("tournament_id", ""))
		cup_alert = ""

	if view.state in ["advanced","schedule"] and lobby.visible and lobby.cup.event.get("state") == view.state \
			and view.get("tournament_id") == lobby.cup.event.get("tournament_id"):
		lobby.cup.event = view
		lobby._render(false)
		return
	if view.state == "cancelled":
		lobby._profile.erase("tournament")
		_reset()
		return
	if view.state in ["champion", "eliminated", "unavailable", "refunded"]:
		lobby._loading = true
		_reset()
		lobby.show_cup(view)
		return
	if view.state in ["playing", "advanced", "draw", "schedule"]:
		_reset(false, true)
		state = OnlineMatch.new()
		state.phase = Phase.RIVAL
		deal_progress = 1.0
		cup_round = int(view.round)
		cup_size = int(view.get("required_players", 8))
	if view.state == "playing":
		props.reroll()
		return
	lobby.show_cup(view, "CUP_" + str(view.state).to_upper())
	_sync_buttons()

func _receive_portrait(view: Dictionary) -> void:
	var seat := int(view.get("seat",-1))
	if seat >= 0 and seat < 6:
		# Each photo owns a distinct texture. A late decode cannot replace a new seat.
		var face: Texture2D = lobby.portrait.remote(view)
		seat_faces[seat] = face
		profiles.receive(view)
		clock_layer.queue_redraw()
		queue_redraw()

func _receive_invite(id: String, sender: String) -> void:
	if online.active or not lobby.visible or dialog.visible or GuestIdentity.changing:
		return
	if sender.is_empty():
		lobby._send("invite", id)
		return
	dialog.present(tr("ROOM_INVITE"), tr("INVITE_BODY") % sender, lobby._glyph(lobby.Glyph.PEOPLE), false, true)
	dialog.add_action(tr("CANCEL"), dialog.BACK)
	dialog.add_action(tr("LOBBY_JOIN"), ModalShell.PLAY_ICON, lobby._send.bind("invite", id), true)

func _show_waiting_table(view: Dictionary) -> void:
	if view.has("ready"):
		view.initial = true
		view.seats = []
		for i in view.occupied.size():
			var role := "ready" if view.ready[i] else "waiting"
			view.seats.append({"seat":i, "role":role if view.occupied[i] else "empty",
				"nickname":view.nicknames[i], "card_count":0})
		_show_rematch(view)
		return
	for seat in view.occupied.size():
		if not view.occupied[seat]:
			seat_faces.erase(seat)
			profiles.players.erase(seat)
	view.faces = seat_faces
	lobby.show_room(view)
	_sync_buttons()

func _online_request_failed(code: String) -> void:
	lobby.analytics.quick_at = -1
	lobby.analytics.signup = false
	lobby.analytics.record("error")
	if online._kind == "tournament":
		_tournament_event({"state": "unavailable"})
		return
	if code == "entry_unavailable" and online.active and lobby.visible:
		lobby.show_error("LOBBY_ENTRY_UNAVAILABLE")
		return
	var invited := online._kind == "invite"
	var outdated := online._kind in ["join", "watch"] and lobby._join_code != lobby.room_code
	_reset()
	if outdated:
		return
	lobby.show_error({"entry_unavailable":"LOBBY_ENTRY_UNAVAILABLE", "confirmation_timeout":"SEAT_TIMEOUT",
		"update_required":"SEAT_UPDATE"}.get(code, "SEAT_CLOSED" if invited else "LOBBY_ROOM_UNAVAILABLE"))

func _apply_online_snapshot(view: Dictionary) -> void:
	if not state is OnlineMatch:
		return
	if lobby.visible or _waiting_at_table():
		dialog.dismiss()
	lobby.hide()
	var match_state := state as OnlineMatch
	var was_your_turn := _your_turn()
	var initial := match_state.match_id.is_empty()
	var previous_center := state.center.duplicate()
	var previous_display := previous_center if match_state.moves.is_empty() else _display_center()
	var previous_hand := state.hand.duplicate()
	var previous_seats := match_state.seats
	var previous_stock := match_state.remote_stock
	var previous_discard := match_state.remote_discard
	match_state.apply_snapshot(view)
	live_seats.receive(match_state, previous_seats, previous_center, match_menu.now(), initial)
	if initial and not match_state.match_id.is_empty():
		lobby.analytics.started()
	if initial:
		chat.clear_chat()
	if previous_display != previous_center:
		_restore_unconfirmed(previous_display, previous_center)
	if initial and match_state.revision == 1 and state.center.is_empty() and match_state.remote_discard == 0:
		for player in match_state.seats:
			if int(player.card_count) > 0:
				opening_order.append(int(player.seat))
	elif not initial and state.center != previous_center:
		# A fast opponent may play before the visual deal ends.
		for key in online_flights.keys():
			if online_flights[key].get("opening", false):
				online_flights.erase(key)
	if not lobby.reduced_motion and state.center.is_empty() and not previous_center.is_empty():
		refill_start = match_menu.now() + Design.GATHER_MS + Design.SLIDE_MS
	_arrange_hand(previous_hand, previous_center, match_state.trump)
	if initial:
		if opening_frame < 0:
			lobby.feedback.deal_tick()
	else:
		for i in state.center.size():
			if not state.center[i].is_empty() and state.center[i] not in previous_center:
				lobby.feedback.play(lobby.feedback.cover if i % 2 else lobby.feedback.card)
				break
	if selected not in state.hand or state.phase == Phase.COMPLETE or match_state.queued(selected) or (not previous_center.is_empty() and state.center.is_empty()):
		selected = ""
		held = ""
		dragging = false
	hint_override = ""
	online_status = ""
	var remaining := maxi(0, int(view.remaining_ms) - roundi(online.timing.rtt_ms * 0.5))
	if initial or online_deadline != int(view.deadline_ms):
		warned_turn = false
		online_deadline = int(view.deadline_ms)
		online_turn_length = maxi(1, int(view.get("turn_ms", view.remaining_ms)))
	turn_deadline = match_state.received_ms + remaining if view.deadline_ms > 0 else 0
	if _your_turn() and not was_your_turn:
		lobby.feedback.play(lobby.feedback.turn, TURN_VIBRATION_MS if lobby.vibration else 0)
	if state.phase != Phase.COMPLETE:
		_animate_online_snapshot(match_state, previous_center, previous_display, previous_hand,
			previous_stock, previous_discard, previous_seats, initial)
		_send_next_card()
	opening_order.clear()
	_sync_buttons()

func _animate_online_snapshot(match_state: OnlineMatch, old_center: Array, old_display: Array, old_hand: Array,
		old_stock: int, old_discard: int, old_seats: Array, initial: bool) -> void:
	_recenter(old_display)
	for i in state.center.size():
		var card := state.center[i]
		if card.is_empty() or card in old_display or initial:
			continue
		var source := int(match_state.sources[i]) if i < match_state.sources.size() else -1
		var from := online_move_origin if card in old_hand else _online_seat_origin(source)
		if card in old_hand:
			_online_flight(card, from, _table_position(i), _hand_scale(), _played_card_scale())
		else:
			_rival_flight(card, from)
	if state.center.is_empty() and not old_center.is_empty():
		if match_state.remote_discard > old_discard:
			_sweep_cards(old_center)
		else:
			# Local pickups are already sorted into the hand by _arrange_hand.
			for public_seat in old_seats:
				if public_seat.role == "defender" and int(public_seat.seat) != match_state.seat:
					_sweep_cards(old_center, _online_seat_origin(int(public_seat.seat)))
					break
	if initial or match_state.remote_stock < old_stock:
		for public_seat in match_state.seats:
			var seat := int(public_seat.seat)
			var old_count := int(old_seats[seat].card_count) if seat < old_seats.size() else 0
			if seat != match_state.seat and int(public_seat.card_count) > old_count:
				var added := int(public_seat.card_count) - old_count
				if not initial and match_state.remote_discard == old_discard and public_seat.role != "empty":
					if seat < old_seats.size() and old_seats[seat].role == "defender":
						added -= old_center.size() - old_center.count("")
				_deal_backs(seat, added, _online_seat_origin(seat))

func _arrange_hand(old_hand: Array, old_center: Array, trump: String) -> int:
	# Preserve arrival order for flights, independent of each card's final slot.
	var arrivals: Array[String] = []
	var keys := {}
	for card in state.hand:
		if card not in old_hand:
			arrivals.append(card)
		var suit := card.right(1)
		var group := Scenario.SUITS.size() if suit == trump.right(1) else Scenario.SUITS.find(suit)
		keys[card] = group * Podkidnoy.FULL_RANKS.size() + Podkidnoy.FULL_RANKS.find(card.left(-1))
	state.hand.sort_custom(func(a: String, b: String): return keys[a] < keys[b])
	var drawn := 0
	if not lobby.reduced_motion and state.phase != Phase.COMPLETE:
		for card in arrivals:
			var slot := old_center.find(card)
			var from := _stock_at() if slot < 0 else _table_position(slot, old_center.size())
			var scale_from := Design.VELVET_STOCK_SCALE if slot < 0 else _played_card_scale(old_center.size())
			if slot < 0:
				var seat := (state as OnlineMatch).seat if state is OnlineMatch else Podkidnoy.PLAYER
				_deal_card(card, seat, drawn, Design.HAND_CENTER, _hand_scale())
			else:
				_online_flight(card, from, Design.HAND_CENTER, scale_from, _hand_scale())
			online_flights[card].inserting = true
			if slot < 0:
				drawn += 1
	_update_hand_spacing(match_menu.now())
	return drawn

func _update_hand_spacing(now: int) -> void:
	hand_offsets.clear()
	hand_span = 0.0
	if online_flights.is_empty() and not dragging and not (state is OnlineMatch and not (state as OnlineMatch).moves.is_empty()):
		return
	# Open just one card-width of space as each incoming card approaches the hand.
	for card in state.hand:
		var width := 1.0 - smoothstep(0.0, 1.0, drag_mix) if dragging and card == held else 1.0
		if state is OnlineMatch and (state as OnlineMatch).queued(card):
			width = 0.0
		var motion: Dictionary = online_flights.get(card, {})
		if motion.get("inserting", false):
			width = 0.0 if opening_frame >= 0 else smoothstep(0.15, 0.85, float(now - motion.start) / (motion.end - motion.start))
		hand_offsets[card] = hand_span + width * 0.5
		hand_span += width
	if hand_span == state.hand.size():
		hand_offsets.clear()

func _deal_backs(seat: int, count: int, destination: Vector2) -> void:
	if lobby.reduced_motion:
		return
	for i in count:
		_deal_card("@%d:%d" % [seat, i], seat, i, destination + _fan_offset(), 0.26)

func _deal_card(card: String, seat: int, index: int, destination: Vector2, target_scale: float) -> void:
	var delay := maxi(0, refill_start - match_menu.now()) + index * Design.DEAL_STEP_MS * 2
	if card.begins_with("@"):
		delay += Design.DEAL_STEP_MS + seat * 15
	_online_flight(card, _stock_at(), destination, Design.VELVET_STOCK_SCALE, target_scale, delay)
	var motion: Dictionary = online_flights[card]
	motion.recipient = seat
	var order := opening_order.find(seat)
	if order >= 0:
		# Spread a full round-robin deal over the same duration at every table size.
		var total := opening_order.size() * Podkidnoy.HAND_SIZE
		var ordinal := index * opening_order.size() + order
		var span := Design.OPENING_MS - Design.DEAL_TRAVEL_MS
		motion.opening = true
		opening_frame = Engine.get_process_frames()
		motion.start = roundi(float(ordinal * span) / (total - 1))
	motion.end = motion.start + Design.DEAL_TRAVEL_MS

func _visible_count(seat: int, count: int) -> int:
	for motion in online_flights.values():
		if motion.get("recipient", -1) == seat:
			count -= 1
	return maxi(0, count)

func _online_flight(card: String, from: Vector2, to: Vector2, from_scale: float,
		to_scale: float, delay := 0) -> void:
	if lobby.reduced_motion:
		return
	var start := match_menu.now() + delay
	online_flights[card] = {"from": from, "to": to, "from_scale": from_scale, "to_scale": to_scale,
		"start": start, "end": start + int(CARD_TRAVEL * 1000), "deal": from == _stock_at()}

func _can_transfer(card: String) -> bool:
	if state.phase != Phase.DEFEND or card not in state.hand:
		return false
	if state is OnlineMatch:
		return card in (state as OnlineMatch).transfers
	return state is Podkidnoy and (state as Podkidnoy).can_transfer(card, Podkidnoy.PLAYER)

func _send_next_card() -> void:
	var match_state := state as OnlineMatch
	if online.pending or match_state.moves.is_empty():
		return
	var move: Dictionary = match_state.moves.front()
	online_move_origin = move.origin
	_send_online_action("transfer" if move.transfer else "play", move.card, move.target)

func _set_online_status(status: String) -> void:
	if not state is OnlineMatch:
		return
	if online._kind == "tournament" and not online.active:
		_reset()
		lobby.show_error(status)
		return
	if online._kind == "tournament" and lobby.visible:
		lobby.show_cup({"state": "connecting"}, status)
		return
	if _waiting_at_table():
		if not online.active:
			_reset()
			lobby.show_error("LOBBY_ROOM_UNAVAILABLE")
		else:
			online_status = status
			_sync_buttons()
		return
	if lobby.visible and (state as OnlineMatch).match_id.is_empty():
		if online.active:
			lobby.show_waiting(status)
		else:
			_reset()
			lobby.show_error(status)
		return
	_cancel_queued_cards()
	(state as OnlineMatch).chat_enabled = false
	online_status = "MATCH_RECONNECT" if status == "ONLINE_RECONNECTING" else status
	turn_deadline = 0
	selected = ""
	held = ""
	dragging = false
	state.phase = Phase.RIVAL if online.active else Phase.COMPLETE
	_sync_buttons()

func _send_chat(reaction: String) -> void:
	if not state is OnlineMatch or not (state as OnlineMatch).chat_enabled or state.phase == Phase.COMPLETE:
		return
	var current := state as OnlineMatch
	if current.seat < 0 or Time.get_ticks_msec() < chat.next_send or chat.muted:
		return
	if online.send_chat(current.chat_match_id(), reaction):
		chat.next_send = Time.get_ticks_msec() + chat.SEND_INTERVAL_MS
		chat.display(current.seat, reaction, true, lobby.reduced_motion)
	else:
		hint_override = "ONLINE_UNAVAILABLE"

func _receive_chat(event: Dictionary) -> void:
	if not state is OnlineMatch or state.phase == Phase.COMPLETE:
		return
	var current := state as OnlineMatch
	var seat := int(event.get("seat", -1))
	if not current.chat_enabled or event.get("match_id") != current.chat_match_id() or seat < 0 or seat >= current.seats.size():
		return
	# Local reactions already appeared on send. A late echo could replace a newer one.
	if seat == current.seat:
		return
	chat.display(seat, str(event.get("reaction", "")), false, lobby.reduced_motion)

func _send_online_action(action: String, card := "", target := "") -> void:
	if online.send_command(state, action, card, target):
		hint_override = ""
		_sync_buttons()

func _set_phase(phase: int) -> void:
	var was_your_turn := _your_turn()
	state.phase = phase
	warned_turn = false
	turn_deadline = 0
	if _your_turn() or phase == Phase.RIVAL:
		var duration := (state as Podkidnoy).turn_limit_ms() if state is Podkidnoy else _turn_limit_ms()
		turn_deadline = match_menu.now() + duration
	if _your_turn() and not was_your_turn:
		lobby.feedback.play(lobby.feedback.turn, TURN_VIBRATION_MS if lobby.vibration else 0)
	_sync_buttons()

func _turn_effects() -> void:
	if lobby.visible or state.phase in [Phase.READY, Phase.COMPLETE] or turn_deadline <= 0:
		return
	var now := match_menu.now()
	if _your_turn() and not warned_turn and turn_deadline - now <= 5000:
		warned_turn = true
		lobby.feedback.play(lobby.feedback.warning)
	if state.phase != Phase.RIVAL or lobby.reduced_motion or now < next_thought:
		return
	var bot := state is Podkidnoy
	if state is OnlineMatch:
		var game := state as OnlineMatch
		bot = game.active_seat >= 0 and game.active_seat < game.seats.size() and game.seats[game.active_seat].get("bot", false)
	if bot:
		next_thought = now + 40
		queue_redraw()

# Input can arrive before the frame that processes a local timeout.
func _turn_expired() -> bool:
	return not state is OnlineMatch and turn_deadline > 0 and match_menu.now() >= turn_deadline

func _check_turn_deadline() -> void:
	if not _turn_expired():
		return
	turn_deadline = 0
	if state is Podkidnoy and state.phase == Phase.RIVAL:
		if current_animation:
			current_animation.kill()
		var match_state := state as Podkidnoy
		if match_state.defending():
			match_state.take_round(Podkidnoy.BOT)
		else:
			_finish_practice_round(Podkidnoy.BOT)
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

func _decision_label() -> String:
	if state is OnlineMatch:
		return (state as OnlineMatch).decision_label()
	if state is Podkidnoy and not (state as Podkidnoy).collecting:
		return "MATCH_DONE"
	return "PASS"

func _can_pass() -> bool:
	if state is OnlineMatch:
		return state.phase == Phase.ATTACK and (state as OnlineMatch).can_pass
	if state is Podkidnoy:
		var match_state := state as Podkidnoy
		return state.phase == Phase.ATTACK and match_state.can_pass_round(Podkidnoy.PLAYER)
	return state.phase == Phase.ATTACK and not state.center.is_empty()

func _pass_attack() -> void:
	if _turn_expired() or not _can_pass():
		return
	selected = ""
	if state is OnlineMatch:
		_send_online_action("pass")
		return
	if state is Podkidnoy:
		_finish_practice_round(Podkidnoy.PLAYER)
		_sync_match_turn()
		return
	_set_phase(Phase.RIVAL)
	_rival_move(Phase.ATTACK)

func _take() -> void:
	if _turn_expired() or state.phase not in [Phase.DEFEND, Phase.TAKE]:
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
	timeline.play("pickup", -1, 8.0 if lobby.reduced_motion else 1.0)
	_sync_buttons()

func set_playfield(playfield_size: Vector2) -> void:
	hand_width = maxf(playfield_size.x, Design.WIDTH)
	side_space = (hand_width - Design.WIDTH) * 0.5
	extra_height = maxf(0.0, playfield_size.y - Design.HEIGHT)
	_fit_toolbar()
	result_modal.fit_playfield(Design.HEIGHT + extra_height, hand_width)
	_fit_terrace()
	_sync_buttons()

func _fit_toolbar() -> void:
	var tool := Design.HEADER_BUTTON.max(Design.ThemeKit.touch_minimum(get_window()))
	var y := maxf(4, 12 - (tool.y - Design.HEADER_BUTTON.y) * 0.5)
	header_icons.position = Vector2(12 - side_space, y)
	header_icons.size = Vector2(tool.x * 2 + Design.LOBBY_GAP, tool.y)
	for button in header_icons.get_children():
		button.custom_minimum_size = tool
	var start := header_icons.position.x + header_icons.size.x + Design.ACTION_GAP
	var end := Design.WIDTH + side_space - Design.LOBBY_PADDING
	table_badge = Design.TOP_BET
	table_badge.size = Vector2(minf(table_badge.size.x, end - start), tool.y)
	table_badge.position = Vector2(end - table_badge.size.x, y)
	# Reserve space for the tilted end cards above both toolbar buttons on wide screens.
	hand_base_scale = Design.HAND_SCALE + minf(side_space / 540.0, 0.10)
	var card_height := Deck.SIZE.y * cos(Design.HAND_TILT) + Deck.SIZE.x * sin(Design.HAND_TILT)
	var row_top := Design.TOOLBAR_Y + extra_height - maxf(Design.CTA_HEIGHT, tool.y) / 2
	hand_center_y = minf(Design.HAND_CENTER.y + extra_height * 0.85,
		row_top - Design.ACTION_GAP - Design.HAND_ARC - card_height * hand_base_scale / 2)

func _fit_terrace() -> void:
	var extent := Vector2(hand_width, Design.HEIGHT + extra_height - Design.TOOLBAR_HEIGHT)
	velvet_background.position = Vector2(-side_space, 0)
	velvet_background.size = extent
	velvet_material.set_shader_parameter("panel_size", extent)
	velvet_material.set_shader_parameter("cup_anchor", props.fit_terrace(extent, side_space))

func _hand_pose(index: int, card: String) -> Transform2D:
	var count := float(state.hand.size()) if hand_offsets.is_empty() else hand_span
	var lift := float(lift_by_card[card]) if lift_by_card.has(card) else _legal_lift(card)
	if card == selected:
		lift += (Design.HAND_SCAN_LIFT if scanning and not held.is_empty() else 16.0) * selected_mix
	var centered := float(hand_offsets.get(card, index + 0.5)) - count * 0.5
	var footprint := Deck.SURFACE_BOUNDS.size
	var card_bounds := footprint.x * cos(Design.HAND_TILT) + footprint.y * sin(Design.HAND_TILT)
	if count >= Design.DENSE_HAND:
		card_bounds = Deck.SIZE.x + Deck.SIZE.y * sin(Design.HAND_TILT)
	var span := hand_width - card_bounds * _hand_scale() - 2 * Design.HAND_SIDE_CLEARANCE
	var gap := minf(Deck.SIZE.x * _hand_scale(), span / maxf(1, count - 1))
	var spread := clampf(centered / maxf(1.0, (count - 1) * 0.5), -1.0, 1.0)
	var at := Vector2(Design.HAND_CENTER.x + gap * centered, hand_center_y + Design.HAND_ARC * spread * spread - lift)
	return Transform2D(spread * Design.HAND_TILT, Vector2.ONE * _hand_scale(), 0.0, at)

func _hand_scale() -> float:
	return lerpf(hand_base_scale, Design.HAND_MIN_SCALE, smoothstep(6.0, 15.0, float(state.hand.size()) if hand_offsets.is_empty() else hand_span))

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_handle_back()
		return
	if dialog.visible:
		return
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R and state.phase != Phase.READY:
			props.preview_next()
			get_viewport().set_input_as_handled()
			return
	if lobby.visible or profiles.intercept(event) or chat.intercept(event):
		return
	if event is InputEventMouseButton and event.pressed and chat.trigger.visible and chat.trigger.get_rect().has_point(to_local(event.position)):
		return
	if state.phase == Phase.RIVAL:
		if not _can_add() and held.is_empty():
			if event is InputEventMouseButton and event.pressed and not _waiting_at_table() and not state.center.is_empty():
				var limit: int = state.attack_limit if state is OnlineMatch else (state.round_limit if state is Podkidnoy else 0)
				if limit > 0 and (state.center.size() + 1) / 2 >= limit and not _card_at(to_local(event.position)).is_empty():
					hint_override = "MATCH_TABLE_FULL"
					hand_layer.queue_redraw()
			return
	elif state.phase not in [Phase.ATTACK, Phase.DEFEND, Phase.TAKE, Phase.COMPLETE] or pickup_progress < 1.0:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		hand_layer.queue_redraw()
		drag_layer.queue_redraw()
		flight_layer.queue_redraw()
		if event.pressed:
			held = _card_at(to_local(event.position))
			if not held.is_empty():
				online_flights.erase(held)
				pointer = to_local(event.position)
				scanning = false
				drag_mix = 0.0
				press_ms = match_menu.now()
				pointer_start = pointer
				second_tap = selected == held
				if not second_tap:
					selected_mix = 0.0
				selected = held
				hint_override = ""
		elif not held.is_empty():
			pointer = to_local(event.position)
			var was_dragging := dragging
			_release_pointer()
			held = ""
			scanning = false
			dragging = false
			clock_layer.queue_redraw()
			_update_hand_spacing(match_menu.now())
			if was_dragging or _can_undo():
				_sync_buttons()
	elif event is InputEventMouseMotion and not held.is_empty():
		pointer = to_local(event.position)
		var travel := pointer - pointer_start
		if not dragging and absf(travel.y) < Design.HAND_SCAN_LIFT and (scanning or absf(travel.x) > absf(travel.y)):
			if absf(travel.x) >= Design.HAND_SCAN_THRESHOLD or scanning:
				_scan_hand()
			return
		if not dragging and travel.length() > 8.0:
			scanning = false
			dragging = true
			lobby.feedback.play(lobby.feedback.slide)
			for key in ["UNDO", "PASS", "TAKE"]:
				_show_action(buttons[key], false)
			clock_layer.queue_redraw()

func _scan_hand() -> void:
	scanning = true
	second_tap = false
	var card := _card_at(pointer, true)
	if not card.is_empty() and card != held:
		selected = card
		held = card
		pointer_start.x = pointer.x
		selected_mix = 1.0 if lobby.reduced_motion else 0.55
	hand_layer.queue_redraw()
	drag_layer.queue_redraw()

func _drag_at() -> Vector2:
	var half := Deck.SIZE * _hand_scale() * Design.DRAG_SCALE / 2
	return (pointer - Design.FINGER_OFFSET).clamp(Vector2(-side_space, 0) + half,
		Vector2(Design.WIDTH + side_space, Design.HEIGHT + extra_height) - half)

func _return_card(card: String, origin: Vector2, factor: float) -> void:
	if card not in state.hand or lobby.reduced_motion:
		return
	_online_flight(card, origin, _hand_pose(state.hand.find(card), card).origin,
		_hand_scale() * factor, _hand_scale())
	online_flights[card].inserting = true

func _reject_feedback(return_held := true) -> void:
	Motion.shake(header_icons)
	lobby.feedback.play(lobby.feedback.tap, 55 if lobby.vibration else 0)
	if return_held and dragging and not held.is_empty():
		_return_card(held, _drag_at(), Design.DRAG_SCALE)
	selected = ""
	hand_layer.queue_redraw()
	drag_layer.queue_redraw()
	queue_redraw()

func _can_add() -> bool:
	if state is OnlineMatch:
		return not (state as OnlineMatch).legal.is_empty()
	return state is Podkidnoy and (state as Podkidnoy).can_add(Podkidnoy.PLAYER)

func _card_at(at: Vector2, scan := false) -> String:
	var card_rect := Rect2(-Deck.SIZE / 2, Deck.SIZE)
	if not scan and selected in state.hand and card_rect.has_point(_hand_pose(state.hand.find(selected), selected).affine_inverse() * at):
		return selected
	for index in range(state.hand.size() - 1, -1, -1):
		var card := state.hand[index]
		if online_flights.has(card) and online_flights[card].get("inserting", false):
			continue
		if state is OnlineMatch and (state as OnlineMatch).queued(card):
			continue
		var pose := _hand_pose(index, card)
		if scan:
			pose.origin.y = at.y
		if card_rect.has_point(pose.affine_inverse() * at):
			return card
	return ""

func _is_flick(travel: Vector2, ms: int) -> bool:
	return ms <= Design.GESTURE_MS and -travel.y >= Design.FLICK_DISTANCE and -travel.y > absf(travel.x) * 1.4 and -travel.y * 1000 >= Design.FLICK_SPEED * ms

func _cover_options(card: String) -> Array:
	if state.phase != Phase.DEFEND:
		return []
	if state is Podkidnoy:
		return (state as Podkidnoy).cover_targets(card)
	if state is OnlineMatch:
		return (state as OnlineMatch).cover_targets(card)
	return []

func _attack_at(at: Vector2) -> String:
	if state.phase != Phase.DEFEND:
		return ""
	var size := Deck.SIZE * _played_card_scale()
	var nearest := INF
	var chosen := ""
	for i in range(0, state.center.size(), 2):
		var area := Rect2(_table_position(i) - size / 2, size)
		area = area.merge(Rect2(_table_position(i + 1) - size / 2, size)).grow(8)
		var distance := area.get_center().distance_squared_to(at)
		if area.has_point(at) and distance < nearest:
			nearest = distance
			chosen = state.center[i]
	return chosen

func _hover_attack() -> String:
	var target := _attack_at(pointer)
	return _attack_at(_drag_at()) if target.is_empty() else target

func _release_pointer() -> void:
	if not dragging:
		if second_tap:
			_play_selected()
		return
	var defending := state.phase == Phase.DEFEND
	var target := _hover_attack() if defending else ""
	var flick := _is_flick(pointer - pointer_start, match_menu.now() - press_ms)
	if not target.is_empty():
		_play_selected(false, target)
	elif _is_transfer_drop(held, pointer) or _is_transfer_drop(held, _drag_at()):
		_play_selected(true)
	elif not defending and (LAYOUT.drop.has_point(pointer) or LAYOUT.drop.has_point(_drag_at()) or flick):
		_play_selected()
	elif defending and flick and _cover_options(held).size() == 1:
		_play_selected(false, _cover_options(held)[0])
	else:
		hint_override = "BAD_DROP"
		_reject_feedback()

func _is_transfer_drop(card: String, at: Vector2) -> bool:
	if not _can_transfer(card) or state.center.is_empty() or not _attack_at(at).is_empty():
		return false
	# Use vacant card positions in the current row, before the table reflows.
	var pairs := (state.center.size() + 1) >> 1
	var end := mini(6, (pairs / 3 + 1) * 3)
	var size := Vector2(Design.BATTLE_COLUMN_GAP, Deck.SIZE.y)
	for pair in range(pairs, end):
		var slot := _table_position(pair * 2)
		if Rect2(slot - size / 2, size).has_point(at):
			return true
	return false

func _table_position(index: int, count := -1) -> Vector2:
	var pairs := ((state.center.size() if count < 0 else count) + 1) >> 1
	var pair := index >> 1
	var row := pair / 3
	var columns := clampi(pairs - row * 3, 1, 3)
	var column := float(pair % 3) - (columns - 1) * 0.5
	if pair > pairs and pair % 3 == 2:
		column = -1.0
	var slot := Vector2(column * Design.BATTLE_COLUMN_GAP, row * Design.BATTLE_ROW_GAP)
	if pairs <= 3:
		slot.y += 35
	var attack_at: Vector2 = LAYOUT.play + slot + Design.ATTACK_CARD_OFFSET
	return attack_at if index % 2 == 0 else attack_at + Design.COVER_CARD_OFFSET

func _played_card_scale(count := -1) -> float:
	return 0.94 if (state.center.size() if count < 0 else count) <= 2 else Design.VELVET_PLAYED_CARD_SCALE

# Only the drawing layer includes unconfirmed cards. Rules and commands use state.center.
func _display_center() -> Array[String]:
	if not state is OnlineMatch or (state as OnlineMatch).moves.is_empty():
		return state.center
	var cards := state.center.duplicate()
	for move in (state as OnlineMatch).moves:
		if move.defense and not move.transfer:
			# Older matches omit the target and cover the first open attack.
			var slot := cards.find(move.target) + 1
			if move.target.is_empty():
				slot = cards.find("")
				if slot < 0:
					slot = cards.size()
			if slot % 2 == 0:
				continue
			if slot == cards.size():
				cards.append(move.card)
			elif cards[slot].is_empty():
				cards[slot] = move.card
		else:
			if cards.size() % 2 == 1:
				cards.append("")
			cards.append(move.card)
	return cards

func _cancel_queued_cards() -> void:
	var game := state as OnlineMatch
	if game.moves.is_empty():
		return
	var previous := _display_center()
	game.moves.clear()
	_refresh_legal()
	_restore_unconfirmed(previous, state.center)
	_recenter(previous)
	_update_hand_spacing(match_menu.now())

func _restore_unconfirmed(previous: Array, confirmed: Array) -> void:
	for i in previous.size():
		var card: String = previous[i]
		if card.is_empty() or card in confirmed or card in state.center or (state as OnlineMatch).queued(card):
			continue
		var motion: Dictionary = online_flights.get(card, {})
		online_flights.erase(card)
		if card not in state.hand or lobby.reduced_motion:
			continue
		var at: Vector2 = motion.get("last_at", motion.get("from", _table_position(i, previous.size())))
		var size: float = motion.get("last_scale", motion.get("from_scale", _played_card_scale(previous.size())))
		_return_card(card, at, size / _hand_scale())

func _recenter(old_center: Array) -> void:
	var cards := _display_center()
	if lobby.reduced_motion or cards.is_empty() or old_center == cards:
		return
	for i in old_center.size():
		var card: String = old_center[i]
		if card.is_empty() or card not in cards:
			continue
		var start := _table_position(i, old_center.size())
		var target := _table_position(cards.find(card), cards.size())
		if start == target:
			continue
		# A second throw can move the first slot before its card has landed.
		var motion: Dictionary = online_flights.get(card, {})
		if not motion.is_empty() and not motion.has("last_at"):
			continue
		_online_flight(card, motion.get("last_at", start), target,
			motion.get("last_scale", _played_card_scale(old_center.size())), _played_card_scale(cards.size()))
		online_flights[card].sliding = true

func _sweep_cards(cards: Array, recipient := Vector2.ZERO) -> void:
	lobby.feedback.play(lobby.feedback.sweep)
	if lobby.reduced_motion:
		return
	var pickup := recipient != Vector2.ZERO
	var target := recipient + _fan_offset() if pickup else Design.DISCARD_AT + Vector2(side_space, 0)
	for i in cards.size():
		var card: String = cards[i]
		if card.is_empty():
			continue
		_online_flight(card, _table_position(i, cards.size()), target, _played_card_scale(cards.size()), 0.36)
		var motion: Dictionary = online_flights[card]
		motion.sweep = i
		motion.pickup = pickup
		motion.end = motion.start + Design.GATHER_MS + Design.SLIDE_MS
		refill_start = motion.end

func _draw_sweep(card: String, motion: Dictionary, elapsed: float) -> void:
	var split := float(Design.GATHER_MS) / (Design.GATHER_MS + Design.SLIDE_MS)
	var gather := smoothstep(0.0, split, elapsed)
	var slide := smoothstep(split, 1.0, elapsed)
	var pile: Vector2 = LAYOUT.play + Vector2(18, 25 - motion.sweep)
	if motion.pickup:
		pile = LAYOUT.play + Vector2(0, -motion.sweep)
	var at: Vector2 = motion.from.lerp(pile, gather).lerp(motion.to, slide)
	var angle := -0.06 if motion.sweep % 2 == 0 else 0.07
	var flip := -1.0 if not state.center.is_empty() else cos(PI * smoothstep(0.0, 1.0, gather))
	Deck.draw_card(flight_layer, "" if flip < 0 else card, at, angle + slide * Design.HAND_TILT,
		lerpf(motion.from_scale, motion.to_scale, slide), Color.TRANSPARENT, sin(elapsed * PI), false, maxf(0.035, absf(flip)))

func _animate_card(card: String, from: Vector2, to: Vector2,
		from_scale: float, to_scale: float) -> void:
	if current_animation:
		current_animation.kill()
	flying_card = card
	flight = from
	flight_scale = from_scale
	current_animation = create_tween()
	current_animation.tween_property(self, "flight", to, 0.0 if lobby.reduced_motion else CARD_TRAVEL).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	current_animation.parallel().tween_property(self, "flight_scale", to_scale, 0.0 if lobby.reduced_motion else CARD_TRAVEL).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	current_animation.tween_callback(func():
		flying_card = ""
		center_layer.queue_redraw()
		hand_layer.queue_redraw()
		drag_layer.queue_redraw())

func _play_selected(transfer := false, target := "") -> void:
	if _turn_expired():
		return
	var phase := state.phase
	if selected not in state.hand or (phase not in [Phase.ATTACK, Phase.DEFEND] and not _can_add()):
		return
	var origin := _drag_at() if dragging else _hand_pose(state.hand.find(selected), selected).origin
	var card := selected
	if transfer and not _can_transfer(card):
		return
	if not transfer and phase == Phase.DEFEND and (state is OnlineMatch or state is Podkidnoy):
		var options := _cover_options(card)
		if target.is_empty() and options.size() == 1:
			target = options[0]
		if target not in options:
			hint_override = "MATCH_BAD_BEAT"
			_reject_feedback()
			return
	if state is OnlineMatch:
		var requested := target if not (state as OnlineMatch).covers.is_empty() else ""
		var previous := _display_center()
		if (state as OnlineMatch).queue_card(card, transfer, origin, requested):
			_refresh_legal()
			_recenter(previous)
			_launch_card(card, origin)
			selected = ""
			_update_hand_spacing(match_menu.now())
			queue_redraw()
			_send_next_card()
		else:
			_reject_feedback()
			hint_override = "MATCH_BAD_BEAT" if phase == Phase.DEFEND else "MATCH_BAD_ATTACK"
		return
	var old_center := state.center.duplicate()
	if transfer:
		(state as Podkidnoy).opponent_transfer(card, Podkidnoy.PLAYER)
	elif not ((state as Podkidnoy).play_target(card, target) if state is Podkidnoy else state.play(card)):
		hint_override = "MATCH_BAD_ATTACK" if phase == Phase.ATTACK else "MATCH_BAD_BEAT"
		if not state is Podkidnoy:
			hint_override = "BAD_ATTACK" if phase == Phase.ATTACK else "BAD_BEAT"
		_reject_feedback()
		return
	lobby.feedback.play(lobby.feedback.cover if phase == Phase.DEFEND and not transfer else lobby.feedback.card, 35 if lobby.vibration else 0)
	selected = ""
	if state is Podkidnoy:
		_recenter(old_center)
		_launch_card(card, origin)
		_practice_played(phase)
		return
	previous_turn_deadline = turn_deadline
	_set_phase(Phase.RIVAL)
	_animate_card(card, origin, _table_position(state.center.find(card)), _hand_scale() * (Design.DRAG_SCALE if dragging else 1.0), _played_card_scale())
	current_animation.tween_interval(REPLY_DELAY)
	current_animation.tween_callback(func():
		if phase == Phase.ATTACK:
			_rival_cover()
		else:
			_rival_move(Phase.DEFEND))

func _launch_card(card: String, origin: Vector2) -> void:
	if lobby.reduced_motion:
		return
	var cards := _display_center()
	var slot := cards.find(card)
	if slot < 0:
		return
	_online_flight(card, origin, _table_position(slot, cards.size()), _hand_scale(), _played_card_scale(cards.size()))
	if not dragging:
		return
	var travel := pointer - pointer_start
	var velocity := travel * 1000.0 / maxi(1, match_menu.now() - press_ms)
	online_flights[card].release = {"angle": clampf(travel.x / Design.WIDTH, -Design.HAND_TILT, Design.HAND_TILT),
		"drift": velocity.limit_length(1300.0) * 0.018}
	online_flights[card].from_scale = _hand_scale() * lerpf(1.0, Design.DRAG_SCALE, minf(1.0, travel.length() / Deck.SIZE.y))

func _practice_played(phase: int) -> void:
	var game := state as Podkidnoy
	if phase == Phase.RIVAL:
		# Renew the defense window without scheduling a second bot reply.
		state.pending_hand_index = -1
		_set_phase(Phase.RIVAL)
		return
	if game.turn_phase() != Phase.RIVAL or game.should_close_round():
		state.pending_hand_index = -1
		_sync_match_turn()
		return
	previous_turn_deadline = turn_deadline
	_set_phase(Phase.RIVAL)
	current_animation = create_tween()
	current_animation.tween_interval(CARD_TRAVEL + REPLY_DELAY)
	current_animation.tween_callback(func():
		state.pending_hand_index = -1
		_run_bot_turn())

func _can_undo() -> bool:
	return state.phase == Phase.RIVAL and state.pending_hand_index >= 0 and (
		tokens >= UNDO_TOKENS and match_menu.now() < previous_turn_deadline)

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
	online_flights.erase(card)
	tokens -= UNDO_TOKENS
	turn_deadline = previous_turn_deadline
	previous_turn_deadline = 0
	_sync_buttons()
	_animate_card(card, origin, _hand_pose(state.hand.find(card), card).origin, origin_scale, _hand_scale())

func _finish_practice_round(seat: int) -> void:
	var game := state as Podkidnoy
	var old_hand := game.hand.duplicate()
	var old_stock := game.stock.size()
	var old_center := game.center.duplicate()
	var discarding := not game.collecting
	var recipient := game.collecting_defender
	if not game.finish_round(seat):
		return
	live_seats.reset()
	if discarding:
		_sweep_cards(old_center)
	elif recipient == Podkidnoy.BOT:
		_sweep_cards(old_center, _bot_origin())
	var drawn := _arrange_hand(old_hand, old_center, game.trump)
	_deal_backs(Podkidnoy.BOT, old_stock - game.stock.size() - drawn, _bot_origin())

func _sync_match_turn() -> void:
	var match_state := state as Podkidnoy
	if match_state.should_close_round():
		_finish_practice_round(match_state.attacker)
	if selected not in state.hand or match_state.turn_phase() == Phase.COMPLETE:
		selected = ""
		held = ""
		dragging = false
	hint_override = ""
	_set_phase(match_state.turn_phase())
	if state.phase == Phase.RIVAL:
		current_animation = create_tween()
		var wait := CARD_TRAVEL
		if state.center.is_empty():
			var now := match_menu.now()
			for motion in online_flights.values():
				wait = maxf(wait, (motion.end - now + Design.NEXT_PLAY_MS) / 1000.0)
			turn_deadline += roundi((wait - CARD_TRAVEL) * 1000)
		current_animation.tween_interval(wait)
		current_animation.tween_callback(_run_bot_turn)

func _bot_origin() -> Vector2:
	return MatchSeats.bounds(self, Podkidnoy.BOT).get_center()

func _fan_offset() -> Vector2:
	return Design.MATCH_FAN if _live_table() else Design.FAN_OFFSET

func _rival_flight(card: String, seat: Vector2) -> void:
	if lobby.reduced_motion:
		return
	_online_flight(card, seat + _fan_offset(), _table_position(state.center.find(card)), 0.26, _played_card_scale())
	if _live_table():
		online_flights[card].end = online_flights[card].start + Design.MATCH_FLIGHT_MS
	online_flights[card].flip = true

func _run_bot_turn() -> void:
	var match_state := state as Podkidnoy
	var card := match_state.choose_bot_transfer() if match_state.defending() else ""
	if card.is_empty():
		card = match_state.choose_bot_card()
	var old_center := state.center.duplicate()
	if not card.is_empty() and match_state.play_bot_card(card):
		lobby.feedback.play(lobby.feedback.cover if state.center.find(card) % 2 else lobby.feedback.card)
		_recenter(old_center)
		_rival_flight(card, _bot_origin())
		_sync_match_turn()
		return
	if not match_state.take_round(Podkidnoy.BOT):
		_finish_practice_round(Podkidnoy.BOT)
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

func _sync_artwork() -> void:
	if _hud_tokens != Design.ThemeKit.tokens:
		_hud_tokens = Design.ThemeKit.tokens
		_badge_style = Design.hud()
		for tool in TOOLS:
			if buttons.has(tool):
				Craft.style_tool(buttons[tool])
		if chat.is_node_ready():
			chat.refresh_palette()
	MemberStyle.request(MemberStyle.choice("scene"), _sync_artwork)
	MemberStyle.request(MemberStyle.choice("back"), queue_redraw)
	MemberStyle.request(MemberStyle.choice("frame"), queue_redraw)
	var scene := MemberStyle.choice("scene")
	var key: String = lobby.Themes.active(lobby.remote_config) if scene.is_empty() else "default"
	var felt: Array = lobby.Themes.felt(key)
	velvet_material.set_shader_parameter("felt_center", felt[0])
	velvet_material.set_shader_parameter("felt_edge", felt[1])
	var artwork: Texture2D = MemberStyle.DESIGNS.get(scene, Art.TABLE)
	if velvet_material.get_shader_parameter("artwork") != artwork:
		velvet_material.set_shader_parameter("artwork", artwork)
	var motion := animate_velvet and not effects_limited and not lobby.reduced_motion
	season_decor.configure(key, motion)
	velvet_material.set_shader_parameter("animate_light", motion)
	velvet_material.set_shader_parameter("water", Terrace.water(artwork))
	velvet_material.set_shader_parameter("baku", artwork == Art.TABLE)
	props.animate_steam = motion and artwork == Art.TABLE

func _build_velvet_background() -> void:
	velvet_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	velvet_background.z_index = -2
	velvet_background.hide()
	animate_velvet = "--static-background" not in OS.get_cmdline_user_args()
	velvet_material.shader = VELVET_SHADER
	velvet_material.set_shader_parameter("settings_mask", preload("res://assets/performance/settings.png"))
	_refresh_budget()
	velvet_material.set_shader_parameter("artwork", Art.TABLE)
	velvet_material.set_shader_parameter("felt_center", Design.FELT_CENTER)
	velvet_material.set_shader_parameter("felt_edge", Design.FELT_EDGE)
	_fit_terrace()
	velvet_material.set_shader_parameter("animate_light", animate_velvet)
	props.animate_steam = animate_velvet
	velvet_background.material = velvet_material
	add_child(velvet_background)
	velvet_background.add_child(season_decor)
	season_decor.anchor_bottom = 0.27
	season_decor.clip_contents = true

func _resume_play() -> void:
	_refresh_budget()
	if state is OnlineMatch and online.active:
		online.resume_clock()

func _refresh_budget() -> void:
	frame_budget_ms = 33.3 if Engine.max_fps == 30 else (8.3 if Engine.max_fps == 120 else 16.6)
	pressure_seconds = 0.0
	recovery_seconds = 0.0

func _check_background_performance(delta: float) -> void:
	if not animate_velvet or not velvet_background.visible or lobby.reduced_motion or delta > 0.25:
		return
	var frame_ms := delta * 1000.0
	if not effects_limited:
		pressure_seconds = maxf(0.0, pressure_seconds + (delta if frame_ms > frame_budget_ms * 1.12 else -delta * 0.25))
		if pressure_seconds < 0.75:
			return
		effects_limited = true
	else:
		recovery_seconds = recovery_seconds + delta if frame_ms <= frame_budget_ms * 1.08 else maxf(0, recovery_seconds - delta * 4)
		if recovery_seconds < 6.0:
			return
		effects_limited = false
	_refresh_budget()
	_sync_artwork()

func _box(rect: Rect2, color: Color, radius: int) -> void:
	draw_style_box(Deck.box(color, radius), rect)

func _label(value: String, at: Vector2, size: int, color: Color, centered := false, type: Font = font) -> void:
	size = maxi(size, Design.SHELL_META_SIZE)
	var bearing := type.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0 if centered else 0.0
	draw_string(type, at - Vector2(bearing, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw() -> void:
	var show_cards := not lobby.visible and state.phase != Phase.READY and not _waiting_at_table()
	for layer in [center_layer, flight_layer, hand_layer, drag_layer]:
		layer.visible = show_cards
		if show_cards:
			layer.queue_redraw()
	if lobby.visible:
		draw_rect(Rect2(Vector2.ZERO, Vector2(Design.WIDTH, Design.HEIGHT + extra_height)), PALETTE.bg)
		return
	if state.phase == Phase.READY:
		_draw_setup()
		return
	_draw_velvet()
	if _waiting_at_table():
		if not result_modal.visible:
			Terrace.rematch(self, state, LAYOUT.play + Vector2(0, extra_height * 0.48 + 55))
		return
	if result_modal.visible and result_modal.compact:
		return
	if state.phase != Phase.COMPLETE and scenario_mode:
		_draw_tokens()
	_draw_stock()
	_draw_discard()

func _draw_online_flights(cards: Array[String]) -> void:
	if opening_frame >= 0:
		return
	var now := match_menu.now()
	for card in online_flights:
		var motion: Dictionary = online_flights[card]
		if now < motion.start:
			continue
		var elapsed := clampf(float(now - motion.start) / (motion.end - motion.start), 0.0, 1.0)
		if motion.has("sweep"):
			_draw_sweep(card, motion, elapsed)
			continue
		var progress := 1.0 - pow(1.0 - elapsed, 2.0)
		if motion.has("recipient"):
			progress = smoothstep(0.0, 1.0, elapsed)
		var face: String = "" if card.begins_with("@") else card
		var target: Vector2 = motion.to
		var scale_to: float = motion.to_scale
		var angle := 0.0
		if card in cards:
			var slot := cards.find(card)
			target = _table_position(slot, cards.size())
			scale_to = _played_card_scale(cards.size())
			angle = -0.06 if slot % 2 == 0 else 0.07
		elif card in state.hand:
			var pose := _hand_pose(state.hand.find(card), card)
			target = pose.origin
			scale_to = _hand_scale()
			angle = pose.get_rotation()
		var lift := 0.0 if motion.get("sliding", false) else sin(elapsed * PI)
		var tilt := clampf((target.x - motion.from.x) / Design.WIDTH, -Design.HAND_TILT, Design.HAND_TILT)
		var at: Vector2 = motion.from.lerp(target, progress) - Vector2(0, 12 * lift)
		var rotation_at := angle if motion.get("sliding", false) else angle * progress + tilt * lift
		if motion.has("release"):
			at += motion.release.drift * lift * (1.0 - elapsed)
			rotation_at += motion.release.angle * (1.0 - progress) + motion.release.drift.x * 0.008 * lift
		var width := 1.0
		if motion.get("flip", false):
			var flip := cos(PI * smoothstep(0.1, 0.83, elapsed))
			if flip > 0:
				face = ""
			width = maxf(0.035, absf(flip))
		var card_scale := lerpf(motion.from_scale, scale_to, progress)
		if state is OnlineMatch and card in cards and not motion.get("flip", false):
			motion.last_at = at
			motion.last_scale = card_scale
		Deck.draw_card(flight_layer, face, at, rotation_at, card_scale,
			Color.TRANSPARENT, lift, false, width)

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

func _cache_badge() -> void:
	var mode := match_mode_option
	var entry := _entry_fee()
	if state is OnlineMatch:
		mode = (state as OnlineMatch).mode
		entry = (state as OnlineMatch).entry
	var table_title := "%s · %s" % [lobby._amount(entry), tr("TRANSFER_SHORT" if mode == "perevodnoy" else "PODKIDNOY")]
	if free_practice:
		table_title = tr("GAME_TRAINING")
	elif state is OnlineMatch and (state as OnlineMatch).is_watching():
		table_title = tr("ONLINE_SPECTATOR")
	elif not lobby.room_code.is_empty():
		table_title = lobby.room_code
	elif entry >= 10000:
		table_title = "%s · %s" % [lobby._amount(entry), tr("LOBBY_CHIPS")]
	var symbol: Texture2D = preload("res://assets/lobby/chip.png")
	if cup_round > 0:
		symbol = lobby._glyph(lobby.Glyph.RANK)
		table_title = lobby.cup.round_name(cup_size, cup_round)
	elif free_practice:
		symbol = lobby._glyph(lobby.Glyph.BOT)
	elif not lobby.room_code.is_empty():
		symbol = lobby._glyph(lobby.Glyph.KEY)
	var label_width := font.get_string_size(table_title, HORIZONTAL_ALIGNMENT_LEFT, -1, Design.SHELL_META_SIZE).x
	if label_width > table_badge.size.x - 42:
		if cup_round > 0:
			table_title = lobby.cup.round_name(cup_size, cup_round, true)
		else:
			table_title = tr("PRACTICE_SHORT") if free_practice else lobby._compact_amount(entry) + " " + tr("LOBBY_CHIPS")
		label_width = font.get_string_size(table_title, HORIZONTAL_ALIGNMENT_LEFT, -1, Design.SHELL_META_SIZE).x
	if symbol is AtlasTexture:
		symbol = Terrace.Tint.tinted(symbol, Emerald.accent, true, Emerald.bg)
	_badge_text = table_title
	_badge_width = label_width
	_badge_icon = symbol

func _draw_velvet() -> void:
	var edge := Design.HEIGHT + extra_height - Design.TOOLBAR_HEIGHT
	draw_rect(Rect2(-side_space, edge, hand_width, Design.TOOLBAR_HEIGHT), Emerald.bg)
	var badge := table_badge
	draw_style_box(_badge_style, badge)
	var center := badge.get_center()
	if _badge_text.is_empty():
		_cache_badge()
	draw_texture_rect(_badge_icon, Rect2(center - Vector2(_badge_width / 2 + 19, 11), Vector2.ONE * 22), false)
	draw_string(font, center + Vector2(14 - _badge_width / 2, 6), _badge_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, Design.SHELL_META_SIZE, Emerald.text)
	if state is OnlineMatch and not (state as OnlineMatch).seats.is_empty():
		for seat_view in (state as OnlineMatch).seats:
			_draw_online_seat(seat_view)
	elif _live_table():
		for view in live_seats.practice_views:
			var local: bool = view.seat == Podkidnoy.PLAYER
			MatchSeats.draw_seat(self, view, tr("YOU" if local else "OPPONENT"), view.seat, local and MemberStyle.vip())
	else:
		Terrace.seat(self, LAYOUT.rival_profile, 1, tr("OPPONENT"), _visible_count(1, state.rival_count),
			state.phase == Phase.RIVAL, "", false, true, null, state is Podkidnoy)
		if not scenario_mode:
			Terrace.seat(self, _local_origin(), 0, tr("YOU"), _visible_count(0, state.hand.size()),
				false, "", true, false)

func _local_origin() -> Vector2:
	return Terrace.seat_origin(0, 0, 2, hand_width, Design.HEIGHT + extra_height)

func _online_seat_origin(seat: int) -> Vector2:
	var match_state := state as OnlineMatch
	if seat < 0 or match_state.seats.is_empty():
		return LAYOUT.rival_cards
	if match_state.in_play():
		return MatchSeats.bounds(self, seat).get_center()
	var at := Terrace.seat_origin(seat, match_state.seat, match_state.seats.size(),
		hand_width, Design.HEIGHT + extra_height)
	if _waiting_at_table() and seat != match_state.seat and match_state.seats.size() > 2:
		at.y = Design.ONLINE_SEAT_ROWS[int(at.y > Design.ONLINE_SEAT_ROWS[0])]
	return at

func _clock_seconds(deadline: int) -> int:
	var remaining := maxi(0, deadline - match_menu.now())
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
	var local := seat == match_state.seat
	var nickname := str(view.get("nickname", "")).strip_edges()
	if nickname.begins_with("Paqon_"):
		nickname = nickname.trim_prefix("Paqon_")
	var label := tr("YOU") if local else (nickname if not nickname.is_empty() else tr("LOBBY_SEAT") % (seat + 1))
	if nickname.is_empty() and view.get("bot", false):
		label = tr("ONLINE_BOT") % (seat + 1)
	var rivals := match_state.seats.size() - int(match_state.seat >= 0)
	var portrait := 0 if local else posmod(seat - match_state.seat - 1, match_state.seats.size()) + 1
	if match_state.seat < 0:
		portrait = seat
	var code := str(profiles.players.get(seat, {}).get("code", ""))
	if not local and not code.is_empty() and not view.get("bot", false):
		portrait = lobby.pages.friend_portrait_id(code)
		if nickname.is_empty():
			label = code
	var role := "passed" if view.get("passed", false) else str(view.get("role", ""))
	if role == "finished" and not match_state.in_play():
		label = tr("ONLINE_FINISHED")
	if role == "empty":
		if _waiting_at_table() and not result_modal.visible:
			return
		label = tr("LOBBY_EMPTY")
	var pressed := profiles.hits[seat].visible and profiles.hits[seat].button_pressed and not lobby.reduced_motion
	if pressed:
		draw_set_transform(at * (1.0 - Design.ACTION_PRESS_SCALE), 0, Vector2.ONE * Design.ACTION_PRESS_SCALE)
	var vip := _seat_vip(seat, match_state.seat, view)
	if match_state.in_play():
		MatchSeats.draw_seat(self, view, label, portrait, vip)
	else:
		Terrace.seat(self, at, portrait, label, _visible_count(seat, int(view.card_count)), active,
			role, local, rivals <= 3, chat.bubbles[seat].texture if chat.bubbles.has(seat) else seat_faces.get(seat), view.get("bot", false), vip)
	if pressed:
		draw_set_transform(Vector2.ZERO)

func _draw_clocks() -> void:
	next_clock_draw = 0
	if lobby.visible or state.phase == Phase.READY:
		return
	if _live_table():
		var views: Array = state.seats if state is OnlineMatch else live_seats.practice_views
		for view in views:
			live_seats.draw_clock(self, view)
	elif state is OnlineMatch:
		for view in state.seats:
			_draw_online_clock(view)
	elif turn_deadline > 0 and (_your_turn() or state.phase == Phase.RIVAL):
		_draw_profile_clock(_your_turn())

func _clock_label(value: String, at: Vector2, size: int, ink: Color) -> void:
	size = maxi(size, Design.TIMER_FONT_SIZE)
	var half_width := font.get_string_size(value, 0, -1, size).x * 0.5
	clock_layer.draw_string(font, at - Vector2(half_width, 0), value, 0, -1, size, ink)

func _draw_online_clock(view: Dictionary) -> void:
	var match_state := state as OnlineMatch
	var seat := int(view.seat)
	var at := _online_seat_origin(seat)
	var active := match_state.active_seat == seat and state.phase != Phase.COMPLETE
	var deadline := int(view.get("disconnect_deadline_ms", 0))
	if deadline > 0:
		var limit := match_state.received_ms + deadline - match_state.server_time_ms
		var chip := Rect2(at - Design.ONLINE_SEAT_SIZE / 2, Design.ONLINE_SEAT_SIZE)
		clock_layer.draw_style_box(Design.hud(true), chip)
		clock_layer.draw_string(font, chip.position + Vector2(0, 21), tr("ONLINE_DISCONNECT"),
			HORIZONTAL_ALIGNMENT_CENTER, chip.size.x, 14, Emerald.text)
		_clock_label(tr("SECONDS") % _clock_seconds(limit), at + Vector2(0, 17), Design.TIMER_FONT_SIZE, Emerald.text)
	elif active and turn_deadline > 0:
		_draw_profile_clock(seat == match_state.seat)
	if deadline <= 0 and _seat_vip(seat, match_state.seat, view):
		var crown := Terrace.ProfileArt.icon(Terrace.ProfileArt.Icon.CROWN)
		var origin := at + Design.AVATAR_OFFSET - Vector2(13, 38)
		clock_layer.draw_texture_rect(crown, Rect2(origin, Vector2.ONE * 26), false)

func _seat_vip(seat: int, local: int, view: Dictionary) -> bool:
	if view.get("role") == "empty" or view.get("bot", false):
		return false
	return MemberStyle.vip() if seat == local else profiles.vip(seat)

func _your_turn() -> bool:
	return state.phase in [Phase.ATTACK, Phase.DEFEND, Phase.TAKE]

func _draw_profile_clock(yours: bool) -> void:
	var seconds := _clock_seconds(turn_deadline)
	var seat_at: Vector2 = _local_origin() if yours else LAYOUT.rival_profile
	var duration := _turn_limit_ms()
	if state is OnlineMatch:
		seat_at = _online_seat_origin((state as OnlineMatch).active_seat)
		if online_turn_length > 0:
			duration = online_turn_length
	var remaining := clampf(float(turn_deadline - match_menu.now()) / duration, 0.0, 1.0)
	if remaining > 0 and not (scenario_mode and yours):
		var color: Color = Emerald.rim if seconds <= 5 else Emerald.gold
		var pulse := 0.0
		if seconds <= 5 and not lobby.reduced_motion:
			pulse = pow(0.5 + 0.5 * cos(TAU * remaining * duration / 1000.0), 2)
			clock_layer.draw_arc(seat_at + Design.AVATAR_OFFSET, Design.TURN_RING_RADIUS + pulse * 4,
				0, TAU, 64, Color(color, 0.48 * pulse), 5, true)
		clock_layer.draw_arc(seat_at + Design.AVATAR_OFFSET, Design.TURN_RING_RADIUS,
			0, TAU, 64, Emerald.bg, 5, true)
		clock_layer.draw_arc(seat_at + Design.AVATAR_OFFSET, Design.TURN_RING_RADIUS,
			-PI / 2, TAU * remaining - PI / 2, 64, color, 3 + 2 * pulse, true)
		if not lobby.reduced_motion:
			next_clock_draw = mini(next_clock_draw, match_menu.now() + 80)
	if yours and _your_turn():
		if dragging or buttons.UNDO.visible or not online_status.is_empty():
			return
		Terrace.turn_timer(self, seconds)
	else:
		var at: Vector2 = LAYOUT.rival_profile
		if state is OnlineMatch:
			at = _online_seat_origin((state as OnlineMatch).active_seat)
		var center := at + Vector2(45, -10)
		clock_layer.draw_circle(center, 14, Emerald.bg, true, -1, true)
		_clock_label(str(seconds), center + Vector2(0, 5), 13, Color.WHITE)

func _sound_label() -> String:
	return "SOUND_OFF" if AudioServer.is_bus_mute(0) else "SOUND_ON"

func _toggle_sound() -> void:
	AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
	lobby.save_preferences()
	lobby._tap_feedback()
	_sync_buttons()

func _confirm_exit() -> void:
	if back_at_result or (state is OnlineMatch and ((state as OnlineMatch).is_watching() or (state as OnlineMatch).match_id.is_empty()
			or state.phase == Phase.COMPLETE)):
		_reset()
		return
	match_menu.confirm_exit(self)

func _leave_table() -> void:
	if state is OnlineMatch and online.active and state.phase != Phase.COMPLETE \
			and not (state as OnlineMatch).is_watching() and not (state as OnlineMatch).match_id.is_empty():
		if online.send_command(state, "leave"):
			return
	_reset()

func _google_sign_in() -> void:
	google_prompt_pending = true
	GuestIdentity.continue_with_google()

func _show_google_status(status: String) -> void:
	google_prompt_pending = false
	if status == "google_cancelled":
		lobby.settings_page._status("GOOGLE_CANCELLED")
		return
	if status == "google_conflict":
		dialog.present(tr("ACCOUNT"), tr("GOOGLE_CONFLICT"), dialog.ACCOUNT, true, true)
		dialog.cancel_action = GuestIdentity.resolve_google_conflict.bind(false)
		dialog.add_action(tr("CANCEL"), dialog.BACK, dialog.cancel_action)
		dialog.add_action(tr("GOOGLE_SWITCH"), dialog.ACCOUNT, _switch_account, true)
		return
	dialog.present(tr("ACCOUNT"), tr(status.to_upper()), dialog.ACCOUNT, false, true)
	dialog.add_action(tr("CLOSE"), dialog.BACK, Callable(), true)

func _switch_account() -> void:
	google_prompt_pending = true
	GuestIdentity.resolve_google_conflict(true)

func _clear_trial() -> void:
	if remote_ui.trial:
		remote_ui.trial.clear()
		lobby.remote_config = remote_ui.current()
		if lobby.visible and lobby.is_node_ready():
			lobby._render(false)

func _on_account_ready(_uid: String, account_name: String) -> void:
	notice_pending = true
	if remote_ui.trial and remote_ui.trial.account_uid != _uid:
		_clear_trial()
	if lobby._profile_uid != _uid:
		cup_alert = ""
		cup_announced = ""
	lobby.identity_changed(account_name)
	if google_prompt_pending and GuestIdentity.provider == "google":
		google_prompt_pending = false
		if state.phase == Phase.READY and not lobby.settings_page.opened:
			lobby._show_page("account")

func _sync_hud_icon(button: Button, key: String) -> void:
	var icon := "MUTE" if key == "SOUND" and AudioServer.is_bus_mute(0) else key
	var texture: Texture2D = Craft.ICONS[icon]
	if key == "EXIT":
		texture = lobby._glyph(lobby.Glyph.BACK)
	# The SVGs include padding around their visible glyphs.
	Craft.set_tool_icon(button, texture, Design.SHELL_ICON_SIZE if key == "EXIT" else 38)

func _draw_discard() -> void:
	var count := (state as OnlineMatch).remote_discard if state is OnlineMatch else state.discard.size()
	for motion in online_flights.values():
		if motion.has("sweep") and not motion.pickup:
			count -= 1
	Terrace.discard(self, Design.DISCARD_AT + Vector2(side_space, 0), count)

func _stock_at() -> Vector2:
	return LAYOUT.stock - Vector2(side_space, 0)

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
	var now := match_menu.now()
	for motion in online_flights.values():
		if motion.has("recipient") and (opening_frame >= 0 or motion.start > now):
			count += 1
	var at := _stock_at()
	if count > 0:
		Terrace.pile_count(self, at, count)
	if count == 0:
		draw_style_box(Deck.box(Design.PAPER, 10), Rect2(at - Vector2(23, 25), Vector2(46, 50)))
		Deck.draw_suit(self, trump.right(1), at, 34, Design.RED_CARD if trump.right(1) in ["♥", "♦"] else PALETTE.ink)
	elif count == 1 and (state is OnlineMatch or state is Podkidnoy):
		Deck.draw_card(self, trump, at, Design.VELVET_STOCK_ANGLE, Design.VELVET_STOCK_SCALE)
	else:
		Deck.draw_stock(self, trump, at, Design.VELVET_STOCK_ANGLE, Design.VELVET_STOCK_SCALE)

func _action_center(height: float) -> Vector2:
	var center := Design.TURN_ACTION.get_center() + Vector2(0, extra_height * 0.48)
	var count := _display_center().size()
	if count > 6:
		# Keep the action below the second row of covered cards on short screens.
		var bottom := _table_position(7, count).y + Deck.SIZE.y * _played_card_scale(count) / 2
		center.y = maxf(center.y, bottom + Design.ACTION_GAP + height / 2)
	return center

func _phase_at() -> Vector2:
	return LAYOUT.phase + Vector2(0, extra_height * 0.48 + 12 * (1.0 - smoothstep(0.0, 1.0, phase_mix)))

func _draw_turn_message(layer: Node2D, text: String) -> void:
	if _live_table() or not (buttons.PASS.visible or buttons.TAKE.visible or buttons.UNDO.visible):
		Terrace.message(layer, _phase_at(), text)
		return
	var left := _local_origin().x + Design.ONLINE_SEAT_SIZE.x / 2 + Design.ACTION_GAP
	var right := Design.WIDTH + side_space - Design.LOBBY_GAP
	var point := Design.SHELL_META_SIZE
	var height := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, right - left, point).y
	var baseline := Design.TOOLBAR_Y + extra_height - height / 2 + font.get_ascent(point)
	layer.draw_multiline_string(font, Vector2(left, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, right - left, point, -1, Emerald.text)

func _draw_center(cards: Array[String]) -> void:
	var phase := state.phase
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
		_draw_turn_message(center_layer, title)
	var options := _cover_options(held) if dragging else []
	var hover := _hover_attack() if not options.is_empty() else ""
	for i in cards.size():
		var card := cards[i]
		if not card.is_empty() and flying_card != card and not online_flights.has(card):
			var focus := card == hover and card in options
			var highlight := Color(Emerald.gold, 1.0 if focus else 0.56) if card in options else Color.TRANSPARENT
			Deck.draw_card(center_layer, card, _table_position(i, cards.size()), -0.06 if i % 2 == 0 else 0.07, _played_card_scale(cards.size()), highlight, 0.4 if focus else 0.0)

# Spread only the painted cards. Keep hit testing in the original positions
# so the next card does not move away from a finger scanning the fan.
func _scan_offset(index: int, focus: int) -> float:
	if focus < 0 or state.hand.size() < Design.DENSE_HAND or index == focus:
		return 0.0
	var distance := index - focus
	var beyond := state.hand.size() - 1 - focus if distance > 0 else focus
	var weight := 1.0 - float(absi(distance) - 1) / maxi(1, beyond - 1)
	return signf(distance) * weight * minf(Design.HAND_SCAN_LIFT, beyond * Design.ACTION_GAP) * selected_mix

func _draw_hand() -> void:
	if state is OnlineMatch and (state as OnlineMatch).seat < 0:
		return
	var phase := state.phase
	var card_count := state.hand.size()
	var focus := state.hand.find(selected) if scanning else -1
	if not hint_override.is_empty():
		_draw_turn_message(hand_layer, tr(hint_override))
	for i in card_count:
		var card := state.hand[i]
		if card == selected or card == flying_card or online_flights.has(card):
			continue
		var pose := _hand_pose(i, card)
		var origin := pose.origin
		origin.x += _scan_offset(i, focus)
		if state is OnlineMatch and (state as OnlineMatch).queued(card):
			continue
		if phase == Phase.DEALING and not state is Podkidnoy and not lobby.reduced_motion:
			var progress := clampf(deal_progress * 1.8 - i * 0.65 / card_count, 0.0, 1.0)
			origin = _stock_at().lerp(origin, ease(progress, 0.5))
		var pickup_index := i - (card_count - pickup_origin.size())
		var card_scale := _hand_scale()
		if pickup_index >= 0:
			var progress := ease(pickup_progress, 0.55)
			origin = pickup_origin[pickup_index].lerp(origin, progress)
			card_scale = lerpf(_played_card_scale(), card_scale, progress)
		Deck.draw_card(hand_layer, card, origin, pose.get_rotation(), card_scale,
			Color(Emerald.gold, 0.96) if lift_targets.get(card, 0.0) > 0 else Color.TRANSPARENT,
			0.0, card_count >= Design.DENSE_HAND)

func _draw_drag() -> void:
	if state is OnlineMatch and (state as OnlineMatch).seat < 0:
		return
	if not selected.is_empty() and selected != flying_card:
		var pose := _hand_pose(state.hand.find(selected), selected)
		var legal: bool = lift_targets.get(selected, 0.0) > 0
		var tilt := clampf((pointer.x - pointer_start.x) / Design.WIDTH, -Design.HAND_TILT, Design.HAND_TILT)
		var lift := clampf(pointer.distance_to(pointer_start) / Deck.SIZE.y, 0.0, 1.0) if dragging else 0.0
		if scanning and not held.is_empty():
			lift = selected_mix
			if state.hand.size() >= Design.DENSE_HAND:
				pose.origin.y -= Design.HAND_SCAN_LIFT * selected_mix
				var half := Deck.SIZE.x * _hand_scale() * Design.DRAG_SCALE * 0.5
				pose.origin.x = clampf(pose.origin.x, half - side_space, Design.WIDTH + side_space - half)
		Deck.draw_card(drag_layer, selected, _drag_at() if dragging else pose.origin,
			tilt if dragging else pose.get_rotation(), _hand_scale() * lerpf(1.0, Design.DRAG_SCALE, lift),
			Emerald.gold if legal else Emerald.edge, lift)
	if not flying_card.is_empty():
		Deck.draw_card(drag_layer, flying_card, flight, 0.0, flight_scale)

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
		if dialog.closing:
			await dialog.dismissed
		if not _expect(not dialog.visible and not lobby.visible, "Cancel must stay at the table"):
			return
		if not _expect(not buttons.has("RULES") and not buttons.has("MENU_SHORT"), "Unexpected match menu"):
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
	# Let the restart effects finish before tearing down the test audio server.
	for effect: AudioStreamPlayer in [lobby.feedback.card, lobby.feedback.turn]:
		if effect.playing:
			await effect.finished
	print("PAQON: attack, beat, take, invalid moves and restart passed; turn expiry passed")
	get_tree().quit()

func _verify_match_controls() -> bool:
	var stake := LobbyShell.BetStepper.new()
	add_child(stake)
	stake.set_state(0, 1000)
	for expected in [100, 500, 1000]:
		stake.plus.pressed.emit()
		if not _expect(stake.value == expected, "Small table tiers"):
			return false
	var limit_ok := stake.value == 1000 and stake.plus.disabled
	stake.set_state(1000000, 10000000)
	stake.plus.pressed.emit()
	limit_ok = limit_ok and stake.value == 10000000 and stake.plus.disabled
	stake.minus.pressed.emit()
	stake.queue_free()
	if not _expect(limit_ok and stake.value == 1000000, "Stake tiers and balance limit"):
		return false
	if not _expect(result_modal.replay.glyph.texture != null and Craft.ICONS.EXIT != null,
			"Result actions keep icons after initialization"):
		return false
	chat.muted = false
	chat.next_send = Time.get_ticks_msec() + chat.SEND_INTERVAL_MS
	chat.open()
	if not _expect(chat.choices.size() == 20 and chat.choices[0].disabled, "Reaction cooldown"):
		return false
	MemberStyle.update({"vip": true, "server_time": 10, "vip_until": 70})
	chat.show_pack("vip")
	var vip_ok := chat.choices.size() == 4 and chat.choices[0].disabled
	MemberStyle.update({"vip": true, "server_time": 70, "vip_until": 70})
	chat.show_pack("vip")
	if not _expect(vip_ok and chat.pack == "favorites" and not chat.R.allowed("star"), "VIP expiry"):
		return false
	chat.next_send = 0
	chat.muted = true
	chat.clear_chat()
	chat.display(0, "laugh", true)
	if not _expect(chat.bubbles.is_empty(), "Muted reactions"):
		return false
	chat.muted = false
	chat.open()
	var ready := not chat.choices[0].disabled
	chat.clear_chat()
	return _expect(ready, "Reactions enabled after unmuting")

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
	transfer.opponent_transfer("9♦", Podkidnoy.PLAYER)
	if not _expect(transfer.center == ["9♥", "", "9♦"]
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
			and pickup.finish_round(Podkidnoy.BOT)
			and pickup.hand.has("6♣") and pickup.hand.has("6♦")
			and pickup.stock.is_empty() and pickup.opponent == ["2♣"], "Bot throw-in after pickup"):
		return false
	var draw := Podkidnoy.new()
	draw.stock.clear()
	draw.hand.clear()
	draw.opponent.clear()
	draw.center.assign(["6♣", "7♣"])
	draw.attacker = Podkidnoy.PLAYER
	if not _expect(draw.finish_round(Podkidnoy.PLAYER) and draw.winner == Podkidnoy.DRAW,
			"Offline final covered cards draw"):
		return false
	return true

func _start_preview(mode: String) -> void:
	lobby.hide()
	preview = mode
	props.reroll()
	var game := Podkidnoy.new()
	game.trump = Scenario.TRUMP
	game.round_limit = Podkidnoy.HAND_SIZE
	game.turn_seconds = _turn_limit_ms() / 1000
	state = game
	state.deal(mode == "full", 2)
	deal_progress = 1.0
	state.phase = Phase.ATTACK
	if mode == "attack":
		state.play(Scenario.ATTACK_CARD)
		state.cover_attack()
		state.phase = Phase.ATTACK
	elif mode == "defend":
		game.attacker = Podkidnoy.BOT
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
	if game.should_close_round():
		_sync_match_turn()
	else:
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
