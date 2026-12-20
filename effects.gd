extends Node3D
## Effects depend only on the replicated state. No particles drive gameplay.
const WIND = Color(.4,.93,1.)
const GOLD = Color(1.,.63,.065)
const ICE = Color(.63,.69,1.)
const FIRE = Color(1.,.19,.025)
var mesh = ImmediateMesh.new()
var material = StandardMaterial3D.new()
var vapor = MultiMesh.new()
var lamp = OmniLight3D.new()
var count = 0
var elapsed = 0.0
var old_action = {}
var waves = []
var drawing = false
var eye = Vector3.ZERO
var goals = 0
var replay_trail=false
var soil=[]
var previous_ball = Vector3.ZERO

func _ready():
	var strips = MeshInstance3D.new()
	strips.mesh=mesh
	strips.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.vertex_color_use_as_albedo=true
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	strips.material_override=material
	add_child(strips)
	var particles=MultiMeshInstance3D.new()
	var shader=ShaderMaterial.new()
	shader.shader=Shader.new()
	shader.shader.code="""
shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
varying vec4 tint;
varying vec4 param;
void vertex(){
	tint=COLOR; param=INSTANCE_CUSTOM;
	vec3 center=(MODELVIEW_MATRIX*vec4(0.,0.,0.,1.)).xyz;
	POSITION=PROJECTION_MATRIX*vec4(center+vec3(VERTEX.xy*param.xy,0.),1.);
}
float hash(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*.1031);
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float plume_noise(vec2 p){
	vec2 i=floor(p), f=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
void fragment(){
	vec2 v=UV*2.-1.;
	vec2 p=v*2.8+vec2(param.z, TIME*(param.w>.5?5.8:.9)+param.z);
	if(param.w>.5){
		p.x+=.34*sin(p.y*2.+TIME*5.);
		p.y*=.65;
	}
	float n=plume_noise(p)*.57+plume_noise(p*2.3)*.28+plume_noise(p*5.9)*.15;
	float r=length(v)+.58*(n-.5);
	if(param.w>.5){
		r+=.38*(n-.5);
		float f=1.-smoothstep(.1,.92,r);
		ALBEDO=mix(tint.rgb,vec3(1.,.67,.06),smoothstep(.24,.79,f));
		ALBEDO=mix(ALBEDO,vec3(1.,1.,.88),smoothstep(.86,1.,f));
		ALPHA=tint.a*(1.-smoothstep(.37,.94,r));
	}else{
		ALBEDO=tint.rgb*(.24+n+.25*v.y);
		ALPHA=tint.a*(1.-smoothstep(.38,.91,r));
	}
}"""
	vapor.transform_format=MultiMesh.TRANSFORM_3D
	vapor.use_colors=true
	vapor.use_custom_data=true
	vapor.mesh=QuadMesh.new()
	vapor.instance_count=256
	vapor.visible_instance_count=0
	particles.multimesh=vapor
	particles.material_override=shader
	particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.extra_cull_margin=6
	add_child(particles)
	lamp.omni_range=10
	lamp.light_energy=0
	add_child(lamp)

func _puff(p,size,col,seed_value,hot=false):
	if count>=vapor.instance_count: return
	vapor.set_instance_transform(count,Transform3D(Basis.IDENTITY,p))
	vapor.set_instance_color(count,col)
	vapor.set_instance_custom_data(count,Color(size.x,size.y,seed_value,1 if hot else 0))
	count+=1

func _line(a,b,width,col,end_width=-1.0):
	var normal=(b-a).cross(eye-a).normalized()
	if normal==Vector3.ZERO or width<=0: return
	if not drawing:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		drawing=true
	var left=normal*width
	var right=normal*(end_width if end_width>=0 else width)
	mesh.surface_set_color(col)
	for point in [a-left,a+left,b-right,b-right,a+left,b+right]:
		mesh.surface_add_vertex(point)

func _circle(a):
	return Vector3(cos(a),0,sin(a))

func _ribbon(center,radius,rise,phase,span,width,col,tilt=0.0):
	var last
	for i in 37:
		var t=i/36.0
		var p=_circle(phase+t*span)*radius
		p.y+=(t-.5)*rise+p.x*tilt
		p+=center
		if i>0:
			var w=sin(PI*(t-.014))*width
			_line(last,p,w,col)
			_line(last,p,w*3.6,Color(col,col.a*.15))
		last=p

func _flash(p,col,energy):
	if energy>lamp.light_energy:
		lamp.position=p
		lamp.light_color=col
		lamp.light_energy=energy

