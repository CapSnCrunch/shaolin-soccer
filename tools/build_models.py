"""Blender 4.1.1: Blender -b --factory-startup -P tools/build_models.py"""
import bpy, math, os
from math import cos,sin,pi,radians
from pathlib import Path
from mathutils import Euler, Vector
out = Path(os.environ.get("CUP_EXPORT_DIR",Path(__file__).resolve().parent.parent / "assets/models"))

def smooth(x):
    x=max(0,min(1,x))
    return x*x*(3-2*x)

# Cyclic cubic tangents keep the velocity continuous through heel strike.
def gait(t):
    stride=[(-53,47),(-37,21),(-25,24),(0,25),(24,39),
            (29,68),(19,97),(-9,110),(-42,98),(-58,75)]
    x=(t%1)*len(stride)
    i=int(x)
    u=x-i
    def sample(k):
        a,b,c,d=(stride[(i+j)%len(stride)][k] for j in (-1,0,1,2))
        return b+.5*u*(c-a+u*(2*a-5*b+4*c-d+u*(3*(b-c)+d-a)))
    return sample(0),sample(1)


def make(name,shirt,accent,pants,skin):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps=60
    keeper=name in ('green','gold')
    monk=name in ('yellow','yellowhair','striker','heavy')
    wrap=monk or name=='red'
    coach=name.startswith('coach')
    jacket=coach or name=='green'
    suit=name=='coachblack'
    rival=name=='black'
    def paint(color):
        return tuple((v/255)**2.2 for v in bytes.fromhex(color))+(1,)
    female=name=='red'
    hair='201a22'
    ivory='fff4da'
    boot='192136'
    dark='42242a'
    bones={'root':(None,0,0,.91),'chest':('root',0,0,1.08),'head':('chest',0,0,1.53)}
    verts,faces,colors,weights=[],[],[],[]
    def sway_weight(index,key,amount):
        if amount<=0: return
        old=weights[index]
        weights[index]={k:w*(1-amount) for k,w in old.items() if w}
        weights[index][key]=amount
    # The hem follows the hips. The chest and number panel stay pinned.
    bones['hem']=('root',0,0,1.17)
    def ringmesh(b,c,rings,n=16):
        start=len(verts)
        for z,w,d,x,y in rings:
            for i in range(n):
                a=i*2*pi/n
                verts.append((x+w*cos(a),y+d*sin(a),z))
                colors.append(tuple((v/255)**2.2 for v in bytes.fromhex(c))+(1,))
                weights.append(b(z) if callable(b) else {b:1})
        for j in range(len(rings)-1):
            for i in range(n):
                k=start+n*j+i
                h=start+n*j+(i+1)%n
                faces.append((k,h,h+n,k+n))
        faces.append(tuple(reversed(range(start,start+n))))
        faces.append(tuple(range(len(verts)-n,len(verts))))
    def oval(b,c,x,y,z,w,d,h,n=12):
        ringmesh(b,c,[(z-h*cos(a*pi/10),w*sin(a*pi/10),d*sin(a*pi/10),x,y) for a in range(1,10)],n)
    def blend(a,b,h,s=.06):
        def get(z):
            f=min(1,max(0,(z-h+s)/(2*s)))
            return {a:1-f,b:f}
        return get
    def band(b,c,x,y,z,w,d,h):
        ringmesh(b,c,[(z,w,d,x,y),(z+h,w,d,x,y)])
    def trunk(c,b,rings):
        ringmesh(b,c,[(z,w,d,0,0) for z,w,d in rings],24)
    spine=blend('root','chest',1.08,.1)
    def fabric(b,c,rings,n=48,fold=.005):
        start=len(verts)
        ringmesh(b,c,rings,n)
        for j in range(start,len(verts)):
            x,y,z=verts[j]
            angle=(j-start)%n*2*pi/n
            k=(j-start)//n
            t=k/(len(rings)-1)
            ripple=sin(angle*6+sin(9*z))+0.29*sin(angle*11+z*7)
            crease=sin(z*71+angle*2+sin(angle*3+z*6)*1.3)*(.1+.8*(1-t)**3)
            d=(ripple*.64+crease)*fold*sin(pi*t)**.5
            verts[j]=(x+d*cos(angle),y+d*sin(angle),z)
            # Woven chevrons pick up highlights on stretched fabric.
            weave=sin(angle*21+abs(z-1.26)*52)*.032+.02*cos(k*pi)
            stitch=.78 if k in (1,len(rings)-2) else 1
            bright=(.965+.076*d/fold+weave)*stitch
            colors[j]=tuple(max(0,v*bright) for v in colors[j][:3])+(1,)
    def samples(profile,steps=4):
        for a,b in zip(profile,profile[1:]):
            for j in range(steps):
                yield tuple(i+(e-i)*j/steps for i,e in zip(a,b))
        yield profile[-1]
    # Jersey follows the major planes of the chest and gathers at the waist.
    trunk(pants,'root',[(.823,.121,.109),(.85,.156,.13),(.90,.176,.136),(.967,.178,.126),(1.02,.153,.114)])
    width=.89 if female else 1.045 if monk else 1.04
    start=len(verts)
    jersey=[(z,(w+(.015 if monk and z<1.36 else 0))*width,d+(.012 if monk and z<1.36 else 0),0,y) for z,w,d,y in samples([
        (.992,.173,.128,0),(1.017,.181,.132,0),(1.047,.17,.125,0),
        (1.082,.174,.127,0),(1.15,.155,.11,0),(1.24,.174,.115,0),
        (1.323,.19,.141 if female else .126,-.004),(1.39,.193,.127,-.003),
        (1.457,.207,.101,0),(1.482,.189,.084,0),(1.509,.112,.073,0),
        (1.525,.073,.062,0)])]
    if jacket:
        jersey=[(.866,.231,.167,0,0),(.921,.227,.161,0,0)]+[(z,max(w,.201) if z<1.37 else w,d+.016,xx,yy) for z,w,d,xx,yy in jersey]
    fabric(spine,shirt,jersey,96,.003)
    for j in range(start,len(verts)):
        x,y,z=verts[j]
        side=abs(cos((j-start)%96*2*pi/96))
        if rival and (side>.9 or (side>.58 and z>1.401) or z>1.474):
            colors[j]=paint(ivory)
        if name=='gold' and (1.35<z<1.399 or side>.975):
            colors[j]=paint(boot)
        if name=='green' and (side>.905 or abs(x)<.007 and y<0):
            colors[j]=paint(accent)
        if name=='coachgold' and (y<0 and abs(x)<.069 or z>1.48):
            colors[j]=paint(ivory)
        if wrap and y<0 and z>1.38 and abs(x)<.78*(z-1.38):
            colors[j]=paint(skin)
    for j in range(start,len(verts)):
        x,y,z=verts[j]
        low=smooth((1.20-z)/(.30 if jacket else .175))
        sway_weight(j,'hem',low*(.58+.34*smooth((y+.09)/.20)))
    if not coach:
        # Small embroidered mountain crest fitted to the curved chest panel.
        cx=.096
        cz=1.363
        def badge_depth(x,z):
            for lower,upper in zip(jersey,jersey[1:]):
                if lower[0]<=z<=upper[0]:
                    t=(z-lower[0])/(upper[0]-lower[0])
                    _,w,d,_,cy=[a+t*(b-a) for a,b in zip(lower,upper)]
                    return cy-d*math.sqrt(max(0,1-(x/w)**2))
        def applique(points,tone,offset):
            base=len(verts)
            for u,v in points:
                x=cx+u*.031
                z=cz+v*.033
                verts.append((x,badge_depth(x,z)-offset,z))
                colors.append(paint(tone))
                weights.append({'chest':1})
            faces.append(tuple(range(base,len(verts))))
        dark_kit=rival or name=='green'
        thread='edf8fa' if dark_kit else 'ffebb3'
        backing='162733' if dark_kit else '9e2e17'
        shield=[(-.94,.7),(-.88,-.33),(0,-1),(.88,-.33),(.94,.7),(0,.94)]
        applique(shield,thread,.007)
        applique([(x*.88,y*.88) for x,y in shield],backing,.0085)
        applique([(-.69,-.24),(-.12,.52),(.03,.23),(-.32,-.24)],thread,.0098)
        applique([(-.2,-.24),(.22,.34),(.69,-.24)],thread,.0103)
        applique([(-.37,-.36),(0,-.63),(.37,-.36)],'efba52',.0104)
    band('root',accent,0,0,.978,.174,.129,.017)
    trunk(skin,'chest',[(1.476,.108,.082),(1.535,.064,.065),(1.564,.055,.058),(1.605,.054,.059)])
    if wrap:
        # Traverse the same elliptical sections as the jersey to seat the cross lapel.
        for side in [-1,1]:
            base=len(verts)
            for z,w,d,_,cy in jersey:
                if z<(1.38 if side<0 else 1.226): continue
                for k in range(6):
                    x=side*(.705*(z-1.38))+.006*(k-2.5)
                    x=min(.996*w,max(-.996*w,x))
                    depth=cy-d*math.sqrt(1-(x/w)**2)-.005-(.003 if side>0 else 0)
                    verts.append((x,depth,z))
                    colors.append(paint(('982918' if k in (0,5) else 'de5132') if female else ('dc891d' if k in (0,5) else 'ffce4a')))
                    weights.append({'chest':1})
                    j=len(verts)-1
                    if k and j>=base+6: faces.append((j-7,j-6,j,j-1))
    else:
        trunk(accent,'chest',[(1.495,.146,.09),(1.517,.109,.081),(1.526,.088,.072)])
        trunk(boot,'chest',[(1.519,.104,.078),(1.53,.083,.072)])
    if suit:
        # Contrasting shirt, tie and satin lapels cut to fit the jacket.
        for col,w1,w2,dy in [('3c4354',.023,.145,.005),('ebe9e2',0,.098,.009),('671f2f',.017,.02,.012)]:
            base=len(verts)
            for z,w,d,_,cy in jersey:
                if z<1.194: continue
                wide=min(.96*w,w1+(w2-w1)*(z-1.194)/.33)
                for k in range(13):
                    x=wide*(k-6)/6
                    y=cy-d*math.sqrt(max(0,1-(x/w)**2))-dy
                    verts.append((x,y,z))
                    colors.append(paint(col))
                    weights.append({'chest':1})
                    j=len(verts)-1
                    if k and j>=base+13: faces.append((j-14,j-13,j,j-1))
        for z in (1.037,1.118,1.19):
            oval('chest','b99b63',0,-.151,z,.009,.006,.009)
    # A continuous facial surface with local relief and painted curvature shadows.
    profile=[(1.602,.018,.029,-.061),(1.608,.034,.043,-.05),(1.625,.051,.063,-.029),
             (1.646,.063,.077,-.016),(1.673,.072,.093,-.001),(1.696,.076,.099,.006),
             (1.72,.076,.101,.011),(1.742,.078,.106,.01),(1.775,.08,.106,.011),
             (1.803,.075,.095,.013),(1.824,.062,.079,.014),(1.839,.044,.052,.012),
             (1.847,.022,.028,.011),(1.85,.005,.008,.01)]
    # Facial proportions and expression are varied independently of the kit.
    jaw,brow_tilt,eye_height,smile,nose_size,chin_height={
        'striker':(.94,.008,1.06,.005,.89,-.002),
        'yellow':(1.12,.001,.94,-.001,1.06,.003),
        'yellowhair':(.99,.004,1.03,.001,1,-.001),
        'heavy':(1.18,-.001,.93,.007,.94,.005),
        'gold':(1.06,.006,1.04,.000,1.07,-.003),
        'red':(.87,.001,1.23,.003,.79,.005),
        'green':(1.17,.011,.78,-.004,1.21,-.005),
        'black':(1.06,.01,.84,-.002,1.04,-.004),
        'coachblack':(1.1,.004,.79,-.003,1.11,-.003),
        'coachgold':(.98,-.002,.91,.002,1.19,.002)
    }[name]
    # Hermite-interpolate skull cross sections and allocate most vertices to the face.
    def skull(z):
        i=next((k for k in range(len(profile)-1) if profile[k+1][0]>=z),len(profile)-2)
        a,b=profile[i:i+2]
        prev=profile[max(0,i-1)]
        nxt=profile[min(len(profile)-1,i+2)]
        dz=b[0]-a[0]
        t=(z-a[0])/dz
        def cubic(j):
            l=(b[j]-prev[j])/(b[0]-prev[0])*dz
            r=(nxt[j]-a[j])/(nxt[0]-a[0])*dz
            return a[j]+t*(l+t*(3*(b[j]-a[j])-2*l-r+t*(2*(a[j]-b[j])+l+r)))
        return (cubic(1)*(1+(jaw-1)*max(0,min(1,(1.704-z)/.069))),cubic(2),cubic(3))
    def relief(x,z):
        u=abs(x)
        def bell(cx,cz,w,h):
            return math.exp(-((u-cx)/w)**2-((z-cz)/h)**2)
        brow=bell(.032,1.74,.028,.01)
        eye=bell(.032,1.722,.022,.011)
        cheek=bell(.044,1.697,.024,.021)
        nose=bell(0,1.685,.011,.012)
        bridge=bell(0,1.706,.009,.034)
        ala=bell(.012,1.68,.007,.007)
        seam=1.648+smile*(u/.022)**2+.001*bell(.006,1.65,.004,.009)
        lips=bell(.005,seam+.003,.019,.003)+bell(.0,seam-.004,.017,.004)
        line=bell(.0,seam,.02,.0018)
        chin=bell(.0,1.619,.025,.012)
        broad=bell(.03,1.69,.037,.089)
        offset=.004*brow-.004*eye+.006*cheek+nose_size*(.018*nose+.012*bridge+.01*ala)+.004*lips+.005*chin+.006*broad
        offset+=.006*bell(.044,1.719,.021,.026)+.002*bell(.02,1.654,.02,.017)-.0025*line
        shade=1-.38*eye-.24*bell(0,1.674,.018,.004)-.2*bell(.0,1.638,.018,.003)-.7*line
        shade-=.55*bell(.009,1.677,.004,.0025)
        # Eye socket, lower lid and philtrum.
        shade-=.11*bell(.035,1.712,.02,.004)+.14*bell(.0,1.664,.003,.006)
        shade+=.085*bell(.038,1.7,.019,.006)
        offset+=.0016*bell(.033,1.713,.016,.004)-.0017*bell(.0,1.664,.003,.006)
        if name in ('coachblack','coachgold','yellow'):
            shade-=.17*bell(.047,1.708,.008,.0014)+.08*bell(.02,1.754,.019,.0014)
            shade-=.14*bell(.023,1.654,.003,.009)
        if not female: shade*=1-.125*max(0,min(1,(1.677-z)/.027))
        if name in ('coachgold','green','coachblack'):
            shade*=1-.35*max(0,min(1,(1.678-z)/.031))*(1-.95*bell(0,1.65,.032,.013))
        if name in ('heavy','red','striker'):
            shade+=.03*cheek
        return offset,shade,lips
    def surface(x,z):
        w,d,cy=skull(z)
        return cy-d*math.sqrt(max(0,1-(x/w)**2))-relief(x,z)[0]
    start=len(verts)
    heights=[1.602+i*.001 for i in range(151)]+[1.753+i*.003 for i in range(33)]+[1.85]
    ringmesh('head',skin,[(z,*skull(z)[:2],0,skull(z)[2]) for z in heights],120)
    for j in range(start,len(verts)):
        x,y,z=verts[j]
        # Remap evenly spaced loops to gather samples across the nose and lips.
        a=((j-start)%120)*2*pi/120
        phi=(a+1.5*pi)%(2*pi)-pi
        angle=phi*(.295+.705*(abs(phi)/pi)**1.5)
        w,d,cy=skull(z)
        x,y=w*sin(angle),cy-d*cos(angle)
        verts[j]=(x,y,z)
        if cos(angle)<0: continue
        ofs,shade,lips=relief(x,z)
        verts[j]=(x,y-ofs*min(1,cos(angle)*3),z)
        blush=math.exp(-((abs(x)-.046)/.017)**2-((z-1.697)/.012)**2)
        colors[j]=tuple(v*shade*(1-(.08 if k==0 else .53)*lips)*(1+blush*(.075 if k==0 else -.15)) for k,v in enumerate(colors[j][:3]))+(1,)
    if name not in ('yellow','red'):
        # A sealed, two-sided scalp shell. Every strand is relief on this surface,
        # so exposing the temple or looking underneath cannot reveal empty slots.
        long=name=='green'
        bones['hair_flow']=('head',0,.04,1.646 if long else 1.723)
        count=128
        rows=45
        cap_start=len(verts)
        first_face=len(faces)
        lift={'yellowhair':.029,'gold':.017,'black':.004,'green':.022,'coachblack':.013,'coachgold':.011,'striker':.038,'heavy':.007}[name]
        def hairline(a):
            front=max(0,min(1,(-sin(a)+.10)/.94))
            edge=1.672+.099*front**.46+.0025*cos(19*a)
            if long:
                drape=max(0,min(1,(sin(a)+.72)/.47))
                edge-=drape*(.117+.012*cos(7*a)+.009*sin(13*a)+.034*max(0,sin(a)))
                edge+=.012*math.exp(-((a-1.5*pi)/.22)**2)
            if name in ('striker','yellowhair'):
                edge-=front*(.014*sin(4*a+.2)+.008*sin(9*a+.7)+.006*cos(15*a))
            return edge
        for inside in [False,True]:
            base=len(verts)
            for j in range(rows):
                r=j/(rows-1)
                for k in range(count):
                    a=2*pi*k/count
                    edge=hairline(a)
                    # Match a common circle at the temples, then round into the crown.
                    z=edge+(1.799-edge)*r/.68 if r<=.68 else 1.799+.051*sin((r-.68)/.32*pi*.5)
                    w,d,cy=skull(max(z,1.714))
                    h=min(1,max(0,(z-1.7)/.15))
                    sweep=h*h*(3-2*h)
                    phase=a+(.34 if name in ('striker','yellowhair') else .1)*sweep
                    valley=sin(phase*15+sin(a*7+z*21)*.9)
                    path=.65*valley+.35*cos(phase*26+sin(a*3))
                    wave=(.001 if rival else .0045)*path
                    thickness=(.006 if not long else .011)+wave
                    if long:
                        free=max(0,min(1,(1.76-z)/.205))
                        thickness+=.012+.025*free
                        cy+=free*.039
                    else:
                        thickness+=lift*.185
                    if inside: thickness-=.014 if long else .009
                    if r>.68:
                        # Elliptical crown follows one shared arc above the forehead.
                        # A separate scale on thickness alone keeps the scalp covered.
                        taper=max(.023,cos((r-.68)/.32*pi*.5))
                        w,d,cy=skull(1.799)
                        w=(w+thickness)*taper
                        d=(d+thickness)*taper
                    else:
                        w+=thickness
                        d+=thickness
                    bias=lift*sweep*(.07 if long else -.51 if name=='striker' else .66)
                    px=w*cos(a)+bias
                    py=cy+d*sin(a)-lift*sweep*.31
                    pz=z+lift*sweep-(.007*h if inside else 0)
                    verts.append((px,py,pz))
                    weights.append({'head':1})
                    # Identical weights on both layers keep the closed cap intact.
                    free=smooth((1.727-z)/.186) if long else smooth((.63-r)/.63)
                    sway_weight(len(verts)-1,'hair_flow',free)
                    # Fine strand highlights run along the locks, never through the shell.
                    fiber=sin(phase*43+cos(a*11+r*3))
                    sheen=math.exp(-((r-.6+.1*cos(phase*5))/.085)**2)
                    tone=(.79+.37*path+.135*fiber+.48*sheen*(1+.5*fiber))*(.51 if inside else 1)
                    colors.append(tuple(v*tone for v in paint('302938' if long else '29222a')[:3])+(1,))
                    if j:
                        prev=base+(j-1)*count
                        f=(prev+k,prev+(k+1)%count,prev+count+(k+1)%count,prev+count+k)
                        faces.append(f[::-1] if inside else f)
            apex=tuple(range(base+(rows-1)*count,base+rows*count))
            faces.append(apex[::-1] if inside else apex)
        for k in range(count):
            nxt=(k+1)%count
            faces.append((cap_start+k,base+k,base+nxt,cap_start+nxt))
        from collections import Counter
        connections=Counter(tuple(sorted((i,j))) for face in faces[first_face:] for i,j in zip(face,face[1:]+face[:1]))
        assert set(connections.values())=={2}, 'non-manifold scalp'
        print(name,'closed hair edges',len(connections))
    if suit:
        oval('head',boot,0,-.115,1.725,.023,.005,.004)
        for s in [-1,1]:
            oval('head','151825',s*.038,-.11,1.717,.034,.009,.023,24)
            oval('head','343b51',s*.04,-.119,1.723,.022,.001,.005)
            oval('head',hair,s*.071,-.052,1.724,.006,.068,.005)
    def ribbon(s,col,count,coords):
        start=len(verts)
        for i in range(count):
            t=i/(count-1)
            for j in range(5):
                u=j/4
                x,z,depth=coords(t,u)
                verts.append((x*s,surface(x,z)-depth,z))
                weights.append({'head':1})
                colors.append(tuple((v/255)**2.2 for v in bytes.fromhex(col))+(1,))
                if j and i:
                    k=len(verts)-1
                    f=(k-6,k-1,k,k-5)
                    faces.append(f if s==1 else f[::-1])
    for s in [-1,1]:
        # Auricle with a rolled outer rim and recessed inner bowl.
        start=len(verts)
        oval('head',skin,.077*s,.003,1.705,.013,.018,.032,24)
        for j in range(start,len(verts)):
            x,y,z=verts[j]
            d=math.exp(-((y-.002)/.01)**2-((z-1.706)/.02)**2)
            if x*s>.077:
                verts[j]=(x-s*d*.008,y,z)
                colors[j]=tuple(v*(1-.5*d) for v in colors[j][:3])+(1,)
        def eye_patch(t,u):
            arch=sin(pi*t)**.78
            return .017+t*.031,1.72+.37*brow_tilt*(t-.5)+arch*eye_height*(.009*u-.004),.001+.002*arch*sin(pi*u)
        ribbon(s,'ded2be',24,eye_patch)
        for color,radius,d in [('291d20',.0049,.0031),('775439',.0041,.0035),('171418',.0026,.0039)]:
            ribbon(s,color,18,lambda t,u:(.032+(2*t-1)*radius,1.7206+2*(u-.5)*radius*math.sqrt(max(0,1-(2*t-1)**2)),d))
        oval('head',ivory,.03*s,surface(.03,1.722)-.0046,1.722,.0011,.0006,.0011)
        def lid(t,u):
            x,z,d=eye_patch(t,1)
            return x,z+u*.002*sin(pi*t),.0018
        ribbon(s,'352321',24,lid)
        ribbon(s,'89584a',24,lambda t,u:(.017+t*.031,eye_patch(t,0)[1]+sin(pi*t)**.78*(.0014*u-.0013),.001))
        ribbon(s,'945f51',24,lambda t,u:(.017+t*.031,eye_patch(t,1)[1]+sin(pi*t)**.78*(.001*u+.0035),.00085))
        ribbon(s,hair,32,lambda t,u:(.012+t*.044,1.732+brow_tilt*(t-.5)+(.006 if female else .003)*sin(pi*t)+u*((.0047 if female else .0075)-.003*t)*sin(pi*t)**.3,.0013))
        # Delicate brow tails, lip seam, corners and the two nostril recesses.
        ribbon(s,hair,14,lambda t,u:(.052+t*.007,1.733+.5*brow_tilt-.002*t+u*.0012*(1-t),.0015))
        ribbon(s,'794039',26,lambda t,u:(.022*t,1.648+smile*t*t+.001*math.exp(-((.022*t-.006)/.004)**2)+(u-.5)*.0018*(1-t**4),.00055))
        ribbon(s,'694138',10,lambda t,u:(.006+t*.006,1.6767+.001*sin(pi*t)+.0014*u*sin(pi*t),.0009))
        a,b,c,u,v=('thigh'+str(s),'shin'+str(s),'foot'+str(s),'upper'+str(s),'fore'+str(s))
        x=.102*s
        bones[a]=('root',x,0,.92)
        bones[b]=(a,x,0,.493)
        bones[c]=(b,x,0,.109)
        leg=blend(b,a,.493)
        def limb(j,col,x,rings):
            ringmesh(j,col,[(z,w,d,x,y) for z,w,d,y in rings])
        limb(leg,skin if not keeper else pants,x,[(.12,.034,.038,0),(.35,.051,.052,0),(.46,.056,.068,-.009),(.49,.065,.074,-.01),(.54,.066,.075,0),(.71,.088,.099,0),(.91,.086,.096,0)])
        if jacket or female:
            fabric(leg,pants,[(z,w,d,x,0) for z,w,d in samples([(.084,.077,.078),(.135,.082,.09),(.32,.073,.09),(.492,.079,.093),(.624,.088,.107),(.8,.101,.12),(.921,.102,.122),(.961,.087,.116)])],28,.002)
        elif monk:
            fabric(a,pants,[(z,w,d,x+dx*s,0) for z,w,d,dx in samples([(.506,.102,.113,0),(.537,.101,.121,0),(.666,.113,.135,0),(.83,.116,.132,-.008),(.949,.097,.134,-.013),(.978,.086,.116,-.013)])],36,.005)
            band(a,accent,x,0,.505,.106,.119,.014)
        else:
            fabric(a,pants,[(z,w,d,x+dx*s,0) for z,w,d,dx in samples([(.605,.092,.104,0),(.63,.091,.11,0),(.702,.094,.114,0),(.82,.102,.125,-.005),(.902,.099,.127,-.009),(.971,.087,.113,-.013)])],36,.0032)
            band(a,accent,x,0,.604,.096,.11,.014)
        socks='df4118' if monk else pants if keeper or coach or female else shirt
        limb(b,socks,x,[(.097,.043,.051,0),(.162,.041,.053,0),(.188,.041,.054,0),(.26,.051,.064,.009),(.315,.062,.079,.016),(.358,.068,.084,.014),(.385,.067,.082,.009),(.428,.061,.073,0)])
        if monk:
            band(b,ivory,x,.003,.402,.066,.079,.021)
            band(b,ivory,x,.01,.369,.069,.085,.021)
        elif not jacket and not female:
            band(b,accent,x,0,.405,.066,.078,.018)
            band(b,ivory,x,0,.394,.067,.081,.006)
        # Canvas layers, oval outsole with studs, embroidered toe and heel patches.
        custom=name=='striker'
        upper='75695b' if custom else 'f1efdf' if monk else '1e2737'
        sole='ad9878' if custom else 'd2cdc2' if monk else '242732'
        seam='5c6147' if custom else 'aca896' if monk else '596170'
        lace='302d28' if custom else 'f8f5ee'
        def cord(col,p1,p2,r,n=6):
            a,b=Vector(p1),Vector(p2)
            m=(a+b)/2
            d=b-a
            rot=d.to_track_quat('Z','Y').to_matrix()
            start=len(verts)
            ringmesh(c,col,[(-d.length/2,r,r,0,0),(d.length/2,r,r,0,0)],n)
            for j in range(start,len(verts)):
                verts[j]=tuple(m+rot@Vector(verts[j]))
        def rim(t,w=.068,d=.143,z=.024):
            return (x+w*cos(t),-.056+d*sin(t),z)
        ringmesh(c,sole,[(z,w,d,x,-.056) for z,w,d in [(.014,.064,.139),(.017,.069,.145),(.034,.069,.145),(.037,.067,.143)]],44)
        ringmesh(c,'544e40' if custom else seam,[(z,.0693,.1455,x,-.056) for z in [.018,.021]],44)
        base=len(verts)
        ringmesh(c,upper,[(z,w,d,x,y) for z,w,d,y in samples([(.034,.067,.143,-.056),(.057,.068,.143,-.056),(.073,.064,.138,-.055),(.085,.062,.125,-.05),(.099,.058,.104,-.035),(.112,.056,.089,-.02),(.133,.052,.07,-.005),(.149,.048,.061,0)],3)],40)
        if custom:
            for j in range(base,len(verts)):
                xo,yo,zo=verts[j]
                value=.92+.08*sin(xo*300+yo*10)*sin(zo*490)+.07*sin(yo*240)+.08*cos(xo*130+zo*50)
                colors[j]=tuple(v*value for v in colors[j][:3])+(1,)
        for k in range(52 if custom else 28):
            gap=2*pi/(52 if custom else 28)
            cord('61553f' if custom else seam,rim(k*gap,.0696,.146,.029),rim((k+.67)*gap,.0696,.146,.029),.00135,5)
        for k in range(8):
            y=-.163+k*.031
            w=.049*math.sqrt(max(.2,1-((y+.056)/.146)**2))
            for side in (-1,1):
                cord('646355' if custom else seam,(x-w,y-.012*side,.013),(x+w,y+.012*side,.013),.0038,4)
        for y in [-.148,-.096,-.038,.031,.053]:
            for side in [-1,1]:
                sx=x+(.027 if y==.053 else .036)*side
                band(c,'575550',sx,y,.006,.011,.011,.01)
                band(c,'c5c7bd',sx,y,.0,.009,.009,.009)
        # Stitched throat and eyelets, crossed laces sitting on the tongue.
        def eye(side,i):
            return (x+side*.028,-.133+.017*i,.097+.009*i)
        for side in [-1,1]:
            for k in range(5):
                xx,yy,zz=eye(side,k)
                cord(seam,(xx,yy-.012,zz-.009),(xx,yy+.011,zz+.003),.006)
                oval(c,'bfbfb1',xx,yy,zz,.005,.005,.004,8)
                oval(c,lace,xx,yy-.001,zz+.002,.003,.003,.003,6)
                if k<4:
                    end=eye(-side,k+1)
                    mid=(x,yy+.006,zz+.015+side*.0018)
                    cord(lace,(xx,yy,zz+.003),mid,.0027)
                    cord(lace,mid,(end[0],end[1],end[2]+.003),.0027)
            cord(seam,(x+side*.065,-.075,.039),(x+side*.06,-.027,.091),.002)
            cord(seam,(x+side*.06,-.027,.091),(x+side*.049,.031,.11),.002)
        if custom:
            # Two bear cub badges appliquéd to the curved toe, with contrasting thread.
            tone='e8dac0' if s==1 else 'e9a446'
            def toe(u,v,h=0):
                return (x+u,-.183+.63*v-.77*h+4*u*u,.079+.77*v+.63*h-2*u*u)
            def patch(col,u,v,h,w,d):
                start=len(verts)
                oval(c,col,u,v,h,w,d,.002,16)
                for j in range(start,len(verts)): verts[j]=toe(*verts[j])
            patch('4c4036',0,0,.006,.049,.033)
            patch('cf7949',0,0,.009,.046,.031)
            for side in (-1,1):
                patch('ab8064',side*.018,.021,.011,.011,.025 if s==1 else .012)
                patch(tone,side*.018,.021,.014,.008,.023 if s==1 else .008)
            patch(tone,0,-.002,.014,.028,.021)
            patch('fffbea',0,-.011,.017,.014,.009)
            for side in (-1,1):
                patch('332821',side*.012,.002,.017,.0033,.004)
                patch('ea7664',side*.019,-.005,.017,.004,.002)
            patch('302522',0,-.008,.02,.005,.003)
            for side in (-1,1):
                for j in range(3):
                    cord('dcc299',toe(side*(.028+.004*j),-.012,.012),toe(side*(.032+.004*j),-.007,.012),.001)
                for k in range(5):
                    a=.004*k
                    cord('52483d',(x+side*.059,-.115+a,.051),(x+side*.063,-.102+a,.062),.001)
                for k,col in enumerate(['b4564b','dab354','6d9175']):
                    oval(c,col,x+side*.065,-.059+k*.019,.069,.004,.011,.012,10)
            for k in range(24):
                t=k*pi/12
                cord(seam,toe(.042*cos(t),.028*sin(t),.011),toe(.042*cos(t+.14),.028*sin(t+.14),.011),.0008,4)
            oval(c,'fff8db',x,.079,.065,.039,.011,.027)
            oval(c,'ee778e',x,.087,.065,.031,.006,.021)
            for side in [-1,1]:
                oval(c,'392832',x+side*.011,.093,.068,.003,.001,.004)
                for i,tone in enumerate(['df5985','f79aa7','ee728f']):
                    oval(c,tone,x+side*.049,.032,.05+.015*i,.011,.018,.008)
        x=.205*s*width
        bones[u]=('chest',x,0,1.427)
        bones[v]=(u,x,0,1.133)
        arm=blend(v,u,1.133)
        limb(arm,shirt if keeper or rival or female or coach else skin,x,[(.872,.027,.032,0),(.908,.029,.032,0),(.956,.031,.039,.002),(1.011,.039,.045,0),(1.068,.047,.054,-.003),(1.099,.046,.05,.002),(1.131,.039,.046,.006),(1.169,.042,.047,.002),(1.211,.05,.057,-.004),(1.267,.056,.065,-.004),(1.345,.06,.067,0),(1.377,.062,.074,0)])
        start=len(verts)
        cuff=1.135 if monk else 1.174 if rival else 1.257
        radius=.079 if monk else .066
        fabric(u,shirt,[(z,w,d,x+dx*s,0) for z,w,d,dx in samples([(cuff,radius,radius+.01,0),((cuff+1.36)/2,radius+.004,radius+.014,0),(1.36,.079,.094,0),(1.421,.076,.091,-.005),(1.453,.073,.082,-.011),(1.476,.063,.066,-.02),(1.489,.044,.046,-.032),(1.495,.025,.031,-.035)])],40,.003)
        if jacket:
            fabric(arm,shirt,[(z,w,d,x,0) for z,w,d in samples([(.895,.047,.052),(.97,.053,.057),(1.09,.061,.066),(1.175,.059,.064),(1.293,.073,.081),(1.35,.073,.082)])],24,.002)
            band(v,accent,x,0,.89,.055,.059,.022)
        if rival or name=='gold':
            for j in range(start,len(verts)):
                xx,yy,zz=verts[j]
                if (abs(sin((j-start)%40*2*pi/40))<.42 and zz>1.258) or zz>1.464:
                    colors[j]=paint(ivory if rival else boot)
        if not jacket: band(u,accent,x,0,cuff-.002,radius+.004,radius+.014,.014)
        if not jacket:
            sleeve='cuff'+str(s)
            bones[sleeve]=(u,x,0,1.39)
            for j in range(start,len(verts)):
                sway_weight(j,sleeve,.88*smooth((1.38-verts[j][2])/(1.38-cuff)))
        if keeper:
            band(v,boot,x,0,.885,.041,.047,.07)
            band(v,accent,x,0,.899,.043,.049,.023)
        elif s==1 and not jacket:
            band(v,ivory,x,0,.892,.033,.037,.038)
        glove=ivory if keeper else skin
        size=1.27 if keeper else 1
        limb(v,glove,x,[(.8,.016*size,.038*size,0),(.816,.021*size,.044*size,0),(.85,.024*size,.041*size,-.004),(.88,.024*size,.034*size,0),(.894,.025*size,.031*size,0)])
        if keeper:
            oval(v,boot,x+s*.029,0,.841,.006,.043,.038)
            oval(v,accent,x+s*.034,0,.841,.004,.03,.021)
        for i,length in enumerate([.077,.084,.079,.062]):
            r=(.0104-.00055*i)*size
            y=(i-1.5)*.021*size
            if keeper:
                oval(v,'c8c8c2',x+s*.011,y,.795,.004,.01,.009)
            else:
                oval(v,skin,x+s*.013,y,.814,.009,.009,.012)
            ringmesh(v,glove,[(.811-length*t,w*r,w*r,x-s*(.032*t*t if not keeper else .009*t*t),y*(1+.24*t)) for t,w in [(1,.35),(.96,.78),(.79,.87),(.72,.92),(.62,.86),(.49,1),(.26,.97),(0,1.12)]],10)
        ringmesh(v,glove,[(z,r*size,r*size,x-s*dx,y*size) for z,r,dx,y in [(.787,.004,.025,-.057),(.791,.009,.025,-.056),(.813,.011,.023,-.052),(.849,.015,.014,-.033),(.863,.013,.009,-.019)]])
    # Lower the entire head assembly and soften the deltoid-to-neck slope.
    for j,(x,y,z) in enumerate(verts):
        if 'head' in weights[j]:
            chin=max(0,min(1,(1.697-z)/.095))
            cheek=max(0,1-abs(1.688-z)/.061)
            verts[j]=(x*(1+(.058 if name=='heavy' else .016)*cheek),y-.007,z-.058+chin_height*chin)
        elif 1.36<z<1.52:
            delta=max(0,abs(x)-.118)*.245*min(1,(z-1.36)/.09)
            verts[j]=(x,y,z-delta)
    bones['head']=('chest',0,0,1.526)
    # Shape each athlete's ribcage, sleeve width and hip line around the rig.
    shoulder,waist,hip={'green':(1.11,1.04,1.01),'black':(1.078,.97,.99),
        'striker':(.99,.93,.96),'yellow':(1.01,1.095,1.065),
        'red':(.947,.935,1.035),'gold':(1.058,.97,.96),
        'coachgold':(.965,1.05,1.045),'coachblack':(1.03,1.012,1.027)
    }.get(name,(1,1,1))
    def build(x,y,z):
        contour=(shoulder-1)*math.exp(-((z-1.399)/.13)**2)+(waist-1)*math.exp(-((z-1.149)/.115)**2)+(hip-1)*math.exp(-((z-.928)/.161)**2)
        return x*(1+contour),y*(1+.57*contour),z
    verts=[build(*v) for v in verts]
    bones={key:(par,*build(x,y,z)) for key,(par,x,y,z) in bones.items()}
    if name=='heavy':
        # Grow the silhouette and joint spacing together so deformation stays centered.
        def shape(x,y,z):
            torso=math.exp(-((z-1.109)/.272)**2)
            head=max(0,min(1,(z-1.575)/.045))
            return x*(1.24+.14*torso-.11*head),y*(1.2+.56*torso-.13*head)-.033*torso,z
        verts=[shape(*v) for v in verts]
        bones={key:(parent,*shape(x,y,z)) for key,(parent,x,y,z) in bones.items()}
    assert len(weights)==len(verts)
    assert all(len(w)<=4 and abs(sum(w.values())-1)<1e-5 for w in weights)
    arm=bpy.data.armatures.new('Athlete')
    rig=bpy.data.objects.new('Rig',arm)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='EDIT')
    for k,(parent,x,y,z) in bones.items():
        bone=arm.edit_bones.new(k)
        bone.head=(x,y,z)
        bone.tail=(x,y,z+.12)
        if parent: bone.parent=arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    mesh=bpy.data.meshes.new('Kit')
    mesh.from_pydata(verts,[],faces)
    color=mesh.color_attributes.new(name='Color',type='FLOAT_COLOR',domain='POINT')
    for i,col in enumerate(colors): color.data[i].color=col
    for p in mesh.polygons: p.use_smooth=len(p.vertices)==4
    obj=bpy.data.objects.new('Player',mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent=rig
    obj.modifiers.new('Skin','ARMATURE').object=rig
    groups={k:obj.vertex_groups.new(name=k) for k in bones}
    for i,w in enumerate(weights):
        for k,f in w.items():
            if f: groups[k].add([i],f,'REPLACE')
    mat=bpy.data.materials.new('Fabric')
    mat.use_backface_culling=False
    mat.use_nodes=True
    tree=mat.node_tree
    tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.92
    attr=tree.nodes.new('ShaderNodeVertexColor')
    attr.layer_name='Color'
    tree.links.new(attr.outputs[0],tree.nodes.get('Principled BSDF').inputs[0])
    mesh.materials.append(mat)
    rig.animation_data_create()
    specials='meteor header spiral crush guard sky hook volley reflex burst leap dive'.split()
    def special_pose(clip,t,s):
        # Eight-tenths of a second per gesture. Wind up, strike at 72%, recover.
        def arc(left,center,right):
            if t<=left or t>=right: return 0
            f=(t-left)/(center-left) if t<center else (right-t)/(right-center)
            return .5-.5*cos(pi*f)
        load=arc(0,.35,.66)
        hit=arc(.39,.72,1)
        hold=arc(0,.54,1)
        sweep=sin(2*pi*t)*hold
        chest,lean,turn,neck=4,0,0,-3
        thigh,knee,hip=-7,13,3
        arm,spread,elbow=7,10,-21
        height=-.016
        if clip=='meteor':
            chest+=18*load-22*hit
            lean=-26*hit
            turn=38*load-36*hit
            arm+=s*(52*load-72*hit)
            spread+=72*hold
            if s==1:
                thigh+=36*load-101*hit
                knee+=82*load-10*hit
                hip+=28*hold
            else:
                knee+=31*load
                thigh-=18*load
            height-=.046*load
        elif clip=='header':
            chest+=-34*load+45*hit
            neck+=-17*load+18*hit
            arm+=-54*load+69*hit
            spread+=46*hold
            thigh-=36*hold+s*15*hit
            knee+=63*hold
            elbow-=37*load
        elif clip=='spiral':
            turn+=69*sweep
            chest+=12*load
            lean+=15*sweep
            arm+=-64*hold+s*57*sweep-18*hit
            spread+=57*load+18*s*sweep-8*hit
            elbow-=58*load
            hip+=12*hold
            thigh-=21*hold+s*8*sweep
            knee+=45*hold
            height-=.132*hold
        elif clip=='crush':
            turn=-23*hold
            lean=11*hit
            if s==1:
                arm-=72*load+115*hit
                elbow+=18*hit-45*load
                spread-=13*hold
            else:
                arm+=23*hold
                elbow-=55*hold
                spread-=3*hold
            hip+=9*hold
            height-=.018*hold
        elif clip=='guard':
            chest+=36*load-36*hit
            neck+=24*load+22*hit
            arm+=-49*load+64*hit
            spread+=44*hold
            elbow-=66*load
            hip+=17*hold
            thigh-=31*load
            knee+=57*load
            height-=.142*load+.034*hit
        elif clip in ('sky','leap'):
            chest+=27*load-17*hit
            neck-=16*load
            spread+=78*hold+19*hit
            elbow+=20*hold
            thigh-=93*hold
            knee+=104*hold
            hip+=14*hold
            if clip=='sky' and s==1:
                thigh-=35*hit
                knee-=69*hit
            if clip=='leap':
                arm-=8*hit
                spread+=8*hit
        elif clip=='hook':
            chest+=49*hold
            lean=35*hold
            arm-=59*hold
            spread+=56*hold
            hip+=39*hold
            thigh-=77*hold+s*44*sweep
            knee+=77*hold+s*43*sweep
            height-=.25*hold
        elif clip=='volley':
            kick=.5+.5*s*cos(8*pi*(t-.72))
            chest-=39*hold
            lean=10*sweep
            arm+=42*hold*s
            spread+=79*hold
            thigh-=(50+61*kick)*hold+24*hit
            knee+=(1-kick)*100*hold-9*hit
            hip+=12*hold
        elif clip=='reflex':
            chest+=14*hold
            turn+=36*sweep
            arm-=98*hit+36*load
            spread+=62*load-18*hit
            elbow-=49*load-13*hit
            hip+=16*hold
            height-=.08*hold
            knee+=26*hold
            thigh-=13*hold
        elif clip=='burst':
            w=s*cos(6*pi*t)
            chest+=34*hold
            neck-=24*hold
            arm+=(28+58*w)*hold
            elbow-=60*hold
            knee+=(35-33*s*sin(6*pi*t))*hold
            thigh-=(19+44*w)*hold
            height+=.04*sin(6*pi*t)*hold
        elif clip=='dive':
            lean=17*hold
            arm-=123*hit+58*load
            spread+=28*load-8*hit
            elbow-=51*load-17*hit
            thigh+=s*22*hold
            knee+=36*hold
            hip+=12*hold
        return chest,lean,turn,neck,thigh,knee,hip,arm,spread,elbow,height
    clips=[('idle',60)] if coach else [('idle',60),('run',20),('kick',15),('jump',24),('save',18)]+[(k,24) for k in specials]
    for clip,frames30 in clips:
        duration=frames30*2
        act=bpy.data.actions.new(clip)
        act.use_fake_user=True
        rig.animation_data.action=act
        for frame in range(duration+1):
            t=frame/duration
            phase=2*pi*t
            p=sin(pi*t)**2
            run=clip=='run'
            jump=p if clip=='jump' else 0
            save=p if clip=='save' else 0
            kick=sin(phase)*p if clip=='kick' else 0
            twist=8.5*cos(phase-.17) if run else -32*kick
            def pose(k,x=0,y=0,z=0,up=0,side=0,back=0):
                bone=rig.pose.bones[k]
                bone.rotation_mode='XYZ'
                bone.rotation_euler=Euler(tuple(map(radians,(x,z,-y))))
                bone.location=(side,up,-back)
                bone.keyframe_insert('rotation_euler',frame=frame)
                bone.keyframe_insert('location',frame=frame)
            # Baked follow-through. The hips bounce twice per stride while
            # the shoulders reverse once. Use different lags for each material.
            if run:
                bounce=cos(2*phase-1.12)
                sway=sin(phase-.58)
                flutter=sin(4*phase-.83)
                drag=1.
            elif clip=='idle':
                bounce=.095*sin(phase-.8)
                sway=.10*sin(phase-.55)
                flutter=.045*sin(2*phase)
                drag=0.
            else:
                # One small delayed rebound on recovery. Rest at both ends.
                bounce=p*sin(phase*2-.58)
                sway=p*sin(phase-1.2)
                flutter=p*cos(3*phase)
                drag=p
            pose('hem',2.7*drag+2.0*bounce,2.6*sway,3.8*sway,
                 .006*drag+.005*bounce+.002*flutter,.005*sway,.004*drag)
            for s in (-1,1):
                cuff_key='cuff'+str(s)
                if cuff_key in bones:
                    pose(cuff_key,3.6*s*sway+1.5*bounce,-s*(1.2*drag+1.7*bounce),
                         3*s*sway,.004*(bounce+.45*s*flutter))
            if 'hair_flow' in bones:
                if long:
                    pose('hair_flow',10*drag+6.8*bounce+1.2*flutter,7*sway,4*sway,
                         .007*bounce,.007*sway,.013*drag+.006*bounce)
                else:
                    softness=min(1,lift/.03)
                    pose('hair_flow',softness*(1.6*bounce+.45*flutter),
                         softness*1.6*sway,0,softness*(.004*drag+.004*bounce),.002*sway*softness)
            if clip in specials:
                for s in [-1,1]:
                    chest,lean,turn,neck,thigh,knee,hip,arm,spread,elbow,height=special_pose(clip,t,s)
                    if s==1:
                        pose('root',0,0,0,height)
                        pose('chest',chest,lean,turn)
                        pose('head',neck,-lean*.5,-turn*.65)
                    tuck=sin(pi*t)**2 if clip in ('leap','sky') else 0
                    pose('thigh'+str(s),thigh,-s*hip,s*27*tuck)
                    if clip=='leap' and tuck>0:
                        # Aim the shins toward a common midline while knees stay open.
                        thigh_rot=rig.pose.bones['thigh'+str(s)].rotation_euler.to_matrix()
                        hip_x=bones['thigh'+str(s)][1]
                        knee_x=hip_x+(thigh_rot @ Vector((0,-.427,0))).x
                        target=abs(hip_x)*(1-tuck)+.078*tuck
                        def miss(angle):
                            shin_rot=Euler(tuple(map(radians,(knee,s*angle,-s*42*tuck)))).to_matrix()
                            ankle_x=knee_x+(thigh_rot @ shin_rot @ Vector((0,-.384,0))).x
                            return abs(s*ankle_x-target)+.00015*abs(angle)
                        twist_angle=min(range(0,81),key=miss)
                        pose('shin'+str(s),knee,s*42*tuck,s*twist_angle)
                    else:
                        pose('shin'+str(s),knee,s*42*tuck)
                    pose('foot'+str(s),-.62*(thigh+knee))
                    pose('upper'+str(s),arm,-s*spread)
                    pose('fore'+str(s),elbow)
                continue
            if run:
                # Load on the support foot and let the head counter the torso.
                pose('root',0,2.2*sin(phase),twist,.001+.035*cos(2*phase),.019*sin(phase+.17))
                pose('chest',13-2.6*cos(2*phase-.45),-3.3*sin(phase-.19),-1.92*twist)
                pose('head',-10+1.8*cos(2*phase-.75),1.1*sin(phase-.3),.88*twist)
            else:
                pose('root',0,0,twist,-.018+.009*sin(phase)-.05*save)
                pose('chest',4+18*jump,-14*kick,-2*twist)
                pose('head',-3-16*jump,0,twist)
            for s in [-1,1]:
                if run:
                    thigh,knee=gait(t+(.5 if s<0 else 0))
                    swing=s*cos(phase-.11)
                    pose('upper'+str(s),28+52*swing,-s*(11+3.5*sin(phase-.28)*s))
                    pose('fore'+str(s),-79+12*s*cos(phase-.62)-5*cos(2*phase))
                else:
                    thigh=-7-54*jump-19*save+(88*kick if s==1 else 0)
                    knee=13+67*jump+34*save+(86*max(0,kick) if s==1 else 0)
                    pose('upper'+str(s),7-97*save-24*jump+35*s*kick,-s*(10+68*jump+35*abs(kick)+35*save))
                    pose('fore'+str(s),-21-18*save-22*jump)
                pose('thigh'+str(s),thigh,-s*(3+12*save))
                pose('shin'+str(s),knee)
                pose('foot'+str(s),-.65*(thigh+knee))
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',export_animation_mode='ACTIONS',export_force_sampling=True)
for args in [('yellow','ffb618','eb9614','ffae12','d4986c'),('yellowhair','ffb618','eb9614','ffae12','c68d6b'),('gold','ffbe23','181923','191c25','c38e67'),('black','171922','eeeae3','161821','b77d60'),('red','bd3520','862319','1c1920','e2a078'),('green','183830','edece0','141722','ae785e'),
             ('striker','ffb618','eb9614','ffae12','d09463'),
             ('heavy','ffb618','eb9614','ffae12','e4ab89'),
             ('coachblack','20212a','191921','f2f1e4','b78469'),
             ('coachgold','e9a325','fff0ce','17171e','c3876a')]:
    make(*args)

import sys
sys.path.insert(0,str(Path(__file__).parent))
from football import football
bpy.ops.wm.read_factory_settings(use_empty=True)
football()
bpy.ops.export_scene.gltf(filepath=str(out/'football.glb'),export_format='GLB')
