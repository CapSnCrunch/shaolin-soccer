extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var world=load("res://game/match/match.tscn").instantiate()
	root.add_child(world)
	var sim=world.sim
	for i in 22:
		var anim=world.anims[i]
		assert(anim.has_animation("movement/dash"))
		var low=10.
		var high=0.
		var lean=0.
		var arm=0.
		var rig=world.rigs[i]
		var a=sim.p[i]
		for tick in 45:
			a.burst_cd=sim.BURST_COOLDOWN-tick/60.
			a.burst=maxf(0,.43-tick/60.)
			a.speed=16. if tick<26 else 9.6
			world.pose(i,1./60)
			low=minf(low,world.joint(i,"root").y)
			high=maxf(high,world.joint(i,"root").y)
			lean=maxf(lean,rig.get_bone_pose_rotation(rig.find_bone("chest")).get_angle())
			arm=maxf(arm,world.joint(i,"fore1").distance_to(world.joint(i,"fore-1")))
			if tick==6: assert(anim.current_animation=="movement/dash")
		print("Root travel ",high-low," chest ",rad_to_deg(lean)," arm spread ",arm)
		assert(high-low>.60 and lean>.32 and arm>.50)
		assert(anim.current_animation=="run")
	print("All 22 players completed the slide and returned to running")
	quit()
