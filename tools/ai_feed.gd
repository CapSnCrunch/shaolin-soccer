extends SceneTree
## Headless replay export. Use 60 Hz match ticks and sample at 30 fps.
const Sim = preload("res://game/match/simulation.gd")
const FPS = 30
var sim=Sim.new()
var frame=0
var events: FileAccess

func log_event(description):
	events.store_line("%05d   %7.3fs   %6.2f remaining   %s" % [frame,frame/float(FPS),sim.clock,description])

func _initialize():
	if DisplayServer.get_name()!="headless":
		printerr("Run the replay exporter with --headless.")
		quit(1)
		return
	events=FileAccess.open("/tmp/cup_events.txt",FileAccess.WRITE)
	var feed=FileAccess.open("/tmp/cup_feed.json",FileAccess.WRITE)
	if not events or not feed:
		printerr("Could not open replay outputs.")
		quit(1)
		return
	sim.selected.clear()
	var old_owner=-1
	var old_actions=[]
	old_actions.resize(22)
	var previous_score=[0,0]
	log_event("KICKOFF")
	feed.store_string("[")
	while true:
		if frame>0: feed.store_string(",\n")
		if sim.score!=previous_score:
			log_event("GOAL %s, score %s" % [sim.banner,sim.score])
			previous_score=sim.score.duplicate()
		if old_owner!=sim.owner:
			if sim.owner>=0:
				log_event("Possession %d" % sim.owner)
			else:
				log_event("Release %d, speed %.2f, charge %.2f" % [sim.last,sim.velocity.length(),maxf(sim.charge,0.0)])
			old_owner=sim.owner
		var rows=[]
		for i in sim.p.size():
			var a=sim.p[i]
			if old_actions[i]!=a.action and not a.action.is_empty():
				log_event("Player %d %s" % [i,a.action])
			old_actions[i]=a.action
			var progress=clampf(1.0-a.time/a.duration,0,1) if a.action!="" else 0.0
			rows.append([a.pos.x,a.air,a.pos.y,atan2(a.dir.x,a.dir.y),a.speed,a.action,progress])
		feed.store_string(JSON.stringify({"frame":frame,"score":sim.score,"clock":sim.clock,
			"owner":sim.owner,"last":sim.last,"charge":sim.charge,
			"ball":[sim.ball.x,sim.height,sim.ball.y],"players":rows}))
		if sim.clock<=0: break
		for tick in 2: sim.step(1.0/60.0,{})
		frame+=1
	log_event("FULL TIME %s" % [sim.score])
	feed.store_line("]")
	feed.close()
	events.close()
	print("Exported %d frames at %d fps, score %s" % [frame+1,FPS,sim.score])
	quit()
