"""Generate the 32-bar gameplay loop and an independent, quiet stands loop.

Run python3 tools/match_music.py. No audio device, sample files or external
services are used. Both WAVs loop over the entire PCM frame range.
"""
from functools import lru_cache
from pathlib import Path
import wave
import numpy as np

ROOT = Path(__file__).resolve().parent.parent / "assets/audio"
RATE = 24000
BEAT = .5
TAU = 2 * np.pi
rng = np.random.default_rng(71)


def time(duration):
    return np.arange(round(duration * RATE))/RATE


def add(bus, at, sound, gain, pan):
    """Place the end of any phrase decaying past the loop back at the start."""
    start = round(at * RATE) % len(bus)
    stereo = sound[:, None] * gain * np.sqrt([1-pan, 1+pan])
    split = min(len(sound), len(bus)-start)
    bus[start:start+split] += stereo[:split]
    if split < len(sound):
        bus[:len(sound)-split] += stereo[split:]


def write(name, bus, db):
    bus -= bus.mean(axis=0)
    x = np.tanh(bus * (.32 / np.std(bus)))
    x *= 10**(db/20) / np.std(x)
    assert abs(x).max() < .98
    with wave.open(str(ROOT/name), 'wb') as out:
        out.setparams((2,2,RATE,0,'NONE',''))
        out.writeframes(np.rint(x * 32767).astype('<i2').tobytes())
    print(name, len(x)/RATE, 'seconds, RMS %.2f dB, peak %.2f dB' %
          (20*np.log10(np.std(x)),20*np.log10(abs(x).max())))


@lru_cache(None)
def voice(kind, key, beats):
    t = time(beats*BEAT+.45)
    f = 440*2**((key-69)/12)
    phase = TAU*f*(t+.0006*(1-np.exp(-47*t)))
    if kind=='bass':
        x = np.tanh(np.sin(phase)+.47*np.sin(phase*2)+.23*np.sin(phase*3))
        attack, decay, release = 210, 1.04, 32
    elif kind=='keys':
        # Rounded tine attack with a quieter, longer fundamental.
        x = np.sin(phase+.76*np.sin(phase*2)*np.exp(-8*t))
        x += .22*np.sin(phase*2.006)+.08*np.sin(phase*3)*np.exp(-6*t)
        attack, decay, release = 92, 1.55, 16
    elif kind=='horn':
        p = phase+.077*np.sin(33*t) - 1.48*(1-np.exp(-47*t))
        x = np.sin(p)+.37*np.sin(2*p+.5)+.19*np.sin(3*p)+.35*np.sin(p*.5)
        attack, decay, release = 34, .68, 20
    else:
        # Two slightly detuned strings with a short, percussive pick.
        x = np.zeros_like(t)
        for n in range(1,9):
            overtone = phase*n*(1+n*n*.000054)
            x += (np.sin(overtone)+.7*np.sin(1.002*overtone)) * (
                np.sin(.92*n)/n**.91) * np.exp(-1.64*n**.72*t)
        attack, decay, release = 340, 1.45, 30
    return x*(1-np.exp(-attack*t))*np.exp(-decay*t-release*np.maximum(0,t-beats*BEAT))


def instrument(bus, beat, key, length, kind, gain, pan=0):
    add(bus, beat*BEAT, voice(kind,key,length),gain,pan)


def drum(bus, beat, gain, pitch=57, pan=0):
    t=time(.54)
    x=np.sin(TAU*(pitch*t+1.94*(1-np.exp(-64*t))))
    x+=.28*np.sin(TAU*1.68*pitch*t)+.17*rng.normal(size=t.size)*np.exp(-110*t)
    add(bus,beat*BEAT,x*(1-np.exp(-720*t))*np.exp(-10.6*t),gain,pan)


def snare(bus, beat, gain):
    t=time(.32)
    x=np.sin(TAU*(185*t+.75*(1-np.exp(-43*t))))*np.exp(-21*t)
    add(bus,beat*BEAT,x,gain*.65,.03)
    for delta,pan in [(0,.06),(.012,.35),(.023,-.42)]:
        palm=np.convolve(rng.normal(size=len(t)),np.hanning(7)/1.5,'same')
        add(bus,beat*BEAT+delta,palm*np.exp(-19*t)*np.minimum(1,t*450),gain*.33,pan)


