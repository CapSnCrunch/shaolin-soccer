extends Node3D
const DashMotion=preload("res://game/players/dash_motion.gd")
const Sim=preload("res://game/match/simulation.gd")
var sim=Sim.new()
var lan=preload("res://game/match/lan.gd").new()
var arena=preload("res://game/stadium/arena.gd").new()
var hud=preload("res://game/presentation/hud.gd").new()
var cam=Camera3D.new()
var actors=[]
var anims=[]
var stride_speed=PackedFloat32Array()
var football=Node3D.new()
var marker=MeshInstance3D.new()
var shadow=MeshInstance3D.new()
var sfx=preload("res://game/presentation/sound.gd").new()
var yaw_input=0.0
var pitch_input=0.0
var mouse_aim=false
var current_side=1
var fx=preload("res://game/presentation/effects.gd").new()
var rigs=[]
var film=""
var drills=[10,21,5,2,20,9,3,12]
var drill_index=-1
var waiting=false
var hint=""
var scene_photos=false
var cut=false
const CLIPS={"tumble":"movement/tumble","rise":"movement/rise","down":"movement/down","hop":"leap","air_kick":"movement/air_kick","spin":"meteor","sky":"sky","jump":"leap","trap":"guard","grip":"crush","spiral":"spiral","header":"header","flurry":"volley","dive":"dive","save":"reflex","launch":"kick","kick":"kick","roll":"hook","dash":"burst","knocked":"jump"}
const TITLES={"spin":"SPIN SHOT","sky":"SKY INFERNO","trap":"TORSO CANNON","grip":"CRUSH GRIP","spiral":"SPIRAL COUNTER","header":"HAMMER HEADER","flurry":"FLURRY","jump":"SKY LEAP","launch":"RELEASE"}

var broadcast
var ai_pov
var aim_preview=preload("res://game/presentation/aim_preview.gd").new()
var seen_board=0
var sky_world=preload("res://game/stadium/atmosphere.gd").new()
var wear=preload("res://game/stadium/wear.gd").new()
var boards=preload("res://game/stadium/boards.gd").new()
var coach_cut=preload("res://game/presentation/coach_cut.gd").new()
var fans=preload("res://game/stadium/fans.gd").new()
var finish=preload("res://game/presentation/finish.gd").new()
var recorder=preload("res://game/replays/recorder.gd").new()
var theme:AudioStreamPlayer
var music_enabled=true
var pending={}
var holding_shot=false
var hints_enabled=true
var guide=0.0
var guide_side=1.0
var attacking=false
var shot_slot=-1
var shot_arc=0.0
var back_aim=false
var crowd_bed:AudioStreamPlayer
var paused=false
var previous=-1
var photo=false
var frame=0
var tag=Label3D.new()
var audio=AudioStreamPlayer.new()
var previous_owner=10
var previous_score=0

