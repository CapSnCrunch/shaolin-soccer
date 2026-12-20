extends Control

# All positions below use a 1280 x 720 design canvas, anchored to screen edges.
const INK := Color("101621")
const PANEL := Color("101621ed")
const PAPER := Color("f5f6fb")
const MUTED := Color("b8c3d2")
const YELLOW := Color("ffcf32")
const MINT := Color("58f3ba")
const DARK_KIT := Color("343e51")

var state: Dictionary = {}:
	set(value):
		state = value
		queue_redraw()

var font := ThemeDB.fallback_font
var bold := FontVariation.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bold.base_font = font
	bold.variation_embolden = 0.7


func _box(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)


func _text(value: String, x: float, y: float, width: float, px: int, color: Color = PAPER,
		heavy: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(bold if heavy else font, Vector2(x, y), value, align, width, px, color)


func _center(value: String, x: float, y: float, width: float, px: int, color: Color = PAPER) -> void:
	_text(value, x, y, width, px, color, true, HORIZONTAL_ALIGNMENT_CENTER)


func _scoreboard(width: float) -> void:
	var seconds := maxi(0, ceili(state.clock))
	var timer := "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
	_box(26, 24, 396, 44, PANEL)
	_box(26, 24, 112, 44, YELLOW)
	_center("SHAOLIN", 26, 52, 112, 17, INK)
	_box(138, 24, 43, 44, INK)
	_box(181, 24, 1, 44, DARK_KIT)
	_center(str(state.score[0]), 138, 54, 43, 23)
	_center(str(state.score[1]), 182, 54, 43, 23)
	_box(225, 24, 115, 44, DARK_KIT)
	_center("TEAM EVIL", 225, 52, 115, 17)
	_center(timer, 340, 52, 82, 18, YELLOW if seconds <= 15 else PAPER)
	if not state.network.is_empty() and state.get("cinematic","").is_empty():
		var label: String = state.network
		var w := minf(width - 490, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 48)
		_box(width - 26 - w, 24, w, 34, PANEL)
		draw_circle(Vector2(width - w - 8, 41), 4, MINT, true, -1, true)
		_text(label, width - w + 5, 46, w - 41, 15)


func _player_card(bottom: float) -> void:
	var accent := YELLOW if state.team == 0 else PAPER
	var y := bottom - 159
	_box(26, y, 336, 84, PANEL)
	_box(26, y, 5, 84, accent)
	_text(state.role, 45, y + 27, 302, 19, accent, true)
	var ready_now: bool = state.cooldown <= 0.0 or _holding()
	var team := "SHAOLIN" if state.team == 0 else "TEAM EVIL"
	_box(26, y - 26, 106, 26, accent)
	_center(team, 26, y - 8, 106, 13, INK)
	_box(45, y + 39, 24, 23, MINT if ready_now else DARK_KIT)
	_center("F", 45, y + 56, 24, 15, INK if ready_now else MUTED)
	_text("Launch" if _holding() else state.skill, 79, y + 56, 207, 16)
	var status := "READY" if ready_now else "%.1fs" % state.cooldown
	_text(status, 284, y + 56, 63, 14, MINT if ready_now else MUTED, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_box(45,y+67,301,7,DARK_KIT)
	var health:float=state.get("health",100.)
	_box(45,y+67,301*health/100.,7,Color("fa7570") if health<=40 else Color("68cda8"))
	_text("HP %d"%roundi(health),270,y+26,80,14,PAPER,true)
	var stamina:float=state.get("stamina",100.)
	var dash_cd:float=state.get("dash_cd",0.)
	_box(26,y-56,336,28,PANEL)
	_text("STAMINA",36,y-37,70,13,PAPER,true)
	_box(106,y-45,147,7,DARK_KIT)
	_box(106,y-45,147*stamina/100,7,MINT if stamina>=25 else YELLOW)
	_text("SLIDE" if dash_cd<=0 else "%.1fs"%dash_cd,265,y-37,82,13,MINT if dash_cd<=0 and stamina>=25 else MUTED,true)
	if state.owned:
		_box(132, y - 26, 116, 26, MINT)
		_center("ON THE BALL", 132, y - 8, 116, 13, INK)


func _holding() -> bool:
	return state.owned and state.get("action","") in ["grip","trap","spiral"]


func _keys(bottom: float) -> void:
	var keys := ["WASD", "SHIFT", "SPACE", "CTRL", "LMB", "E", "Q", "F", "V"]
	var actions := ["Move", "Sprint", "Jump", "Slide", "Launch" if _holding() else ("Shoot" if state.owned else "Steal"), "Pass", "Switch", "Power", "Record"]
	if not state.get("online",false):
		keys.append_array(["P","ESC"])
		actions.append_array(["Drills","Pause"])
	var x := 38.0
	var y := bottom - 52
	var widths := []
	for i in keys.size():
		var w := maxf(25., bold.get_string_size(keys[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14)
		var step := w + font.get_string_size(actions[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 25
		widths.append(Vector2(w,step))
		x += step
	_box(26, y - 7, x - 32, 40, PANEL)
	x = 38
	for i in keys.size():
		var w: float = widths[i].x
		_box(x, y, w, 26, DARK_KIT)
		_center(keys[i], x, y + 18, w, 13)
		_text(actions[i], x + w + 8, y + 18, widths[i].y-w, 14)
		x += widths[i].y


func _flame_row(origin: Vector2, span: float, height: float, phase: float, color: Color) -> void:
	# Each contour is a monotonic strip. Vary the tips independently so they
	# flicker instead of sliding sideways as a single wave.
	var shape := PackedVector2Array()
	shape.append(origin + Vector2(0, 2))
	for j in 121:
		var t := j / 120.0
		var a := t * TAU
		var wave := 0.5 + 0.5 * sin(11.0*a + 1.3*sin(4.0*a + phase) + 0.62*cos(phase*2.0))
		var tongue := 0.2 + pow(wave, 2.1) * (0.61 + 0.25*sin(5.0*a - 1.8*phase))
		var edge := smoothstep(0.0, 0.05, minf(t,1.0-t))
		shape.append(origin + Vector2(span*t, -height*tongue*edge))
	shape.append(origin + Vector2(span, 2))
	draw_colored_polygon(shape, color)


func _shot_meter(canvas: Vector2) -> void:
	var power := clampf(state.windup, 0.0, 1.0)
	var hot := power >= 0.8
	var heat := clampf((power-0.8)*5.0, 0.0, 1.0)
	var arc: float = state.get("arc", 0.0)
	var style := "LOB" if arc > 0.24 else ("LOW DRIVE" if arc < -0.24 else "STANDARD")
	var x := canvas.x*0.5 - 200
	var y := canvas.y - 146
	var level := 400.0 * power
	var tick := x + 320.0
	var ink := YELLOW.lerp(Color("ffaf28"), power)
	_box(x-16, y-50, 432, 120, PANEL)
	_box(x, y, 400, 13, DARK_KIT)
	_box(tick, y, 80, 13, Color("8c4028"))
	if hot:
		var phase := Time.get_ticks_msec() * 0.007
		var rise := 15.0 + 24.0*heat
		var start := Vector2(x,y)
		_flame_row(start, level, rise, phase, Color("ff4c17"))
		_flame_row(start, level, rise*.69, phase+.38, Color("ff9621"))
		_flame_row(start, level, rise*.38, phase+.72, Color("ffe960"))
		ink = Color("ffcd35").lerp(Color("fff9d4"),heat)
		for j in 10:
			var u := fposmod(phase*.28 + j*.37, 1.0)
			var sx := x + (j+.5)*level*.1 + sin(phase+j)*3.0
			var sy := y - u*(rise+6.0)
			draw_line(Vector2(sx,sy),Vector2(sx+1,sy+3),Color(1,.8,.36,1-u),1.8,true)
	else:
		_text("SHOT POWER", x, y-18, 190, 15, PAPER, true)
	_box(x, y, level, 13, ink)
	_box(tick-3, y-4, 6, 22, INK)
	_box(tick-1, y-4, 2, 22, PAPER)
	_center("80%", tick-25, y+35, 50, 14, PAPER)
	_text(style, x, y+36, 228, 17, PAPER, true)
	var percent := 100 if power >= 1.0 else floori(power*100)
	_text("%d%%" % percent, x+345, y+37, 55, 19, ink, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_center("Release to shoot     •     Right click to fake", x, y+59, 400, 15, MUTED)


func _recovery(canvas: Vector2, down: bool) -> void:
	var x := canvas.x*.5 - 200
	var y := canvas.y - 144
	_box(x,y,400,68,PANEL)
	_box(x,y,5,68,YELLOW if down else MINT)
	if down:
		_center("PLAYER DOWN",x,y+27,400,17,YELLOW)
		_center("Waiting for a teammate",x,y+50,400,15,PAPER)
	else:
		var progress := clampf(state.assist,0.0,1.0)
		_text("Stay close to help your teammate",x+18,y+29,312,16,PAPER,true)
		_text("%d%%" % floori(progress*100),x+330,y+29,52,16,MINT,true,HORIZONTAL_ALIGNMENT_RIGHT)
		_box(x+18,y+43,364,8,DARK_KIT)
		_box(x+18,y+43,364*progress,8,MINT)


func _context(canvas: Vector2, cinematic: String) -> void:
	if not cinematic.is_empty():
		var w := minf(canvas.x - 470, bold.get_string_size(cinematic, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 52)
		var x := canvas.x - w - 26
		_box(x, 24, w, 44, PANEL)
		_box(x + w - 5, 24, 5, 44, YELLOW)
		_center(cinematic, x, 53, w, 20)
	var hint: String = state.get("drill","")
	var prompt := ""
	var color := MINT
	if state.get("action","")=="down":
		_recovery(canvas,true)
		return
	if state.get("windup",0.0)>0:
		_shot_meter(canvas)
		return
	if state.get("assist",-1.0)>=0:
		_recovery(canvas,false)
		return
	if _holding():
		prompt = "A / D   Aim      F  or  LMB   Launch"
	elif state.get("threat",-1)==state.team*11:
		color=YELLOW
		prompt="SHOT ON GOAL    •    AI KEEPER"
	if not prompt.is_empty():
		var w := bold.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x + 46
		var y := canvas.y - (116 if cinematic.is_empty() else 82)
		_box((canvas.x-w)*.5, y, w, 44, color)
		_center(prompt, (canvas.x-w)*.5, y+29, w, 18, INK)
	elif not hint.is_empty():
		var label := hint if state.network=="AI vs AI" else "P   Next drill      " + hint
		var w := minf(canvas.x-64, bold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x + 40)
		_box((canvas.x-w)*.5, 85, w, 38, PANEL)
		_center(label, (canvas.x-w)*.5, 110, w, 16, MINT)


func _radar(width: float, height: float) -> void:
	var center := Vector2(width - 101, height - 134)
	var ratio := -2.0 if state.team == 1 else 2.0
	var line := Color("ffffff66")
	_box(center.x - 75, center.y - 110, 150, 220, Color("0a1921c7"))
	draw_rect(Rect2(center - Vector2(64, 96), Vector2(128, 192)), line, false, 1)
	draw_line(center - Vector2(64, 0), center + Vector2(64, 0), line)
	draw_arc(center, 18, 0, TAU, 40, line, 1, true)
	for side in [-1, 1]:
		draw_rect(Rect2(center + Vector2(-40, 79 * side - 17), Vector2(80, 34)), line, false, 1)
		_box(center.x - 9, center.y + 98 * side - 1, 18, 2, PAPER)
	for i in state.players.size():
		var p: Vector2 = center + state.players[i] * ratio
		if i == state.selected:
			draw_arc(p, 7, 0, TAU, 24, MINT, 2, true)
		draw_circle(p, 4, INK if i < 11 else MUTED, true, -1, true)
		draw_circle(p, 3, YELLOW if i < 11 else INK, true, -1, true)
	var ball: Vector2 = center + state.ball * ratio
	draw_circle(ball, 4.5, INK, true, -1, true)
	draw_circle(ball, 3.5, PAPER, true, -1, true)


func _guide(canvas:Vector2) -> void:
	var value:float=state.get("guide",0.)
	if absf(value)<.035: return
	var side=signf(value)
	var tint=YELLOW if state.get("attack",false) else MINT
	var cycle=Time.get_ticks_msec()*.0048
	for j in 2:
		var pulse=.5+.5*sin(cycle-j*.8)
		var alpha=absf(value)*(.37+.48*pulse)
		var x=canvas.x*.5+side*(canvas.x*.5-47.+j*13.+3.*pulse)
		var tip=Vector2(x,canvas.y*.48)
		var shape=PackedVector2Array([tip+Vector2(-side*9,-12),tip,tip+Vector2(-side*9,12)])
		draw_polyline(shape,Color(INK,alpha*.54),7.,true)
		draw_polyline(shape,Color(tint,alpha),3.5,true)

func _draw() -> void:
	if state.is_empty() or size.x <= 0 or size.y <= 0:
		return
	if not state.get("paused",false): _trajectory()
	var factor := minf(size.x / 1280.0, size.y / 720.0)
	var canvas := size / factor
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * factor)
	_scoreboard(canvas.x)
	if state.get("watch",false):
		_watch(canvas)
		return
	var cinematic: String = state.get("cinematic","")
	var message: String = state.banner
	if cinematic.is_empty() or state.paused:
		_player_card(canvas.y)
		_keys(canvas.y)
		_radar(canvas.x, canvas.y)
	if not state.paused and state.clock > 0 and message.is_empty():
		if cinematic.is_empty(): _guide(canvas)
		_context(canvas,cinematic)
	if state.paused:
		message = "PAUSED   /   ESC TO RESUME"
		var x := canvas.x*.5 - 245
		_box(x, 180, 490, 178, PANEL)
		for i in 4:
			_text(["Q  +  WASD","TAB","P","M"][i],x+24,214+38*i,132,16,MINT,true)
			_text(["Switch toward a teammate","Play for the opposing team","Cycle through special move drills","View models and animations"][i],x+160,214+38*i,320,16)
	elif state.clock <= 0.0:
		message = ("FULL TIME" if message.is_empty() else message) + "    •    R TO RESTART"
	if not message.is_empty():
		var w := minf(canvas.x - 80, bold.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 60)
		var x := (canvas.x - w) * 0.5
		_box(x, 100, w, 54, PANEL)
		_box(x, 154, w, 3, YELLOW)
		_center(message, x, 135, w, 24)

func _watch(canvas):
	var caption=state.cinematic
	if not caption.is_empty():
		var w=bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+38
		_box(canvas.x-w-26,24,w,44,PANEL)
		_box(canvas.x-30,24,4,44,YELLOW)
		_center(caption,canvas.x-w-26,53,w,19)
	if state.recording: return
	var line="SPACE  Pause      S  Slow motion      C  Camera      H  Save      Enter  Saved      Tab  "+("Full match      ← →  Skip" if state.reel else "Highlights")
	if state.finished: line="R  Replay      Tab  Change mode      Enter  Saved plays"
	if state.paused: line="PAUSED       Space  Resume      H  Save play"
	if state.slow: line="½ SPEED       "+line
	if state.notice: line=state.network
	var w=font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+76
	_box((canvas.x-w)*.5,canvas.y-61,w,38,PANEL)
	_center(line,(canvas.x-w)*.5,canvas.y-36,w,15,MINT if state.notice else PAPER)

func _trajectory() -> void:
	var path: Array=state.get("path",[])
	if path.is_empty():return
	var points:PackedVector2Array=path[0]
	var ground:PackedVector2Array=path[1]
	if points.size()<2:return
	var arc:float=state.arc
	var tint:=Color("72e7ff") if arc>.24 else (YELLOW if arc<-.24 else PAPER)
	draw_polyline(ground,Color("11243898"),2.,true)
	draw_polyline(points,Color("0c17218a"),4.,true)
	draw_polyline(points,Color(tint,.55),2.,true)
	var last:=points[0]
	for i in points.size():
		if i>0 and points[i].distance_to(last)<12.:continue
		last=points[i]
		if ground[i].distance_to(last)>15.:
			draw_line(ground[i],last,Color(tint,.22),1.,true)
		draw_circle(last,4.,INK,true,-1,true)
		draw_circle(last,2.8,tint,true,-1,true)
	draw_arc(points[-1],6.,0.,TAU,24,tint,2.,true)
