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
var collecting := false
var winner := -1

func start(deck_size: int, random: RandomNumberGenerator) -> void:
	reset()
	winner = -1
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
	round_limit = mini(HAND_SIZE, cards_at(1 - attacker).size())
	collecting = false
	phase = Phase.DEALING

func cards_at(seat: int) -> Array[String]:
	return hand if seat == PLAYER else opponent

func suit_of(card: String) -> String:
	return card.right(1)

func rank_value(card: String) -> int:
	return FULL_RANKS.find(card.left(-1))

func active_seat() -> int:
	return 1 - attacker if defending() else attacker

func defending() -> bool:
	return not collecting and center.size() % 2 == 1

func can_pass_round(seat: int) -> bool:
	return winner == -1 and seat == attacker and not center.is_empty() and not defending()

func can_take_round(seat: int) -> bool:
	return winner == -1 and defending() and seat == 1 - attacker

func turn_phase() -> int:
	if winner != -1:
		return Phase.COMPLETE
	if active_seat() == BOT:
		return Phase.RIVAL
	return Phase.DEFEND if defending() else Phase.ATTACK

func can_play(card: String) -> bool:
	return phase in [Phase.ATTACK, Phase.DEFEND] and legal(card, PLAYER)

func legal(card: String, seat: int) -> bool:
	if winner != -1 or seat != active_seat() or not cards_at(seat).has(card):
		return false
	if defending():
		var attack: String = center.back()
		if suit_of(card) == suit_of(attack):
			return rank_value(card) > rank_value(attack)
		return suit_of(card) == suit_of(trump)
	if center.size() / 2 >= round_limit:
		return false
	if center.is_empty():
		return true
	for shown in center:
		if not shown.is_empty() and rank_value(card) == rank_value(shown):
			return true
	return false

func play(card: String) -> bool:
	if not can_play(card):
		return false
	pending_phase = phase
	pending_hand_index = hand.find(card)
	_place(card, PLAYER)
	phase = Phase.RIVAL
	return true

func undo_play() -> String:
	if pending_hand_index < 0 or phase != Phase.RIVAL:
		return ""
	if collecting:
		center.pop_back()
	return super.undo_play()

func _place(card: String, seat: int) -> void:
	cards_at(seat).erase(card)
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

func play_bot(card: String) -> bool:
	if not legal(card, BOT):
		return false
	_place(card, BOT)
	return true

func take_round(seat: int) -> bool:
	if not can_take_round(seat):
		return false
	collecting = true
	center.append("")
	return true

func pass_round(seat: int) -> bool:
	if not can_pass_round(seat):
		return false
	for card in center:
		if not card.is_empty():
			if collecting:
				cards_at(1 - attacker).append(card)
			else:
				discard.append(card)
	center.clear()
	for seat_to_draw in [attacker, 1 - attacker]:
		var cards := cards_at(seat_to_draw)
		while cards.size() < HAND_SIZE and not stock.is_empty():
			cards.append(stock.pop_front())
	if stock.is_empty() and (hand.is_empty() or opponent.is_empty()):
		winner = DRAW if hand.is_empty() and opponent.is_empty() else (PLAYER if hand.is_empty() else BOT)
	if not collecting:
		attacker = 1 - attacker
	collecting = false
	round_limit = mini(HAND_SIZE, cards_at(1 - attacker).size())
	return true
