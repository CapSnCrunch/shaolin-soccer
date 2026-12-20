extends Node3D
## Cutaway set. The camera faces away from the pitch, beyond its far stand.
const KITS = ["yellowhair","yellow","heavy","striker","red","black","gold","green"]
var people=[]
var paper=[]
var banner:Label3D
var trim=StandardMaterial3D.new()
var navy=StandardMaterial3D.new()
var lights=StandardMaterial3D.new()
var cloth=ShaderMaterial.new()
var built=false
var active=-1

func _ready():
	position=Vector3(0,0,-240)
	hide_goal()

func railing(a:Vector3,b:Vector3,r:float,material):
	var post=MeshInstance3D.new()
	var tube=CylinderMesh.new()
	tube.top_radius=r
	tube.bottom_radius=r
	tube.height=a.distance_to(b)
	tube.radial_segments=12
	post.mesh=tube
	post.material_override=material
	add_child(post)
	post.position=(a+b)*.5
	post.quaternion=Quaternion(Vector3.UP,(b-a).normalized())

func fabric_panel(at:Vector3,size:Vector2,material):
	var node=MeshInstance3D.new()
	var panel=QuadMesh.new()
	panel.size=size
	node.mesh=panel
	node.material_override=material
	add_child(node)
	node.position=at
	return node

func build():
	built=true
	navy.albedo_color=Color("101e34")
	lights.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lights.albedo_color=Color("fff4da")
	trim.roughness=.85
	trim.cull_mode=BaseMaterial3D.CULL_DISABLED
	cloth.shader=Shader.new()
	cloth.shader.code="""
shader_type spatial;
render_mode cull_disabled;
uniform vec3 primary : source_color;
void fragment(){
	float chevron = fract(UV.x*16.+abs(UV.y-.5)*3.);
	ALBEDO = mix(vec3(.014,.029,.058), primary, .17+.45*smoothstep(.70,.76,chevron));
	ROUGHNESS = .96;
}
"""
	fabric_panel(Vector3(0,2,-3.25),Vector2(32,13),cloth)
	for h in [3.6,3.81]:
		railing(Vector3(-11,h,-3),Vector3(11,h,-3),.035,lights)
	for row in 3:
		var y=row*.54
		var z=-row*.93
		fabric_panel(Vector3(0,y-.21,z+.54),Vector2(13,.57),navy)
		railing(Vector3(-6,y+.89,z+.46),Vector3(6,y+.89,z+.46),.031,navy)
		for n in 9:
			var k=(n+row*9)
			var model=load("res://assets/models/"+KITS[[3,0,2,4,1,0,5,6,7,0,1][(k*7+row)%11]]+".glb").instantiate()
			add_child(model)
			var sk=model.find_children("*","Skeleton3D",true,false)[0]
			var anim=model.find_child("AnimationPlayer",true,false)
			if anim: anim.active=false
			sk.reset_bone_poses()
			var body=model.find_children("*","MeshInstance3D",true,false)[0]
			var skin=ShaderMaterial.new()
			skin.shader=supporter_shader()
			body.material_override=skin
			var place=Vector3((n-4)*.91+(.39 if row%2 else 0),y,z)
			model.position=place
			model.scale=Vector3(1+.1*sin(k*6.7),.96+.087*cos(k*2.2),1)
			var joints={}
			for part in ["chest","head","upper1","upper-1","fore1","fore-1","hair_flow"]:
				joints[part]=sk.find_bone(part)
			people.append([model,sk,place,joints,skin])
	fabric_panel(Vector3(0,.415,.49),Vector2(13,.91),navy)
	for y in [.03,.795]:
		railing(Vector3(-7,y,.53),Vector3(7,y,.53),.035,trim)
	banner=Label3D.new()
	add_child(banner)
	banner.position=Vector3(0,.41,.54)
	banner.font_size=96
	banner.pixel_size=.0041
	banner.outline_size=0
	for k in 68:
		var piece=fabric_panel(Vector3.ZERO,Vector2(.031,.078),trim if k%3 else lights)
		paper.append(piece)

var shader_cache:Shader
func supporter_shader():
	if shader_cache: return shader_cache
	shader_cache=Shader.new()
	shader_cache.code="""
shader_type spatial;
uniform vec3 ink : source_color;
void fragment(){
	vec3 c=COLOR.rgb;
	bool jersey = (c.r>.45 && c.g>.19 && c.b<.031) || (c.r>.28 && c.g<.066 && c.b<.036);
	if (jersey) c=ink*(.65+.4*c.r);
	ALBEDO=c;
	ROUGHNESS=.89;
}
"""
	return shader_cache

func show_goal(cam,progress,team):
	if not built: build()
	visible=true
	if active!=team:
		active=team
		trim.albedo_color=Color("ffbd21") if team==0 else Color("c8e1ed")
		cloth.set_shader_parameter("primary",Color("a34d10") if team==0 else Color("345275"))
		banner.text="★     S H A O L I N     ★" if team==0 else "★     T E A M   E V I L     ★"
		banner.modulate=trim.albedo_color
		for i in people.size():
			var hues=["ffc122","f79416","ffdd65"] if team==0 else ["182231","11141d","334662"]
			people[i][4].set_shader_parameter("ink",Color(hues[i%3]))
	var t=clampf(progress,0.,1.)
	for k in people.size():
		var fan=people[k]
		var sk=fan[1]
		var j=fan[3]
		var phase=k*3.73+t*(12.+k%5)
		var hop=maxf(0.,sin(phase))
		fan[0].position=fan[2]+Vector3(.052*sin(phase*.48),(.12+.045*(k%4))*hop,0)
		fan[0].rotation.y=.21*sin(.48*phase)-fan[2].x*.075
		sk.set_bone_pose_rotation(j.chest,Quaternion(Vector3.RIGHT,-.1+.18*sin(phase)))
		sk.set_bone_pose_rotation(j.head,Quaternion(Vector3.UP,.23*sin(phase*.53)))
		if j.hair_flow>=0: sk.set_bone_pose_rotation(j.hair_flow,Quaternion(Vector3.RIGHT,.18*cos(phase)))
		for s in [-1,1]:
			var wave=phase+s*.42
			var lift=2.43+.47*sin(wave)
			if k%4==1 and s==1: lift=1.03+.3*sin(wave)
			var bend=-.43-.38*cos(wave)
			sk.set_bone_pose_rotation(j["upper"+str(s)],Quaternion(Vector3.FORWARD,-s*lift)*Quaternion(Vector3.RIGHT,-.28))
			sk.set_bone_pose_rotation(j["fore"+str(s)],Quaternion(Vector3.RIGHT,bend))
	for i in paper.size():
		var phase=i*5.73+t*7
		paper[i].position=Vector3(4*sin(i*4.54)+t*.35+.2*cos(phase),4.4-fposmod(i*.713+t*(2.8+i%4),4.6),.67+.64*sin(i*3.76))
		paper[i].rotation=Vector3(phase*2,phase*.69,phase)
	cam.fov=36-3*t
	cam.global_position=to_global(Vector3(-1.15+2.3*t,1.67+.14*sin(t*PI),4.32-.34*t))
	cam.look_at(to_global(Vector3(-.42+.84*t,1.64+.12*sin(t*PI),-.32)),Vector3.UP)

func hide_goal():
	visible=false
