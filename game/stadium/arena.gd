extends Node3D
## Fixed geometry is batched by shape. All distances are metres.
var rng := RandomNumberGenerator.new()
var batches := {}
var nets := {}
var crowd=preload("res://game/stadium/spectator_rows.gd").new()
var flags=preload("res://game/stadium/pennants.gd").new()
var turf:ShaderMaterial
var wave_age=3.0
var net_motion = {}
const LINE = "fffbd7"
const GOLD = "ffac32"
var displays = []
const STONE = "adadab"
const WHITE = "fff6e7"

func _ready():
	rng.seed = 701
	add_child(crowd)
	add_child(flags)
	_light()
	_pitch()
	_flush(self)
	for side in [-1,1]:
		var net = Node3D.new()
		add_child(net)
		nets[side] = net
		_goal(side)
		_flush(net)
		_install_net_motion(side,net)
		_stands(side,0,58,43)
		_stands(side,1,43,60)
		_canopy(side)
		_board(side)
	_flush(self)
	flags.build()
	crowd.build()

func _install_net_motion(side,net):
	# Vertices share identical world-space displacement across strands.
	var mat=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""
shader_type spatial;
render_mode world_vertex_coords;
uniform float age = 3.;
uniform float impact_x = 0.;
void vertex(){
	if(age < 2.5){
		float r=length(vec2(VERTEX.x-impact_x,VERTEX.y-1.3));
		float t=max(0.,age-r*.047);
		float edge=(1.-smoothstep(3.6,4.5,abs(VERTEX.x)))*smoothstep(0.,.45,VERTEX.y)*(1.-smoothstep(2.25,2.6,VERTEX.y));
		float dz=sign(VERTEX.z)*smoothstep(49.,50.,abs(VERTEX.z))*edge;
		VERTEX.z+=dz*sin(t*19.)*exp(-t*3.6)*1.5;
	}
}
void fragment(){ ALBEDO=vec3(1.,.95,.88); }
"""
	net.get_child(0).material_override=mat
	net_motion[side]=mat

func hit_net(side,x):
	net_motion[side].set_shader_parameter("impact_x",clampf(x,-3.6,3.6))
	net_motion[side].set_shader_parameter("age",0.0)

func shock(point):
	wave_age=0.
	turf.set_shader_parameter("epicenter",Vector2(point.x,point.z))
	turf.set_shader_parameter("wave_age",wave_age)

func _process(_delta):
	if wave_age<2.5:
		wave_age+=_delta
		turf.set_shader_parameter("wave_age",wave_age)
	for mat in net_motion.values():
		var age=mat.get_shader_parameter("age")
		if age!=null and age<2.5: mat.set_shader_parameter("age",age+_delta)
	var camera = get_viewport().get_camera_3d()
	if camera:
		for side in nets:
			nets[side].visible = camera.global_position.z * side < 47.5 or abs(camera.global_position.x)>7

func _light():
	var world = WorldEnvironment.new()
	var env = Environment.new()
	var sky = Sky.new()
	var mat = ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("3989bf")
	mat.sky_horizon_color = Color("d4ebff")
	mat.sky_curve = 0.35
	mat.ground_horizon_color = mat.sky_horizon_color
	mat.sun_angle_max = 18
	mat.sun_curve = 0.08
	sky.sky_material = mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c4d6ff")
	env.ambient_light_energy = 0.69
	env.fog_enabled = true
	env.fog_light_color = Color("d9eaff")
	env.fog_density = 0.0017
	env.fog_sun_scatter = 0.1
	world.environment = env
	add_child(world)
	var sun = DirectionalLight3D.new()
	sun.light_color = Color("fff1d7")
	sun.light_energy = 1.75
	sun.light_angular_distance = 2.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 85
	add_child(sun)
	sun.look_at(Vector3(-0.8,-1.8,0.94))

func _shape(kind, pos, size, tint, basis=Basis.IDENTITY):
	if not batches.has(kind):
		batches[kind] = []
	batches[kind].append([Transform3D(basis.scaled_local(size),pos),Color(tint)])

func _box(x,y,z,w,h,d,tint):
	_shape("box",Vector3(x,y,z),Vector3(w,h,d),tint)

func _rod(a:Vector3,b:Vector3,r,col):
	var y_axis = (b-a).normalized()
	var z_axis = y_axis.cross(Vector3.RIGHT if abs(y_axis.x)<0.95 else Vector3.UP).normalized()
	_shape("box",(a+b)*0.5,Vector3(r,a.distance_to(b),r),col,Basis(y_axis.cross(z_axis),y_axis,z_axis))

func _flush(parent, shadows=true):
	for kind in batches:
		var model
		match kind:
			"box": model = BoxMesh.new()
			"orb":
				model = SphereMesh.new()
				model.radial_segments = 8
				model.rings = 4
		var material = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.94
		model.material = material
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = model
		mm.instance_count = batches[kind].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,batches[kind][i][0])
			mm.set_instance_color(i,batches[kind][i][1])
		var node = MultiMeshInstance3D.new()
		node.multimesh = mm
		if not shadows: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
	batches.clear()

func _pitch():
	var pitch = MeshInstance3D.new()
	pitch.mesh = PlaneMesh.new()
	pitch.mesh.size = Vector2(82,118)
	pitch.mesh.subdivide_width=244
	pitch.mesh.subdivide_depth=352
	var mat = ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
uniform sampler2D wear_mask : filter_linear, repeat_disable;
uniform float wear_time=0.;
varying vec2 turf_uv;
uniform vec2 epicenter=vec2(0.);
uniform float wave_age=3.;
varying float crest;
float ripple(vec2 p){
	float r=length(p-epicenter);
	float q=r-wave_age*19.;
	float envelope=smoothstep(.4,2.,r)*(1.-smoothstep(.35,2.25,wave_age));
	return envelope*(.54*exp(-q*q*.64)+.22*exp(-pow(abs(q+3.),2.)*1.3));
}
void vertex(){
	crest=0.;
	turf_uv=VERTEX.xz/vec2(82.,118.)+vec2(.5);
	if(wave_age<2.25){
		vec2 pos=VERTEX.xz;
		crest=ripple(pos);
		VERTEX.y+=crest;
		float dx=ripple(pos+vec2(.15,0.))-ripple(pos-vec2(.15,0.));
		float dz=ripple(pos+vec2(0.,.15))-ripple(pos-vec2(0.,.15));
		NORMAL=normalize(vec3(-dx,.3,-dz));
	}
}
float hash(vec2 p) {
	vec3 q=fract(p.xyx * 0.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float turf_noise(vec2 p){
	vec2 i=floor(p), f=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
void fragment(){
	vec2 p=UV*vec2(82.,118.)-vec2(41.,59.);
	float stripe=mod(floor(p.y/6.),2.);
	float grain=(hash(floor(p*18.))-.5)*.18/(1.+length(fwidth(p))*10.);
	float cut=step(abs(p.x),32.)*step(abs(p.y),48.);
	float wear = .25*turf_noise(p*.5)+.18*turf_noise(p*4.)+.05*stripe;
	wear += .38*(1.-smoothstep(0.,6.,length(vec2(.55*p.x,48.-abs(p.y)))));
	ALBEDO=mix(vec3(.087,.209,.035),vec3(.362,.306,.109),wear)*(1.+grain)*(.9+.1*cut);
	vec4 marks=texture(wear_mask,turf_uv);
	float remaining=1.-.88*smoothstep(8.,89.,wear_time-marks.a*200.);
	vec3 tracks=marks.rgb*remaining;
	ALBEDO=mix(ALBEDO,vec3(.22,.103,.037)*(1.+grain),tracks.r*.84);
	ALBEDO=mix(ALBEDO,vec3(.017,.013,.012),tracks.g);
	ALBEDO=mix(ALBEDO,vec3(.085,.047,.021),tracks.b*.8);
	ALBEDO+=crest*vec3(.16,.36,.19);
	ROUGHNESS=1.;
}"""
	turf=mat
	pitch.material_override = mat
	add_child(pitch)
	_box(0,-.12,0,125,.2,155,"97362c")
	for side in [-1,1]:
		for i in 7:
			_box(side*(35+i),.014,0,.055,.01,114,WHITE)
			_box(0,.014,side*(52+i),86,.01,.055,WHITE)
		_box(side*38,.003,0,6.8,.01,116,"993125")
		_box(0,.003,side*55,82,.01,6.8,"993125")
	_box(0,0.005,0,64,.01,.14,LINE)
	for s in [-1,1]:
		_box(32*s,.005,0,.14,.01,96,LINE)
		_box(0,.005,48*s,64,.01,.14,LINE)
		for dim in [Vector2(20,16),Vector2(9,5.5)]:
			_box(0,.006,(48-dim.y)*s,dim.x*2,.01,.14,LINE)
			for t in [-1,1]:
				_box(t*dim.x,.006,(48-dim.y/2)*s,.14,.01,dim.y,LINE)
		_shape("orb",Vector3(0,0,s*37),Vector3(.36,.03,.36),LINE)
		_arc(Vector3(0,.011,s*37),9.15,PI/2*s,0.99)
		for t in [-1,1]:
			_arc(Vector3(t*32,.011,s*48),1,atan2(s,-t),PI/4)
			_box(t*32,.78,s*48,.05,1.56,.05,WHITE)
			_box(t*32+.22,1.38,s*48,.44,.32,.03,GOLD)
	_arc(Vector3.UP*.011,9.15,0,PI)
	_shape("orb",Vector3.ZERO,Vector3(.44,.035,.44),LINE)

