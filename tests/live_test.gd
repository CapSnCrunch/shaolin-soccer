extends SceneTree
const DT=1./60
const Sim=preload("res://game/match/simulation.gd")
func _initialize(): run.call_deferred()
func mouse(w,button,down):
	var e=InputEventMouseButton.new()
	e.pressed=down
	e.button_index=button
	w._input(e)
func run():
	var w=load("res://game/match/match.tscn").instantiate()
	root.add_child(w)
	var sim=w.sim
	assert(w.theme.stream.loop_end>1000000 and w.crowd_bed.stream.loop_end>100000)
	mouse(w,MOUSE_BUTTON_LEFT,true)
	for t in 12: w._physics_process(DT)
	w.draw_game(DT)
	assert(sim.owner==10 and sim.p[10].windup>.1 and w.anims[10].current_animation=="movement/windup")
	mouse(w,MOUSE_BUTTON_RIGHT,true)
	mouse(w,MOUSE_BUTTON_LEFT,false)
	w._physics_process(DT)
	assert(sim.owner==10 and sim.p[10].windup==0)
	for angle in [-1.,1.]:
		w.lan.restart()
		sim.selected={1:10}
		var pos=sim.p[10].pos
		mouse(w,MOUSE_BUTTON_LEFT,true)
		var motion=InputEventMouseMotion.new()
		motion.relative=Vector2(0,-140*angle)
		w._input(motion)
		for t in 18:
			w.pending.move=Vector2.RIGHT
			w._physics_process(DT)
		assert(sim.p[10].pos==pos)
		mouse(w,MOUSE_BUTTON_LEFT,false)
		w._physics_process(DT)
		print("Angle ",angle," lift ",sim.lift)
		assert(sim.owner==-1 and (sim.lift>4 if angle>0 else sim.lift<1))
	w.prepare_drill(5)
	w.waiting=false
	sim.power_move(5,Vector2.UP)
	for n in 39:
		sim.step(DT,{})
		w.draw_game(DT)
		assert(not w.cut)
	assert(w.cam.position.y>5. and sim.p[5].air>4.5)
	print("Sky Leap camera ",w.cam.position)
	w.end_drill()
	for sign_z in [-1,1]:
		w.lan.restart()
		sim.owner=-1
		sim.ball=Vector2(3.6,34*sign_z)
		sim.velocity=Vector2(0,43*sign_z)
		sim.height=1.8
		sim.charge=1.8
		sim.last=10 if sign_z<0 else 21
		sim.p[0 if sign_z>0 else 11].pos.x=-4
		sim.p[0 if sign_z>0 else 11].cd=10.
		for t in 26:
			sim.step(DT,{})
			w.draw_game(DT)
			if sim.pause_time>0: break
		assert(sim.pause_time>0)
		for age in [.23,1.7,2.48,3.14,4.15]:
			sim.pause_time=sim.GOAL_SECONDS-age
			w.draw_game(DT)
			print(sign_z," ",age," ",w.film," ",w.football.position)
			assert(w.cut and sim.selected[1]%11!=0)
			if age==.23: assert(abs(w.football.position.z)>49.)
			if age==1.7: assert(w.film.begins_with("REPLAY"))
			if age==3.14: assert(w.fans.visible)
			if age==4.15: assert(w.coach_cut.visible and not w.fans.visible)
		sim.pause_time=0.
		w.draw_game(DT)
		assert(not w.coach_cut.visible and w.football.visible)
	sim.catch_special(11)
	w.draw_game(DT)
	assert(w.arena.wave_age==0.)
	print("Both goals, fans, coaches, pitch wave, audio loops and charge controls OK")
	quit()
