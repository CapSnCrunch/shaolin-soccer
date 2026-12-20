"""Score and package /tmp/cup-impact frames. Run with no arguments to build all MP4s.

Use 'python3 tools/impact_reel.py audio' to generate just the stereo soundtrack.
The Godot one-shots in /tmp/cup-audio come from tools/cues.gd.
"""
import argparse
from pathlib import Path
import subprocess
import wave
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
CUES = Path('/tmp/cup-audio')
RATE = 48000
FPS = 24
LENGTH = 96
SAMPLES = RATE // FPS
SCENES = [('slide','Slide-Tackle'),('wall','Board-Impact'),('keeper','Keeper-Catch')]


def read(path):
    with wave.open(str(path),'rb') as source:
        assert source.getsampwidth()==2 and source.getnchannels()==2, path
        rate=source.getframerate()
        signal=np.frombuffer(source.readframes(source.getnframes()),dtype='<i2')
    return signal.reshape(-1,2).astype(float)/32768, rate


def save(path, audio):
    with wave.open(str(path),'wb') as out:
        out.setparams((2,2,RATE,0,'NONE',''))
        out.writeframes(np.rint(audio*32767).astype('<i2').tobytes())


def score():
    rng=np.random.default_rng(714)
    duration=3*LENGTH*SAMPLES
    bed=np.zeros((duration,2))
    fx=np.zeros_like(bed)

    def play(frame, path, volume, speed=1, dest=fx):
        source,rate=read(path)
        offset=round(frame*SAMPLES)
        times=np.arange(0,len(source),speed*rate/RATE)[:duration-offset]
        for channel in range(2):
            dest[offset:offset+len(times),channel]+=volume*np.interp(times,np.arange(len(source)),source[:,channel])

    def cue(frame, name, gain, speed=1):
        play(frame,CUES/(name+'.wav'),gain,speed)

    def detail(frame, seconds, weight, width, decay, pitch=0, pan=0):
        # Filtered grains give the skid and cloth texture. Pitched decays add
        # the resonance of the barrier, with successive impacts fading out.
        start=round(frame*SAMPLES)
        t=np.arange(round(seconds*RATE))/RATE
        window=np.hanning(width)
        grain=np.convolve(rng.standard_normal(len(t)),window/np.linalg.norm(window),'same')
        if pitch:
            grain=.24*grain+np.sin(2*np.pi*pitch*t)+.42*np.sin(2*np.pi*pitch*1.48*t)
        grain*=np.minimum(1,t*1300)*np.exp(-t*decay)*np.minimum(1,(seconds-t)*85)
        fx[start:start+len(t)] += grain[:,None]*weight*np.sqrt([1-pan,1+pan])

    play(0,ROOT/'assets/audio/match_music.wav',.75,dest=bed)
    play(0,ROOT/'assets/audio/stadium.wav',.17,dest=bed)
    cue(12,'sweep',.24,.85)
    detail(17,.56,.068,22,3.9)
    cue(24,'catch',.55,.80)
    cue(24,'blast',.26,1.16)
    detail(28,.38,.045,59,6.1)
    cue(31,'sweep',.13,.73)
    cue(42,'cheer',.10)
    for start in (96,192):
        cue(start,'sweep',.22,1.13)
        cue(start+13,'blast',.63,1.05 if start==96 else .94)
        cue(start+14,'sweep',.22,.84)
    cue(96+26,'catch',.53,.79)
    cue(96+32,'wind',.13,.95)
    cue(96+70,'blast',.35,.72)
    detail(96+70,.66,.28,12,8.1,97)
    for i in range(19):
        t=rng.uniform(.1,13)
        detail(166+t,.18,.093*np.exp(-t*.14),7,29,rng.uniform(256,870),rng.uniform(-.65,.65))
    cue(192+36,'catch',.68,.93)
    cue(192+36,'wind',.16,1.07)
    for i in range(30):
        detail(192+45+i*.26,.039,.055*(1-i/46),rng.integers(6,15),97,pan=i/35-.4)
    cue(192+51,'cheer',.32)
    # The continuous render keeps cue tails across cuts. Only individual clips
    # get a short fade at their boundaries.
    for delay,gain in [(.054,.12),(.164,.08)]:
        n=round(delay*RATE)
        fx[n:]+=fx[:-n,::-1]*gain
    return .94*np.tanh((bed+fx)*1.14)