func _storm(p,t,ball):
	var center=p+Vector3.UP*4.2
	var k=smoothstep(0.,.23,t)*(1.-smoothstep(.69,1.,t))
	if k<.01: return
	for j in 28:
		var a=j*2.4+elapsed*.89
		var r=sqrt(j/28.)*3.5*k
		var point=center+_circle(a)*r+Vector3.UP*(.5*cos(a*3.)+.18*r)
		_puff(point,Vector2(4.7,2.6)*k,Color(.043,.039,.079,.94*k),j*.78)
	for ray in 3:
		var seed_value=floor(elapsed*13)+ray*137
		var origin=center+_circle(seed_value*1.21)*(ray+1)*k
		var prev=origin
		for j in range(1,17):
			var f=j/16.
			var next=origin.lerp(ball,f)+_circle(j*seed_value+3*j)*sin(PI*f)*.36
			_line(prev,next,.022*k,Color(ICE,.95))
			_line(prev,next,.105*k,Color(.28,.3,1.,.33))
			if j%4==0: _line(next,next+_circle(j*2.4)*.63+Vector3.DOWN*.48,.014*k,ICE,0.)
			prev=next
	_flash(ball+Vector3.UP,ICE,(2.+sin(elapsed*45))*k)

func _fire(ball,strength,evil):
	if strength<.01: return
	var tint=Color(1.,.034,.002) if evil else Color(1.,.19,.004)
	for j in 23:
		var f=fposmod(elapsed*2.4+j*.38197,1.)
		var yaw=elapsed*3.6+j*2.4
		var r=strength*(.25+.43*f+.08*sin(j))
		var p=ball+_circle(yaw)*r+Vector3.UP*strength*(1.65*f*f-.18)
		var scale_factor=strength*(1.-f*.88)
		_puff(p,Vector2(.81,1.62)*scale_factor,Color(tint,1.-f*f),j*3.47,true)
	_puff(ball,Vector2.ONE*strength*1.48,tint,4.6,true)
	for j in 36:
		var f=fposmod(elapsed*1.4+j*.618,1.)
		var d=_circle(j*7.31+f*.9)
		var p=ball+strength*(d*f*(1.4+.54*cos(j))+Vector3.UP*f*(1.3+1.6*sin(j)))
		_line(p,p+strength*(d+Vector3.UP)*.17,.024*strength*(1.-f),Color(GOLD,1.-f*f),0.)
	_flash(ball+Vector3.UP*.3,tint,(7.+sin(elapsed*25.))*strength)

func _shot(ball,velocity,who):
	var back=-Vector3(velocity.x,0,velocity.y).normalized()
	var side=back.cross(Vector3.UP)
	var hot=who!=0 and who!=16
	var col=FIRE if hot else (WIND if who==0 else GOLD)
	if hot:
		_fire(ball,1.42 if who==21 else 1.05,who>=11)
		for j in range(25,-1,-1):
			var u=j/25.
			var pos=ball+back*u*10.+Vector3.UP*(.12+u*u*1.3)
			pos+=side*sin(j*14.+elapsed*15.)*.62*u+Vector3.UP*cos(j+elapsed*11)*.43*u
			var size=(2.5+.4*cos(elapsed*14+j))*(1.-u*.85)
			_puff(pos,Vector2(.85,1.08)*size,Color(1.,.065,.001,1.-u),j+elapsed*4,true)
		_flash(ball+Vector3.UP,FIRE,6.)
	for j in 8:
		var last=ball
		for k in range(1,19):
			var u=k/18.
			var a=elapsed*13+j*2.4+u*4.
			var p=ball+back*u*(5.+.39*j)+(side*cos(a)+Vector3.UP*sin(a))*(.24+u*(1.1 if hot else .42))
			_line(last,p,.063*(1.-u*.99),Color(col,1.-u))
			last=p

func _whirlwind(origin,age):
	# Taper the rotating funnel into the hands, then expand it overhead.
	var release=smoothstep(.93,1.45,age)
	var fade=smoothstep(0.,.14,age)*(1.-smoothstep(1.,1.52,age))
	for j in 9:
		var t=fposmod(elapsed*1.45+j/9.,1.)
		var radius=.42+t*t*(1.56+release*1.58)
		var y=.27+t*(2.68+release*7.)
		var c=origin+Vector3.UP*y
		var alpha=sin(PI*t)*fade
		var angle=elapsed*13.+j*2.4
		_ribbon(c,radius,.72+release*2.2,angle,4.97,.048+.06*t,Color(WIND,alpha*.57),.14)
		_puff(c+_circle(angle)*radius,Vector2(1.64,.68),Color(.72,.89,1.,.36*alpha),j)

