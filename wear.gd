extends Node3D
## Persistent linear surface data in world XZ. R dirt, G scorch, B gouged turf.
const RES=8
const EXTENT=Vector2(41,59)
const WIDTH=82*RES
const HEIGHT=118*RES
var image=Image.create(WIDTH,HEIGHT,false,Image.FORMAT_RGBA8)
var mask:ImageTexture=ImageTexture.create_from_image(image)
var stamp=0.
var dirty=false
var elapsed=0.
var trails={}
var last_ball:Vector3=Vector3.INF
var was_hot=false

func reset_wear():
	image.fill(Color(0,0,0,0))
	mask.update(image)
	dirty=false
	elapsed=0.
	_clear_history()

func _clear_history():
	trails.clear()
	last_ball=Vector3.INF
	was_hot=false

# A single continuous capsule per movement segment, feathered into the grass.
# Taking the maximum avoids darkening stationary marks at higher frame rates.
func _stroke(a:Vector2,b:Vector2,radius:float,channel:int,strength:float):
	if strength<.01:return
	var start=(a+EXTENT)*RES-Vector2(.5,.5)
	var end=(b+EXTENT)*RES-Vector2(.5,.5)
	var v=end-start
	var inv=1./maxf(.0001,v.length_squared())
	var r=radius*RES
	for y in range(maxi(0,floori(minf(start.y,end.y)-r)),mini(HEIGHT,ceili(maxf(start.y,end.y)+r)+1)):
		for x in range(maxi(0,floori(minf(start.x,end.x)-r)),mini(WIDTH,ceili(maxf(start.x,end.x)+r)+1)):
			var rel=Vector2(x,y)-start
			var d=(rel-v*clampf(rel.dot(v)*inv,0,1)).length_squared()/(r*r)
			if d>=1.:continue
			var grain=float(hash(Vector2i(x,y))&255)/255.
			var wear=strength*(1.-smoothstep(.018,.66+.34*grain,d))*(.68+.32*grain)
			var old=image.get_pixel(x,y)
			if stamp-old.a>.10:
				var fade=1.-.88*smoothstep(8.,89.,(stamp-old.a)*200.)
				old.r*=fade
				old.g*=fade
				old.b*=fade
			if old[channel]+.002<wear:
				old.a=stamp
				old[channel]=wear
				image.set_pixel(x,y,old)
				dirty=true

func _divot(where:Vector2,axis:Vector2,size:float):
	_stroke(where-axis*.1,where+axis*.16,size,2,.87)
	_stroke(where+axis*.23,where+axis*.39,size*.55,0,.52)

func update_wear(dt,sim,football):
	if dt<=0:return
	elapsed+=dt
	stamp=clampf((180.-sim.clock)/200.,0.,1.)
	if sim.pause_time>0:
		_clear_history()
	else:
		for i in sim.p.size():
			var a=sim.p[i]
			var slide=a.burst>0
			var down=a.action in ["tumble","knocked"] and a.air<.21
			if not (slide or down):
				trails.erase(i)
				continue
			var kind=1 if slide else 2
			var prev=trails.get(i)
			var pos:Vector2=a.pos
			var axis:Vector2=a.burst_dir if slide else a.dash
			var fresh=prev==null or prev[1]!=kind or pos.distance_squared_to(prev[0])>6.25
			var start:Vector2=pos if fresh else prev[0]
			if fresh:_divot(pos,axis,.19 if slide else .37)
			if slide:
				var gap=axis.orthogonal()*.15
				_stroke(start+gap,pos+gap,.138,0,.78)
				_stroke(start-gap,pos-gap,.127,0,.67)
			else:
				_stroke(start,pos,.42,0,.66-.8*a.air)
			trails[i]=[pos,kind]
		var ball:Vector3=football.position
		var pos=Vector2(ball.x,ball.z)
		var moving=sim.owner<0 and sim.velocity.length_squared()>36
		var hot=moving and sim.charge>0 and ball.y<1.08
		var close=last_ball.distance_squared_to(ball)<25.
		if hot:
			var start=Vector2(last_ball.x,last_ball.z) if close and was_hot else pos
			var amount=1.-smoothstep(.24,1.08,ball.y)
			_stroke(start,pos,.21+.16*amount,1,.85*amount)
		if moving and close and last_ball.y>.255 and ball.y<=.255:
			_divot(pos,sim.velocity.normalized(),.29 if hot else .2)
		was_hot=hot
		last_ball=ball
	if dirty and elapsed>=.05:
		mask.update(image)
		dirty=false
		elapsed=0.
