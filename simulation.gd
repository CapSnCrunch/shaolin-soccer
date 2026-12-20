extends RefCounted

const BURST_COOLDOWN=1.15
const HOP_TIME=.64
const CHARGE_TIME=.5
const FORM = [Vector2(0,46),Vector2(-23,30),Vector2(-8,32),Vector2(8,32),Vector2(23,30),Vector2(-21,14),Vector2(-6,17),Vector2(8,15),Vector2(22,12),Vector2(-6,5),Vector2(0,1)]
const NUM = [1,2,3,4,5,6,7,8,9,11,10,21,2,3,4,5,6,7,8,10,11,9]
const SKILLS = ["Spiral catch","Hook roll","Torso cannon","Shield run","Long stride","Sky leap","Lofted assist","Side step","Rising shot","Hammer header","Spin shot","Crush grip","Sliding steal","Iron wall","Rush tackle","Long intercept","Piercing pass","Cut inside","Blitz","Ground rocket","Flurry","Sky inferno"]
const WINDUP={9:["header",0.95],10:["spin",1.55],20:["flurry",1.45],21:["sky",1.85]}
# speed, seconds, interception radius
const DASH={1:[15,0.8,2.2],3:[8,2,1.5],4:[17,1,1.1],7:[13,0.75,1.6],12:[16,0.48,2.7],13:[5,2.25,3],14:[14,0.72,2.3],15:[11,1.2,2],17:[15,0.8,1.6],18:[23,0.54,1.3]}
var acceleration=-4.5
var cannon=0.0
var receiver=-1
var threat=-1
var p = []
var score = [0,0]
var clock = 180.0
var ball = Vector2.ZERO
var height = 0.22
var velocity = Vector2.ZERO
var lift = 0.0
var owner = 10
var last = 10
var lock = 0.0
const FALLEN=["tumble","down","rise","knocked"]
var board_count=0
var board_point=Vector2.ZERO
var board_direction=Vector2.ZERO
var heavy_shot=false
const GOAL_SECONDS=5.15
var impact=Vector3.ZERO
var pause_time = 0.0
var banner = ""
var charge = 0.0
var selected = {1:10}
var fast_hands = false
var torso_keeper = false

func _init():
	for i in 22:
		p.append(dict_player(i))
	kickoff(0)

func dict_player(i):
	return {"pos":Vector2.ZERO,"dir":forward(i),"speed":0.0,"cd":0.0,"action":"","time":0.0,"guard":0.0,"hold":0.0,"dash":Vector2.ZERO,"air":0.0,"duration":1.0,"hang":false,"steering":Vector2.ZERO,"stamina":100.0,"tired":false,"rest":0.0,"burst":0.0,"burst_cd":0.0,"burst_dir":Vector2.ZERO,"windup":0.0,"health":100.0,"torn":false,"tear_age":3.0,"hurt":0.0,"assist":-1.0,"fall_speed":0.0}

func forward(i):
	return Vector2.UP if i<11 else Vector2.DOWN

func kickoff(team):
	heavy_shot=false
	threat=-1
	receiver=-1
	acceleration=-4.5
	cannon=0.0
	focus(10+team*11)
	for i in 22:
		p[i] = dict_player(i)
		p[i].pos = FORM[i%11]*(1 if i<11 else -1)
	owner = 10+team*11
	last = owner
	p[owner].pos = -forward(owner)*0.88
	# Defending forwards start outside the centre circle.
	var defending = (1-team)*11
	p[defending+10].pos = forward(owner)*10+Vector2(-4*forward(owner).y,0)
	p[defending+9].pos = forward(owner)*9+Vector2(6*forward(owner).y,0)
	ball = Vector2.ZERO
	velocity = Vector2.ZERO
	lift = 0.0
	height = 0.22
	lock = 0.4
	charge = 0.0

func nearest(team,target,exclude=[],keeper=false):
	var best = -1
	var dist = INF
	for i in range(team*11,team*11+11):
		if p[i].action in FALLEN or i in exclude or (i%11==0 and not keeper): continue
		var d = p[i].pos.distance_squared_to(target)
		if d<dist:
			dist=d
			best=i
	return best

