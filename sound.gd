extends Node
## Deterministic one-shot samples, generated once. Presentation never feeds the simulation.
const RATE = 24000
const LENGTHS = {"sweep":.52,"rise":.97,"storm":1.44,"blast":1.24,"catch":.76,"wind":1.76,"flurry":1.12}
var cache={}
var voices=[]
var previous={}
var shot=-1
var held=-1
var index=0
var score_total=0
var stands: AudioStreamPlayer

func _ready():
	if DisplayServer.get_name()=="headless": return
	stands=AudioStreamPlayer.new()
	add_child(stands)
	stands.stream=_crowd()
	stands.volume_db=-4.5
	for i in 8:
		var voice=AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	for cue in LENGTHS:
		cache[cue]=_sample(cue)

func _sample(cue):
	var data=PackedByteArray()
	var duration=LENGTHS[cue]
	var frames=int(RATE*duration)
	data.resize(frames*4)
	var rng=RandomNumberGenerator.new()
	rng.seed=cue.hash()
	var bass=0.
	var soft=0.
	var medium=0.
	var delay=PackedFloat32Array()
	delay.resize(2903)
	for j in frames:
		var t=j/float(RATE)
		var u=t/duration
		var white=rng.randf_range(-1.,1.)
		bass+=.031*(white-bass)
		soft+=.092*(white-soft)
		medium+=.33*(white-medium)
		var air=medium-soft
		var body=soft-bass
		var x=0.
		var pan=0.
		match cue:
			"storm","rise":
				var sweep=sin(TAU*(42*t+110*t*u*u))
				var pressure=sin(TAU*(71*t+16*t*u))
				x=(.37*pressure+.22*sweep+.88*body+air*u*.73)*pow(u,.85)
				if cue=="storm":
					var flash=fposmod(t,.32)
					x+=(.66*white+1.9*bass)*exp(-flash*24.)+.16*sin(295*t)
				pan=.28*sin(10*t)
			"catch","blast":
				var hit=cue=="blast"
				var phase=TAU*((44 if hit else 70)*t+4.7*(1.-exp(-35*t)))
				x=.86*sin(phase)*exp(-6*t)+.52*sin(phase*1.98)*exp(-14*t)
				x+=white*exp(-96*t)+1.4*body*exp(-8*t)
				if hit:
					x+=2.4*bass*exp(-2.9*t)+.72*air*exp(-5*t)
				else:
					x+=.33*sin(TAU*436*t)*exp(-18*t)
			"sweep","wind","flurry":
				var v=fposmod(t,.154)/.154 if cue=="flurry" else u
				var envelope=sin(PI*v)
				var whirl=sin(14*t)
				pan=.61*sin(TAU*v) if cue!="wind" else .53*whirl
				x=(body*2.1+air*.71+.3*sin(TAU*131*t+whirl*17))*envelope*envelope
				if cue=="wind": x+=.15*sin(TAU*296*t+5*whirl)*envelope
				if cue=="flurry": x+=.45*sin(500*t)*exp(-v*6.)
		# Two staggered reflections leave space between impact and decay.
		var k=j%delay.size()
		var echo=delay[k]
		var early=delay[(k+1231)%delay.size()]
		delay[k]=x+.31*echo
		var env=smoothstep(0.,.003,t)*smoothstep(0.,.12,duration-t)
		data.encode_s16(j*4,int(23800*env*tanh(x*(1.-pan)+.29*echo+.16*early)))
		data.encode_s16(j*4+2,int(23800*env*tanh(x*(1.+pan)+.18*echo+.31*early)))
	var stream=AudioStreamWAV.new()
	stream.stereo=true
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=RATE
	stream.data=data
	return stream

func _play(cue,pitch=1.,db=-6.):
	if voices.is_empty(): return
	var voice=voices[index]
	index=(index+1)%voices.size()
	voice.stream=cache[cue]
	voice.pitch_scale=pitch
	voice.volume_db=db-10.0 if cue in ["rise","storm","wind","sweep"] else db-5.0
	voice.play()

func update_audio(sim):
	var total=sim.score[0]+sim.score[1]
	if total>score_total and stands and stands.stream:
		stands.pitch_scale=.965+.021*((total*3)%5)
		stands.play()
	elif total<score_total and stands and stands.playing:
		stands.stop()
	score_total=total
	for i in sim.p.size():
		var a=sim.p[i]
		if previous.get(i,"")==a.action: continue
		previous[i]=a.action
		match a.action:
			"sky": _play("storm",1.,-5.)
			"spin","header":
				_play("rise",.97/(a.duration*.72),-5.)
				_play("sweep",.86)
			"flurry": _play("flurry")
			"jump","roll","dash","dive": _play("sweep",.84+i%5*.11,-12.)
			"spiral","trap","grip":
				_play("catch",.84 if i==11 else 1.,-4.)
				_play("wind",.81 if a.action=="spiral" else 1.24,-9.)
	if sim.owner in [0,11] and held!=sim.owner and sim.p[sim.owner].action not in ["spiral","trap","grip"]:
		_play("catch")
	held=sim.owner
	var firing=sim.last if sim.owner<0 and sim.charge>0 else -1
	if firing!=shot and firing>=0:
		_play("blast",.87 if firing==21 else 1.08,-4.)
		_play("sweep",.78,-8.)
	shot=firing

