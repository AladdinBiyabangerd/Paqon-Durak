extends RefCounted

const Craft = preload("res://scripts/table_craft.gd")
const Online = preload("res://scripts/online_match.gd")
const Phase = preload("res://scripts/scenario.gd").Phase
const PAUSE = preload("res://assets/craft/pause.svg")
const MENU = preload("res://assets/craft/match-menu.svg")

var frozen_at := -1
var elapsed_pause := 0
var countdown: Label
var last_second := -1

func update_clock(board) -> void:
	if not is_instance_valid(countdown) or countdown != board.dialog.message_label:
		return
	var seconds := maxi(0, ceili((board.turn_deadline - Time.get_ticks_msec()) / 1000.0))
	if last_second == seconds:
		return
	last_second = seconds
	countdown.text = tr("MATCH_SECONDS") % seconds if seconds > 0 else tr("MATCH_RUNNING")
	countdown.add_theme_color_override("font_color",
		board.Design.E.accent if seconds > 0 and seconds <= 5 else board.Design.E.muted)

# Deal, drag, undo and turn deadlines must all use the same practice clock.
func now() -> int:
	return (frozen_at if frozen_at >= 0 else Time.get_ticks_msec()) - elapsed_pause

func resume(board) -> void:
	if frozen_at >= 0:
		elapsed_pause += Time.get_ticks_msec() - frozen_at
		frozen_at = -1
		board.get_tree().paused = false
		board.clock_layer.queue_redraw()

func reset(board) -> void:
	resume(board)
	elapsed_pause = 0

func open(board) -> void:
	if board.back_at_result or board.state.phase == Phase.COMPLETE:
		board._confirm_exit()
		return
	var remote := board.state is Online
	if not remote and frozen_at < 0:
		frozen_at = Time.get_ticks_msec()
		board.get_tree().paused = true
	var dialog = board.dialog
	dialog.present(tr("MATCH_MENU" if remote else "PAUSE"),
		tr("MATCH_RUNNING" if remote else "PAUSED_INFO"), MENU if remote else PAUSE, true, true)
	if remote:
		countdown = dialog.message_label
		last_second = -1
		update_clock(board)
	dialog.cancel_action = resume.bind(board)
	dialog.add_action(tr("CLOSE" if remote else "RESUME"), board.RULE_PLAY, dialog.cancel_action, true)
	var sound := "MUTE" if AudioServer.is_bus_mute(0) else "SOUND"
	dialog.add_action(tr(board._sound_label()), Craft.ICONS[sound], _sound.bind(board))
	if remote and board.chat.avatar.visible:
		dialog.add_action(tr("REACTIONS"), Craft.ICONS.CHAT, board.chat.open)
	dialog.add_action(tr("RULES"), dialog.RULES, board._show_rules.bind(open.bind(board)))
	dialog.add_action(tr("EXIT"), dialog.EXIT, board._confirm_exit.bind(open.bind(board)))

func _sound(board) -> void:
	board._toggle_sound()
	open(board)
