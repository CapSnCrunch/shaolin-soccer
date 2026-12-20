extends SceneTree
const DT=1./60
func _initialize(): run.call_deferred()
func run():
	var w=load("res://game/match/match.tscn").instantiate()
	root.add_child(w)
	var sim=w.sim
	sim.p[10].pos=Vector2(10,0)
	sim.p[10].dir=Vector2.RIGHT
	sim.held_ball(10)
	sim.p[13].pos=Vector2(21,0)
	sim.selected[2]=13
	for n in 52:
		sim.step(DT,{1:{"charge_start":n==0,"facing":Vector2.RIGHT,"move":Vector2.UP}})
		w.draw_game(DT)
	assert(sim.p[10].pos==Vector2(10,0) and sim.p[10].windup>.8)
	assert(w.actors[10].basis.z.normalized().dot(Vector3.RIGHT)>.98)
	sim.step(DT,{1:{"shoot":true,"arc":-1.,"facing":Vector2.RIGHT}})
	var stages={}
	for n in 120:
		sim.step(DT,{})
		w.draw_game(DT)
		stages[sim.p[13].action]=true
		if sim.p[13].action=="down":break
	print(stages," boards ",sim.board_count," debris ",w.boards.scraps.size()," soil ",w.fx.soil.size())
	assert(stages.has("tumble") and stages.has("down") and sim.board_count==1 and w.boards.scraps.size()>0)
	sim.selected[3]=14
	sim.p[14].pos=sim.p[13].pos+Vector2.LEFT*1.1
	for n in 58: sim.step(DT,{})
	assert(sim.p[13].action=="down")
	for n in 5: sim.step(DT,{})
	assert(sim.p[13].action=="rise")
	for n in 60: sim.step(DT,{})
	assert(sim.p[13].action=="" and sim.p[13].health>=55)
	sim.kickoff(1)
	sim.selected={1:10,2:21}
	sim.p[10].pos=Vector2(0,4)
	sim.p[21].pos=Vector2.ZERO
	sim.held_ball(21)
	for n in 14: sim.step(DT,{1:{"burst":n==0,"move":Vector2.UP}})
	assert(sim.owner==10)
	print("Slide steal, charged hit, board break and assist OK")
	quit()