# Separate stereo bus so a long cheer survives a burst of gameplay cues.
const CROWD_RATE=16000
const CROWD_SECONDS=4.65

func _crowd():
	var rng=RandomNumberGenerator.new()
	rng.seed=31017
	var n=int(CROWD_RATE*CROWD_SECONDS)
	var stereo=PackedVector2Array()
	stereo.resize(n)
	# Two independent banks of broad vowel resonances model the distant tiers.
	for channel in 2:
		var pan=Vector2(.91,.26) if channel==0 else Vector2(.26,.91)
		var low=0.
		var l1=0.
		var l2=0.
		var m1=0.
		var m2=0.
		var h1=0.
		var h2=0.
		for j in n:
			var t=j/float(CROWD_RATE)
			var lift=smoothstep(0.,.56,t)*(1.-.52*smoothstep(1.,3.6,t))
			var white=rng.randf_range(-1.,1.)
			low+=.095*(white-low)
			var l=white*.024+(1.948-.016*lift)*l1-.96*l2
			var m=white*.033+(1.885-.046*lift)*m1-.936*m2
			var h=white*.04+(1.738-.052*lift)*h1-.908*h2
			l2=l1
			l1=l
			m2=m1
			m1=m
			h2=h1
			h1=h
			var swell=smoothstep(0.,.29,t)*(.77+.21*lift+.045*sin(10*t+channel))
			stereo[j]+=pan*swell*(.26*l+.32*m+.21*h+.25*low+.047*white)
	# Individual shouts rise, break and fall at different rates. Blend vowels
	# by moving between the first three harmonics over the course of each call.
	for i in 57:
		var pitch=rng.randf_range(162.,345.)
		var duration=rng.randf_range(.39,1.43)
		var start=int(CROWD_RATE*(rng.randf_range(.02,.36) if i<23 else rng.randf_range(.24,3.66)))
		var pan=Vector2.RIGHT.rotated(rng.randf_range(.06,1.51))*rng.randf_range(.037,.086)
		var phase=rng.randf()*TAU
		var bend=rng.randf_range(.18,.88)
		for j in mini(n-start,int(duration*CROWD_RATE)):
			var t=j/float(CROWD_RATE)
			var u=t/duration
			var y=smoothstep(0.,.26,u)-.73*smoothstep(.31,1.,u)
			phase+=TAU*pitch*(1.+bend*y+.022*sin(t*43.+i)+rng.randf_range(-.024,.024))/CROWD_RATE
			var voice=sin(phase)*.73+sin(2.*phase)*(.33+.48*y)+sin(3.*phase)*(.57-.39*y)
			stereo[j+start]+=pan*voice*smoothstep(0.,.15,u)*smoothstep(0.,.42,1.-u)
	# Independent clapping rhythms, with a second palm transient.
	for row in 43:
		var beat=rng.randf_range(.22,.49)
		var at=rng.randf_range(.17,1.6)
		var pan=Vector2.RIGHT.rotated(rng.randf()*PI/2.)*rng.randf_range(.055,.22)
		while at<CROWD_SECONDS-.045:
			var start=int(at*CROWD_RATE)
			var soft=0.
			for j in 640:
				var white=rng.randf_range(-1.,1.)
				soft+=.29*(white-soft)
				var env=exp(-j*.009)+.49*exp(-absf(j-117)*.025)
				stereo[start+j]+=pan*(white-soft)*env
			at+=beat*rng.randf_range(.87,1.13)
	# Distant finger whistles above the roar.
	for i in 8:
		var start=int(rng.randf_range(.4,3.42)*CROWD_RATE)
		var length=int(rng.randf_range(.18,.84)*CROWD_RATE)
		var pitch=rng.randf_range(1540.,2410.)
		var pan=Vector2.RIGHT.rotated(rng.randf()*PI/2.)*.058
		var phase=0.
		for j in length:
			var u=j/float(length)
			phase+=TAU*(pitch+144.*sin(PI*u)+41.*sin(39.*u))/CROWD_RATE
			stereo[start+j]+=pan*sin(phase)*sin(PI*u)*(.72+.28*cos(63.*u))
	var bytes=PackedByteArray()
	bytes.resize(n*4)
	for j in n:
		var t=j/float(CROWD_RATE)
		var v=stereo[j]
		if j>=1069: v+=stereo[j-1069]*.32
		if j>=2447:
			var far=stereo[j-2447]
			v+=Vector2(far.y,far.x)*.22
		stereo[j]=v
		var f=29000.*(1.-.44*smoothstep(1.22,3.4,t))*(1.-smoothstep(3.14,CROWD_SECONDS,t))
		bytes.encode_s16(j*4,int(f*tanh(v.x*1.19)))
		bytes.encode_s16(j*4+2,int(f*tanh(v.y*1.19)))
	var out=AudioStreamWAV.new()
	out.format=AudioStreamWAV.FORMAT_16_BITS
	out.stereo=true
	out.mix_rate=CROWD_RATE
	out.data=bytes
	return out
