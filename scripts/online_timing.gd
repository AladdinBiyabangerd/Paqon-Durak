extends RefCounted

# Monotonic timestamps only. A reconnect requests authoritative state, never
# repeats a move or an entry charge whose outcome is unknown.
const PING_INTERVAL := 3000
const PONG_TIMEOUT := 4000
const MOVE_TIMEOUT := 2500
const START_TIMEOUT := 5000

var rtt_ms := 0
var last_move_ms := 0
var next_ping := 0
var ping_sent := -1
var command_sent := -1
var command_until := 0
var command_revision := -1

func reset() -> void:
	next_ping = 0
	ping_sent = -1
	rtt_ms = 0
	last_move_ms = 0
	clear_command()

func clear_command() -> void:
	command_sent = -1
	command_until = 0
	command_revision = -1

func track(now: int, revision: int = -1) -> void:
	command_sent = now
	command_revision = revision
	command_until = now + (START_TIMEOUT if revision < 0 else MOVE_TIMEOUT)

func acknowledge(now: int, revision: int) -> bool:
	if command_sent >= 0 and command_revision >= 0:
		if revision <= command_revision:
			return false
		last_move_ms = now - command_sent
	clear_command()
	return true

func ping_due(now: int) -> bool:
	return next_ping > 0 and now >= next_ping and ping_sent < 0

func accept_pong(now: int, code: String) -> void:
	if ping_sent < 0 or code != str(ping_sent):
		return
	var sample := now - ping_sent
	rtt_ms = sample if rtt_ms == 0 else roundi(lerpf(rtt_ms, sample, 0.25))
	ping_sent = -1
	next_ping = now + PING_INTERVAL

func expired(now: int) -> bool:
	return (command_until > 0 and now >= command_until) or (
		ping_sent >= 0 and now - ping_sent >= PONG_TIMEOUT)
