extends Node
## Only the game viewport and Master audio bus are captured.
const FPS=30
const LIMIT=300
var folder=ProjectSettings.globalize_path("res://Recordings")
var encoder="/opt/homebrew/bin/ffmpeg"
var running=false
var saving=false
var started=0
var last_frame=-1
var base=""
var track:AudioEffectRecord
var worker:Thread
var lock=Mutex.new()
var ready_frame=Semaphore.new()
var queue=[]
var badge=Label.new()
var timeout=0
var last_second=-1

func _ready():
	var layer=CanvasLayer.new()
	layer.layer=80
	add_child(layer)
	layer.add_child(badge)
	badge.position=Vector2(26,77)
	badge.add_theme_font_size_override("font_size",17)
	badge.add_theme_constant_override("outline_size",6)
	badge.add_theme_color_override("font_outline_color",Color.BLACK)
	if DisplayServer.get_name()!="headless":
		RenderingServer.frame_post_draw.connect(capture)

func message(value,seconds=0):
	badge.text=value
	timeout=Time.get_ticks_msec()+seconds*1000 if seconds else 0

func toggle():
	if saving: return
	if running: stop()
	else: start()

func start():
	if running or saving: return
	if not FileAccess.file_exists(encoder):
		message("Recording unavailable • FFmpeg missing",5)
		return
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		message("Cannot create Recordings folder",5)
		return
	base=folder.path_join("Cup-"+Time.get_datetime_string_from_system().replace(":","-")+"-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_msec()))
	var stream=FileAccess.open(base+".mjpeg",FileAccess.WRITE)
	if not stream:
		message("Cannot write recording",5)
		return
	worker=Thread.new()
	if worker.start(encode.bind(stream,base))!=OK:
		stream.close()
		message("Recording could not start",5)
		return
	track=AudioEffectRecord.new()
	track.format=AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0,track)
	track.set_recording_active(true)
	started=Time.get_ticks_usec()
	last_frame=-1
	last_second=-1
	running=true
	message("● REC   00:00    V  Stop")

func capture():
	if not running: return
	var tick=int((Time.get_ticks_usec()-started)*FPS/1000000.)
	if tick<=last_frame: return
	lock.lock()
	var full=queue.size()>=4
	lock.unlock()
	if full: return
	var picture=get_viewport().get_texture().get_image()
	if picture and not picture.is_empty(): submit(picture,tick)

func submit(picture,tick):
	last_frame=tick
	lock.lock()
	queue.append([picture,tick])
	lock.unlock()
	ready_frame.post()

func stop():
	if not running: return
	running=false
	saving=true
	message("Saving MP4…")
	var frames=maxi(last_frame+1,ceili((Time.get_ticks_usec()-started)*FPS/1000000.))
	track.set_recording_active(false)
	var audio=track.get_recording()
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0,i)==track:
			AudioServer.remove_bus_effect(0,i)
			break
	track=null
	lock.lock()
	queue.append([null,frames,audio])
	lock.unlock()
	ready_frame.post()

# JPEG compression and final MP4 encoding stay off the game thread.
# Repeat frames for missed deadlines to keep the recording in real time.
func encode(stream,path):
	var count=0
	var previous=PackedByteArray()
	var audio
	while true:
		ready_frame.wait()
		lock.lock()
		var entry=queue.pop_front()
		lock.unlock()
		var picture=entry[0]
		var target=entry[1]
		if picture:
			if picture.get_width()!=1280 or picture.get_height()!=720:
				picture.resize(1280,720,Image.INTERPOLATE_BILINEAR)
			if picture.get_format()!=Image.FORMAT_RGB8: picture.convert(Image.FORMAT_RGB8)
			var jpeg=picture.save_jpg_to_buffer(.88)
			if previous.is_empty(): previous=jpeg
			while count<target:
				stream.store_buffer(previous)
				count+=1
			previous=jpeg
		else:
			audio=entry[2]
			if previous.is_empty():
				stream.close()
				DirAccess.remove_absolute(path+".mjpeg")
				return "No frames captured"
			while count<target:
				stream.store_buffer(previous)
				count+=1
			stream.close()
			break
	var args=["-nostdin","-v","error","-n","-f","mjpeg","-framerate",str(FPS),"-i",path+".mjpeg"]
	var has_audio=audio!=null and audio.get_length()>0 and audio.save_to_wav(path+".wav")==OK
	if has_audio: args.append_array(["-i",path+".wav","-af","apad","-shortest","-c:a","aac","-b:a","160k"])
	args.append_array(["-c:v","libx264","-threads","2","-preset","veryfast","-crf","19","-pix_fmt","yuv420p","-movflags","+faststart",path+".mp4"])
	var output=[]
	if OS.execute(encoder,args,output,true)!=0:
		printerr("Recording conversion failed ",output)
		return "MP4 failed • raw video kept in Recordings"
	DirAccess.remove_absolute(path+".mjpeg")
	if has_audio: DirAccess.remove_absolute(path+".wav")
	return "Saved in Recordings" if has_audio else "Saved in Recordings • silent"

func _process(_dt):
	if running:
		var second=int((Time.get_ticks_usec()-started)/1000000.)
		if second>=LIMIT: stop()
		elif second!=last_second:
			last_second=second
			message("● REC   %02d:%02d    V  Stop"%[floori(second/60.),second%60])
	if saving and not worker.is_alive():
		message(worker.wait_to_finish(),6)
		saving=false
	if timeout and Time.get_ticks_msec()>timeout: message("")

func _exit_tree():
	stop()
	if saving: worker.wait_to_finish()
