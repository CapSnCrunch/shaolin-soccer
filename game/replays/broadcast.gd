extends RefCounted
## A replay is a range of 60 Hz ticks from an AI fixture, never a second ball simulation.
const RATE=60
const DT=1.0/RATE
const PLAYS=["spin","sky","header","flurry","jump","trap","grip","spiral","knocked"]
var game
var moments=[]
var tick=0
var length=0
var index=0
var reel=false
var recording=false
var finished=false
var fixed_camera=false
var slow=false
var skip_tick=false
var notice=""
var notice_until=0
var last_goal=Vector3.ZERO
var camera_anchor=Vector3.ZERO
var snapped=true
var hold=0
var zoom=0
var beat=""
var marks_path="user://cup_bookmarks.json"
var previous_move=""


func start(state,args):
	game=state
	moments=[]
	index=0
	recording="--record" in args
	reel="--highlights" in args or "--saved" in args
	if reel:
		if "--saved" in args:
			moments=read_marks()
			if moments.is_empty():
				print("No saved plays. Using automatic highlights.")
		if moments.is_empty(): find_moments()
		seek(0)
	else:
		reset_match()

func reset_match():
	game.selected.clear()
	game.score=[0,0]
	game.clock=180.0
	game.pause_time=0.0
	game.banner=""
	game.kickoff(0)
	tick=0
	finished=false
	snapped=true
	previous_move=""
	clear_cut()

func simulate():
	var before=game.score[0]+game.score[1]
	var origin=game.ball
	var altitude=game.height
	var was_goal=game.pause_time>0
	game.step(DT,{})
	tick+=1
	if was_goal and game.pause_time<=0: snapped=true
	if game.score[0]+game.score[1]>before:
		last_goal=Vector3(origin.x,altitude,origin.y)
		# Vary restart positions deterministically, so clips can be regenerated.
		for j in 22:
			if j%11==0 or j==game.owner: continue
			game.p[j].pos.x+=sin((before+1)*3.1+j*1.79)*2.7
		return true
	return false

func find_moments():
	reset_match()
	var old=[]
	old.resize(22)
	var candidates=[]
	var active={}
	while game.clock>0:
		var goal=simulate()
		var names=[]
		for j in 22:
			var action=game.p[j].action
			if action!=old[j] and action in PLAYS:
				names.append(action)
			old[j]=action
		if goal: names.append("goal")
		if names.is_empty(): continue
		if active.is_empty() or tick>active.event+165:
			active={"start":maxi(0,tick-110),"event":tick,"end":tick+178,"plays":[]}
			candidates.append(active)
		active.event=tick
		active.end=tick+(95 if goal else 160)
		for action in names:
			if not active.plays.has(action): active.plays.append(action)
	length=tick
	moments=[]
	var seen={}
	for entry in candidates:
		var key=" + ".join(entry.plays)
		if seen.has(key): continue
		seen[key]=true
		var begin=entry.start
		if not moments.is_empty(): begin=maxi(begin,moments[-1][1])
		if begin>=entry.event: continue
		moments.append([begin,mini(entry.end,length),key.to_upper()])
		if moments.size()==8: break
	if moments.is_empty(): moments.append([0,mini(length,480),"KICKOFF"])

func seek(which):
	index=wrapi(which,0,moments.size())
	var start_tick=int(moments[index][0])
	if tick>start_tick or index==0 or game.clock<=0: reset_match()
	while tick<start_tick: simulate()
	finished=false
	snapped=true
	skip_tick=false
	clear_cut()

func clear_cut():
	hold=0
	zoom=0
	beat=""

# Freeze simulation ticks while the lens moves. Never change the outcome of a play.
func emphasize():
	var key=""
	for i in [0,11,2,10,21,20,9,5]:
		var a=game.p[i]
		var phase=1.0-a.time/a.duration
		if a.action=="spin" and phase<.22:
			key="boot" if phase>=.09 else ""
		elif a.action in ["spin","sky","header","flurry","jump"] and phase>=.46 and game.owner==i:
			key=a.action
		elif a.action in ["grip","spiral","trap"] and game.owner==i and phase>=.05:
			key=a.action
		if key!="": break
	if key!=beat and key!="":
		hold=18 if key in ["grip","spiral","boot"] else 12
		zoom=hold
	beat=key