func _arc(center,radius,angle,span):
	var last
	var count = ceili(span*radius*3)
	for i in count+1:
		var theta = angle-span+span*2*i/count
		var p = center + Vector3(cos(theta),0,-sin(theta))*radius
		if i>0:
			_shape("box",(last+p)/2,Vector3(.14,.012,last.distance_to(p)+.018),LINE,Basis(Vector3.UP,theta-span/count))
		last=p

func _goal(s):
	for x in [-4.5,4.5]:
		_box(x,1.3,48*s,.14,2.6,.14,WHITE)
		_box(x,1.3,50*s,.065,2.6,.065,WHITE)
		_box(x,2.6,49*s,.07,.07,2,WHITE)
		for i in 10:
			_box(x,1.3,(48+i*.2)*s,.019,2.6,.019,WHITE)
		for i in 13:
			_box(x,i*.2,s*49,.019,.019,2,WHITE)
	_box(0,2.6,s*48,9.14,.14,.14,WHITE)
	for i in 14:
		_box(0,i*.2,s*50,9,.019,.019,WHITE)
	for i in 46:
		_box(-4.5+i*.2,1.3,s*50,.019,2.6,.019,WHITE)
		_box(-4.5+i*.2,2.6,s*49,.019,.019,2,WHITE)
	for i in 10:
		_box(0,2.6,(48+i*.2)*s,9,.019,.019,WHITE)

