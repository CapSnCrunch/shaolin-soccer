extends Node3D
## One crowd mesh per stand section. Each spectator is one transform.
## Only two shared uniforms need updating after the seats are populated.
var sections={}
var cloth=ShaderMaterial.new()
var seconds=0.
var cheer_age=10.
var celebrating=false

func add_person(pos:Vector3, facing:Vector3, color:Color, seed_index:int):
	var key=Vector2i(floori(pos.x/16.),floori(pos.z/16.))
	if not sections.has(key): sections[key]=[]
	var rng=RandomNumberGenerator.new()
	rng.seed=hash(pos)^seed_index
	var yaw=atan2(facing.x,facing.z)+rng.randf_range(-.31,.31)
	var shape=Vector3(rng.randf_range(.84,1.08),rng.randf_range(.89,1.11),1.)
	var xform=Transform3D(Basis(Vector3.UP,yaw).scaled_local(shape),pos)
	var wave=pos.x*.48+pos.z*.37+pos.y*.14
	sections[key].append([xform,color.srgb_to_linear(),Color(rng.randf(),rng.randf(),rng.randf(),fposmod(wave/TAU,1.))])

# A ring gives the shape of each cross section. UV.x marks the part and
# UV.y carries the length from the shoulder for the two animated arms.
func _piece(vertices,uv,indices,part,offset,rings):
	var base=vertices.size()
	for r in rings:
		for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			vertices.append(offset+Vector3(corner.x*r.y,r.x,corner.y*r.z))
			uv.append(Vector2(part,-r.x))
	for row in rings.size()-1:
		var start=base+row*4
		for i in 4:
			var a=start+i
			var b=start+(i+1)%4
			indices.append_array([a,b,a+4,b,b+4,a+4])
	var top=base+4*(rings.size()-1)
	indices.append_array([top,top+1,top+2,top,top+2,top+3])

func _person():
	var vertices=PackedVector3Array()
	var uv=PackedVector2Array()
	var indices=PackedInt32Array()
	_piece(vertices,uv,indices,0,Vector3.ZERO,[Vector3(-.42,.159,.125),Vector3(.197,.191,.117),Vector3(.282,.097,.086)])
	_piece(vertices,uv,indices,1,Vector3.ZERO,[Vector3(.266,.079,.081),Vector3(.406,.112,.117),Vector3(.517,.084,.09)])
	for side in [-1,1]:
		_piece(vertices,uv,indices,2 if side<0 else 3,Vector3(.18*side,.192,0),[Vector3(-.531,.039,.037),Vector3(-.236,.045,.044),Vector3(.027,.054,.056)])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=indices
	var body=ArrayMesh.new()
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	body.surface_set_material(0,cloth)
	return body

func build():
	cloth.shader=Shader.new()
	cloth.shader.code="""
shader_type spatial;
render_mode unshaded,cull_disabled;
uniform float seconds=0.;
uniform float cheer_age=10.;
varying vec3 shade;
void vertex(){
	vec4 rnd=INSTANCE_CUSTOM;
	float phase=rnd.x*6.283185;
	float sector=rnd.w*6.283185;
	float beat=seconds*(5.8+2.4*rnd.y)+phase;
	float wave=sin(seconds*2.15-sector);
	float lag=cheer_age-.24*rnd.z-.085*wave;
	float goal=smoothstep(0.,.22,lag)*(1.-smoothstep(1.65,3.9,lag));
	float excitement=max(goal,smoothstep(.80,1.,wave)*smoothstep(.53,.67,rnd.x)*.86);
	float jump=max(0.,sin(beat*1.93+sector))*(.13+.19*rnd.x);
	float sway=sin(beat*.52)*.025+wave*.029;
	float part=UV.x;
	vec3 skin=mix(vec3(.25,.096,.054),vec3(.88,.53,.31),rnd.y);
	vec3 hair=mix(vec3(.012,.009,.018),vec3(.109,.042,.024),rnd.z);
	vec3 color=COLOR.rgb;
	if(part>1.5){
		float side=part<2.5?-1.:1.;
		float arm=max(0.,UV.y);
		float lift=clamp(excitement*(1.15+side*.24*sin(phase)),0.,1.);
		float angle=.20+.28*rnd.z+.15*sin(beat+side)+lift*(2.52+.24*sin(beat*2.+side));
		float elbow=max(0.,arm-.236);
		float bend=.92-lift*.71;
		float upper=arm-elbow;
		VERTEX.y+=arm-upper*cos(angle)-elbow*cos(angle+bend);
		VERTEX.z+=upper*sin(angle)+elbow*sin(angle+bend);
		VERTEX.x+=side*arm*(.07+lift*.26)+lift*.084*sin(beat+side);
		if(arm>.24){ color=skin; }
	}else if(part>.5){
		color=(VERTEX.y>.41 || VERTEX.z<0.)?hair:skin;
		if(rnd.z>.89 && VERTEX.y>.41){color=COLOR.rgb;}
	}
	float weight=smoothstep(-.38,.23,VERTEX.y);
	VERTEX.x+=sway*weight;
	VERTEX.y+=weight*(.022*sin(beat)+excitement*(.1+jump));
	shade=color*(.71+.38*weight+.14*rnd.x);
}
void fragment(){ ALBEDO=shade; }
"""
	var body=_person()
	for seats in sections.values():
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.use_custom_data=true
		mm.mesh=body
		mm.instance_count=seats.size()
		for i in seats.size():
			mm.set_instance_transform(i,seats[i][0])
			mm.set_instance_color(i,seats[i][1])
			mm.set_instance_custom_data(i,seats[i][2])
		var section=MultiMeshInstance3D.new()
		section.multimesh=mm
		section.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		section.extra_cull_margin=1.
		add_child(section)
	sections.clear()

func update_crowd(dt,goal:bool):
	seconds+=dt
	if goal and not celebrating: cheer_age=0.
	celebrating=goal
	cheer_age+=dt
	cloth.set_shader_parameter("seconds",seconds)
	cloth.set_shader_parameter("cheer_age",cheer_age)