func advance():
	if finished: return
	if fixed_camera: clear_cut()
	if hold>0:
		hold-=1
		return
	if slow:
		skip_tick=not skip_tick
		if skip_tick: return
	if reel and (tick>=moments[index][1] or game.clock<=0):
		if index+1>=moments.size():
			finished=true
			return
		seek(index+1)
		return
	if game.clock<=0:
		finished=true
		return
	simulate()
	if not fixed_camera: emphasize()

func read_marks():
	if not FileAccess.file_exists(marks_path): return []
	var data=JSON.parse_string(FileAccess.get_file_as_string(marks_path))
	var valid=[]
	if data is Array:
		for pair in data:
			if pair is Array and pair.size()==3 and str(pair[0]).is_valid_float() and str(pair[1]).is_valid_float():
				var first=int(pair[0])
				var last=int(pair[1])
				if first>=0 and last>first and last<=15000 and last-first<=900:
					valid.append([first,last,"SAVED PLAY"])
	return valid

func bookmark():
	var marks=read_marks()
	var start_tick=maxi(0,tick-7*RATE)
	var end_tick=tick+2*RATE
	if reel:
		start_tick=moments[index][0]
		end_tick=moments[index][1]
	notice_until=Time.get_ticks_msec()+2200
	for mark in marks:
		if abs(mark[0]-start_tick)<30 and abs(mark[1]-end_tick)<30:
			notice="ALREADY SAVED"
			return
	marks.append([start_tick,end_tick,"SAVED PLAY"])
	var file=FileAccess.open(marks_path,FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(marks))
		file.close()
		notice="SAVED PLAY  %02d"%marks.size()
	else: notice="SAVE FAILED"

func label():
	if notice_until>Time.get_ticks_msec(): return notice
	if reel: return "REPLAY   %02d / %02d"%[index+1,moments.size()]
	return "AI MATCH"

func net_ball():
	# The simulation has already reset for kickoff. Keep the finish on screen.
	var t=clampf(1.7-game.pause_time,0,1.7)
	var depth=48+1.42*(1-exp(-t*22))-.73*smoothstep(.13,.68,t)
	var height=lerpf(last_goal.y,.22,smoothstep(.1,.64,t))+.19*maxf(0,sin((t-.64)*9))*(1-smoothstep(.64,1.15,t))
	return Vector3(last_goal.x,height,signf(last_goal.z)*depth)

func direct(world,dt):
	var ball=world.football.position
	var cam=world.cam
	cam.fov=53
	if not fixed_camera and zoom>0:
		var progress=1.0-float(hold)/zoom
		cam.fov-=11.0*smoothstep(0,.64,progress)*(1.0-smoothstep(.68,1,progress))
	if not fixed_camera: world.cinema(-1,1)
	var goal=game.pause_time>0
	var target=Vector3(ball.x,clampf(ball.y,.8,4.5),ball.z)
	if goal:
		target=last_goal.lerp(ball,.5)
		world.cut=false
		world.film=game.banner
		cam.fov=53-10*smoothstep(0,1.6,1.7-game.pause_time)
	if not world.cut:
		if snapped or previous_move!="": camera_anchor=target
		else: camera_anchor=camera_anchor.lerp(target,1-exp(-dt*10))
		var offset=Vector3(16,8.8,3.5)
		if goal: offset=Vector3(9,4,-signf(last_goal.z)*9)
		elif fixed_camera: offset=Vector3(23,15,2)
		cam.position=camera_anchor+offset
		cam.look_at(target.lerp(camera_anchor,.4))
	previous_move=world.film
	snapped=false