func _text(pos,angle,caption,scale_factor,tint):
	var label = Label3D.new()
	label.text = caption
	label.pixel_size = scale_factor/128
	label.font_size = 128
	label.outline_size = 2
	label.position = pos
	label.rotation.y = angle
	label.modulate = Color(tint)
	add_child(label)
	return label

func _stands(s,axis,n,offset):
	var along = Vector3.FORWARD if axis==0 else Vector3.RIGHT
	var out = (Vector3.RIGHT if axis==0 else Vector3.BACK)*s
	var base = out*offset
	var colors = ["32374a","ffb521","b33820","ffdd99","27283f","36649a","ffffff","9b1925","dd3024"]
	var rows = 25 if axis==0 else 13
	for row in rows:
		var p = base+out*(row*.83)+Vector3.UP*(1+row*.62)
		_shape("box",p,along.abs()*n*2+out.abs()*.84+Vector3.UP*2.2,STONE)
		for i in range(-n*2,n*2):
			if abs(i)%36<3 or rng.randf()<.045: continue
			var person = p+along*(i*.5+rng.randf_range(-.04,.04))+Vector3.UP*rng.randf_range(1.31,1.48)
			crowd.add_person(person,-out,Color(colors[rng.randi()%colors.size()]),i+row*500)
	_flush(self,false)
	var top=base+out*(rows*.83)+Vector3.UP*(1+rows*.62)
	_shape("box",top,along.abs()*n*2+out.abs()*.8+Vector3.UP*5,STONE)
	_shape("box",base-out*.72+Vector3.UP*1.1,along.abs()*n*2+out.abs()*.6+Vector3.UP*2.2,STONE)
	for i in range(-n,n-6,7):
		var p=base+along*(i+3.5)-out*8.8+Vector3.UP*.55
		_shape("box",p,along.abs()*6.98+out.abs()*.19+Vector3.UP*1.07,WHITE)
		var angle=atan2(-out.x,-out.z)
		_text(p-out*.13,angle,["ATLAS","KICK  11","SPORT","CUP  •  01"][abs(i)%4],.74,"ba1016" if i%2 else "143473")
		var banner=base+along*(i+3.5)-out*1.08+Vector3.UP*1.45
		_shape("box",banner,along.abs()*6.9+out.abs()*.12+Vector3.UP*1.33,"db121b" if i%2 else "ffb811")
		for j in range(-2,3):
			_shape("box",banner+along*j-out*.08,along.abs()*.55+out.abs()*.05+Vector3.UP*.55,WHITE,Basis(out,PI/4))
	_flush(self)
	for i in range(-n,n,5):
		if axis==1 and abs(i)<29: continue
		var pole=top+along*i+Vector3.UP*4
		_shape("box",pole,Vector3(.085,5,.085),WHITE)
		flags.add_flag(pole+Vector3.UP*1.7,along,Color(colors[abs(i)%colors.size()]))
		if i%3==0:
			_flush(self)
			var bunch=Node3D.new()
			flags.add_child(bunch)
			bunch.position=pole+Vector3.UP*1.5
			flags.bunches.append(bunch)
			for j in 7:
				var tip=Vector3(rng.randf_range(-1.35,1.35),rng.randf_range(2.,5.),rng.randf_range(-1.35,1.35))
				_rod(Vector3.ZERO,tip,.012,WHITE)
				_shape("orb",tip,Vector3(.8,1,.8),colors[j])
			_flush(bunch,false)
	_flush(self)