def music():
    bus=np.zeros((64*RATE,2))
    # Low roots, then close mid-register voicings for keys and guitar.
    chords={'d':(38,53,57,60,64), 'b':(34,53,57,62,65),
            'f':(29,53,57,60,65), 'c':(36,52,55,60,62),
            'g':(31,53,58,62,67), 'a':(33,52,55,60,64)}
    form='dbfcdbgc'+'bfcdgbca'+'gfdbgdca'+'dbfcgbca'
    # Each pair of bars carries a question, an answer or space for gameplay.
    motifs=[
        [(0,62,.64),(.75,65,.4),(1.5,69,.82),(3,67,.38),(3.5,65,.4),
         (4,62,1.2),(6,60,.36),(6.5,62,.85)],
        [(.5,60,.4),(1,65,.32),(1.5,69,.8),(2.75,72,.76),(4,67,1.18),(5.5,64,.65)],
        [(0,65,1.15),(1.5,69,.35),(2,72,.67),(3,69,.62),(4,67,1.28),(6,65,.48),(7,64,.4)],
        [(0,67,.32),(.5,69,.67),(1.5,70,1.3),(3,69,.72),(4,65,.32),(4.5,62,1.24)],
        [(1.5,62,.32),(2,65,1.27),(4.5,67,.44),(5,65,.39),(5.5,64,.9),(7,60,.42)],
        [(0,69,1.18),(1.5,67,.38),(2,65,.67),(3,62,.37),(4,60,.58),(4.75,62,1.45)],
    ]
    phrases=[0,1,0,4,2,5,3,4,3,None,4,None,0,1,3,5]
    for bar,symbol in enumerate(form):
        section=bar//8
        root,*tones=chords[symbol]
        at=bar*4
        light=section==2
        kicks=[(0,1), (1.5,.72), (2.75,.74)] if bar%2==0 else [(0,1),(.75,.57),(2,.86),(3.5,.62)]
        if light: kicks=[(0,.93),(2.5,.66)]
        if section==3: kicks=[(0,1),(1,.7),(2,.87),(3,.72)]
        for offset,weight in kicks:
            drum(bus,at+offset,weight)
        for offset in ([2] if light else [1,3]):
            snare(bus,at+offset+.014,.68 if light else .84)
        for j in range(8):
            t=time(.15)
            sand=rng.normal(size=t.size)
            x=np.diff(np.convolve(sand,np.hanning(4),'same'),prepend=0)
            add(bus,(at+j/2+.017*(j%2))*BEAT,
                x*np.minimum(1,t*450)*np.exp(-t*39),.066 if j%2 else .027,.36)
        if bar%8==7:
            for j,pitch in enumerate([177,149,118,92]):
                drum(bus,at+3+j*.25,.46+j*.058,pitch,.17*(j-1.5))
        walking=[(0,root,.69),(.75,root+12,.27),(1.5,root,.48),(2.5,root+7,.38),(3.5,root+12,.32)]
        if bar%2: walking=[(0,root,1.2),(1.5,root+7,.32),(2,root+12,.75),(3.25,root+7,.48)]
        if light: walking=[(0,root,1.7),(2.5,root+7,.6),(3.5,root+12,.4)]
        for offset,key,hold in walking:
            instrument(bus,at+offset,key,hold,'bass',.54 if key==root else .37)
        for j,key in enumerate(tones):
            instrument(bus,at+.012*j,key,2.8 if light else 1.35,'keys',.102,.21*(j-1.5))
            if not light:
                for hit in ([.5,1.5,3.5] if bar%2==0 else [.5,2.5]):
                    instrument(bus,at+hit+.012*j,key,.23,'pick',.085,(-1)**j*.62)
        if light or section==1:
            for j,n in enumerate([0,2,1,3,2,0]):
                instrument(bus,at+.54+.5*j,tones[n]+12,.35,'keys',.117,(-1)**j*.5)
        if bar%2==0 and phrases[bar//2] is not None:
            for offset,key,hold in motifs[phrases[bar//2]]:
                instrument(bus,at+offset,key,hold,'horn' if section in [1,3] else 'pick',.235,.12)
                instrument(bus,at+offset+.02,key-12,hold,'keys',.143,-.21)
    for delay,gain in [(.038,.065),(.063,.06),(.147,.068),(.23,.045)]:
        bus+=gain*np.roll(bus[:,::-1],round(RATE*delay),axis=0)
    return bus


def stands():
    bus=np.zeros((12*RATE,2))
    # Independent, band-limited banks of distant chatter. All modulation
    # rates are integer cycles around the loop, so there's no seam.
    hz=np.fft.rfftfreq(len(bus),1/RATE)
    t=np.arange(len(bus))/len(bus)
    for bank in range(5):
        spectrum=np.zeros_like(hz)
        for centre,width,gain in [(235,105,1),(465,130,.73),(810,210,.47),
                                  (1390,310,.25),(2050,365,.12),(3100,590,.055)]:
            spectrum+=gain*np.exp(-.5*((hz-centre*rng.uniform(.87,1.13))/width)**2)
        spectrum*=1-np.exp(-(hz/105)**4)
        x=np.fft.irfft(np.fft.rfft(rng.standard_normal(len(t)))*spectrum)
        swell=1+.12*np.sin(TAU*t*(1+bank)+bank)+.075*np.cos(TAU*t*11+2*bank)
        add(bus,0,x*swell,.55,bank*.4-.8)
    # Overlapping pitched voices stay beneath the broad crowd bed.
    for _ in range(370):
        duration=rng.uniform(.37,1.55)
        u=time(duration)
        phase=rng.uniform(0,TAU)
        f=rng.uniform(106,260)*(1+.045*np.sin(22*u+phase)+.08*np.sin(5*u+phase))
        phi=np.cumsum(f)*TAU/RATE
        x=np.sin(phi)+.56*np.sin(phi*2)+.27*np.sin(phi*3)+.15*np.sin(phi*4)
        x*=np.sin(np.pi*u/duration)**2*(.69+.3*np.sin(28*u+phase))
        add(bus,rng.uniform(0,12),x,.037,rng.uniform(-.88,.88))
    return bus


if __name__=='__main__':
    write('match_music.wav',music(),-16)
    write('stadium.wav',stands(),-20)
