extends SceneTree
## Sample the imported run at twice its authoring rate. Foot support spans
## keys 8–13 and 28–33 of the 40-key cycle at 6 metres per second.
func _initialize(): run.call_deferred()
func run():
	for name in ["green","red","striker","gold","black","yellow","yellowhair","heavy"]:
		var actor=load("res://assets/models/"+name+".glb").instantiate()
		root.add_child(actor)
		var player=actor.find_child("AnimationPlayer",true,false)
		var sk=actor.find_children("*","Skeleton3D",true,false)[0]
		var body=actor.find_children("*","MeshInstance3D",true,false)[0]
		var arr=body.mesh.surface_get_arrays(0)
		var v=arr[Mesh.ARRAY_VERTEX]
		var joints=arr[Mesh.ARRAY_BONES]
		var weights=arr[Mesh.ARRAY_WEIGHTS]
		for side in ["1","-1"]:
			var joint=sk.find_bone("foot"+side)
			var bind=-1
			for k in body.skin.get_bind_count():
				if body.skin.get_bind_name(k)==sk.get_bone_name(joint) or body.skin.get_bind_bone(k)==joint: bind=k
			assert(bind>=0)
			var patch=PackedVector3Array()
			for i in v.size():
				if v[i].y<.034 and joints[4*i]==bind and weights[4*i]>.999:
					patch.append(body.skin.get_bind_pose(bind)*v[i])
			assert(patch.size()>0)
			player.play("run",0)
			var low=1.
			var drift=0.
			var first=0.
			for k in 81:
				var t=k/120.
				player.seek(t,true)
				var matrix=sk.get_bone_global_pose(joint)
				var z=0.
				for point in patch:
					var current=matrix*point
					low=min(low,current.y)
					z+=current.z
				z=z/patch.size()+6*t
				var start=16 if side=="1" else 56
				if k==start: first=z
				if k>=start and k<=start+10: drift=max(drift,abs(z-first))
			print(name, " foot ", side, " minimum height (mm) ", low*1000, " forward drift (mm) ", drift*1000)
			if abs(low) > .003 or drift > .002:
				printerr("Foot outside stance tolerance")
				quit(1)
				return
		actor.queue_free()
		await process_frame
	print("Verified both feet on all eight player rigs")
	quit()
