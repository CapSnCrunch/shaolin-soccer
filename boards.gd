extends Node3D
## Four runs of printed, breakaway perimeter panels. The advertising skin is
## in panel coordinates, so the lettering stays attached to each broken piece.
const W=3.98
const H=1.06
const THICK=.064
const DEBRIS_LAYER=1<<18
const GLYPHS={
	"S":[31,16,16,31,1,1,31],"U":[17,17,17,17,17,17,31],
	"M":[17,27,31,21,17,17,17],"I":[31,4,4,4,4,4,31],
	"T":[31,4,4,4,4,4,4],"E":[31,16,16,30,16,16,31],
	"P":[30,17,17,30,16,16,16],"O":[14,17,17,17,17,17,14],
	"R":[30,17,17,30,20,18,17],"A":[14,17,17,31,17,17,17],
	"C":[15,16,16,16,16,16,15],"K":[17,18,20,24,20,18,17]
}
var panels=[]
var scraps=[]
var dust=[]
var rng=RandomNumberGenerator.new()
var dust_material=ShaderMaterial.new()

func _advert(word:String,base:String,ink:String,accent:String):
	var img=Image.create(384,102,false,Image.FORMAT_RGB8)
	img.fill(Color(base))
	for y in 102:
		for start in [0,19,38,330,349,368]:
			var x=start+(101-y)/4
			img.fill_rect(Rect2i(x,y,10,1),Color(accent))
	for i in word.length():
		var rows=GLYPHS[word[i]]
		for y in 7:
			for x in 5:
				if rows[y] & (16>>x):
					var left=192-word.length()*21+42*i+7*x+(6-y)
					img.fill_rect(Rect2i(left,23+8*y,7,8),Color(ink))
	img.fill_rect(Rect2i(0,0,384,4),Color("b5c4c8"))
	img.fill_rect(Rect2i(0,96,384,6),Color("263641"))
	img.generate_mipmaps()
	var material=StandardMaterial3D.new()
	material.albedo_texture=ImageTexture.create_from_image(img)
	material.roughness=.68
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	return material

func _ready():
	var paint=[_advert("SUMMIT","0c344a","fff2d7","149ea7"),_advert("TEMPO","f7b326","182238","fff1be"),_advert("TRACK","9f271f","fff4d6","e75836")]
	var panel_mesh=_print_mesh([Vector2(-W/2,-H/2),Vector2(W/2,-H/2),Vector2(W/2,H/2),Vector2(-W/2,H/2)],Vector2.ZERO)
	for side in [-1,1]:
		for row in 2:
			var count=24 if row==0 else 16
			for i in count:
				var along=4*i-2*count+2
				var board=MeshInstance3D.new()
				board.mesh=panel_mesh
				board.material_override=paint[(i+row)%3]
				add_child(board)
				board.position=Vector3(side*34.5,H/2,along) if row==0 else Vector3(along,H/2,side*51)
				board.rotation.y=-side*PI/2 if row==0 else (PI if side>0 else 0.)
				panels.append(board)
	var floor_body=StaticBody3D.new()
	floor_body.collision_layer=DEBRIS_LAYER
	floor_body.collision_mask=DEBRIS_LAYER
	add_child(floor_body)
	var ground=CollisionShape3D.new()
	ground.shape=BoxShape3D.new()
	ground.shape.size=Vector3(110,1,142)
	floor_body.add_child(ground)
	ground.position.y=-.49
	dust_material.shader=Shader.new()
	dust_material.shader.code="""
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float fade;
void fragment(){
	vec2 p=UV*2.-1.;
	float u=length(p)+.07*sin(13.*p.x)*sin(11.*p.y);
	ALBEDO=vec3(.66,.57,.43);
	ALPHA=fade*(1.-smoothstep(.07,1.,u));
}
"""

# Clip a rectangle against each bisector to construct matching irregular cells.
func _cell(seed:Vector2,sites:Array):
	var poly=[Vector2(-W/2,-H/2),Vector2(W/2,-H/2),Vector2(W/2,H/2),Vector2(-W/2,H/2)]
	for other in sites:
		if seed==other: continue
		var n=other-seed
		var mid=(seed+other)*.5
		var cut=[]
		for i in poly.size():
			var a=poly[i-1]
			var b=poly[i]
			var da=n.dot(a-mid)
			var db=n.dot(b-mid)
			if (da<=0)!=(db<=0): cut.append(a.lerp(b,da/(da-db)))
			if db<=0: cut.append(b)
		poly=cut
	return poly

func _print_mesh(poly,center):
	var points=PackedVector3Array()
	var uv=PackedVector2Array()
	var triangles=PackedInt32Array()
	var n=poly.size()
	for face in [1,-1]:
		for xy in poly:
			var p=(xy-center)*.996
			points.append(Vector3(p.x,p.y,face*THICK*.5))
			uv.append(Vector2(.5+xy.x/W,.5-xy.y/H))
	for i in range(1,n-1):
		triangles.append_array([0,i+1,i,n,n+i,n+i+1])
	for i in n:
		var b=(i+1)%n
		triangles.append_array([i,b,n+i,n+i,b,n+b])
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx in triangles:
		st.set_uv(uv[idx])
		st.add_vertex(points[idx])
	st.generate_normals()
	return st.commit()