func _ready():
	get_window().title="Mountain Cup • Slide & Replay"
	add_child(boards)
	add_child(coach_cut)
	add_child(fans)
	add_child(recorder)
	add_child(lan)
	lan.configure(sim)
	var args=OS.get_cmdline_user_args()
	if not lan.online and ("--watch" in args or "--highlights" in args or "--saved" in args):
		broadcast=preload("res://game/replays/broadcast.gd").new()
		broadcast.start(sim,args)
		if broadcast.reel:
			get_window().title="Mountain Cup • AI Highlights"
			print("Highlights ready. Playing %d clips." % broadcast.moments.size())
		theme=AudioStreamPlayer.new()
		add_child(theme)
		theme.stream=load("res://assets/audio/cup-theme.wav")
		theme.volume_db=-8
		theme.finished.connect(play_theme)
		play_theme()
	else:
		theme=loop_audio("res://assets/audio/match_music.wav",-9.)
		crowd_bed=loop_audio("res://assets/audio/stadium.wav",-12.)
	if not lan.online and ("--ai-pov" in args or "--impacts" in args or "--abilities" in args or "--goals" in args):
		ai_pov=preload("res://game/replays/ai_pov.gd").new()
		ai_pov.goals="--goals" in args
		ai_pov.abilities="--abilities" in args
		ai_pov.impacts="--impacts" in args and not ai_pov.abilities and not ai_pov.goals
		ai_pov.reset(sim)
		get_window().title="Mountain Cup • AI Gameplay"
		hint="AI vs AI    •    Space  Pause    R  Restart    V  Record"
	add_child(arena)
	add_child(sky_world)
	sky_world.setup(arena)
	add_child(wear)
	arena.turf.set_shader_parameter("wear_mask",wear.mask)
	add_child(cam)
	cam.fov=53
	add_child(fx)
	add_child(sfx)
	for team in 2:
		var coach=load("res://assets/models/coach"+("gold" if team==0 else "black")+".glb").instantiate()
		add_child(coach)
		coach.position=Vector3(-34,0,9 if team==0 else -9)
		coach.rotation.y=PI/2
		var idle=coach.find_child("AnimationPlayer",true,false)
		idle.get_animation("idle").loop_mode=Animation.LOOP_LINEAR
		idle.play("idle")
	rigs.resize(22)
	actors.resize(22)
	anims.resize(22)
	stride_speed.resize(22)
	for i in 22:
		var kit="yellow" if i<11 else "black"
		if i in [1,3,5,6,8,10]: kit="yellowhair"
		if i==10: kit="striker"
		if i==5: kit="heavy"
		if i==0: kit="red"
		if i==11: kit="green"
		add_player(i,kit)
	add_child(football)
	football.add_child(load("res://assets/models/football.glb").instantiate())
	ring(marker,0.64,0.71,Color("48ffbb"))
	ring(shadow,0.31,0.345,Color.WHITE)
	add_child(tag)
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size=40
	tag.outline_size=9
	tag.modulate=Color("5affc7")
	add_child(audio)
	var layer=CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	photo="--photo" in OS.get_cmdline_user_args()
	draw_game(0)
	if "--stills" in OS.get_cmdline_user_args(): capture_actions()
	if "--review" in OS.get_cmdline_user_args():
		drill_index=0
		prepare_drill(10)

func add_player(i,kit):
	stride_speed[i]=0.0
	if actors[i]: actors[i].queue_free()
	var actor=load("res://assets/models/"+kit+".glb").instantiate()
	add_child(actor)
	actors[i]=actor
	preload("res://game/players/kit.gd").apply(actor,i,kit)
	rigs[i]=actor.find_children("*","Skeleton3D",true,false)[0]
	rigs[i].add_child(preload("res://game/players/spring_motion.gd").new())
	var anim=actor.find_child("AnimationPlayer",true,false)
	for n in ["run","idle"]: anim.get_animation(n).loop_mode=Animation.LOOP_LINEAR
	anims[i]=anim
	DashMotion.install(anim)
	var factor=[1.01,0.98,1.06,1.03,0.99,1.02,0.98,1.04,1.0,1.03,1.01][i%11]
	actor.scale=Vector3(1.13 if i in [2,11] else factor,factor,factor)

func ring(node,r1,r2,color):
	var mesh=TorusMesh.new()
	mesh.inner_radius=r1
	mesh.outer_radius=r2
	node.mesh=mesh
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=color
	node.material_override=mat
	add_child(node)

func sphere(parent,r,color):
	var node=MeshInstance3D.new()
	var mesh=SphereMesh.new()
	mesh.radius=r
	mesh.height=r*2
	mesh.radial_segments=16
	mesh.rings=8
	node.mesh=mesh
	var mat=StandardMaterial3D.new()
	mat.albedo_color=color
	node.material_override=mat
	parent.add_child(node)
	return node

func kick_sound():
	if DisplayServer.get_name()=="headless": return
	var stream=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=22050
	var samples=PackedByteArray()
	var length=3100
	samples.resize(length*2)
	for i in length:
		var t=i/22050.0
		var hz=115.0
		var wave=sin(TAU*t*hz*exp(-4*t))
		samples.encode_s16(i*2,int(wave*6500*exp(-t*28)))
	stream.data=samples
	audio.stream=stream
	audio.play()

func _exit_tree():
	if mouse_aim: Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func reset_aim():
	yaw_input=0
	pitch_input=0
	mouse_aim=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func loop_audio(path,db):
	var sound=AudioStreamPlayer.new()
	add_child(sound)
	var wav=load(path) as AudioStreamWAV
	if wav:
		wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin=0
		wav.loop_end=roundi(wav.get_length()*wav.mix_rate)
		sound.stream=wav
		sound.volume_db=db
		if DisplayServer.get_name()!="headless": sound.play()
	return sound

func play_theme():
	if DisplayServer.get_name()!="headless" and music_enabled and broadcast.reel and not broadcast.finished:
		theme.play()

