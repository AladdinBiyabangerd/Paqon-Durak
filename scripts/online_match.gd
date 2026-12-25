extends "res://scripts/scenario.gd"

var chat_enabled := false
var seat := 0
var seats: Array = []
var sources: Array = []
var transfers: Array = []
var entry := 0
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
var remote_rival := 0

func apply_snapshot(view: Dictionary) -> void:
	server_time_ms = int(view.get("server_time_ms", Time.get_unix_time_from_system() * 1000.0))
	received_ms = Time.get_ticks_msec()
	seat = int(view.get("seat", 0))
	chat_enabled = view.get("chat", false) and seat >= 0
	seats = view.get("seats", [])
	sources = view.get("center_sources", [])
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
	result_kind = view.get("result_kind", "")
	remote_stock = int(view.stock_count)
	remote_discard = int(view.discard_count)
	remote_rival = int(view.opponent_count)
	phase = {
		"attack": Phase.ATTACK, "defend": Phase.DEFEND,
		"rival": Phase.RIVAL, "complete": Phase.COMPLETE
	}.get(view.phase, Phase.RIVAL)

func can_play(card: String) -> bool:
	return phase in [Phase.ATTACK, Phase.DEFEND] and (card in legal or card in transfers)

func is_watching() -> bool:
	return seat < 0 or (phase != Phase.COMPLETE and seat < seats.size() and seats[seat].role == "finished")