func possess(i):
	heavy_shot=false
	focus(i)
	threat=-1
	receiver=-1
	acceleration=-4.5
	cannon=0.0
	owner=i
	last=i
	p[i].hold=0.0
	lock=0.42
	charge=0.0
	velocity=Vector2.ZERO
	lift=0.0
	height=0.22

func animate(i,name,duration):
	p[i].hang=false
	p[i].action=name
	p[i].time=duration
	p[i].duration=duration

func release(i,target,speed,up,power=false):
	heavy_shot=power
	var d = p[i].pos.direction_to(target)
	p[i].dir=d
	ball=p[i].pos+d*0.95
	receiver=-1
	velocity=d*speed
	acceleration=-4.5
	cannon=0.0
	lift=up
	charge=1.9 if power else 0.0
	owner=-1
	lock=0.15
	last=i
	if p[i].time<=0: animate(i,"kick",0.5)

# Same constant acceleration for ball integration and keeper anticipation.
func flight_time(distance,speed,accel):
	var residual=speed*speed+2*accel*distance
	if residual<0: return INF
	return 2*distance/(speed+sqrt(residual))

func shoot(i,aim,power=false,torso=0.0,arc=0.):
	var goal = forward(i)*48
	goal.x=clamp(aim.x*5.0,-3.9,3.9)
	if absf(aim.x)<0.1: goal.x=3.15 if p[i].pos.x<=0 else -3.15
	# A normal jump can overlap the charge. Sample the hold point after
	# this tick's movement so the launch uses the current airborne height.
	if p[i].action=="hop":
		held_ball(i)
		animate(i,"air_kick",p[i].time)
	var strength=p[i].windup
	if not power and (strength>.08 or aim.dot(forward(i))<.5) and aim.length_squared()>.01:
		goal=p[i].pos+aim.normalized()*clampf(absf(goal.y-p[i].pos.y),8,48)
	var speed = 43.0 if power else 30.0+13.0*strength
	p[i].windup=0.
	var accel = 34.0 if power else -4.5
	if torso>0:
		speed+=10*torso
		accel+=25*torso
	var distance=maxf(0.1,p[i].pos.distance_to(goal)-0.95)
	var travel=flight_time(distance,speed,accel)
	var up=6.5*travel+(1.25-height)/maxf(0.033,travel)
	if not power and strength>=.8: up=1.2
	if not power and arc!=0:
		if arc<0: up=lerpf(up,.0,-arc)
		else: up=lerpf(up,minf(10.,up+5.),arc)
	if i==20 and power: up=-7.0
	if i==10 and power:
		# Drive the ball down, including on a long shot from the centre circle.
		up=minf(up,-3.5)
	release(i,goal,speed,clampf(up,-120,10),power)
	acceleration=accel
	if not power and strength>=.8:
		heavy_shot=true
		charge=1.55
		acceleration=8.
	cannon=torso

func pass_ball(i,aim,_peer):
	var best=-INF
	var recipient=-1
	for j in 22:
		if (j<11)!=(i<11) or i==j or p[j].action in FALLEN: continue
		var delta = p[j].pos-p[i].pos
		var weight = delta.normalized().dot(aim)-absf(delta.length()-14)*0.019
		# Prefer a clear passing lane between similarly aligned teammates.
		for k in range(11*int(i<11),11*int(i<11)+11):
			var point=Geometry2D.get_closest_point_to_segment(p[k].pos,p[i].pos,p[j].pos)
			if p[k].pos.distance_squared_to(point)<1.5:
				weight-=0.18
				break
		if weight>best:
			best=weight
			recipient=j
	if recipient<0: return
	var distance=p[i].pos.distance_to(p[recipient].pos)
	var pace=clampf(26.0+distance*0.45,28,40)
	release(i,p[recipient].pos,pace,0.0 if _peer!=0 else 1.6)
	receiver=recipient
	focus(receiver)

func focus(i):
	if i%11==0: return
	for peer in selected:
		if (selected[peer]<11)==(i<11):
			selected[peer]=i

