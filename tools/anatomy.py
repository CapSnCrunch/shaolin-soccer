"""Fit the shared CC0 sculpt to the soccer skeleton in Blender rest coordinates."""
from pathlib import Path
import math
import numpy as np

with np.load(Path(__file__).with_name("anatomy.npz")) as data:
    points = data["v"].tolist()
    polygons = [[k for k in face if k >= 0] for face in data["faces"].tolist()]
    pigment = data["rgb"].tolist()
    materials = data["ids"].tolist()


def append_anatomy(verts, faces, colors, weights, name, skin, width, keeper, blend, surface):
    # Width at jaw and temples, nasal projection, brow lift, lip corners (metres).
    jaw, temples, nose, tilt, smile = {
        "coachgold": (1.11, .99, 1.17, -.002, .002),
        "coachblack": (1.07, .99, 1.05, .006, -.004),
        "striker": (.93, .97, .98, .004, .001),
        "heavy": (1.16, 1.01, .91, -.002, .005),
        "green": (1.12, 1.03, 1.16, .006, -.004),
        "black": (1.06, .97, 1.08, .007, -.003),
        "yellowhair": (.97, .99, .93, .002, .004),
        "yellow": (1.09, 1.02, 1.05, -.002, -.001),
        "gold": (1.02, 1., 1.13, .003, .001),
        "red": (.95, .96, .87, .001, .003),
    }[name]

    def bell(d):
        return math.exp(-d*d)

    def ramp(t):
        t = min(1., max(0., t))
        return t*t*(3-2*t)

    remap = {}
    for j, ((x, y, z), rgb, mat) in enumerate(zip(points, pigment, materials)):
        if mat == 17:
            # Straighten the angled forearms. Tuck their ends into the sleeves.
            if keeper or z < .61 or abs(x) < .14:
                continue
            side = 1 if x > 0 else -1
            wrist = max(0., z-.81)
            taper = 1-.32*ramp((z-.99)/.11)
            x = side*(.205*width + (abs(x)-.227+.105*wrist)*taper)
            y = (y+.035-.16*wrist)*taper
            # Curl the fingers inward from the knuckles in a relaxed running pose.
            x -= side*.026*ramp((.742-z)/.102)
            z = .893+(z-.81)*(.96 if z < .81 else 1.04)
            w = blend("fore"+str(side), "upper"+str(side), 1.133)(z)
            shade = .8+.17*ramp((z-.72)/.14)-.27*ramp((z-1.08)/.07)
            color = tuple(c*shade for c in skin[:3])
        else:
            # Keep the eyelids, eyeballs and brows in one continuous deformation.
            a = abs(x)
            front = ramp((-y-.025)/.045)
            # Fit the upper lid over the iris and narrow the outer corners.
            lid = bell((a-.034)/.022)*bell((z-1.54)/.011)*front
            z -= lid*(z-1.54)*(.19 if name=="red" else .32)
            if mat == 0:
                # Cylindrical coordinates on the original sculpt, before fitting.
                u=.5+math.atan2(x,.002-y)/math.tau
                surface[len(verts)]=(2,u,(points[j][2]-1.232)/.456)
            elif mat in (1,2,3,4):
                surface[len(verts)]=(4,0.,0.)
            cheek = bell((z-1.46)/.065)
            x *= .95*(temples+(jaw-temples)*cheek)
            y -= front*.022*(nose-1)*bell(a/.021)*bell((z-1.50)/.024)
            z += front*(tilt*(a/.033-1)*bell((z-1.557)/.014)
                        + smile*bell((a-.027)/.013)*bell((z-1.46)/.015))
            # Shape the cheek pads, chin and brow without moving the eye sockets.
            fullness = {"heavy": .009, "yellow": .004, "green": .003,
                        "black": -.003, "red": .002}.get(name, 0.)
            y -= front*fullness*bell((a-.046)/.023)*bell((z-1.482)/.036)
            y -= front*(jaw-1)*.033*bell((z-1.43)/.021)
            z -= front*tilt*bell((z-1.558)/.012)*.4
            # A softer jaw and fuller lip line on the red keeper. Lower the
            # brow and deepen the cheek hollow of the away forward.
            if name=="red":
                y+=.004*front*bell((z-1.46)/.018)
                z+=.005*front*ramp((1.483-z)/.065)
                x*=1+.035*cheek
            if name in ("black","green","coachblack"):
                z-=.004*front*bell((z-1.56)/.013)
                y+=.004*front*bell((a-.046)/.018)*bell((z-1.473)/.025)
            if name=="heavy":
                y-=.006*front*cheek
            # Blend the neck into the chest below the animated head pivot.
            t = ramp((z-1.373)/.054)
            x *= .82+.18*t
            y *= .83+.11*t
            z = 1.664+(z-1.54)*.955-.012*(1-t)
            w = {"head": t, "chest": 1-t}
            if mat == 0:
                # Vertex samples of the high resolution face bake, tinted per kit.
                occlusion = .77+.23*ramp((z-1.51)/.093)
                contrast = .34
                beard = {"black": .41, "green": .22, "coachgold": .5,
                         "coachblack": .30, "yellow": .16}.get(name,0.)
                occlusion*=1-beard*ramp((1.611-z)/.041)*ramp((z-1.54)/.034)*front
                occlusion*=1-.18*front*bell((z-1.652)/.011)*bell((a-.03)/.018)
                occlusion*=1-.40*front*bell((z-1.588)/.002)*bell(a/.023)
                if name=="red":
                    occlusion*=1-.2*front*bell((z-1.59)/.007)*bell(a/.022)
                color = tuple(c*occlusion*(v/ref)**contrast
                              for c,v,ref in zip(skin, rgb, (.69,.475,.38)))
            else:
                color = tuple(rgb)
        remap[j] = len(verts)
        verts.append((x,y,z))
        colors.append(color+(1.,))
        weights.append(w)
    for face in polygons:
        if all(i in remap for i in face):
            faces.append(tuple(remap[i] for i in face))
