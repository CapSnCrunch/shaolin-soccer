extends Node

# Only the host runs match rules. Clients send controls and receive presentation state.
const PORT := 24711
const ACTIONS := ["", "kick", "header", "flip", "save", "jump", "dash", "roll","spiral","grip","trap","launch","spin","sky","knocked","flurry","dive","hop","tumble","down","rise","air_kick"]
const BUTTONS := ["shoot", "pass", "power", "switch", "jump", "burst", "charge_start", "cancel"]
const STRIDE := 12
var local_id := 1
var status := "SOLO"
var online := false
var sim
var commands := {}
var last_input := {}
var snapshot_timer := 0.0


func configure(match_state) -> void:
	sim = match_state
	var args := OS.get_cmdline_user_args()
	var host := "--host" in args
	var address := ""
	for arg in args:
		if arg.begins_with("--join="):
			address = arg.trim_prefix("--join=")
	if not host and address.is_empty():
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, 1) if host else peer.create_client(address, PORT)
	if err != OK:
		status = "LAN unavailable • SOLO"
		return
	if host:
		multiplayer.peer_connected.connect(_joined)
		multiplayer.peer_disconnected.connect(_left)
		status = "HOST • 1/2"
	else:
		multiplayer.connection_failed.connect(_offline)
		multiplayer.server_disconnected.connect(_offline)
		status = "Connecting…"
	multiplayer.multiplayer_peer = peer
	online = true


func _offline() -> void:
	online = false
	var current = sim.selected.get(local_id, 10)
	local_id = 1
	sim.selected = {1: current}
	status = "Disconnected • SOLO"
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _joined(id: int) -> void:
	if sim.selected.size()>=2: return
	sim.selected[id] = 21 if sim.selected[1]<11 else 10
	commands[id] = {}
	status = "HOST • 2/2"


func _left(id: int) -> void:
	sim.selected.erase(id)
	commands.erase(id)
	last_input.erase(id)
	status = "HOST • %d/2" % sim.selected.size()


func restart() -> void:
	if online and not multiplayer.is_server():
		return
	# Keep connected seats and keeper selection.
	sim.score = [0, 0]
	sim.clock = 180.0
	sim.pause_time = 0.0
	sim.banner = ""
	sim.kickoff(0)


func tick(dt: float, cmd: Dictionary) -> void:
	if online and not multiplayer.is_server():
		if local_id != 1:
			_motion.rpc_id(1, cmd.get("move", Vector2.ZERO), cmd.get("sprint", false), cmd.get("facing", Vector2.ZERO), cmd.get("arc",0.0))
			for i in BUTTONS.size():
				if cmd.get(BUTTONS[i], false):
					_press.rpc_id(1, i)
		return
	commands[1] = cmd
	sim.step(dt, commands)
	if not online:
		return
	for id in last_input:
		var c: Dictionary = commands[id]
		for key in BUTTONS:
			c.erase(key)
		if Time.get_ticks_msec() - last_input[id] > 300:
			c.clear()
	snapshot_timer -= dt
	if snapshot_timer <= 0 and commands.size() > 1:
		snapshot_timer += 1.0 / 30.0
		_broadcast()
	elif commands.size() == 1:
		snapshot_timer = 0.0


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _motion(move: Vector2, sprint: bool, facing: Vector2, arc: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and commands.has(id) and move.is_finite() and facing.is_finite():
		commands[id].facing = facing.normalized()
		commands[id].arc=clampf(arc,-1,1) if is_finite(arc) else 0.
		commands[id].move = move.limit_length()
		commands[id].sprint = sprint
		last_input[id] = Time.get_ticks_msec()


@rpc("any_peer", "call_remote", "reliable")
func _press(button: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and commands.has(id) and button >= 0 and button < BUTTONS.size():
		commands[id][BUTTONS[button]] = true
		last_input[id] = Time.get_ticks_msec()


func _broadcast() -> void:
	# Pack all players into 1056 bytes rather than serializing 22 dictionaries.
	var rows := PackedFloat32Array()
	for a in sim.p:
		rows.append_array(PackedFloat32Array([a.pos.x, a.pos.y, a.dir.x, a.dir.y,
				a.speed, a.cd, ACTIONS.find(a.action), a.time, a.guard, a.air, a.duration, int(a.hang)]))
	var game := [sim.score, sim.clock, sim.ball, sim.height, sim.velocity, sim.owner,
			sim.last, sim.banner, sim.charge, sim.fast_hands, sim.pause_time, sim.threat, sim.torso_keeper, sim.acceleration, sim.cannon, sim.lift]
	var bursts=[]
	for i in 22:
		if sim.p[i].burst_cd>0: bursts.append([i,sim.p[i].burst_cd,sim.p[i].burst])
	game.append(bursts)
	game.append(sim.impact)
	game.append(sim.p[sim.owner].windup if sim.owner>=0 else 0.)
	game.append([sim.board_count,sim.board_point,sim.board_direction])
	for k in [0,11]: game.append([sim.p[k].torn,sim.p[k].tear_age,sim.p[k].health])
	for id in sim.selected:
		if id != 1:
			var controlled=sim.p[sim.selected[id]]
			_snapshot.rpc_id(id, rows, game, sim.selected[id], sim.selected.size(),controlled.stamina,controlled.health,controlled.assist)


@rpc("authority", "call_remote", "unreliable_ordered")
func _snapshot(rows: PackedFloat32Array, game: Array, slot: int, count: int, stamina: float, health: float, assist: float) -> void:
	sim.p[slot].stamina=stamina
	sim.p[slot].health=health
	sim.p[slot].assist=assist
	sim.board_count=game[19][0]
	sim.board_point=game[19][1]
	sim.board_direction=game[19][2]
	for side in 2:
		sim.p[side*11].torn=game[20+side][0]
		sim.p[side*11].tear_age=game[20+side][1]
		sim.p[side*11].health=game[20+side][2]
	local_id = multiplayer.get_unique_id()
	status = "LAN • %d/2" % count
	sim.selected = {local_id: slot}
	sim.score = game[0]
	sim.clock = game[1]
	sim.ball = game[2]
	sim.height = game[3]
	sim.velocity = game[4]
	sim.owner = game[5]
	sim.last = game[6]
	sim.banner = game[7]
	sim.charge = game[8]
	sim.fast_hands = game[9]
	sim.pause_time = game[10]
	sim.threat = game[11]
	sim.torso_keeper = game[12]
	sim.acceleration = game[13]
	sim.cannon = game[14]
	sim.lift = game[15]
	sim.impact=game[17]
	for i in sim.p.size():
		var a = sim.p[i]
		var j: int = i * STRIDE
		a.pos = Vector2(rows[j], rows[j + 1])
		a.dir = Vector2(rows[j + 2], rows[j + 3])
		a.speed = rows[j + 4]
		a.cd = rows[j + 5]
		a.action = ACTIONS[int(rows[j + 6])]
		a.time = rows[j + 7]
		a.guard = rows[j + 8]
		a.air = rows[j + 9]
		a.duration = rows[j + 10]
		a.hang = rows[j + 11] > 0.5
		a.windup=game[18] if i==sim.owner else 0.
		a.burst_cd=0.
		a.burst=0.
	for state in game[16]:
		sim.p[state[0]].burst_cd=state[1]
		sim.p[state[0]].burst=state[2]
