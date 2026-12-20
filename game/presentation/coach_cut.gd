extends Node3D
## Sideline reactions. All poses and effects are driven by normalized replay time.
var coaches=[]
var rigs=[]
var mouths=[]
var smoke=[]
var stripe=StandardMaterial3D.new()
var lettering=[]
var active=-1

func _ready():
	position=Vector3(0,0,-370)
	hide_goal()

func _material(tint,rough=.7):
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(tint)
	m.roughness=rough
	return m

func _mesh(parent,geo,mat,at):
	var part=MeshInstance3D.new()
	part.mesh=geo
	part.material_override=mat
	parent.add_child(part)
	part.position=at
	return part

func _rail(a,b,r,mat):
	var cyl=CylinderMesh.new()
	cyl.top_radius=r
	cyl.bottom_radius=r
	cyl.height=a.distance_to(b)
	cyl.radial_segments=12
	var beam=_mesh(self,cyl,mat,(a+b)*.5)
	beam.quaternion=Quaternion(Vector3.UP,(b-a).normalized())

func _oval(parent,at,radii,mat):
	var geo=SphereMesh.new()
	geo.radial_segments=24
	geo.rings=12
	var obj=_mesh(parent,geo,mat,at)
	obj.scale=radii*2
	return obj

func _build():
	var ink=_material("0c1929")
	var leather=_material("233956",.44)
	var steel=_material("657991",.36)
	var lamp=_material("e9f8ff")
	lamp.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var back=QuadMesh.new()
	back.size=Vector2(20,9)
	_mesh(self,back,ink,Vector3(0,1.5,-2.1))
	var deck=PlaneMesh.new()
	deck.size=Vector2(21,12)
	_mesh(self,deck,_material("234740"),Vector3.ZERO)
	for i in range(-6,7):
		var x=i*.86
		_oval(self,Vector3(x,.46,-1.06),Vector3(.38,.102,.46),leather)
		var backrest=_oval(self,Vector3(x,.86,-1.36),Vector3(.356,.49,.105),leather)
		backrest.rotation.x=-.14
		_oval(self,Vector3(x,1.288,-1.408),Vector3(.232,.166,.108),stripe)
		_oval(self,Vector3(x,1.289,-1.391),Vector3(.22,.153,.115),leather)
		for side in [-1,1]:
			_rail(Vector3(x+.325*side,.48,-1.16),Vector3(x+.256*side,1.242,-1.37),.021,stripe)
		if i%2:
			_rail(Vector3(x,0,-1.66),Vector3(x,3.5,-1.66),.038,steel)
			_rail(Vector3(x,2.75,-1.66),Vector3(x,3.5,-.65),.035,steel)
		else:
			var signboard=Label3D.new()
			add_child(signboard)
			signboard.position=Vector3(x,1.94,-1.92)
			signboard.font_size=94
			signboard.pixel_size=.0021
			signboard.outline_size=0
			lettering.append(signboard)
	for y in [1.69,2.21,2.26,2.93,3.26]:
		_rail(Vector3(-9,y,-1.8),Vector3(9,y,-1.8),.016,lamp if y>2.4 else stripe)
	for kit in ["coachgold","coachblack"]:
		var model=load("res://assets/models/"+kit+".glb").instantiate()
		add_child(model)
		preload("res://game/players/kit.gd").apply(model,0,kit)
		model.find_child("AnimationPlayer",true,false).active=false
		var sk=model.find_children("*","Skeleton3D",true,false)[0]
		sk.reset_bone_poses()
		coaches.append(model)
		rigs.append(sk)
		var lips=Node3D.new()
		sk.add_child(lips)
		_oval(lips,Vector3.ZERO,Vector3(.024,.006,.012),_material("451f22"))
		_oval(lips,Vector3(0,.0046,.003),Vector3(.019,.003,.0039),_material("f2ddc0"))
		_oval(lips,Vector3(0,-.006,.003),Vector3(.014,.003,.0034),_material("ad4945"))
		mouths.append(lips)
	var mist=Shader.new()
	mist.code="""
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float opacity;
uniform float drift;
void fragment(){
	vec2 p=UV*2.-1.;
	float curl=sin(9.*p.x+drift+3.*sin(4.*p.y))+cos(8.*p.y-2.*drift);
	float density=1.-smoothstep(.07,.94,length(p)+.085*curl);
	ALBEDO=vec3(.78,.84,.92);
	ALPHA=opacity*density;
}
"""
	for i in 14:
		var vapor=ShaderMaterial.new()
		vapor.shader=mist
		var card=QuadMesh.new()
		card.size=Vector2.ONE
		var puff=_mesh(self,card,vapor,Vector3.ZERO)
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.append(puff)

