"""Build one jersey-print atlas with 22 starting slots and two keeper variations."""
from pathlib import Path
import json
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
FONTS = Path('/System/Library/Fonts')
DIN = FONTS / 'Supplemental/DIN Condensed Bold.ttf'
HAN = FONTS / 'STHeiti Medium.ttc'
NUM = json.loads((ROOT/'game/match/simulation.gd').read_text().split('const NUM = ')[1].splitlines()[0])
SLOTS = [
    ('Mui','阿梅'), ('Hooking Leg','貓仔'), ('Iron Shirt','田雞'),
    ('Centre Back','中堅'), ('Full Back','閘位'), ('Light Weight Vest','肥仔聰'),
    ('Midfielder','中場'), ('Playmaker','組織核心'), ('Winger','翼鋒'),
    ('Iron Head','阿飛'), ('Sing','阿星'), ('Goalkeeper','守門員'),
    ('Full Back','閘位'), ('Centre Back','中堅'), ('Centre Back','中堅'),
    ('Full Back','閘位'), ('Winger','翼鋒'), ('Midfielder','中場'),
    ('Midfielder','中場'), ('Winger','翼鋒'), ('Forward','前鋒'), ('Striker','前鋒'),
    ('Empty Hand','小龍'), ('Iron Shirt','田雞'),
]
W,H = 384,512
atlas=Image.new('L',(W*6,H*4))
for i, (name, local) in enumerate(SLOTS):
    tile=Image.new('L',(W,H))
    def print_line(label, face, top, height, width, stroke):
        font=ImageFont.truetype(str(face),440)
        left,up,right,down=font.getbbox(label,stroke_width=stroke)
        ink=Image.new('L',(right-left,down-up))
        ImageDraw.Draw(ink).text((-left,-up),label,font=font,fill=255,stroke_width=stroke)
        ink=ink.crop(ink.getbbox())
        line_width=min(width,round(height*ink.width/ink.height))
        ink=ink.resize((line_width,height),Image.Resampling.LANCZOS)
        tile.paste(ink,((W-line_width)//2,top))
    print_line(name.upper(),DIN,24,57,291 if 11<=i<=21 else 344,3)
    print_line(local,HAN,97,64,278,9)
    print_line(str(NUM[i] if i<22 else NUM[0]),DIN,186,289,285,5)
    atlas.paste(tile,(i%6*W,i//6*H))
atlas.save(ROOT/'assets/textures/kit_print.png',optimize=True)
