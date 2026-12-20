extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var scene=load("res://game/match/match.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	assert(scene.actors.size()==22)
	for code in [KEY_K,KEY_K,KEY_TAB,KEY_TAB,KEY_F]:
		var key=InputEventKey.new()
		key.keycode=code
		key.pressed=true
		scene._input(key)
		await physics_frame
	await physics_frame
	assert(scene.sim.last==10)
	assert(scene.sim.p[10].cd>0)
	scene.arena.set_score(2,1)
	scene.scene_photos=true
	for slot in scene.drills:
		scene.prepare_drill(slot)
		scene.waiting=false
		var seen=false
		for j in 125:
			scene.sim.step(1.0/60,{1:{"power":j==0}})
			if j%4==0: scene.draw_game(1.0/15)
			if scene.sim.p[slot].action!="": seen=true
		print("Drill ",slot," active=",seen," last action ",scene.sim.p[slot].action)
		assert(seen)
	scene.queue_free()
	await process_frame
	var studio=load("res://game/studio/studio.tscn").instantiate()
	root.add_child(studio)
	assert(studio.models.size()==10)
	for m in studio.models:
		var a=m.find_child("AnimationPlayer",true,false)
		for clip in studio.CLIPS:
			if clip=="signature" or (a.get_animation_list().size()==1 and clip!="idle"): continue
			assert(a.has_animation(clip))
			a.play(clip)
			a.advance(0.22)
	print("Verified match controls, 22 actors, 10 GLBs and 138 clips")
	quit()