func _pose(sk,bone,forward,tilt=0.,yaw=0.):
	var q=Quaternion(Vector3.UP,yaw)*Quaternion(Vector3.BACK,tilt)*Quaternion(Vector3.RIGHT,forward)
	sk.set_bone_pose_rotation(sk.find_bone(bone),q)

func show_goal(cam,progress,team):
	if coaches.is_empty(): _build()
	visible=true
	if active!=team:
		active=team
		coaches[0].visible=team==0
		coaches[1].visible=team==1
		stripe.albedo_color=Color("ffb936") if team==0 else Color("86acca")
		for label in lettering:
			label.text="★    SHAOLIN    ★" if team==0 else "★    TEAM EVIL    ★"
			label.modulate=stripe.albedo_color
	var t=clampf(progress,0,1)
	var sk=rigs[team]
	var model=coaches[team]
	var lips=mouths[team]
	if team==0:
		var leap=clampf((t-.125)/.51,0.,1.)
		var rise=4.*leap*(1.-leap)
		var dip=.12*pow(sin(PI*clampf(t/.22,0.,1.)),2)+.14*pow(sin(PI*clampf((t-.565)/.19,0.,1.)),2)
		var lift=smoothstep(.05,.295,t)-.38*smoothstep(.5,.705,t)+.32*smoothstep(.705,.84,t)
		model.position=Vector3(.13*t,.397*rise-dip,.06*t)
		_pose(sk,"chest",1.2*dip-.14*rise,.08*lift,-.21+.37*lift)
		_pose(sk,"head",-.23*lift,.084*sin(12*t-.35),.12)
		_pose(sk,"upper1",-.23-.34*rise,.36+2.4*lift)
		_pose(sk,"fore1",-1.14+.86*lift)
		_pose(sk,"upper-1",.09+.31*rise,-.27-.78*lift)
		_pose(sk,"fore-1",-1.2+.18*rise)
		for side in [-1,1]:
			var bend=2.3*dip
			_pose(sk,"thigh"+str(side),-bend-rise*(.42+.54*side),side*.11)
			_pose(sk,"shin"+str(side),2*bend+rise*1.03)
			_pose(sk,"foot"+str(side),-bend-.14*rise)
		lips.scale=Vector3(.91,.21+lift*(.97+.2*sin(17*t)),1)
		cam.fov=42-7*smoothstep(.54,1.,t)
		cam.global_position=to_global(Vector3(-.63+.93*t,1.19+.22*rise,2.88-.58*t))
		cam.look_at(to_global(Vector3(.15,1.31+.32*rise+.225*t,0)),Vector3.UP)
	else:
		var laugh=smoothstep(.24,.43,t)
		var bounce=sin(32*t)*laugh
		var arch=.13*sqrt(laugh)+.086*bounce
		model.position=Vector3(0,.014*bounce,0)
		_pose(sk,"chest",.09-arch,.044*sin(11*t),.23-.31*smoothstep(.05,.92,t))
		_pose(sk,"head",-.02-.24*laugh-.13*sin(32*t-.45)*laugh,.034*bounce,.11)
		for side in [-1,1]:
			_pose(sk,"upper"+str(side),-.11+.33*side+.08*bounce,.32*side)
			_pose(sk,"fore"+str(side),-1.42+.6*side+.14*bounce,side*.46)
		lips.scale=Vector3(.57+.61*laugh,.32+(.49+.26*bounce)*laugh,1.)
		cam.fov=27+3*t
		cam.global_position=to_global(Vector3(.77-.99*t,1.44-.14*t,1.64+.72*t))
		cam.look_at(to_global(Vector3(.06,1.517-.083*t,0)),Vector3.UP)
	var head=sk.get_bone_global_pose(sk.find_bone("head"))
	lips.transform=Transform3D(head.basis.scaled_local(lips.scale),head*Vector3(0,.063,.107))
	for i in smoke.size():
		var puff=smoke[i]
		var age=(t-.011*i)/.68
		puff.visible=team==1 and age>0. and age<1.
		if puff.visible:
			var r=.053+.37*age
			puff.scale=Vector3.ONE*r
			puff.position=Vector3(.076+.49*age+.039*sin(i+age*5),1.549+.11*age+.47*age*age+.045*cos(i*.62),.186+.44*age)
			puff.material_override.set_shader_parameter("opacity",.48*pow(1.-age,1.3))
			puff.material_override.set_shader_parameter("drift",i*.5+age*2)

func hide_goal():
	visible=false
