extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var game=load("res://game/match/match.tscn").instantiate()
	root.add_child(game)
	game.scene_photos=true
	var stalled=0
	var frames=0
	var changes=0
	var last={}
	for k in 200:
		game.sim.step(1.0/60,{1:{"move":Vector2.UP,"sprint":true}})
		for sample in 2:
			game.draw_game(1.0/120)
			for i in 22:
				if i==game.sim.selected[1]: continue
				var actor=game.actors[i]
				var motion=game.anims[i].current_animation
				if motion!=last.get(i,""): changes+=1
				last[i]=motion
				if game.sim.p[i].speed>3 and k>2:
					frames+=1
					if actor.position.distance_to(actor.get_meta("last",Vector3.ZERO))<0.00001: stalled+=1
				actor.set_meta("last",actor.position)
	print("Running AI frames ",frames," stalled ",stalled," motion changes ",changes)
	quit(1 if stalled>frames*.1 else 0)
