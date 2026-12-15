extends RefCounted

enum Phase { READY, DEALING, ATTACK, RIVAL, DEFEND, TAKE, COMPLETE }
const ATTACK_CARD := "6♣"
const DEFENSE_CARD := "7♥"
const SHORT_HAND: Array[String] = ["6♣", "9♠", "7♥", "Q♦", "K♣", "A♠"]
const EXTRA_CARDS: Array[String] = ["8♦", "10♣", "J♠", "8♥", "Q♣", "A♦"]
const TRUMP := "9♦"
const RIVAL_ATTACK := "6♥"
const RIVAL_LAST := "J♦"
const RIVAL_COVER := "8♣"
const RANKS := ["6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const SUITS := ["♣", "♠", "♥", "♦"]
const RIVAL_HAND: Array[String] = [RIVAL_COVER, RIVAL_ATTACK, RIVAL_LAST, "10♠", "Q♥", "K♦"]

var phase := Phase.READY
var pending_hand_index := -1
var pending_phase := Phase.READY
var hand: Array[String] = []
var center: Array[String] = []
var stock: Array[String] = []
var opponent: Array[String] = []
var side_hands: Array[Array] = []
var discard: Array[String] = []
var draw_count: int:
	get:
		return 36 if phase == Phase.READY else stock.size()
var rival_count: int:
	get:
		return opponent.size()

func reset() -> void:
	phase = Phase.READY
	pending_hand_index = -1
	hand.clear()
	center.clear()
	stock.clear()
	opponent.clear()
	side_hands.clear()
	discard.clear()

func deal(dense: bool, seats: int) -> void:
	hand.assign(SHORT_HAND)
	if dense:
		hand.append_array(EXTRA_CARDS)
	opponent.assign(RIVAL_HAND)
	for suit in SUITS:
		for rank in RANKS:
			var card: String = rank + suit
			if card != TRUMP and card not in hand and card not in opponent:
				stock.append(card)
	if seats == 4:
		side_hands = [stock.slice(0, 6), stock.slice(6, 12)]
		stock = stock.slice(12)
	stock.append(TRUMP)
	phase = Phase.DEALING

func can_play(card: String) -> bool:
	if not hand.has(card):
		return false
	if phase == Phase.ATTACK:
		return center.is_empty() and card == ATTACK_CARD
	return phase == Phase.DEFEND and card == DEFENSE_CARD

func play(card: String) -> bool:
	if not can_play(card):
		return false
	pending_hand_index = hand.find(card)
	pending_phase = phase
	hand.remove_at(pending_hand_index)
	center.append(card)
	phase = Phase.RIVAL
	return true

func undo_play() -> String:
	if phase != Phase.RIVAL or pending_hand_index < 0:
		return ""
	var card: String = center.pop_back()
	hand.insert(pending_hand_index, card)
	pending_hand_index = -1
	phase = pending_phase
	return card

func cover_attack() -> void:
	pending_hand_index = -1
	opponent.erase(RIVAL_COVER)
	center.append(RIVAL_COVER)

func rival_attack(card: String) -> void:
	pending_hand_index = -1
	discard.append_array(center)
	center.assign([card])
	opponent.erase(card)

func take() -> void:
	if phase in [Phase.DEFEND, Phase.TAKE]:
		hand.append_array(center)
		center.clear()
		phase = Phase.COMPLETE