func _fragment(board,poly,at,push):
	if poly.size()<3: return
	var center=Vector2.ZERO
	var area=0.
	for i in poly.size():
		center+=poly[i]
		area+=poly[i-1].cross(poly[i])*.5
	if area<.0001:return
	center/=poly.size()
	var mesh=MeshInstance3D.new()
	mesh.mesh=_print_mesh(poly,center)
	mesh.material_override=board.material_override
	var body=RigidBody3D.new()
	body.mass=maxf(.08,area*2.3)
	body.collision_layer=DEBRIS_LAYER
	body.collision_mask=DEBRIS_LAYER
	body.linear_damp=.34
	body.angular_damp=.98
	body.physics_material_override=PhysicsMaterial.new()
	body.physics_material_override.friction=.8
	body.physics_material_override.bounce=.14
	body.add_child(mesh)
	var collider=CollisionShape3D.new()
	# Inscribe a rectangular collision core to avoid hull instability when
	# a fracture runs within a millimeter of an existing edge.
	var bounds=mesh.mesh.get_aabb()
	var extent=Vector2(bounds.size.x,bounds.size.y)*.5
	var fit=1.
	for i in poly.size():
		var normal=(poly[i]-poly[i-1]).orthogonal().normalized()
		var distance=absf(normal.dot(poly[i]-center))
		fit=minf(fit,distance/maxf(.0001,normal.abs().dot(extent)))
	collider.shape=BoxShape3D.new()
	collider.shape.size=Vector3(maxf(.01,extent.x*1.95*fit),maxf(.01,extent.y*1.95*fit),THICK)
	body.add_child(collider)
	body.transform=board.transform*Transform3D(Basis.IDENTITY,Vector3(center.x,center.y,0))
	add_child(body)
	var d=center-at
	var weight=exp(-1.4*d.length())
	body.linear_velocity=push*(1.25+4.1*weight)+board.basis.x*d.x*.48+Vector3.UP*(.45+weight*2.15)
	body.angular_velocity=board.basis*Vector3(-rng.randf_range(1.5,4.5),-d.x*3,rng.randf_range(-2.,2.))
	scraps.append(body)

func hit(point:Vector3,direction:Vector3):
	var local=to_local(point)
	var best=INF
	var board
	for p in panels:
		var dist=Vector2(p.position.x-local.x,p.position.z-local.z).length_squared()
		if dist<best:
			best=dist
			board=p
	if best>25. or not board.visible: return false
	board.visible=false
	rng.seed=panels.find(board)*119+31
	var pos=board.to_local(point)
	var at=Vector2(clampf(pos.x,-1.72,1.72),clampf(pos.y,-.27,.32))
	var velocity=Vector3(direction.x,0,direction.z).normalized()
	var out=-board.global_basis.z
	var push=(velocity*.38+out*.72).normalized()
	var sites=[at]
	for i in 8:
		var v=at+Vector2.from_angle(TAU*i/8)*rng.randf_range(.14,.46)
		sites.append(Vector2(clampf(v.x,-1.96,1.96),clampf(v.y,-.51,.51)))
	for i in 6:
		sites.append(Vector2(-1.72+.688*i,rng.randf_range(-.42,.42)))
	for site in sites:
		_fragment(board,_cell(site,sites),at,push)
	var source=board.position+board.basis.x*at.x+Vector3.UP*at.y
	for i in 12:
		var puff=MeshInstance3D.new()
		puff.mesh=QuadMesh.new()
		puff.material_override=dust_material.duplicate()
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puff)
		puff.position=source+board.basis.x*rng.randf_range(-.58,.58)
		var drift=push*rng.randf_range(-.34,.73)+Vector3.UP*rng.randf_range(.32,1.05)
		dust.append([puff,drift,0.,rng.randf_range(.51,.98)])
	return true

func _process(dt):
	for i in range(dust.size()-1,-1,-1):
		var entry=dust[i]
		var puff=entry[0]
		entry[2]+=dt
		var u=entry[2]/entry[3]
		if u>=1:
			puff.queue_free()
			dust.remove_at(i)
			continue
		puff.position+=entry[1]*dt
		var cam=get_viewport().get_camera_3d()
		if cam: puff.quaternion=cam.global_basis.get_rotation_quaternion()
		puff.scale=Vector3.ONE*(.21+u*.93)
		puff.material_override.set_shader_parameter("fade",.39*(1.-u)*(1.-u))

func reset_boards():
	for board in panels: board.visible=true
	for body in scraps: body.queue_free()
	for entry in dust: entry[0].queue_free()
	scraps.clear()
	dust.clear()