func smart_switch(i,aim):
	if owner>=0 and owner%11!=0 and owner!=i and (owner<11)==(i<11): return owner
	var target=ball+velocity*0.26
	var best=-INF
	var next=i
	for j in range(11*int(i>=11),11*int(i>=11)+11):
		if j%11==0 or i==j or p[j].action in FALLEN: continue
		var d=p[i].pos.direction_to(p[j].pos)
		var value=aim.dot(d)*15-p[j].pos.distance_to(target)
		if value>best:
			best=value
			next=j
	return next

func goal_threat():
	if owner>=0 or receiver>=0 or absf(velocity.y)<5: return -1
	var side=signf(velocity.y)
	var t=(48*side-ball.y)/velocity.y
	if t<0 or t>2.5 or absf(ball.x+t*velocity.x)>4.5: return -1
	var speed=velocity.length()
	var arrival=flight_time(speed*t,speed,acceleration)
	if not is_finite(arrival): return -1
	if height+lift*arrival-6.5*arrival*arrival>=2.6: return -1
	return 0 if side>0 else 11

func catch_special(i,hang=false):
	possess(i)
	var a=p[i]
	a.dir=forward(i)
	a.guard=3.1
	a.cd=6
	animate(i,"trap" if i==2 or (i==0 and torso_keeper) else ("spiral" if i==0 else "grip"),3.0)
	a.hang=hang
	if hang:
		a.pos.y=-47.55
		a.pos.x=clampf(a.pos.x,-4.1,4.1)

func launch(i,aim):
	var a=p[i]
	var whirlwind=i==0 and a.action=="spiral"
	var strength=clampf((a.duration-a.time)/1.5,0.2,1.0)
	a.guard=0.0
	animate(i,"launch",0.55)
	if i==2 or (i==0 and torso_keeper):
		for j in range(11,22):
			if p[j].pos.distance_to(a.pos)<4+3*strength:
				hit(j,45,a.pos.direction_to(p[j].pos),true)
		shoot(i,aim,true,strength)
	else:
		var d=Vector2(aim.x*0.55,forward(i).y).normalized()
		height=1.5
		if whirlwind:
			# A 20 m apex, then a playable landing just beyond halfway.
			release(i,a.pos+d*60,25,22,true)
			charge=3.35
		else:
			release(i,a.pos+d*60,26,13,true)

func power_move(i,aim):
	var a=p[i]
	if a.cd>0 or a.action=="knocked": return
	if i%11==0:
		if i==0 and not fast_hands and not torso_keeper and goal_threat()!=0: return
		if owner==i:
			if i==0 and torso_keeper:
				catch_special(i)
				return
			if i==0 and not fast_hands: return
			launch(i,aim)
		else:
			a.guard=1.3
			animate(i,"save",1.3)
	elif i==2:
		if owner==i: catch_special(i)
		else:
			a.guard=1.6
			animate(i,"save",1.6)
	elif i in WINDUP:
		if owner!=i:
			if owner!=-1 or a.pos.distance_to(ball)>2.5 or height>2.8: return
			possess(i)
		a.dash=aim
		a.guard=WINDUP[i][1]
		animate(i,WINDUP[i][0],a.guard)
	elif i==5:
		a.dash=aim
		a.guard=1.25
		animate(i,"jump",1.25)
	elif i in [6,16]:
		if owner!=i: return
		pass_ball(i,aim,0)
		velocity*=1.5
		lift=5.8 if i==6 else 1.0
		charge=0.34 if i==16 else 0.0
	elif i in [8,19]:
		if owner!=i: return
		height=0.3
		shoot(i,aim,true)
		if i==19: lift=0.5
		else: lift+=0.8
	else:
		a.dash=aim
		a.guard=DASH[i][1]
		animate(i,"roll" if i==1 else "dash",a.guard)
	a.cd=6.0

func aim_input(cmd,fallback):
	var facing=cmd.get("facing",Vector2.ZERO)
	if facing.is_finite() and facing.length_squared()>0.0001:
		return facing.normalized()
	return fallback