func watch_input(e):
	if broadcast.recording or not (e is InputEventKey and e.pressed and not e.echo): return
	match e.keycode:
		KEY_SPACE,KEY_ESCAPE:
			paused=not paused
			for anim in anims: anim.active=not paused
		KEY_M:
			music_enabled=not music_enabled
			if music_enabled: play_theme()
			else: theme.stop()
		KEY_C: broadcast.fixed_camera=not broadcast.fixed_camera
		KEY_H: broadcast.bookmark()
		KEY_S: broadcast.slow=not broadcast.slow
		KEY_LEFT,KEY_RIGHT:
			if broadcast.reel: broadcast.seek(broadcast.index+(1 if e.keycode==KEY_RIGHT else -1))
		KEY_R:
			if broadcast.reel: broadcast.seek(0)
			else: broadcast.reset_match()
		KEY_TAB:
			broadcast.start(sim,["--watch"] if broadcast.reel else ["--highlights"])
		KEY_ENTER:
			if not broadcast.read_marks().is_empty(): broadcast.start(sim,["--saved"])
	if e.keycode in [KEY_TAB,KEY_ENTER,KEY_R]:
		theme.stop()
		play_theme()
	if broadcast.snapped and e.keycode in [KEY_LEFT,KEY_RIGHT,KEY_R,KEY_TAB,KEY_ENTER]:
		paused=false
		for anim in anims: anim.active=true

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_V and not (broadcast and broadcast.recording):
		recorder.toggle()
		return
	if ai_pov:
		if e is InputEventKey and e.pressed and not e.echo:
			match e.keycode:
				KEY_SPACE,KEY_ESCAPE:
					paused=not paused
					for a in anims:a.active=not paused
				KEY_N: theme.stream_paused=not theme.stream_paused
				KEY_R:
					ai_pov.tick=0
					ai_pov.finished=false
					ai_pov.reset(sim)
					previous=-1
					paused=false
					for a in anims:a.active=true
		return
	if broadcast:
		watch_input(e)
		return
	if e is InputEventMouseButton and not paused and sim.pause_time<=0:
		if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
			if holding_shot:
				holding_shot=false
				pending.cancel=true
			else: reset_aim()
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:
				holding_shot=true
				back_aim=Input.is_key_pressed(KEY_S)
				shot_slot=sim.selected.get(lan.local_id,10)
				shot_arc=0.
				pending.charge_start=true
				mouse_aim=true
				Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			elif holding_shot:
				holding_shot=false
				if sim.selected.get(lan.local_id,10)==shot_slot: pending.shoot=true
				else: pending.cancel=true
	if e is InputEventMouseMotion and mouse_aim and not paused:
		yaw_input=wrapf(yaw_input+e.relative.x*.004,-PI,PI)
		if holding_shot: shot_arc=clampf(shot_arc-e.relative.y*.009,-1,1)
		else: pitch_input=clampf(pitch_input+e.relative.y*.0025,-.18,.48)
	if e is InputEventKey and e.pressed and not e.echo:
		if holding_shot and e.keycode in [KEY_CTRL,KEY_X,KEY_E,KEY_Q,KEY_F,KEY_ESCAPE,KEY_TAB,KEY_P]:
			holding_shot=false
			pending.cancel=true
		match e.keycode:
			KEY_ESCAPE:
				reset_aim()
				if not lan.online:
					paused=not paused
					for a in anims: a.active=not paused
					pending.clear()
					pending.cancel=true
			KEY_J: hints_enabled=not hints_enabled
			KEY_N:
				music_enabled=not music_enabled
				theme.stream_paused=not music_enabled
			KEY_R:
				if drill_index>=0: end_drill()
				elif sim.clock<=0:
					boards.reset_boards(); wear.reset_wear()
					finish.frames.clear()
					lan.restart()
			KEY_SPACE: pending.jump=true
			KEY_CTRL,KEY_X: pending.burst=true
			KEY_E: pending["pass"]=true
			KEY_Q: pending["switch"]=true
			KEY_F: pending.power=true
			KEY_TAB:
				if not lan.online:
					var i=sim.selected[1]
					sim.selected[1]=(i+11)%22
			KEY_G:
				if not lan.online:
					prepare_drill(10)
					drill_index=0
					sim.p[10].pos=Vector2(11,-17)
					sim.p[13].pos=Vector2(11,-38)
					for n in range(12,22):
						if n!=13: sim.p[n].pos=Vector2(-20+(n%4)*2,-4.+n*.8)
					sim.held_ball(10)
					hint="Hold left click   •   Aim low   •   Release above 80%"
			KEY_P:
				if not lan.online:
					drill_index=(drill_index+1)%(drills.size()+1)
					if drill_index==drills.size():
						end_drill()
					else: prepare_drill(drills[drill_index])
			KEY_K:
				if not lan.online:
					var next=1 if not (sim.fast_hands or sim.torso_keeper) else (2 if sim.fast_hands else 0)
					keeper(next)
			KEY_M:
				if not lan.online: get_tree().change_scene_to_file("res://game/studio/studio.tscn")
			_:
				if e.keycode>=KEY_1 and e.keycode<=KEY_9 and not lan.online:
					var slot=[8,10,9,1,2,5,3,4,6,7][e.keycode-KEY_0]
					sim.selected[1]=slot+11*int(sim.selected[1]>=11)