func _canopy(side):
	for z in range(-60,60,4):
		var a=Vector3(39*side,23-.0018*z*z,z)
		var b=Vector3(39*side,23-.0018*(z+4)*(z+4),z+4)
		var low=(a+b)*.5-Vector3.UP*2
		_shape("box",(a+b)*.5+Vector3(side*13,0,0),Vector3(26,.55,4.15),"132333",Basis(Vector3.RIGHT,-atan2(b.y-a.y,4)))
		_rod(a,b,.26,WHITE)
		_rod(a,low,.19,WHITE)
		_rod(b,low,.19,WHITE)
		_rod(low-Vector3.BACK*2,low+Vector3.BACK*2,.26,WHITE)
		_rod(low,a+Vector3(side*25,0,2),.24,STONE)
		if z%12==0:
			_box(side*63,10,z,.95,21,.95,STONE)
			_box(side*39,low.y-.36,z+2,1,.43,3.8,WHITE)

var _board_seconds=-1
var _board_score=Vector2i(-1,-1)

func _board_type(side,x,y,caption,size,tint,condense=.86,slant=0.):
	var text=_text(Vector3(-side*x,y,side*65.54),0. if side<0 else PI,caption,size,tint)
	var face=FontVariation.new()
	face.base_font=ThemeDB.fallback_font
	face.variation_embolden=.65
	face.variation_transform=Transform2D(Vector2(condense,0),Vector2(-slant,1),Vector2.ZERO)
	text.font=face
	text.outline_size=0
	text.shaded=false
	text.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return text