def trim(audio):
    result=audio.copy()
    for end,n in [(False,960),(True,6000)]:
        fade=np.linspace(0,1,n)[:,None]**2
        if end: result[-n:] *= fade[::-1]
        else: result[:n] *= fade
    return result


def package(folder,output):
    folder.mkdir(parents=True,exist_ok=True)
    audio=score()
    manifest=SCENES+[('all','Mountain-Cup-Impacts')]
    for i,(_,name) in enumerate(manifest):
        track=trim(audio if i==3 else audio[i*4*RATE:(i+1)*4*RATE])
        save(folder/(name+'.wav'),track)
        print(name, '%.2fs   peak %.1f dB   RMS %.1f dB' %
              (len(track)/RATE,20*np.log10(abs(track).max()),20*np.log10(np.std(track))))
    if output is None:
        return
    output.mkdir(exist_ok=True,parents=True)
    font='/System/Library/Fonts/Supplemental/Arial Bold.ttf'
    label_font=ImageFont.truetype(font,17)
    index_font=ImageFont.truetype(font,15)
    # Read and title each PNG once. The same compressed frames are used for
    # individual clips and the reel, so the reel incurs no second encode.
    stream=folder/'impact-video.mp4'
    cmd=['ffmpeg','-v','error','-nostdin','-y']
    encoder=cmd+['-f','rawvideo','-pixel_format','rgb24','-video_size','896x504',
                 '-framerate','24','-i','-','-an','-c:v','libx264','-threads','2',
                 '-pix_fmt','yuv420p','-crf','16','-g','96','-bf','0','-sc_threshold','0',str(stream)]
    with subprocess.Popen(encoder,stdin=subprocess.PIPE) as proc:
        for part,(stem,name) in enumerate(SCENES):
            label=name.replace('-',' ').upper()
            for j in range(LENGTH):
                with Image.open(folder/f'{stem}-{j:03d}.png') as image:
                    pic=image.convert('RGB')
                if pic.size!=(896,504):
                    raise ValueError(f'Unexpected size {pic.size} at {stem}/{j}')
                draw=ImageDraw.Draw(pic,'RGBA')
                accent='#53e3ff' if part==2 else '#ffd04a'
                draw.rounded_rectangle((20,19,82+round(label_font.getlength(label)),55),5,(10,18,30,235))
                draw.text((30,28),f'{part+1:02}',font=index_font,fill=accent)
                draw.line((55,29,55,45),fill=accent,width=2)
                draw.text((66,26),label,font=label_font,fill='white')
                proc.stdin.write(pic.tobytes())
    if proc.returncode:
        raise RuntimeError("Could not encode frames")
    for i,(_,name) in enumerate(manifest):
        start=0 if i==3 else 4*i
        duration=12 if i==3 else 4
        subprocess.run(cmd+['-ss',str(start),'-i',str(stream),'-i',str(folder/(name+'.wav')),
            '-map','0:v','-map','1:a','-t',str(duration),'-c:v','copy','-c:a','aac',
            '-b:a','192k','-movflags','+faststart',str(output/(name+'.mp4'))],check=True)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode',nargs='?',choices=['all','audio'],default='all')
    parser.add_argument('--frames',type=Path,default=Path('/tmp/cup-impact'))
    parser.add_argument('--output',type=Path,default=ROOT/'previews')
    args=parser.parse_args()
    package(args.frames,args.output if args.mode=='all' else None)