func _physics_process(dt):
	if paused or photo or scene_photos: return
	if ai_pov:
		if ai_pov.finished:
			if ai_pov.impacts and "--fixture" in OS.get_cmdline_user_args():
				ai_pov.impacts=false
				ai_pov.finished=false
				ai_pov.tick=0
				ai_pov.reset(sim)
				previous=-1
			elif "--record" in OS.get_cmdline_user_args(): get_tree().quit()
			else:
				ai_pov.tick=0
				ai_pov.finished=false
				ai_pov.reset(sim)
			return
		if ai_pov.goals: hint=""
		if ai_pov.abilities and ai_pov.tick%ai_pov.TAKE==0:
			hint=Sim.SKILLS[ai_pov.CAST[int(ai_pov.tick/ai_pov.TAKE)]].to_upper()
			previous=-1
			finish.frames.clear()
		if ai_pov.impacts and ai_pov.tick%ai_pov.LENGTH==0:
			previous=-1
			finish.frames.clear()
		ai_pov.advance(sim,dt)
		update_score()
		return
	if broadcast:
		broadcast.advance()
		if broadcast.finished:
			theme.stop()
			if broadcast.recording:
				print("Reel complete. Played %d clips." % (broadcast.index+1))
				get_tree().quit()
		update_score()
		return
	if sim.pause_time>0:
		holding_shot=false
		pending.clear()
	if waiting:
		if not (pending.get("charge_start",false) or pending.get("power",false) or pending.get("shoot",false) or pending.get("pass",false) or pending.get("jump",false) or pending.get("burst",false)): return
		waiting=false
		hint="R   Return to match"
	var side=1 if sim.selected.get(lan.local_id,10)<11 else -1
	pending.move=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))).normalized()*side
	pending.move=pending.move.rotated(yaw_input)
	if mouse_aim:
		var reverse=back_aim and (holding_shot or pending.get("shoot",false))
		pending.facing=Vector2.UP.rotated(yaw_input)*side*(-1 if reverse else 1)
	pending.arc=shot_arc if holding_shot or pending.get("shoot",false) else 0.
	pending.sprint=Input.is_key_pressed(KEY_SHIFT)
	lan.tick(dt,pending)
	pending={}
	update_score()

func update_score():
	var total=sim.score[0]+sim.score[1]
	if total!=previous_score:
		arena.set_score(sim.score[0],sim.score[1])
	elif previous_owner>=0 and sim.owner<0 and sim.charge<=0: kick_sound()
	previous_owner=sim.owner
	previous_score=total

func xyz(point,h=0.0):
	return Vector3(point.x,h,point.y)

func _process(dt):
	draw_game(dt)
	frame+=1
	if photo and frame==10:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://pitch.png"))
		get_tree().quit()