func advance_action(i,dt,cmd,human):
	var a=p[i]
	a.time=maxf(0,a.time-dt)
	a.guard=maxf(0,a.guard-dt)
	var u=1.0-a.time/a.duration
	a.air=0.0
	if a.action=="dive":
		a.air=sin(PI*u)*0.75
		a.pos+=a.dash*dt*7
	elif a.action=="knocked":
		a.air=sin(PI*u)*3
		a.pos+=a.dash*dt*6
	elif a.action in ["hop","air_kick"]:
		# Changing clips on release must not restart the jump arc.
		var remaining=a.time/HOP_TIME
		a.air=1.24*4*remaining*(1.-remaining)
	elif a.action=="jump": a.air=4.65*4*u*(1-u)
	elif a.action in ["header","sky","spin","flurry"]:
		a.air=sin(PI*u)*{"header":1.1,"sky":6.5,"spin":4.8,"flurry":0.8}[a.action]
		if a.action=="spin":
			a.air=4.8*sin(PI*clampf((u-0.17)/0.83,0,1))
		if owner==i:
			a.dash=aim_input(cmd,a.dash)
		if owner==i and u>=0.72:
			shoot(i,a.dash,true)
	elif a.action in ["trap","grip","spiral"] and owner==i:
		if (u>0.10 and (cmd.get("shoot",false) or cmd.get("power",false))) or (not human and u>0.33) or a.time<=0:
			launch(i,aim_input(cmd,cmd.get("move",Vector2.ZERO)))
	if a.time<=0:
		if a.action=="knocked" and a.health<=20:
			animate(i,"down",1.)
			return
		a.action=""

func held_ball(i):
	var a=p[i]
	var u=1.0-a.time/a.duration
	ball=a.pos+a.dir*0.86
	height=0.22+a.air
	match a.action:
		"trap","grip","spiral":
			ball=a.pos+a.dir*0.43
			height=1.13
			if a.action=="trap":
				var buildup=minf(1.0,u*2)
				ball=a.pos+a.dir*(0.42-0.11*buildup)
				ball+=a.dir.orthogonal()*sin(u*TAU*2)*0.12
				height=1.04+0.06*sin(u*TAU*4)
			if a.action=="spiral":
				ball+=a.dir.orthogonal()*sin(u*TAU*3)*0.65
				height+=cos(u*TAU*3)*0.44
			if a.action=="grip":
				ball+=a.dir.orthogonal()*0.52
				height=1.88 if a.hang else 1.65
		"header": height+=minf(1,u*2)*1.72
		"sky": height+=minf(1,u*4)*0.94
		"spin":
			var turn=clampf((u-0.17)/0.55,0,1)
			ball=a.pos+a.dir.rotated(2*TAU*turn)*0.87
			height+=0.7*turn
		"flurry":
			ball+=a.dir.orthogonal()*sin(u*TAU*7)*0.49
			height+=absf(sin(u*TAU*7))*0.95
		"jump": ball=a.pos+a.dir*0.35

func hit(i,damage,direction,launch_player=false):
	var a=p[i]
	if a.guard>0 or a.action in ["tumble","rise","knocked"] or (a.hurt>0 and a.action!="down"): return
	a.health=maxf(0,a.health-damage)
	a.hurt=1.4
	if launch_player or a.health<=20 or damage>=48:
		a.dash=direction.normalized()
		a.burst=0.
		a.burst_cd=0.
		a.windup=0.
		if launch_player:
			animate(i,"knocked",1.1)
		else:
			a.fall_speed=37. if damage>=48 else 9.
			a.dir=a.dash
			animate(i,"tumble",1.32 if damage>=48 else .65)

func recoveries(dt,humans):
	var helpers={}
	for i in 22:
		var a=p[i]
		a.assist=-1.
		if a.action!="down": continue
		var nearest_helper=-1
		var best=INF
		for j in range(11*int(i>=11)+1,11*int(i>=11)+11):
			if j==i or j==owner or j in helpers or p[j].action!="": continue
			var distance=p[j].pos.distance_to(a.pos)
			if j in humans and distance>2.05: continue
			if distance<best:
				best=distance
				nearest_helper=j
		if nearest_helper<0:
			a.time=1.
			continue
		helpers[nearest_helper]=i
		if best<2.05:
			a.time=maxf(0,a.time-dt)
			p[nearest_helper].assist=1.-a.time
			a.assist=1.-a.time
			if a.time<.001:
				a.health=55.
				a.guard=1.25
				animate(i,"rise",.82)
		else: a.time=1.
	return helpers

