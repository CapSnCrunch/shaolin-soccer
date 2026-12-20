extends SceneTree
const DT=1./60
func _initialize(): run.call_deferred()
func run():
	var w=load("res://game/match/match.tscn").instantiate()
	root.add_child(w)
	var sim=w.sim
	var g=InputEventKey.new()
	g.pressed=true
	g.keycode=KEY_G
	w._input(g)
	var left=InputEventMouseButton.new()
	left.button_index=MOUSE_BUTTON_LEFT
	left.pressed=true
	w._input(left)
	var motion=InputEventMouseMotion.new()
	motion.relative=Vector2(0,150)
	w._input(motion)
	for t in 57:
		w._physics_process(DT)
		w.draw_game(DT)
	left.pressed=false
	w._input(left)
	for t in 135:
		w._physics_process(DT)
		w.draw_game(DT)
		if t%25==0: print(t," ",sim.ball," target ",sim.p[13].pos," ",sim.p[13].action)
	print("Board ",sim.board_count," ",w.boards.scraps.size())
	assert(sim.board_count>0)
	w.end_drill()
	for i in [0,11]:
		sim.kickoff(0)
		sim.p[i].health=40.
		sim.owner=-1
		sim.ball=-sim.forward(i)*39.
		sim.velocity=-sim.forward(i)*42.
		sim.charge=1.3
		for n in 28:
			sim.step(DT,{})
			w.draw_game(DT)
		print(i," owner ",sim.owner," torn ",sim.p[i].torn," ",w.film)
		assert(sim.owner==i and sim.p[i].torn and sim.p[i].health<40.)
		assert(w.actors[i].get_meta("kit_material").get_shader_parameter("tear")>0)
		sim.kickoff(0)
		sim.p[i].health=11
		sim.p[i].cd=5
		sim.owner=-1
		sim.ball=-sim.forward(i)*44.5
		sim.velocity=-sim.forward(i)*25.
		sim.charge=1.
		sim.step(DT,{})
		assert(sim.p[i].action=="tumble")
	for i in [10,21]:
		sim.kickoff(int(i>=11))
		sim.selected={1:i}
		sim.step(DT,{1:{"shoot":true,"move":-sim.forward(i)}})
		assert(sim.velocity.dot(sim.forward(i))<0.)
	print("Practice, goalkeeper health, kit damage and back kicks passed")
	quit()
