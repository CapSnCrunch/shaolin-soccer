extends SceneTree
func _initialize():
	var preview=preload("res://game/presentation/aim_preview.gd").new()
	for arc in [-1.,0.,1.]:
		for height in [.22,1.4]:
			for aim in [Vector2.UP,Vector2.DOWN,Vector2(.3,-.9).normalized()]:
				var s=preload("res://game/match/simulation.gd").new()
				s.p[10].windup=1.
				s.p[10].dir=aim
				s.height=height
				for j in 22:
					if j!=10:s.p[j].pos=Vector2(-28,0)
				var guide=preview.path(s,10,arc)
				assert(s.owner==10 and s.p[10].windup==1.)
				s.shoot(10,aim,false,0.,arc)
				for j in range(1,guide.size()):
					s.update_ball(1./60.,{})
					var actual=Vector3(s.ball.x,s.height,s.ball.y)
					if actual.distance_to(guide[j])>=.01:print(arc," ",height," ",j," ",actual," ",guide[j])
					assert(actual.distance_to(guide[j])<.01)
	print("18 aim paths match simulated flight")
	quit()