func tumble(i,dt):
	var a=p[i]
	a.time=maxf(0,a.time-dt)
	var u=1.-a.time/a.duration
	a.air=.59*absf(sin(u*PI*3.))*(1.-u)
	a.pos+=a.dash*a.fall_speed*dt
	a.fall_speed=maxf(0,a.fall_speed-22.*dt)
	if absf(a.pos.x)>=33.9 or absf(a.pos.y)>=50.4:
		board_point=a.pos.clamp(Vector2(-34.5,-51),Vector2(34.5,51))
		board_direction=a.dash
		board_count+=1
		a.pos=a.pos.clamp(Vector2(-33.7,-50.2),Vector2(33.7,50.2))
		a.dash=-a.dash
		a.fall_speed=8.
		a.time=minf(a.time,.46)
	if a.time<=0.:
		a.air=0.
		a.pos=a.pos.clamp(Vector2(-32.6,-48.6),Vector2(32.6,48.6))
		animate(i,"down",1.)

func slide(a,direction):
	a.burst=.43
	a.burst_cd=BURST_COOLDOWN
	a.burst_dir=direction.normalized()
	a.stamina-=25
	a.rest=.65
	a.windup=0.

func step(dt,commands):
	if clock<=0: return
	if pause_time>0:
		pause_time-=dt
		if pause_time<=0: banner=""
		return
	clock=maxf(0,clock-dt)
	if clock<=0:
		banner="FULL TIME"
		return
	lock-=dt
	charge-=dt
	var predicted=goal_threat()
	
	threat=predicted
	var humans={}
	for peer in selected:
		var i=selected[peer]
		var cmd=commands.get(peer,{})
		if cmd.get("switch",false):
			var next=smart_switch(i,cmd.get("move",Vector2.ZERO))
			if next>=0:
				i=next
				selected[peer]=i
		humans[i]=peer
	var helpers=recoveries(dt,humans)
	var chase=[nearest(0,ball,humans.keys()),nearest(1,ball,humans.keys())]
	for i in 22:
		var team=int(i>=11)
		var a=p[i]
		var f=forward(i)
		var move=Vector2.ZERO
		var speed=7.4
		a.cd=maxf(0,a.cd-dt)
		a.burst_cd=maxf(0,a.burst_cd-dt)
		a.burst=maxf(0,a.burst-dt)
		a.rest=maxf(0,a.rest-dt)
		a.hurt=maxf(0,a.hurt-dt)
		if a.action=="tumble":
			tumble(i,dt)
			continue
		if a.action=="down": continue
		if a.hurt<=0: a.health=minf(100,a.health+(1.4 if i%11==0 else 6.)*dt)
		a.tear_age+=dt
		if a.rest<=0: a.stamina=minf(100,a.stamina+30*dt)
		if a.stamina>=24: a.tired=false
		var peer=humans.get(i,0)
		var cmd=commands.get(peer,{})
		if i!=owner or cmd.get("cancel",false) or cmd.get("pass",false) or cmd.get("power",false) or peer==0: a.windup=0.
		elif cmd.get("charge_start",false) and a.action in ["","hop"] and a.burst<=0: a.windup=.001
		if a.windup>0: a.windup=minf(1.,a.windup+dt/CHARGE_TIME)
		advance_action(i,dt,cmd,peer!=0)
		if i==owner: a.hold+=dt
		if a.action in ["rise","trap","grip","spiral","launch","header","spin","sky","flurry","knocked","dive"]:
			a.speed=0
			a.steering=Vector2.ZERO
			a.pos=a.pos.clamp(Vector2(-31.5,-47.5),Vector2(31.5,47.5))
			continue
		if i in humans:
			move=cmd.get("move",Vector2.ZERO).limit_length()
			var aim=aim_input(cmd,move if move!=Vector2.ZERO else f)
			speed=9.6
			if cmd.get("burst",false) and a.burst_cd<=0 and a.stamina>=25 and a.action=="":
				slide(a,move if move!=Vector2.ZERO else aim)
			if a.burst>0:
				move=a.burst_dir
			elif a.windup>0: move=Vector2.ZERO
			elif cmd.get("sprint",false) and move!=Vector2.ZERO and not a.tired and a.stamina>0:
				speed=16.8
				a.stamina=maxf(0,a.stamina-dt*25)
				a.rest=.65
				if a.stamina<=0: a.tired=true
			if a.burst<=0 and cmd.get("jump",false) and a.action=="":
				animate(i,"hop",HOP_TIME)
			if a.burst>0: pass
			elif cmd.get("power",false) and a.action not in ["hop","air_kick"]: power_move(i,aim)
			elif cmd.get("pass",false) and owner==i: pass_ball(i,aim,peer)
			elif cmd.get("shoot",false):
				if owner==i: shoot(i,aim,false,0.,clampf(cmd.get("arc",0.),-1,1))
				elif i%11==0 and absf(move.x)>0.1:
					a.dash=Vector2(signf(move.x),0)
					animate(i,"dive",0.55)
				elif owner>=0 and (owner<11)!=(i<11) and a.pos.distance_to(ball)<3.05 and p[owner].guard<=0 and p[owner].air<.65:
					possess(i)
					animate(i,"kick",0.35)
		else:
			var target=FORM[i%11]*(1-team*2)
			var attack=owner>=0 and (owner<11)==(i<11)
			if i==owner:
				target=f*48
				if i%11==0:
					if a.hold>0.55: pass_ball(i,f,0)
				elif a.pos.distance_to(target)<21 and a.hold>0.18:
					var corner = Vector2(1 if p[(1-team)*11].pos.x<=0 else -1,0)
					if i in WINDUP and a.cd<=0: power_move(i,corner)
					else: shoot(i,corner)
				else:
					speed=10.3
					var defender=nearest(1-team,a.pos)
					var offset=p[defender].pos-a.pos
					# Cut across the defender's approach instead of running into them.
					if offset.length()<4 and offset.dot(f)>-0.5:
						var side=1 if offset.x<0 else -1
						target=a.pos+Vector2(side*1.4,f.y)
						if (i in DASH or i==5) and a.cd<=0:
							power_move(i,Vector2(side*0.5,f.y).normalized())
					if a.hold>1.6 and a.guard<=0: pass_ball(i,f,0)
			elif i%11==0:
				if threat==i and not selected.is_empty():
					# Track the shot intersection and commit when it enters saving range.
					var goal_x=ball.x+(-48*f.y-ball.y)*velocity.x/velocity.y
					target.x=clampf(goal_x,-3.65,3.65)
					var reach=absf(goal_x-a.pos.x)
					var friendly=false
					for controlled in selected.values():
						if (controlled<11)==(i<11): friendly=true
					# Give allied keepers time to set their guard before a fast
					# angled shot. Diving too early previously locked out a save.
					var remaining=Vector2(goal_x,-48*f.y).distance_to(ball)
					var arrival=flight_time(remaining,velocity.length(),acceleration)
					if friendly and a.action=="" and a.cd<=0 and arrival<.34 and absf(ball.y)<47.5:
						power_move(i,f)
					elif (not friendly or a.cd>0) and a.action=="" and a.pos.distance_to(ball)<10:
						if reach>2.5:
							a.dash=Vector2(signf(goal_x-a.pos.x),0)
							animate(i,"dive",.55)
							a.cd=maxf(a.cd,2.)
						elif a.cd<=0: power_move(i,f)
				elif threat==i and a.cd<=0 and a.pos.distance_to(ball)<14:
					var offset=ball.x+(-48*f.y-ball.y)*velocity.x/velocity.y-a.pos.x
					# A keeper occasionally anticipates a corner, but cannot cover both every time.
					var read_corner=charge>0 and int(clock/3.0)%3==1
					if read_corner and i==11 and absf(offset)>1.7:
						a.dash=Vector2(signf(offset),0)
						a.cd=6.0
						animate(i,"dive",0.55)
					elif read_corner or absf(offset)<(3.4 if charge>0 else 1.8):
						power_move(i,f)
				if threat!=i or selected.is_empty(): target.x=clampf(ball.x*(0.23 if threat==i and int(clock/3.0)%2==1 else 0.64),-3.5,3.5)
				speed=7.8
			elif i==chase[team] and not attack:
				target=ball+(velocity*0.1 if owner<0 else p[owner].dir*1.4)
				if owner>=0 and p[owner].windup>.22 and a.action=="" and a.burst_cd<=0 and a.stamina>=25 and a.pos.distance_to(ball)<6.4:
					slide(a,a.pos.direction_to(ball))
				speed=11.9
			else:
				target.y=clampf(target.y+ball.y*0.68+f.y*(19 if attack else 3),-43,43)
				target.x+=ball.x*0.24
				if last>=0 and owner<0 and (last<11)==(i<11) and i==chase[team]: target=ball
			# Brake as we approach a moving formation target. A binary distance
			# cutoff otherwise alternates idle and full-speed running each tick.
			if i in helpers:
				var mate=p[helpers[i]]
				target=mate.pos+mate.pos.direction_to(a.pos)*1.05
				speed=10.
			var gap=target-a.pos
			var desired=gap.limit_length(1.0)*speed if gap.length_squared()>0.01 else Vector2.ZERO
			a.steering=a.steering.move_toward(desired,dt*34.0)
			if a.steering.length()>0.2:
				move=a.steering/speed
			elif i!=owner and a.pos.distance_squared_to(ball)>1.0:
				a.dir=a.dir.rotated(clampf(a.dir.angle_to(ball-a.pos),-7*dt,7*dt))
		if i==receiver and owner<0 and velocity.length_squared()>1.0:
			# Assist first touch across the lane while allowing a run upfield.
			var axis=velocity.normalized()
			var gap=a.pos-ball
			if gap.dot(axis)>0:
				var lateral=gap-axis*gap.dot(axis)
				var along=clampf(move.dot(axis),-0.75,0.60) if i in humans else 0.0
				move=(axis*along-lateral*0.65).limit_length()
			else: receiver=-1
		if a.action in ["roll","jump","dash"]:
			move=a.dash
			speed=10 if i==5 else DASH[i][0]
			if i in [7,17]:
				move=move.rotated((1 if i==7 else -1)*sin(TAU*a.time/a.duration)*1.22)
			if owner>=0 and (owner<11)!=(i<11) and p[owner].guard<=0 and a.pos.distance_to(ball)<(1.7 if i==5 else DASH[i][2]):
				possess(i)
		if a.burst>0 and a.action=="":
			move=a.burst_dir
			speed=6.+13.*a.burst/.43
			a.dir=move
			var toe=a.pos+move*1.12
			var gap=Geometry2D.get_closest_point_to_segment(ball,a.pos,toe+move*speed*dt).distance_to(ball)
			if gap<.68 and height<.85 and charge<=0 and (owner<0 or ((owner<11)!=(i<11) and p[owner].guard<=0)):
				if owner>=0: hit(owner,32,move)
				possess(i)
				lock=.55
		elif a.action not in ["kick","air_kick","header","spin","sky","flurry","dive","launch"]:
			if i in humans:
				a.dir=move.normalized() if move!=Vector2.ZERO else aim_input(cmd,a.dir)
			elif move!=Vector2.ZERO:
				a.dir=a.dir.rotated(clampf(a.dir.angle_to(move),-10*dt,10*dt))
		a.speed=move.length()*speed
		a.pos+=move*speed*dt
		a.pos.x=clampf(a.pos.x,-31.5,31.5)
		a.pos.y=clampf(a.pos.y,-47.5,47.5)
	for i in 22:
		for j in range(i):
			var delta=p[i].pos-p[j].pos
			if absf(p[i].air-p[j].air)<1.5 and delta.length_squared()<0.64:
				var shift=delta.normalized()*(0.8-delta.length())*0.5
				p[i].pos+=shift
				p[j].pos-=shift
	update_ball(dt,humans)