func draw_game(dt):
	if not broadcast:
		theme.volume_db=lerpf(theme.volume_db,-15. if sim.pause_time>0 or paused else -9.,1.-exp(-dt*6))
		crowd_bed.volume_db=lerpf(crowd_bed.volume_db,-8. if sim.threat>=0 else -12.,1.-exp(-dt*5))
	var id=ai_pov.focus if ai_pov else sim.selected.get(lan.local_id,10)
	var side=1 if id<11 else -1
	if broadcast:
		theme.stream_paused=paused
		id=sim.owner if sim.owner>=0 else sim.last
		if broadcast.snapped:
			previous=-1
			fx.waves.clear()
			sfx.score_total=sim.score[0]+sim.score[1]
			fx.goals=sfx.score_total
			arena.set_score(sim.score[0],sim.score[1])
	if not broadcast and finish.showing and sim.pause_time<=0: previous=-1
	if broadcast and (broadcast.hold>0 or paused or broadcast.finished): dt=0
	var positions=[]
	for i in 22:
		var a=sim.p[i]
		var model=actors[i]
		if i%11==0:
			var cloth=model.get_meta("kit_material")
			cloth.set_shader_parameter("tear",smoothstep(.04,.5,a.tear_age) if a.torn else 0.)
		positions.append(a.pos)
		if sim.pause_time>0 and (not broadcast or not broadcast.snapped):
			anims[i].speed_scale=0
		else:
			pose(i,dt)
			if broadcast:
				if dt==0: anims[i].speed_scale=0
				elif broadcast.slow: anims[i].speed_scale*=.5
	var target=broadcast.net_ball() if broadcast and sim.pause_time>0 else ball_target()
	if not broadcast:
		if not paused: finish.time+=dt
		target=finish.sample(self,target)
	if not paused:
		var movement=target-football.position
		if movement.length()>0.001: football.rotate(Vector3.UP.cross(movement).normalized() if Vector2(movement.x,movement.z).length()>0 else Vector3.RIGHT,movement.length()/.188)
		if sim.owner>=0 and sim.p[sim.owner].action in ["spiral","trap"]:
			var hold=sim.p[sim.owner]
			football.rotate_y((15+minf(1,hold.hold/1.5)*34)*dt)
			football.rotate_x(16*dt)
		football.position=target
	var focus=actors[id].position
	focus.y=0
	var follow_air=sim.p[id].air if sim.p[id].action in ["jump","hop","air_kick"] else 0.
	if current_side!=side:
		current_side=side
		yaw_input=0
		pitch_input=0
	marker.position=focus+Vector3.UP*0.06
	shadow.position=Vector3(target.x,0.05,target.z)
	tag.position=focus+Vector3.UP*2.32
	tag.text="▼"
	var camera_yaw=yaw_input
	if (holding_shot and back_aim and sim.owner==id) or (ai_pov and id==13 and sim.p[id].action in Sim.FALLEN):
		camera_yaw+=PI
	var desired=focus+Vector3(-1.48*side,2.45+pitch_input*4.5+follow_air*.78,(5.35+follow_air*.26)*side).rotated(Vector3.UP,-camera_yaw)
	cam.position=desired if previous!=id or cut or mouse_aim else cam.position.lerp(desired,1-exp(-dt*18))
	cam.look_at(focus+Vector3(-0.60*side,1.04-pitch_input*2+follow_air*.75,-3.5*side).rotated(Vector3.UP,-camera_yaw))
	cut=false
	film=""
	fx.replay_trail=false
	if broadcast: broadcast.direct(self,dt)
	else:
		if not paused and not (ai_pov and sim.p[id].action=="tumble"): cinema(id,side)
		var boost=clampf((sim.p[id].speed-9.6)/7.2,0,1)
		var lens=53+boost*5+minf(1,sim.p[id].burst/.13)*5
		cam.fov=53 if cut else lerpf(cam.fov,lens,1-exp(-dt*12))
		finish.direct(self)
	for node in [marker,shadow,tag]: node.visible=not cut and not broadcast
	sky_world.update_weather(0. if paused else dt,sim)
	arena.crowd.update_crowd(0. if paused else dt,sim.pause_time>0)
	arena.set_time(sim.clock)
	if not paused:
		wear.update_wear(dt,sim,football)
		arena.turf.set_shader_parameter("wear_time",180.-sim.clock)
	if sim.board_count!=seen_board:
		seen_board=sim.board_count
		var at=xyz(sim.board_point,.54)
		boards.hit(at,xyz(sim.board_direction))
		arena.shock(at)
		sfx._play("catch",.65,-4.)
	if not paused and dt>0:
		fx.update_fx(dt,sim,actors,football,arena)
		if not scene_photos: sfx.update_audio(sim)
	previous=id
	if broadcast:
		hud.state={"watch":true,"score":sim.score,"clock":sim.clock,"banner":sim.banner,"cinematic":film,"paused":paused,"network":broadcast.label(),"recording":broadcast.recording,"finished":broadcast.finished,"slow":broadcast.slow,"reel":broadcast.reel,"notice":broadcast.notice_until>Time.get_ticks_msec()}
		return
	var role=["Keeper","Left back","Centre back","Centre back","Right back","Wing","Midfield","Midfield","Wing","Forward","Striker"][id%11]
	update_guide(id,dt)
	var arc=ai_pov.arc if ai_pov else shot_arc
	var preview=[]
	if not cut and sim.owner==id and sim.p[id].windup>0 and sim.pause_time<=0:
		preview=aim_preview.project(sim,id,arc,cam)
	hud.state={"path":preview,"guide":guide,"attack":attacking,"assist":sim.p[id].assist,"arc":arc,"health":sim.p[id].health,"windup":sim.p[id].windup,"stamina":sim.p[id].stamina,"dash_cd":sim.p[id].burst_cd,"threat":sim.threat,"action":sim.p[id].action,"cinematic":film,"online":lan.online,"drill":hint if film.is_empty() else "","score":sim.score,"clock":sim.clock,"banner":film if sim.pause_time>0 else sim.banner,"skill":"Quick hands" if id==0 and sim.fast_hands else ("Torso cannon" if id==0 and sim.torso_keeper else Sim.SKILLS[id]),"role":"#%d   %s"%[Sim.NUM[id],role.to_upper()],"cooldown":sim.p[id].cd,"owned":sim.owner==id,"team":int(id>=11),"players":positions,"selected":id,"ball":sim.ball,"network":"AI vs AI" if ai_pov else lan.status,"paused":paused}

