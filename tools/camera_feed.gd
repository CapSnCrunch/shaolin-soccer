extends SceneTree
# Capture the match's actual camera cuts, timing and pose clocks without a display.
func _initialize(): run.call_deferred()

func vector(v): return [v.x,v.y,v.z]
func placement(node):
	var b=node.global_basis.orthonormalized()
	return [vector(node.global_position),vector(b.x),vector(b.y),vector(b.z)]

func run():
	if DisplayServer.get_name()!="headless":
		quit(1)
		return
	var scene=load("res://game/match/match.tscn").instantiate()
	root.add_child(scene)
	var watch=scene.broadcast
	watch.seek(3)
	var frames=[]
	var prev=""
	while not watch.finished and frames.size()<300:
		for i in 2: scene._physics_process(1.0/60)
		scene.draw_game(1.0/30)
		var actors=[]
		for i in 22:
			var anim=scene.anims[i]
			actors.append([placement(scene.actors[i]),anim.current_animation,anim.current_animation_position/maxf(.01,anim.current_animation_length)])
			if not scene.paused: anim.advance(1.0/30)
		if prev!=scene.film:
			print(frames.size()," ",scene.film," ",scene.sim.ball)
			prev=scene.film
		frames.append([placement(scene.cam),scene.cam.fov,vector(scene.football.position),actors,scene.film,scene.sim.owner])
	var file=FileAccess.open("/tmp/cup-camera.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(frames))
	file.close()
	print("Director frames ",frames.size())
	quit()
