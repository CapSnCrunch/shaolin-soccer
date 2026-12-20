extends SceneTree
# Export the actual skin matrices, including procedurally authored animations.
const DT=1./60.
const ROOT="/tmp/cup-impact/"
func _initialize(): run.call_deferred()
func v(p):return [p.x,p.y,p.z]
func xf(a):
	return [v(a.basis.x),v(a.basis.y),v(a.basis.z),v(a.origin)]
func run():
	if DisplayServer.get_name()!="headless":
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ROOT)
	var w=load("res://game/match/match.tscn").instantiate()
	root.add_child(w)
	var sim=w.sim
	var file=FileAccess.open(ROOT+"mesh.bin",FileAccess.WRITE)
	var bind={}
	for i in [10,11,13]:
		var obj=w.actors[i].find_children("*","MeshInstance3D",true,false)[0]
		var skin=obj.skin
		var rig=w.rigs[i]
		bind[i]=[]
		for j in skin.get_bind_count():
			var idx=rig.find_bone(skin.get_bind_name(j))
			if idx<0: idx=skin.get_bind_bone(j)
			assert(idx>=0)
			bind[i].append([idx,skin.get_bind_pose(j)])
		var arr=obj.mesh.surface_get_arrays(0)
		print(i," points ",arr[0].size()," bind ",bind[i].size())
		for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
			var bytes=arr[slot].to_byte_array()
			file.store_32(bytes.size())
			file.store_buffer(bytes)
	file.close()
	var cases={}
	for scenario in ["slide","wall","keeper"]:
		w.end_drill()
		w.waiting=false
		w.previous=-1
		sim.selected.clear()
		for j in 22: sim.selected[j+1]=j
		var active=[10,13]
		if scenario=="slide":
			sim.p[10].pos=Vector2(0,-21)
			sim.p[13].pos=Vector2(-.1,-27)
			sim.p[10].health=27.
			sim.possess(10)
			sim.held_ball(10)
		elif scenario=="wall":
			sim.p[10].pos=Vector2(10,-17)
			sim.p[13].pos=Vector2(10,-28)
			sim.possess(10)
			sim.held_ball(10)
		else:
			active=[10,11]
			sim.p[10].pos=Vector2(0,-24)
			sim.p[11].health=37.
			sim.possess(10)
			sim.held_ball(10)
		var frames=[]
		var last=""
		for n in 195:
			var commands={}
			if scenario=="slide":
				if n<14: commands[11]={"move":Vector2.UP}
				commands[14]={"move":Vector2.DOWN,"burst":n==12}
			else:
				commands[11]={"charge_start":n==0,"shoot":n==58,"arc":-1. if scenario=="wall" else 0.,"facing":Vector2.UP}
				if scenario=="keeper" and n==73: sim.power_move(11,Vector2.DOWN)
			sim.step(DT,commands)
			if sim.pause_time>0: break
			w.draw_game(DT)
			var row={"ball":v(w.football.position),"power":sim.charge,"owner":sim.owner,"wall":w.boards.scraps.size()>0}
			var state=str(sim.owner)+" "+str(row.wall)
			for j in active:
				var transforms=[]
				var rig=w.rigs[j]
				var anim=w.anims[j]
				for b in bind[j]:
					transforms.append(xf(rig.global_transform*rig.get_bone_global_pose(b[0])*b[1]))
				var a=sim.p[j]
				row[str(j)]={"bones":transforms,"pos":[a.pos.x,a.air,a.pos.y],"action":a.action,"tear":a.tear_age if a.torn else -1}
				state+=" "+a.action
				anim.advance(DT)
			if state!=last: print(scenario," ",n," ",state," ",row.ball)
			last=state
			frames.append(row)
		cases[scenario]=frames
	var out=FileAccess.open(ROOT+"plays.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(cases))
	out.close()
	quit()
