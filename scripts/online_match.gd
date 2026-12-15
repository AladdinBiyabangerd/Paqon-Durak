extends "res://scripts/scenario.gd"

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
	return phase in [Phase.ATTACK, Phase.DEFEND] and card in legal