func update_guide(id,dt):
	attacking=sim.owner>=0 and (sim.owner<11)==(id<11)
	var target=sim.forward(id)*48 if attacking else sim.ball
	var delta=target-sim.p[id].pos
	var front=Vector2(-cam.global_basis.z.x,-cam.global_basis.z.z).normalized()
	var bearing=front.angle_to(delta)
	var strength=0.
	if hints_enabled and not cut and not paused and sim.clock>0 and delta.length()>2.:
		if absf(bearing)<PI-.12: guide_side=signf(bearing)
		strength=smoothstep(.42,.91,absf(bearing))*guide_side
	guide=lerpf(guide,strength,1-exp(-dt*10))

func pose(i,dt):
	var a=sim.p[i]
	var model=actors[i]
	var t=clampf(1-a.time/a.duration,0,1)
	var angle=atan2(a.dir.x,a.dir.y)
	var tilt=0.0
	var roll=0.0
	var pos=xyz(a.pos,a.air)
	var anim=anims[i]
	# Filter cadence only. Movement, input and timed ball contact remain immediate.
	if not paused:
		stride_speed[i]=lerpf(stride_speed[i],a.speed,1.0-exp(-dt*15.0))
	var threshold=0.42 if anim.current_animation=="run" else 0.95
	var motion=CLIPS.get(a.action,"run" if stride_speed[i]>threshold else "idle")
	var phase=t
	var winding=a.windup>0 and a.action in ["","hop"]
	var lunging=not winding and a.action=="" and a.burst_cd>Sim.BURST_COOLDOWN-DashMotion.LENGTH
	if winding:
		motion="movement/air_charge" if a.action=="hop" else "movement/windup"
		phase=minf(.9999,a.windup)
	if lunging:
		motion="movement/dash"
		phase=clampf((Sim.BURST_COOLDOWN-a.burst_cd)/DashMotion.LENGTH,0,1)
	match a.action:
		"spin":
			angle+=TAU*smoothstep(.24,.72,t)
			roll=TAU*smoothstep(.20,.85,t)
		"tumble":
			tilt=TAU*(1.-pow(1.-t,1.5))*2.
			roll=sin(TAU*t)*.83
			angle+=sin(t*TAU)*.38
		"roll": tilt=TAU*t
		"knocked": tilt=-TAU*t
		"dive": roll=-a.dash.x*sin(PI*t)*1.22
		"grip":
			phase=minf(.72,t*6+.44)
			if a.hang:
				motion="dive"
				phase=.5
				roll=-.92
				pos.y=.86
		"trap": phase=minf(.39,.22+t*1.5)
		"launch": motion="guard" if i==2 or (i==0 and sim.torso_keeper) else "kick"
	if not anim.has_animation(motion): motion="idle"
	var yaw=angle if previous<0 or a.action!="" or a.burst>0 or winding else lerp_angle(model.rotation.y,angle,1-exp(-dt*18))
	if a.action=="" and a.speed>1 and not lunging:
		var delta_yaw=angle_difference(yaw,angle)
		roll=clampf(-delta_yaw*.24,-.18,.18)*minf(a.speed/9,1)
		tilt=clampf((a.speed-9.6)*.009,0,.15)
	model.rotation=Vector3(tilt,yaw,roll)
	var destination=pos+Vector3.UP*.89-model.basis.orthonormalized().y*.89
	if a.action=="air_kick": phase=maxf(t,smoothstep(0.,.37,a.duration-a.time))
	if a.action=="tumble": destination=pos+Vector3.UP*.57-model.basis.orthonormalized()*Vector3(0,1.08,.27)
	if previous>=0 and a.action=="" and model.position.distance_to(destination)<1.5:
		model.position=model.position.lerp(destination,1-exp(-dt*42))
	else: model.position=destination
	if anim.current_animation!=motion:
		anim.play(motion,0.0 if lunging or winding or a.action!="" else .11)
		if motion=="idle": anim.seek((i%8)*.19)
		if motion=="run": anim.seek(fmod(i*.381966,1.0)*anim.get_animation("run").length)
	if (a.action!="" or lunging or winding) and motion!="idle":
		anim.speed_scale=0
		anim.seek(phase*anim.get_animation(motion).length,true)
		anim.advance(0)
	else:
		# The baked sole travels 0.1 metres per 60 Hz stance sample.
		anim.speed_scale=clampf(stride_speed[i]/6.0,.58,1.65) if motion=="run" else 1

