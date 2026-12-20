extends RefCounted
# Bot inputs use the same command path as a local human. Off-ball players
# remain under the normal team AI. No animation or collision is scripted.
const LENGTH=240
var impacts=false
var tick=0
var focus=10
var arc=0.
var events={}
var finished=false

func reset(s):
	s.selected.clear()
	s.clock=180.
	s.score=[0,0]
	s.pause_time=0.
	s.banner=""
	s.kickoff(0)
	focus=10
	if not impacts: return
	s.selected={1:10}
	var scene=int(tick/LENGTH)
	# Clear a practice lane while retaining all 22 players.
	for i in 22:
		if i%11!=0 and i!=10 and s.p[i].pos.y<0:
			s.p[i].pos.x=22 if i%2 else -22
	match scene:
		0:
			s.p[10].pos=Vector2(0,-21)
			s.p[10].health=27.
			s.p[13].pos=Vector2(0,-30)
		1:
			s.p[10].pos=Vector2(10,-17)
			s.p[13].pos=Vector2(10,-33)
		2:
			s.p[10].pos=Vector2(0,-24)
			s.p[11].health=37.
	s.possess(10)
	s.held_ball(10)

func advance(s,dt):
	if finished:return
	if goals:
		goal_step(s,dt)
		return
	if abilities:
		ability_step(s,dt)
		return
	var commands={}
	arc=0.
	if impacts:
		var n=tick%LENGTH
		var scene=int(tick/LENGTH)
		if n==0: reset(s)
		if scene==0:
			commands[1]={"move":Vector2.UP,"charge_start":n==18,"facing":Vector2.UP,"shoot":n==57}
		else:
			arc=-1. if scene==1 else clampf((51.-n)/24.,0.,1.)
			commands[1]={"charge_start":n==10,"shoot":n==51,"arc":arc,"facing":Vector2.UP}
		if n==60:s.selected.clear()
	s.step(dt,commands)
	if impacts:
		if s.p[10].action=="tumble": events.slide=true
		if s.p[13].action=="tumble": events.spin=true
		if s.board_count>0: events.board=true
		if s.p[11].torn: events.tear=true
		if s.p[11].action=="grip": events.catch=true
		if tick%LENGTH==LENGTH-1: print("AI impact events ",events)
	var next=s.owner if s.owner>=0 else s.last
	if impacts and tick<2*LENGTH:
		if tick<LENGTH and s.p[10].action in s.FALLEN: next=10
		if tick>=LENGTH and s.p[13].action in s.FALLEN: next=13
	if next>=0 and next%11!=0 and s.pause_time<=0: focus=next
	tick+=1
	finished=(impacts and tick>=3*LENGTH) or s.clock<=0

# Normal bot inputs from set pieces. The keeper and defenders decide how to respond.
var abilities=false
const CAST=[10,5,20,9,2,21]
const TAKE=210
func ability_step(s,dt):
	var n=tick%TAKE
	var hero=CAST[int(tick/TAKE)]
	var f=s.forward(hero)
	if n==0:
		reset(s)
		focus=hero
		s.selected={1:hero}
		for j in 22:
			if j%11!=0 and j!=hero and s.p[j].pos.dot(f)>0:
				s.p[j].pos.x=21. if j%2 else -21.
		s.p[hero].pos=f*20
		if hero in [5,2]:
			for j in 3:
				s.p[12+j].pos=f*(28.+j*1.5)+Vector2((j-1)*1.4,0)
		s.possess(hero)
		s.held_ball(hero)
		events.clear()
	var aim=(f+Vector2(.24 if hero==21 else .88,0)).normalized()
	var input={"facing":f if hero in [5,2] else aim,"power":n==14}
	if hero==2: input.shoot=n==99
	if hero==5:
		input.move=f
		input.shoot=n==111
		input.charge_start=n==91
	s.step(dt,{1:input})
	for a in s.p:
		if a.action!="": events[a.action]=true
	tick+=1
	if n==TAKE-1:print("Ability take ",s.SKILLS[hero]," ",events," score ",s.score)
	finished=tick>=TAKE*CAST.size()

# Two set pieces. A second bot commits the keeper to the near post.
var goals=false
var take=0
var start_tick=0
var celebrating=false
func goal_step(s,dt):
	if tick==0:
		take=0
		start_tick=0
		celebrating=false
	var n=tick-start_tick
	var striker=10+11*take
	var keeper=11*(1-take)
	var f=s.forward(striker)
	if n==0:
		if take==0:reset(s)
		else:s.kickoff(1)
		focus=striker
		s.selected={1:striker,2:keeper}
		for j in 22:
			if j%11!=0 and j!=striker and s.p[j].pos.dot(f)>0:
				s.p[j].pos.x=21. if j%2 else -21.
		s.p[striker].pos=f*21
		s.p[keeper].pos.x=-2.9
		s.possess(striker)
		s.held_ball(striker)
	s.step(dt,{1:{"power":n==15,"facing":(f+Vector2.RIGHT).normalized()},2:{"facing":-f}})
	tick+=1
	if s.pause_time>0:
		if not celebrating:print("Goal ",s.score," at ",tick," impact ",s.impact)
		celebrating=true
	elif celebrating:
		print("Replay and celebration ended at ",tick)
		take+=1
		start_tick=tick
		celebrating=false
		finished=take==2
	elif n>240:
		push_error("Goal drill missed")
		finished=true
