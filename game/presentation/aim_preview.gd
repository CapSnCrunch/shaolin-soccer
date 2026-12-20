extends RefCounted
# A private shooter samples the exact release code without changing the match.
var ghost=preload("res://game/match/simulation.gd").new()

func path(s,id,arc):
	ghost.p[id]=s.p[id].duplicate()
	ghost.height=s.height
	ghost.shoot(id,s.p[id].dir,false,0.,arc)
	var origin=ghost.ball
	var direction=ghost.velocity.normalized()
	var speed=ghost.velocity.length()
	var out=PackedVector3Array()
	for j in range(81):
		var t=j/60.
		var xy=origin+direction*t*(speed+.5*ghost.acceleration*t)
		if absf(xy.x)>33. or absf(xy.y)>48.:break
		var h=ghost.height+t*(ghost.lift-6.5*t)
		out.append(Vector3(xy.x,maxf(.22,h),xy.y))
		if h<.22 and (ghost.lift>0. or ghost.height>.22):break
	return out

func project(s,id,arc,cam):
	var points=PackedVector2Array()
	var floor_points=PackedVector2Array()
	for pos in path(s,id,arc):
		if cam.is_position_behind(pos):break
		points.append(cam.unproject_position(pos))
		floor_points.append(cam.unproject_position(Vector3(pos.x,.02,pos.z)))
	return [points,floor_points]
