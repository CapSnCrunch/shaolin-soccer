extends RefCounted
# Rolling render history. Playback never rewinds the authoritative match.
var frames=[]
var time=0.
var showing=false
var bounced=false
var goal_age=0.
var replay=false
var crowd=false
var powered=false
var point=Vector3.ZERO
var cursor=0

func sample(world,normal):
	var sim=world.sim
	if sim.pause_time<=0:
		if showing:
			world.fans.hide_goal()
			world.coach_cut.hide_goal()
			world.cam.fov=53
			world.football.visible=true
			frames.clear()
			showing=false
			world.previous=-1
		if not world.paused and (frames.is_empty() or time-frames[-1][0]>=.012):
			if not frames.is_empty() and frames.back()[1].distance_to(normal)>9.: frames.clear()
			var rows=[]
			for i in 22:
				var anim=world.anims[i]
				rows.append([world.actors[i].transform,anim.current_animation,anim.current_animation_position])
			frames.append([time,normal,rows,sim.charge>0])
			while frames.size()>1 and time-frames.front()[0]>1.1: frames.pop_front()
		return normal
	if not showing:
		showing=true
		point=sim.impact
		bounced=false
		powered=not frames.is_empty() and frames[-1][3]
		cursor=0
	goal_age=sim.GOAL_SECONDS-sim.pause_time
	replay=goal_age>=.75 and goal_age<2.85 and not frames.is_empty()
	crowd=goal_age>=2.85
	world.football.visible=not crowd
	var impact_age=goal_age
	if replay:
		var dt=(goal_age-2.35)*.5
		impact_age=maxf(0,dt)
		var moment=frames[-1][0]+dt
		while cursor+1<frames.size() and frames[cursor+1][0]<=moment: cursor+=1
		var a=frames[cursor]
		var b=frames[mini(cursor+1,frames.size()-1)]
		var u=clampf((moment-a[0])/maxf(.001,b[0]-a[0]),0,1)
		for i in 22:
			var x=a[2][i]
			var y=b[2][i]
			world.actors[i].transform=x[0].interpolate_with(y[0],u)
			var anim=world.anims[i]
			if x[1]!="":
				if anim.current_animation!=x[1]: anim.play(x[1],0)
				anim.speed_scale=0
				anim.seek(lerpf(x[2],y[2],u) if x[1]==y[1] else x[2],true)
		if dt<0: return a[1].lerp(b[1],u)
		if not bounced:
			world.arena.hit_net(int(signf(point.z)),point.x)
			bounced=true
	var travel=1.98*(1-exp(-impact_age*24))-.96*smoothstep(.14,.6,impact_age)
	return Vector3(point.x,lerpf(point.y,.2,smoothstep(.09,.64,impact_age)),point.z+signf(point.z)*travel)

func direct(world):
	var sim=world.sim
	var cam=world.cam
	var ball=world.football.position
	if not showing:
		if sim.threat<0 and sim.owner<0:
			for a in sim.p:
				if a.action!="tumble" or a.duration<1.: continue
				var target=Vector3(a.pos.x,.65,a.pos.y)
				var flight=Vector3(a.dir.x,0,a.dir.y)
				cam.position=target-flight*6.5+flight.cross(Vector3.UP)*4.6+Vector3.UP*2.25
				cam.look_at(target+flight*1.25)
				cam.fov=62
				world.cut=true
				world.film="POWER HIT"
				return
		if sim.owner<0 and sim.goal_threat()>=0 and absf(ball.z)>34:
			var s=signf(ball.z)
			var side=1 if ball.x<0 else -1
			cam.position=Vector3(side*8.2,3.6,s*36.5)
			cam.look_at(Vector3(ball.x*.34,1.3,s*46.5))
			cam.fov=55
			world.cut=true
			world.film="ON TARGET"
		return
	world.cut=true
	world.film=sim.banner
	var s=signf(point.z)
	var side=1 if point.x<0 else -1
	if goal_age>=3.75:
		world.fans.hide_goal()
		world.coach_cut.show_goal(cam,clampf((goal_age-3.75)/1.4,0,1),int(s>0))
	elif crowd:
		world.film="GOAL  •  "+("SHAOLIN" if s<0 else "TEAM EVIL")
		world.fans.show_goal(cam,clampf((goal_age-2.85)/.9,0,1),int(s>0))
	elif replay:
		world.film="REPLAY   •   "+sim.banner
		cam.position=Vector3(-side*8.6,2.8,s*40.4)
		var aim=ball.lerp(Vector3(point.x,1.25,s*48.5),.18)
		cam.look_at(aim)
		cam.fov=56-13*smoothstep(.75,2.6,goal_age)
		if powered and goal_age<2.35: world.fx.replay_trail=true
	else:
		cam.position=Vector3(side*8.2,3.6,s*36.5)
		cam.look_at(Vector3(point.x*.34,1.3,s*46.5).lerp(ball,.5*smoothstep(0,.75,goal_age)))
		cam.fov=55-16*smoothstep(0,.75,goal_age)
