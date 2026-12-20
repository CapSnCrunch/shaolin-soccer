"""Turn skill_shots.py frames into shareable clips and a four-play reel."""
from pathlib import Path
import subprocess as sp
import sys
from PIL import Image,ImageDraw,ImageFont

root=Path(__file__).resolve().parents[1]
out=root/'previews'
frames=Path('/tmp/cup-skills')
spec=[
 (2,'Torso Cannon',56,['.16:wind:.16','1.5:rise:.28','2.33:blast:.77','2.4:sweep:.42']),
 (5,'Sky Leap',32,['.07:sweep:.52','1.22:wind:.2','2.88:catch:.4']),
 (9,'Hammer Header',56,['.4:rise:.21','1.54:blast:.52','2.33:catch:.8','2.4:wind:.29']),
 (20,'Flurry',61,['.22:flurry:.38','1.46:rise:.22','2.55:blast:.65','3.58:cheer:.6'])]
def font(size):return ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial Bold.ttf',size)
def run(*args):
    sp.run(['ffmpeg','-v','error','-y',*args],check=True)
def movie(part):
    hero,title,beat,cues=spec[part]
    name=title.replace(' ','-')
    silent=frames/(name+'.mp4')
    encoder=sp.Popen(['ffmpeg','-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s','896x504','-framerate','24','-i','-','-an','-c:v','libx264','-threads','2','-crf','17','-pix_fmt','yuv420p',str(silent)],stdin=sp.PIPE)
    for i in range(96):
        pic=Image.open(frames/f'{hero}-{i:03d}.png').convert('RGB')
        if beat<=i<beat+4 and hero!=5:
            pic=Image.blend(pic,Image.new('RGB',pic.size,'#fff6ce'),.15*(1-(i-beat)/4))
        d=ImageDraw.Draw(pic,'RGBA')
        label='CRUSH GRIP' if hero==9 and i>=56 else title.upper()
        accent='#53e3ff' if label=='CRUSH GRIP' else '#ffd04a'
        width=round(font(17).getlength(label))+82
        d.rounded_rectangle((20,19,width,55),5,(10,18,30,235))
        d.text((30,28),f'0{part+1}',font=font(15),fill=accent)
        d.line((55,29,55,45),fill=accent,width=2)
        d.text((66,26),label,font=font(17),fill='white')
        if hero==2 and i<56:
            d.rectangle((20,60,width,64),fill='#253545')
            d.rectangle((20,60,20+(width-20)*min(i/48,1),64),fill=accent)
        encoder.stdin.write(pic.tobytes())
    encoder.stdin.close()
    assert encoder.wait()==0
    sound=frames/(name+'-fx.mp4')
    sp.run([sys.executable,str(root/'tools/mix_reel.py'),str(silent),str(sound),*cues],check=True)
    run('-i',str(sound),'-ss',str(part*4),'-t','4','-i','/tmp/cup-music2.wav','-filter_complex','[0:a]volume=.39[fx];[1:a]volume=.86[m];[m][fx]amix=inputs=2:normalize=0:duration=first,afade=t=in:d=0.012,afade=t=out:st=3.94:d=0.06[a]','-map','0:v','-map','[a]','-c:v','copy','-c:a','aac','-b:a','192k','-movflags','+faststart',str(out/(name+'.mp4')))
if __name__=='__main__':
    for part in sys.argv[1:]:
        if part=='join':
            files=[out/(s[1].replace(' ','-')+'.mp4') for s in spec]
            run(*[a for f in files for a in ('-i',str(f))],'-filter_complex',''.join(f'[{i}:v][{i}:a]' for i in range(4))+'concat=n=4:v=1:a=1[v][a]','-map','[v]','-map','[a]','-c:v','libx264','-threads','2','-crf','17','-c:a','aac','-b:a','192k','-movflags','+faststart',str(out/'Mountain-Cup-Vol-2.mp4'))
        else: movie(int(part))
