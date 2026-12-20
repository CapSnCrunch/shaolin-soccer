extends SceneTree

func _initialize():
	run.call_deferred()

func press(scene,code):
	var key=InputEventKey.new()
	key.keycode=code
	key.pressed=true
	scene._input(key)

func run():
	var scene=load("res://game/match/match.tscn").instantiate()
	root.add_child(scene)
	var watch=scene.broadcast
	assert(watch and watch.reel)
	var zooms={}
	var boot=false
	var flight=false
	var goals={}
	for step in 3000:
		if watch.finished: break
		var tick=watch.tick
		scene._physics_process(1.0/60)
		if step%2==0: scene.draw_game(1.0/30)
		if step%2==0 and scene.sim.pause_time>0:
			assert(absf(scene.football.position.z)>=48)
			goals[scene.sim.banner]=true
		if watch.hold>0 and watch.hold<watch.zoom:
			assert(tick==watch.tick)
			if scene.cam.fov<45 and scene.cut:
				zooms[watch.beat]=true
				if watch.beat=="boot":
					boot=scene.cam.position.distance_to(scene.joint(10,"foot1"))<1
		if scene.cut and scene.sim.owner<0 and scene.sim.charge>0: flight=true
	print("Close-ups ",zooms," shoe insert ",boot," flight ",flight)
	assert(watch.finished and boot and flight)
	for key in ["spin","grip","sky","spiral"]: assert(zooms.has(key))
	assert(goals.size()==2)
	watch.marks_path="user://director_test_%d.json"%Time.get_ticks_usec()
	press(scene,KEY_R)
	press(scene,KEY_RIGHT)
	assert(watch.index==1)
	press(scene,KEY_SPACE)
	var before=watch.tick
	scene._physics_process(1.0/60)
	assert(watch.tick==before)
	press(scene,KEY_H)
	press(scene,KEY_ENTER)
	assert(watch.moments.size()==1 and watch.tick==before and not scene.paused)
	press(scene,KEY_TAB)
	assert(not watch.reel and watch.tick==0)
	press(scene,KEY_S)
	press(scene,KEY_C)
	for j in 60: scene._physics_process(1.0/60)
	assert(watch.tick==30 and watch.fixed_camera)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(watch.marks_path))
	print("Director checks OK")
	quit()
