extends SceneTree
# Stage repeatable drills. Use the same simulation, rigs and cinematic camera as the match.
func _initialize(): run.call_deferred()
func vec(v): return [v.x,v.y,v.z]
func transform_data(n):
	var b=n.global_basis
	return [vec(n.global_position),vec(b.x),vec(b.y),vec(b.z)]
func run():
	if DisplayServer.get_name()!="headless":
		quit(1)
		return
	var world=load("res://game/match/match.tscn").instantiate()
	root.add_child(world)
	var sim=world.sim
	var cases={}
	for id in [2,5,9,20]:
		world.prepare_drill(id)
		world.waiting=false
		world.previous=-1
		sim.selected.clear()
		for n in 22: sim.selected[n+1]=n
		var f=sim.forward(id)
		if id==9: sim.p[11].pos=Vector2(2.6,-46)
		var frames=[]
		var last=""
		for tick in 186:
			if tick==0: sim.power_move(id,f)
			if id==9 and tick==48: sim.power_move(11,sim.forward(11))
			if id==2 and tick==92: sim.launch(id,f)
			var commands={}
			if id==5: commands[6]={"move":f}
			sim.step(1./60,commands)
			if sim.pause_time>0: break
			world.draw_game(1./60)
			world.cut=false
			world.film=""
			world.cinema(-1,1)
			var actors={}
			for n in [0,2,5,9,11,12,13,14,20]:
				var anim=world.anims[n]
				actors[str(n)]=[transform_data(world.actors[n]),anim.current_animation,anim.current_animation_position/maxf(.01,anim.current_animation_length),sim.p[n].action]
				anim.advance(1./60)
			var key=str(sim.owner)+" "+sim.p[id].action+" "+sim.p[11].action+" "+sim.p[13].action
			if key!=last:
				print(id," tick ",tick," ",key," ",sim.ball)
				last=key
			frames.append([transform_data(world.cam),world.cam.fov,vec(world.football.position),actors,world.film,sim.owner])
		print(id," frames ",frames.size()," score ",sim.score)
		cases[str(id)]=frames
	var out=FileAccess.open("/tmp/cup-skills.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(cases))
	out.close()
	quit()
