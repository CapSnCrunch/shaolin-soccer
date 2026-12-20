"""Join the two offscreen previews with stadium audio and compact play labels."""
from pathlib import Path
import subprocess as sp
from PIL import Image, ImageDraw, ImageFont

root = Path(__file__).resolve().parents[1]
out = root/'previews'
font = ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial Bold.ttf',15)
labels = [('SKY INFERNO',0,4.09),('SPIRAL COUNTER',4.1,6.36),('SPIN SHOT',6.36,8.85),('GOAL',8.86,10.51)]
cmd = ['ffmpeg','-loglevel','error','-y','-i',str(out/'storm-highlight.mp4'),'-i',str(out/'goal-highlight.mp4')]
filters = ['[0:v][0:a][1:v][1:a]concat=n=2:v=1:a=1[base][sound]']
prev = 'base'
for i,(name,begin,end) in enumerate(labels):
    image = Image.new('RGBA',(int(font.getlength(name))+34,33),(16,22,33,235))
    d = ImageDraw.Draw(image)
    d.rectangle((0,0,4,33),fill='#ffcf32')
    d.text((18,7),name,font=font,fill='white')
    label = Path('/tmp/cupgoal')/f'label{i}.png'
    image.save(label)
    cmd += ['-i',str(label)]
    filters.append(f"[{prev}][{2+i}:v]overlay=x=18:y=18:enable='between(t,{begin},{end})'[clip{i}]")
    prev=f'clip{i}'
cmd += ['-i','/tmp/cup-music.wav']
filters.append('[sound]volume=0.19[fx];[6:a]volume=0.66[music];[fx][music]amix=inputs=2:normalize=0:duration=first[mix]')
sp.run(cmd+['-filter_complex',';'.join(filters),'-map',f'[{prev}]','-map','[mix]','-threads','2','-c:v','libx264','-crf','18','-pix_fmt','yuv420p','-c:a','aac','-b:a','192k','-movflags','+faststart',str(out/'Mountain-Cup.mp4')],check=True)