func update_ball(dt,humans):
	var previous=ball
	if owner>=0:
		var a=p[owner]
		held_ball(owner)
		if lock<=0 and a.guard<=0 and a.air<.65:
			var enemy=nearest(int(owner<11),ball,humans.keys(),true)
			if enemy>=0 and p[enemy].action not in FALLEN and p[enemy].burst<=0 and p[enemy].pos.distance_to(ball)<1.25: possess(enemy)
	else:
		var speed=velocity.length()
		var next_speed=maxf(0.0,speed+acceleration*dt)
		var axis=velocity.normalized()
		ball+=axis*(speed+next_speed)*0.5*dt
		velocity=axis*next_speed
		height+=(lift-6.5*dt)*dt
		lift-=13*dt
		if charge>0 and heavy_shot and cannon<=0 and height<2.0:
			for j in 22:
				if (j<11)==(last<11) or j%11==0 or p[j].air>.5: continue
				var contact_point=Geometry2D.get_closest_point_to_segment(p[j].pos,previous,ball)
				if contact_point.distance_to(p[j].pos)<.87 and (p[j].action!="down" or height<.72): hit(j,48,axis)
		if cannon>0:
			# Sweep the whole segment so distant players cannot be skipped.
			for j in range(12,22):
				var rival=p[j]
				if rival.action=="knocked": continue
				var contact=Geometry2D.get_closest_point_to_segment(rival.pos,previous,ball)
				if rival.pos.distance_to(contact)<1.6+1.4*cannon:
					hit(j,45,axis+contact.direction_to(rival.pos)*0.6,true)
		if height<0.22:
			height=0.22
			lift=absf(lift)*0.43
		for i in 22:
			if lock>0 and i==last: continue
			var a=p[i]
			if a.action in FALLEN: continue
			var keeper=i%11==0
			var reach=1.85 if i==receiver else 1.05
			if keeper and a.action=="dive": reach=3.45 if i==11 else 2.85
			elif keeper: reach=2.2 if i==11 or fast_hands else 1.95
			if a.burst>0: continue
			if a.guard>0:
				if keeper: reach=5.8
				elif i==2: reach=3.2
				elif i in DASH: reach=DASH[i][2]
			if charge>0 and a.guard<=0 and not (i==11 and a.action=="dive") and (not keeper or i in humans or absf(ball.x-a.pos.x)>0.8): continue
			if a.pos.distance_to(ball)>reach: continue
			if height>(3.3 if keeper else (2.3 if i==2 else 1.4))+a.air: continue
			if a.air>height+0.3: continue
			if keeper and charge>0:
				if a.health<=18. and a.guard<=0 and a.action!="dive":
					hit(i,55,axis)
					continue
				if a.health<=45 and not a.torn:
					a.torn=true
					a.tear_age=0.
				a.health=maxf(8.,a.health-32.)
				a.hurt=4.
			if i==11 and a.action=="dive":
				catch_special(i,true)
			elif a.action=="save" and (i==2 or i==11 or (i==0 and not fast_hands and (torso_keeper or threat==0))):
				catch_special(i)
			else:
				possess(i)
				if keeper: animate(i,"save",0.6)
			break
	if absf(ball.y)>48:
		if absf(ball.x)<4.5 and height<2.6:
			var team=int(ball.y>0)
			var portion=clampf((48*signf(ball.y)-previous.y)/(ball.y-previous.y),0.,1.)
			impact=Vector3(lerpf(previous.x,ball.x,portion),height,48*signf(ball.y))
			score[team]+=1
			banner="SHAOLIN   •   GOAL" if team==0 else "TEAM EVIL   •   GOAL"
			var keepers=[p[0],p[11]]
			kickoff(1-team)
			for j in 2:
				p[j*11].torn=keepers[j].torn
				p[j*11].health=keepers[j].health
			pause_time=1.7 if selected.is_empty() else GOAL_SECONDS
		else:
			acceleration=-4.5
			cannon=0.0
			ball.y=signf(ball.y)*47.95
			velocity.y*=-0.68
	if absf(ball.x)>32:
		acceleration=-4.5
		cannon=0.0
		ball.x=signf(ball.x)*31.95
		velocity.x*=-0.68