func update_fx(dt,sim,actors,football,arena):
	var camera=get_viewport().get_camera_3d()
	if not camera: return
	eye=camera.global_position
	elapsed+=dt
	count=0
	lamp.light_energy=0
	mesh.clear_surfaces()
	var ball=football.position
	var total=sim.score[0]+sim.score[1]
	if total>goals:
		arena.hit_net(-1 if sim.impact.z<0 else 1,sim.impact.x)
	goals=total
	previous_ball=ball
	for i in actors.size():
		var a=sim.p[i]
		var p=Vector3(a.pos.x,0,a.pos.y)
		var center=p+Vector3.UP*(1.+a.get("air",0.))
		var t=clampf(1.-a.time/maxf(.01,a.get("duration",.8)),0.,1.)
		if a.burst>0 and a.action=="":
			var f=Vector3(a.dir.x,0,a.dir.y)
			var across=f.cross(Vector3.UP)
			var strength=sin(PI*clampf(a.burst/.43,0.,1.))
			for s in [-1,1]:
				var start=actors[i].position+across*.28*s+Vector3.UP*(.36+.11*s)
				_line(start,start-f*strength*1.68+Vector3.UP*.12,.026,Color(GOLD if i<11 else ICE,strength*.63),.001)
		if i%11==0 and a.torn and a.tear_age<.95:
			var u=a.tear_age
			for j in 18:
				var spread=_circle(j*2.4)
				var tip=p+Vector3.UP*(1.3+u*(1.+1.9*sin(j*6.9))-2.6*u*u)+spread*(.14+u*(1.+.58*cos(j)))
				var col=Color("a73a31" if i==0 else "357964")
				col.a=1.-u
				_line(tip,tip+Vector3(.09*cos(j+u*17),.13,.09*sin(j+u*17)),.049,col,.007)
		if a.action=="tumble" and a.air<.45 and soil.size()<110:
			soil.append([p,0.,elapsed*37+i])
		if a.action!=old_action.get(i,""):
			if a.action=="tumble": arena.shock(p)
			old_action[i]=a.action
			if a.action in ["grip","launch","trap","spiral"] or (i==11 and a.action=="save"):
				waves.append({"origin":p,"age":0.,"color":WIND if i==0 else (ICE if i==11 else GOLD)})
				if i==11:
					arena.hit_net(-1,p.x)
					if a.action=="grip": arena.shock(p)
		if sim.owner==i and a.action in ["sky","spin","header","flurry","trap"]:
			var heat=smoothstep(.26 if a.action=="spin" else .025,.67,t)
			_fire(ball,(.94 if i==21 else .65)*heat,i>=11)
		if i==0 and a.action=="spiral": _whirlwind(p,t*a.duration)
		elif i==0 and a.action=="launch" and not sim.fast_hands and not sim.torso_keeper:
			_whirlwind(p,.98+t*.55)
		match a.action:
			"sky": _storm(center-Vector3.UP,t,ball if t<.72 else center)
			"spiral","spin","trap","grip","header","flurry":
				var color=WIND if i==0 else (ICE if i==11 else (FIRE if i==20 else GOLD))
				var k=sin(PI*minf(.99,t))*.4+.6
				for j in (12 if i==20 else 6):
					var phase=elapsed*(17. if i==20 else 8.)+j*2.4
					var r=(1.05+.25*sin(phase*.5))*(1.64 if i==0 else 1.)
					var y=sin(phase*.42)*.65
					_ribbon(center+Vector3.UP*y,r,1.2,phase,4.3,.046*k,Color(color,.77),sin(j*3.44)*.5)
					if i==20:
						var tip=center+_circle(phase)*r+Vector3.UP*y
						_puff(tip,Vector2.ONE*.55,Color(.97,.07,.01,.8),j,true)
				_flash(center,color,1.35*k)
			"jump","roll":
				for j in 3: _ribbon(center,.81,1.35,elapsed*11+j*2.,4.,.042,Color(GOLD,.67))
	for clod in soil.duplicate():
		clod[1]+=dt
		var age=clod[1]
		if age>.6:
			soil.erase(clod)
			continue
		var seed_value=clod[2]
		var drift=_circle(seed_value*2.4)
		var top=clod[0]+Vector3.UP*(.1+age*.95)+drift*age
		_puff(top,Vector2.ONE*(.46+age*1.65),Color(.61,.38,.18,.64*(1.-age/.6)),seed_value)
		var grit=clod[0]+drift*age*2.+Vector3.UP*maxf(.02,age*(3.3-age*6.))
		_line(grit,grit+drift*.15,.037,Color(.36,.17,.045,1.-age/.6),.006)
	if replay_trail:
		_shot(ball,Vector2(0,signf(sim.impact.z)),21 if sim.impact.z>0 else 10)
	elif sim.owner<0 and sim.charge>0:
		_shot(ball,sim.velocity,sim.last)
	for w in waves.duplicate():
		w.age+=dt
		if w.age>=.9:
			waves.erase(w)
			continue
		var u=w.age/.9
		var r=.38+6.*(1.-pow(1.-u,2.))
		var origin=w.origin+Vector3.UP*.11
		for j in 3:
			_ribbon(origin,r*(1.-j*.09),.08,j*2.,TAU,.115*(1.-u),Color(w.color,1.-u))
		for j in 28:
			var direction=_circle(j*2.4)
			var point=origin+direction*r*(.8+.2*sin(j*13))
			point.y+=sin(u*PI)*(.5+.42*cos(j))
			_line(point,point+direction*.71,.04*(1.-u),Color(w.color,1.-u),0.)
			_puff(point,Vector2.ONE*(.6+u),Color(.69,.56,.4,(1.-u)*.45),j*2.)
		_flash(origin+Vector3.UP,w.color,4.*(1.-u))
	if drawing:
		mesh.surface_end()
		drawing=false
	vapor.visible_instance_count=count
