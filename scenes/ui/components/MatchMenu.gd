extends RefCounted

const Practice = preload("res://scripts/podkidnoy.gd")

var frozen_at := -1
var elapsed_pause := 0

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

func confirm_exit(board) -> void:
	var practice := board.state is Practice
	if practice and frozen_at < 0:
		frozen_at = Time.get_ticks_msec()
		board.get_tree().paused = true
	var dialog = board.dialog
	dialog.present(tr("EXIT"), tr("CUP_NO_REFUND" if board.cup_round > 0 else "SURRENDER_BODY"), dialog.EXIT, false, true)
	if practice:
		dialog.cancel_action = resume.bind(board)
	dialog.add_action(tr("CANCEL"), dialog.BACK, dialog.cancel_action)
	dialog.add_action(tr("EXIT"), dialog.EXIT, board._leave_table, true)
