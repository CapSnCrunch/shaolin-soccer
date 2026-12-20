extends Node3D
var flags=[]
var bunches=[]
var breeze=0.
func add_flag(at,along,color):
	flags.append([Transform3D(Basis(along,Vector3.UP,along.cross(Vector3.UP)),at+along*1.05),color])

func build():
	var node=MultiMeshInstance3D.new()
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	var quad=QuadMesh.new()
	quad.size=Vector2(2.1,1.31)
	quad.subdivide_width=15
	quad.subdivide_depth=5
	batch.mesh=quad
	batch.instance_count=flags.size()
	for i in flags.size():
		batch.set_instance_transform(i,flags[i][0])
		batch.set_instance_color(i,flags[i][1])
	node.multimesh=batch
	var mat=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""
shader_type spatial;
render_mode cull_disabled;
void vertex(){
	float u=UV.x;
	float phase=TIME*4.8-u*7.4+float(INSTANCE_ID)*2.31;
	VERTEX.z+=u*(.32*sin(phase)+.13*sin(phase*1.83+UV.y));
	VERTEX.y+=u*(.105*sin(phase+.5)-.13*u);
	VERTEX.x-=.1*u*abs(sin(phase));
	NORMAL=normalize(vec3(u*cos(phase),0.,1.));
}
void fragment(){
	float trim=1.-smoothstep(.013,.032,abs(abs(UV.y-.5)-.38));
	float crest=1.-smoothstep(.115,.13,abs(UV.x-.5)+abs(UV.y-.5)*.72);
	ALBEDO=mix(COLOR.rgb,vec3(.93,.89,.73),max(trim,crest)*.85);
	if(!FRONT_FACING) NORMAL=-NORMAL;
	ROUGHNESS=.9;
}
"""
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin=1.
	add_child(node)
func _process(dt):
	breeze+=dt
	for i in bunches.size():
		var t=breeze*1.64+i*2.47
		bunches[i].rotation=Vector3(.09*sin(t)+.034*cos(2.4*t),.12*sin(.67*t),.115*cos(.86*t)+.075)
