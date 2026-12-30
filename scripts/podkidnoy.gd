extends "res://scripts/scenario.gd"

const PLAYER := 0
const BOT := 1
const DRAW := 2
const HAND_SIZE := 6
const FULL_RANKS := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const DECK_SIZES := [24, 36, 52]

var trump := ""
var attacker := PLAYER
var round_limit := 0
var pending_slot := -1
var collecting := false
var winner := -1
var transfer_mode := false
var collecting_defender := -1
var turn_seconds := 18

func start(deck_size: int, random: RandomNumberGenerator) -> void:
	start_with_options(deck_size, "podkidnoy", 18, random)

func start_with_options(deck_size: int, mode: String, seconds: int, random: RandomNumberGenerator) -> void:
	reset()
	winner = -1
	transfer_mode = mode == "perevodnoy"
	turn_seconds = 12 if seconds == 12 else 18
	assert(deck_size in DECK_SIZES)
	for suit in SUITS:
		for rank in FULL_RANKS.slice(FULL_RANKS.size() - deck_size / SUITS.size()):
			stock.append(rank + suit)
	for index in range(stock.size() - 1, 0, -1):
		var other := random.randi_range(0, index)
		var card := stock[index]
		stock[index] = stock[other]
		stock[other] = card
	trump = stock.back()
	for _index in HAND_SIZE:
		hand.append(stock.pop_front())
		opponent.append(stock.pop_front())
	attacker = random.randi_range(PLAYER, BOT)
	var lowest := FULL_RANKS.size()
	for seat in [PLAYER, BOT]:
		for card in cards_at(seat):
			if suit_of(card) == suit_of(trump) and rank_value(card) < lowest:
				lowest = rank_value(card)
				attacker = seat
	round_limit = _capacity(1 - attacker)
	collecting = false
	phase = Phase.DEALING

func _capacity(defender: int) -> int:
	var maximum := 5 if discard.is_empty() else HAND_SIZE
	return mini(maximum, cards_at(defender).size())

func cards_at(seat: int) -> Array[String]:
	return hand if seat == PLAYER else opponent

func suit_of(card: String) -> String:
	return card.right(1)

func rank_value(card: String) -> int:
	return FULL_RANKS.find(card.left(-1))

func active_seat() -> int:
	return attacker if collecting else (1 - attacker if defending() else attacker)

func defending() -> bool:
	return not collecting and uncovered() >= 0

func turn_limit_ms() -> int:
	# Match the server's defense window, including transfers and extra attacks.
	return (mini(turn_seconds, 14) if defending() else turn_seconds) * 1000

func uncovered() -> int:
	for index in range(0, center.size(), 2):
		if index + 1 == center.size() or center[index + 1].is_empty():
			return index
	return -1

func _can_finish_round() -> bool:
	return winner == -1 and not center.is_empty() and not defending()

func _forced_close() -> bool:
	return (center.size() + 1) / 2 >= round_limit or cards_at(attacker).is_empty() or (
		not collecting and cards_at(1 - attacker).is_empty())

func can_pass_round(seat: int) -> bool:
	return seat == attacker and _can_finish_round() and not _forced_close()

func should_close_round() -> bool:
	return _can_finish_round() and _forced_close()

func can_take_round(seat: int) -> bool:
	return winner == -1 and defending() and seat == 1 - attacker

func can_transfer(card: String, seat: int) -> bool:
	if not transfer_mode or seat != 1 - attacker or not defending() or center.is_empty():
		return false
	if rank_value(card) != rank_value(center[0]) or not cards_at(seat).has(card):
		return false
	for index in range(1, center.size(), 2):
		if not center[index].is_empty():
			return false
	return (center.size() + 3) / 2 <= _capacity(attacker)

func turn_phase() -> int:
	if winner != -1:
		return Phase.COMPLETE
	if active_seat() == BOT:
		return Phase.RIVAL
	return Phase.DEFEND if defending() else Phase.ATTACK

func cover_targets(card: String) -> Array[String]:
	var targets: Array[String] = []
	if attacker == PLAYER or not defending() or card not in hand:
		return targets
	for i in range(0, center.size(), 2):
		if i + 1 < center.size() and not center[i + 1].is_empty():
			continue
		var attack := center[i]
		if suit_of(card) == suit_of(attack):
			if rank_value(card) > rank_value(attack):
				targets.append(attack)
		elif suit_of(card) == suit_of(trump):
			targets.append(attack)
	return targets

func can_play(card: String) -> bool:
	return phase in [Phase.ATTACK, Phase.DEFEND, Phase.RIVAL] and legal(card, PLAYER)