func joint(i,bone,offset=Vector3.ZERO):
	var rig=rigs[i]
	return rig.global_transform*rig.get_bone_global_pose(rig.find_bone(bone))*offset

func ball_target():
	var i=sim.owner
	var target=xyz(sim.ball,sim.height)
	if i<0: return target
	var a=sim.p[i]
	var f=xyz(a.dir)
	var t=1-a.time/a.duration
	match a.action:
		"grip":
			return joint(i,"fore1",Vector3(0,-.32,0))+f*.145
		"jump","sky":
			var feet=(joint(i,"foot1")+joint(i,"foot-1"))*.5
			return feet+Vector3.UP*.125+f*.085
		"spiral":
			var palm=joint(i,"fore1",Vector3(0,-.32,0))
			return target.lerp(palm+Vector3.UP*.25,smoothstep(.22,.55,t))
		"trap": return target-f*.048
		"spin":
			var strike=joint(i,"foot1")+Vector3.UP*.17+f*.21
			# Keep the ball outside the boot insert until the launch begins.
			var setup=xyz(a.pos,.21)+f*.87
			return setup.lerp(strike,smoothstep(.21,.33,t))
		"header": return joint(i,"head")+f*.225+Vector3.UP*.16
		"":
			# Time the nudge to the leading boot, then let the player catch up.
			# Only the visual offset changes. LAN interception rules still use sim.ball.
			var run=anims[i]
			var pace=clampf(a.speed/8.0,0,1)
			var phase=0.0
			if run.current_animation=="run":
				phase=fposmod(run.current_animation_position/run.current_animation_length+.09,1.0)
			var step=fmod(phase*2,1.0)
			var glide=sin(PI*pow(step,.7))
			var lead=lerpf(.41,.61+.49*glide,pace)
			var lateral=lerpf(.18,cos(phase*TAU)*.135,pace)
			var travel=actors[i].basis.z
			travel.y=0
			travel=travel.normalized()
			var contact=actors[i].position+travel*lead+Vector3(travel.z,0,-travel.x)*lateral
			contact.y=.189+.047*glide*pace
			return contact
	return target

