extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var w=load("res://game/match/match.tscn").instantiate()
	root.add_child(w)
	for id in [10,21]:
		w.sim.owner=id
		var f=w.sim.forward(id)
		w.sim.p[id].pos=Vector2.ZERO
		var dir=Vector3(f.x,0,f.y)
		w.cam.look_at(w.cam.position+dir)
		w.update_guide(id,1.)
		assert(abs(w.guide)<.01)
		w.cam.look_at(w.cam.position+dir.rotated(Vector3.UP,PI/2))
		w.update_guide(id,1.)
		assert(w.guide>.9 and w.attacking)
		w.sim.owner=-1
		w.sim.ball=-f*20
		w.update_guide(id,1.)
		assert(w.guide<-.9 and not w.attacking)
		w.cut=true
		w.update_guide(id,1.)
		assert(abs(w.guide)<.01)
		w.cut=false
	print("Both teams passed attack, defense, alignment and cinematic fade")
	quit()
