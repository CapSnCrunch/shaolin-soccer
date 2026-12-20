extends SceneTree
# Exercise the input path as well as the host simulation. No graphics required.
const DT=1./60.

func _initialize():
	run.call_deferred()

func button(w,pressed,code=MOUSE_BUTTON_LEFT):
	var event=InputEventMouseButton.new()
	event.pressed=pressed
	event.button_index=code
	w._input(event)

func jump(w):
	var event=InputEventKey.new()
	event.keycode=KEY_SPACE
	event.pressed=true
	w._input(event)

func run():
	var w=load("res://game/match/match.tscn").instantiate()
	root.add_child(w)
	var sim=w.sim
	for jump_tick in [0,3,16]:
		w.lan.restart()
		sim.selected={1:10}
		var actor=sim.p[10]
		var start=actor.pos
		for tick in 33:
			if tick==jump_tick: jump(w)
			if tick==3: button(w,true)
			w._physics_process(DT)
			w.draw_game(DT)
			assert(actor.pos==start)
			if tick==31: assert(actor.windup<1.)
		assert(is_equal_approx(actor.windup,1.) and actor.air>0.)
		assert(w.anims[10].current_animation=="movement/air_charge")
		assert(is_equal_approx(w.football.position.y,actor.air+.22))
		var remaining=actor.time-DT
		button(w,false)
		w._physics_process(DT)
		w.draw_game(DT)
		assert(is_equal_approx(actor.time,remaining) and actor.action=="air_kick")
		assert(w.anims[10].current_animation=="movement/air_kick")
		assert(sim.owner==-1 and sim.charge>0 and sim.velocity.length()>42.)
		# Reverse one frame of flight using the post-integration vertical speed.
		var origin=sim.height-(sim.lift+6.5*DT)*DT
		assert(is_equal_approx(origin,.22+actor.air))
		for tick in 27: w._physics_process(DT)
		assert(actor.air==0. and actor.action=="")
	w.lan.restart()
	button(w,true)
	jump(w)
	for tick in 42: w._physics_process(DT)
	assert(sim.p[10].air==0. and sim.p[10].windup==1.)
	button(w,true,MOUSE_BUTTON_RIGHT)
	button(w,false)
	w._physics_process(DT)
	assert(sim.owner==10 and sim.p[10].windup==0.)
	print("Stationary jump, both charge orders, same-tick input, current-height release, landing and cancel passed")
	quit()