func cinema(id,side):
	# Presentation only. Both teams keep the same simulation time and counter window.
	if waiting or sim.clock<=0 or sim.pause_time>0: return
	for k in [0,11]:
		var keeper_state=sim.p[k]
		if keeper_state.torn and keeper_state.tear_age<.92 and sim.owner==k:
			var focus=xyz(keeper_state.pos,1.3)
			var f=xyz(sim.forward(k))
			cam.position=focus+f*(3.1-keeper_state.tear_age*.82)+f.cross(Vector3.UP)*1.14+Vector3.UP*.22
			cam.look_at(focus)
			cut=true
			film="LAST STAND   •   KEEPER %d HP"%roundi(keeper_state.health)
			return
	var who=-1
	for i in [0,11,2,10,21,20,9,5]:
		if sim.p[i].action in TITLES:
			who=i
			break
	if who>=0 and sim.owner<0 and sim.last==who and sim.charge>0:
		who=-1
	if who<0:
		if sim.owner<0 and sim.charge>0 and sim.last in [0,2,9,10,20,21] and sim.velocity.length()>15:
			var flight=xyz(sim.velocity.normalized())
			cam.position=football.position-flight*5+flight.cross(Vector3.UP)*1.65+Vector3.UP*1.38
			cam.look_at(football.position+flight*1.5)
			cut=true
			film=Sim.SKILLS[sim.last].to_upper()
		return
	var a=sim.p[who]
	var t=1-a.time/a.duration
	
	if t>.76 and sim.charge<=0 and a.action not in ["grip","spiral","trap","launch"]: return
	if a.action=="jump" and (id>=0 or sim.owner!=who): return
	if a.action=="trap": film="TORSO CANNON    %d%%"%int(minf(1,t*2)*100)
	cut=true
	if film.is_empty(): film=TITLES[a.action]
	var front=xyz(sim.forward(who))
	var right=front.cross(Vector3.UP)
	var center=xyz(a.pos,.98+a.air)
	var offset=front*3.55+right*(1.9-t*3)+Vector3.UP*.45
	match a.action:
		"sky":
			offset=front*(7.8-t*4)+right*3-Vector3.UP*minf(a.air*.6,2.55)
			center.y+=.6
		"spin":
			if t<.23:
				front=actors[who].basis.z.normalized()
				center=joint(who,"foot1")+front*.09
				offset=front*(.44-.42*t)+actors[who].basis.x.normalized()*.16+Vector3.UP*.31
			else:
				offset=right*3.4+front*(4-t*5)-Vector3.UP*minf(1,a.air*.54)
		"grip":
			if a.hang: center.y+=.65
			offset=front*4.1+right*(2-t*3)+Vector3.UP*.7
		"launch":
			center=center.lerp(football.position,.5)
			offset=right*5+Vector3.UP*2-front*2
		"flurry","header","jump": offset=front*3.8+right*2.8
	cam.position=center+offset
	cam.look_at(center)

func keeper(mode):
	sim.fast_hands=mode==1
	sim.torso_keeper=mode==2
	add_player(0,["red","gold","yellowhair"][mode])

func end_drill():
	boards.reset_boards(); wear.reset_wear()
	finish.frames.clear()
	drill_index=-1
	waiting=false
	hint=""
	keeper(0)
	sim.selected={1:10}
	lan.restart()
	pending={}
	previous=-1

func prepare_drill(i):
	boards.reset_boards(); wear.reset_wear()
	finish.frames.clear()
	yaw_input=0
	pitch_input=0
	lan.restart()
	sim.selected={1:i}
	pending={}
	previous=-1
	keeper(0)
	waiting=true
	hint="F   "+Sim.SKILLS[i]+"     R   Fresh match"
	var f=sim.forward(i)
	if i%11==0:
		var shooter=21 if i==0 else 10
		sim.p[shooter].pos=-f*18
		sim.possess(shooter)
		sim.shoot(shooter,Vector2.RIGHT,true)
		sim.threat=i
		hint="F   Counter     R   Fresh match"
	else:
		sim.p[i].pos=f*18
		sim.p[i].dir=f
		sim.possess(i)
		if i in [2,5]:
			for j in 3: sim.p[12+j].pos=sim.p[i].pos+f*4+Vector2((j-1)*1.2,0)
		sim.held_ball(i)
	if i==3 or i==12: hint="F   "+Sim.SKILLS[i]+"     P   Continue"

func capture_actions():
	scene_photos=true
	for i in [10,21,5,0,11,2,20,9]:
		prepare_drill(i)
		waiting=false
		hint=""
		if i%11==0: sim.catch_special(i)
		else: sim.power_move(i,sim.forward(i))
		var count=int(sim.p[i].duration*60*.48)
		for step in count:
			if i==10 and step==9:
				for j in 4: await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("/private/tmp/cup-boot.png")
			sim.step(1.0/60,{})
			draw_game(1.0/60)
		for frame_index in 5: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/private/tmp/cup%d.png"%i)
		if i==21:
			for k in 42:
				sim.step(1.0/60,{})
				draw_game(1.0/60)
			for j in 4: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/private/tmp/cup-fire.png")
	get_tree().quit()