func _board(side):
	# Front edge overhangs the rear seating tier, bringing the whole display
	# forward of the end-stand flags. All lettering reads left-to-right on both ends.
	var z=side*67.
	var shell="192938"
	var edge="487086"
	var screen="07131f"
	for x in [-18.,18.]:
		for depth in [67.,69.]:
			_box(x,10,depth*side,.86,20,.84,shell)
		for h in [8.,10.,12.]:
			_rod(Vector3(x,h,67.*side),Vector3(x,h+2.,69.*side),.29,edge)
		_rod(Vector3(x,10,z),Vector3(x*.68,14,z),.45,shell)
	_box(0,20.5,z,47.8,15.1,2.16,shell)
	_box(0,20.5,side*65.88,46.4,13.96,.22,screen)
	_box(0,28.15,z,48.3,.46,3.1,edge)
	_box(0,12.93,z,48.3,.43,2.8,edge)
	for h in [13.38,27.65]:
		_box(0,h,side*65.81,47.15,.12,.26,"87acbb")
	for sign_x in [-1.,1.]:
		var lane=sign_x*-side
		var color="ffbd24" if sign_x<0 else "c9e3fb"
		_box(lane*14.78,25.04,side*65.72,15.64,3.01,.11,color)
		_box(lane*14.78,14.53,side*65.72,15.64,.23,.11,color)
		_box(lane*6.57,20.48,side*65.72,.095,11.93,.1,edge)
		# Bracket fasteners, end vents and slanted rail flashes.
		for h in [14.,27.]:
			_shape("orb",Vector3(lane*23.47,h,side*65.83),Vector3(.25,.25,.22),"bed0d4")
		for i in 15:
			_box(lane*23.47,15.35+i*.72,side*65.88,.51,.205,.16,"080f14")
		for i in 3:
			var x=lane*(19.6+i*.91)
			_rod(Vector3(x,15.5,side*65.68),Vector3(x+lane*.54,16.76,side*65.68),.33,color)
		_board_type(side,sign_x*14.78,25.04,"SHAOLIN" if sign_x<0 else "TEAM EVIL",2.75,screen,.82,.11)
	_board_type(side,0,24.87,"MOUNTAIN CUP",1.4,"d9ebff",.79,.09)
	_box(0,23.48,side*65.69,11.8,.12,.12,edge)
	_box(0,17.26,side*65.69,11.8,.12,.12,edge)
	for i in [-1,0,1]:
		_shape("box",Vector3(i*1.39,15.84,side*65.68),Vector3(.7,.7,.15),"ffbd24" if i==0 else edge,Basis(Vector3.BACK,PI*.25))
	displays.append({
		"home":_board_type(side,-14.78,19.24,"0",9.52,"ffcf48",.94,.045),
		"away":_board_type(side,14.78,19.24,"0",9.52,"eff8ff",.94,.045),
		"clock":_board_type(side,0,20.46,"03:00",4.42,"f3fcff",.84)
	})

func set_score(home,away):
	var score=Vector2i(home,away)
	if _board_score==score: return
	_board_score=score
	for board in displays:
		board.home.text=str(home)
		board.away.text=str(away)
		board.home.pixel_size=(9.52 if home<10 else 7.35 if home<100 else 4.9)/128.
		board.away.pixel_size=(9.52 if away<10 else 7.35 if away<100 else 4.9)/128.

func set_time(seconds):
	var remaining=maxi(0,ceili(seconds))
	if remaining==_board_seconds: return
	_board_seconds=remaining
	for board in displays:
		board.clock.text="%02d:%02d" % [floori(remaining/60.),remaining%60]
		board.clock.modulate=Color("ffb538" if remaining<=15 else "f3fcff")
