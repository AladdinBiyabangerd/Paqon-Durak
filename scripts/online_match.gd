extends "res://scripts/scenario.gd"

var rematch_id := ""
var auto_fill := false
var entry_failed := false
var rematch_ready := false
var chat_enabled := false
var seat := 0
var seats: Array = []
var sources: Array = []
var transfers: Array = []
var entry := 0
var net_win := 0
var mode := ""
var active_seat := -1
var loser := -1
var server_time_ms := 0
var received_ms := 0
var match_id := ""
var revision := 0
var trump := ""
var legal: Array[String] = []
var can_pass := false
var can_take := false
var result := ""
var result_kind := ""
var remote_stock := 0
var remote_discard := 0
var attack_limit := 6
var remote_rival := 0
var covers: Dictionary = {}

func cover_targets(card: String) -> Array:
	if covers.has(card):
		return covers[card]
	if phase == Phase.DEFEND and card in legal:
		for i in range(0, center.size(), 2):
			if i + 1 == center.size() or center[i + 1].is_empty():
				return [center[i]]
	return []

var moves: Array[Dictionary] = []

func queue_card(card: String, transfer: bool, origin: Vector2, target := "") -> bool:
	if phase not in [Phase.ATTACK, Phase.RIVAL, Phase.DEFEND] or card not in hand or queued(card):
		return false
	if phase != Phase.DEFEND and (center.size() + 1) / 2 + moves.size() >= attack_limit:
		return false
	var follow: bool = not moves.is_empty() and not moves.front().defense and not transfer
	var same_rank := follow and card.left(-1) == str(moves.front().card).left(-1)
	if follow and center.is_empty() and not same_rank:
		return false
	if transfer and (phase != Phase.DEFEND or card not in transfers):
		return false
	if not target.is_empty():
		if transfer or phase != Phase.DEFEND or target not in cover_targets(card) or moves.any(func(m): return m.target == target):
			return false
	elif not transfer and card not in legal and not same_rank:
		return false
	moves.append({"card": card, "target": target, "transfer": transfer, "origin": origin, "defense": phase == Phase.DEFEND})
	return true

func queued(card: String) -> bool:
	return moves.any(func(move): return move.card == card)

func _refresh_moves() -> void:
	while not moves.is_empty():
		var move: Dictionary = moves.front()
		if move.card in hand:
			var valid: bool = move.card in (transfers if move.transfer else legal)
			if not move.target.is_empty():
				valid = move.target in cover_targets(move.card)
			if move.defense != (phase == Phase.DEFEND) or not valid:
				moves.clear()
			return
		moves.pop_front()

func table_full() -> bool:
	return not seats.is_empty() and not seats.any(func(player): return player.role == "empty")

func chat_match_id() -> String:
	return match_id if rematch_id.is_empty() else rematch_id

func apply_rematch(view: Dictionary) -> void:
	chat_enabled = view.get("chat", false)
	rematch_id = view.match_id
	auto_fill = view.get("auto_fill", false)
	seat = int(view.seat)
	seats = view.seats
	entry = int(view.options.entry)
	mode = view.options.mode
	entry_failed = view.get("entry_failed", false)
	rematch_ready = seats[seat].role == "ready"
	phase = Phase.RIVAL

func apply_snapshot(view: Dictionary) -> void:
	rematch_id = ""
	rematch_ready = false
	entry_failed = false
	if match_id != view.match_id or (not center.is_empty() and (view.center.is_empty() or view.center[0] != center[0])):
		moves.clear()
	server_time_ms = int(view.get("server_time_ms", Time.get_unix_time_from_system() * 1000.0))
	received_ms = Time.get_ticks_msec()
	seat = int(view.get("seat", 0))
	chat_enabled = view.get("chat", false) and seat >= 0
	seats = view.get("seats", [])
	sources = view.get("center_sources", [])
	covers = view.get("covers", {})
	transfers = view.get("transfer_legal", [])
	entry = int(view.get("entry", 0))
	mode = view.get("mode", "")
	active_seat = int(view.get("active_seat", -1))
	loser = int(view.get("loser_seat", -1))
	match_id = view.match_id
	revision = int(view.revision)
	hand.assign(view.hand)
	center.assign(view.center)
	legal.assign(view.legal)
	trump = view.trump
	can_pass = view.can_pass
	can_take = view.can_take
	result = view.get("result", "")
	net_win = int(view.get("net_win", 0)) if result == "win" and seat >= 0 else 0
	result_kind = view.get("result_kind", "")
	remote_stock = int(view.stock_count)
	remote_discard = int(view.discard_count)
	attack_limit = int(view.get("attack_limit", 6))
	remote_rival = int(view.opponent_count)
	phase = {
		"attack": Phase.ATTACK, "defend": Phase.DEFEND,
		"rival": Phase.RIVAL, "complete": Phase.COMPLETE
	}.get(view.phase, Phase.RIVAL)
	_refresh_moves()

func can_play(card: String) -> bool:
	return not queued(card) and (card in legal or (phase == Phase.DEFEND and (card in transfers or covers.has(card))))

func is_watching() -> bool:
	return seat < 0 or (phase != Phase.COMPLETE and seat < seats.size() and seats[seat].role == "finished")

func in_play() -> bool:
	return rematch_id.is_empty() and not seats.is_empty() and phase in [Phase.ATTACK, Phase.DEFEND, Phase.RIVAL]

func picking_up() -> bool:
	# Covers may arrive out of order. A gap means pickup only after the turn
	# has left the defender and the table still has an unanswered card.
	return "" in center and active_seat >= 0 and active_seat < seats.size() and seats[active_seat].role != "defender"

func decision_label() -> String:
	return "PASS" if picking_up() else "MATCH_DONE"

func attacking_seat() -> int:
	if not in_play() or active_seat < 0 or active_seat >= seats.size():
		return -1
	if seats[active_seat].role != "defender":
		return active_seat
	# A different player may have thrown the latest still-uncovered card.
	for slot in range((center.size() - 1) & ~1, -1, -2):
		if slot < sources.size() and (slot + 1 >= center.size() or center[slot + 1].is_empty()):
			var source := int(sources[slot])
			if source >= 0 and source < seats.size() and source != active_seat:
				return source
	for view in seats:
		if view.role == "attacker":
			return int(view.seat)
	return -1