func can_add(seat: int) -> bool:
	return seat == attacker and defending() and (center.size() + 1) / 2 < round_limit

func legal(card: String, seat: int) -> bool:
	if winner != -1 or (seat != active_seat() and not can_add(seat)) or not cards_at(seat).has(card):
		return false
	if defending() and seat != attacker:
		if seat == PLAYER and not cover_targets(card).is_empty():
			return true
		if can_transfer(card, seat):
			return true
		var attack: String = center[uncovered()]
		if suit_of(card) == suit_of(attack):
			return rank_value(card) > rank_value(attack)
		return suit_of(card) == suit_of(trump)
	if (center.size() + 1) / 2 >= round_limit:
		return false
	if center.is_empty():
		return true
	for shown in center:
		if not shown.is_empty() and rank_value(card) == rank_value(shown):
			return true
	return false

func play(card: String) -> bool:
	return play_target(card, "")

func play_target(card: String, target: String) -> bool:
	if not can_play(card):
		return false
	pending_slot = center.size()
	if defending() and attacker != PLAYER:
		var options := cover_targets(card)
		if options.is_empty() or (target != "" and target not in options):
			return false
		pending_slot = center.find(options[0] if target.is_empty() else target) + 1
	elif not target.is_empty():
		return false
	if can_add(PLAYER) and center.size() % 2 == 1:
		pending_slot += 1
	pending_phase = phase
	pending_hand_index = hand.find(card)
	_place(card, PLAYER, pending_slot)
	phase = Phase.RIVAL
	return true

func play_bot_card(card: String) -> bool:
	if not legal(card, BOT):
		return false
	if defending() and can_transfer(card, BOT):
		opponent_transfer(card, BOT)
		return true
	_place(card, BOT)
	return true

func opponent_transfer(card: String, seat: int) -> void:
	cards_at(seat).erase(card)
	if center.size() % 2 == 1:
		center.append("")
	attacker = seat
	round_limit = _capacity(1 - attacker)
	center.append(card)

func undo_play() -> String:
	if pending_hand_index < 0 or phase != Phase.RIVAL:
		return ""
	if collecting:
		center.pop_back()
	if pending_slot < center.size() - 1:
		var card := center[pending_slot]
		center[pending_slot] = ""
		hand.insert(pending_hand_index, card)
		pending_hand_index = -1
		phase = pending_phase
		return card
	return super.undo_play()

func _place(card: String, seat: int, slot := -1) -> void:
	cards_at(seat).erase(card)
	if seat == attacker and defending() and center.size() % 2 == 1:
		center.append("")
	if slot < 0:
		slot = uncovered() + 1
	if seat != attacker and defending() and slot < center.size():
		center[slot] = card
		return
	center.append(card)
	if collecting:
		center.append("")

func choose_bot_card() -> String:
	var best := ""
	var best_value := FULL_RANKS.size() * 2
	for card in opponent:
		if not legal(card, BOT):
			continue
		var value := rank_value(card)
		if suit_of(card) == suit_of(trump):
			value += FULL_RANKS.size()
		if value < best_value:
			best = card
			best_value = value
	return best

func choose_bot_transfer() -> String:
	for card in opponent:
		if can_transfer(card, BOT):
			return card
	return ""

func play_bot(card: String) -> bool:
	if not legal(card, BOT):
		return false
	_place(card, BOT)
	return true

func take_round(seat: int) -> bool:
	if not can_take_round(seat):
		return false
	collecting = true
	collecting_defender = seat
	if center.size() % 2 == 1:
		center.append("")
	return true

func finish_round(seat: int) -> bool:
	if seat != attacker or not _can_finish_round():
		return false
	var defender := collecting_defender if collecting else 1 - attacker
	for card in center:
		if not card.is_empty():
			if collecting:
				cards_at(defender).append(card)
			else:
				discard.append(card)
	center.clear()
	for draw_seat in [attacker, 1 - attacker]:
		var cards := cards_at(draw_seat)
		while cards.size() < HAND_SIZE and not stock.is_empty():
			cards.append(stock.pop_front())
	if stock.is_empty():
		var player_out := hand.is_empty()
		var bot_out := opponent.is_empty()
		if player_out and bot_out:
			winner = DRAW
		elif player_out:
			winner = PLAYER
		elif bot_out:
			winner = BOT
	if not collecting:
		attacker = 1 - attacker
	else:
		attacker = 1 - defender
	collecting = false
	collecting_defender = -1
	round_limit = _capacity(1 - attacker)
	return true
