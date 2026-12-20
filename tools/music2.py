"""Original eight-bar instrumental for the four-action reel. No audio device required."""
import wave
import numpy as np

RATE = 48000
BEAT = 60 / 120
RNG = np.random.default_rng(1984)
TAU = 2 * np.pi
bus = np.zeros((16*RATE, 2))


def seconds(duration):
    return np.arange(round(duration * RATE)) / RATE


def place(beat, signal, pan=0.0):
    start = round(RATE * BEAT * beat)
    count = min(len(signal), len(bus) - start)
    if count <= 0:
        return
    edge = np.clip(np.minimum(np.arange(count), np.arange(count)[::-1]) / 100, 0, 1)
    bus[start:start+count] += (signal[:count]*edge)[:, None]*np.sqrt([1-pan, 1+pan])


def noise(t, width):
    return np.convolve(RNG.standard_normal(len(t)), np.hanning(width), 'same') / np.sqrt(width*.375)


def kick(beat, weight=1):
    t = seconds(.45)
    head = np.sin(TAU*(54*t+2.2*(1-np.exp(-54*t))))
    shell = .28*np.sin(TAU*(97*t+.47*(1-np.exp(-80*t))))
    place(beat, weight*((head+shell)*np.exp(-10*t)+.23*noise(t,8)*np.exp(-86*t)))


def snare(beat, weight=1):
    t = seconds(.32)
    ring = np.sin(TAU*(172*t+.62*(1-np.exp(-61*t))))
    skin = .37*np.sin(TAU*316*t)+.64*ring
    place(beat, weight*(skin*np.exp(-20*t)+noise(t,11)*.32*np.exp(-15*t)), -.04)
    for delay, pan in [(.013, -.4), (.039, .44)]:
        place(beat+delay, weight*noise(t,5)*np.exp(-28*t)*.23, pan)


def hats(beat, loud):
    t = seconds(.13 if loud else .07)
    hiss = noise(t,6)-noise(t,13)*.44
    place(beat, np.diff(hiss,prepend=0)*(.065 if loud else .038)*np.exp(-t*(29 if loud else 57)), .45)


def bass(beat, note, hold, amp):
    t = seconds(hold*BEAT+.15)
    f = 440*2**((note-69)/12)
    phase = TAU*f*(t+.00045*(1-np.exp(-25*t)))
    x = np.sin(phase)+.46*np.sin(phase*2)+.22*np.sin(phase*3+.15)
    e = (1-np.exp(-245*t))*np.exp(-1.4*t-32*np.maximum(t-hold*BEAT,0))
    place(beat, amp*np.tanh(x*1.12)*e)


def strings(beat, pitches, hold, amp, muted):
    # Two picks, slightly detuned, with the upper partials decaying first.
    for side in [-1, 1]:
        t = seconds(hold*BEAT+.26)
        s = np.zeros_like(t)
        for key in pitches:
            f = 440*2**((key-69)/12)*(1+side*.0018)
            for n in range(1, 9):
                decay = (6.2 if muted else 1.45)*n**.63
                phase = TAU*f*n*(t+.00031*(1-np.exp(-54*t)))
                s += np.sin(phase+.21*n)*np.sin(1.13*n)*np.exp(-decay*t)/n**.88
        env = (1-np.exp(-512*t))*np.exp(-33*np.maximum(0,t-hold*BEAT))
        place(beat+.009*(side+1), amp*np.tanh(s*.87)*env, side*.76)


def brass(beat, key, hold, amp):
    # Round midrange horn line with octave support and a short breath attack.
    t = seconds(hold*BEAT+.29)
    e = (1-np.exp(-64*t))*np.exp(-.86*t-19*np.maximum(t-hold*BEAT,0))
    for side in [-1,1]:
        f = 440*2**((key-69)/12)*(1+.0019*side)
        phase = TAU*f*(t-.00093*(1-np.exp(-45*t)))+.063*np.sin(31*t)
        x = np.sin(phase)+.4*np.sin(phase*2+.15)+.16*np.sin(phase*3)+.23*np.sin(phase*.5)
        place(beat+.007*(side+1), amp*e*x, side*.26)


# Two bars per action. Each cue begins with a bass and drum accent.
# Melody tuples are beat, MIDI pitch, length in beats.
phrases = [
    [(0,64,.65),(.75,67,.4),(1.5,69,.46),(2,71,1.18),(3.5,67,.41),
     (4,64,.74),(5.5,62,.39),(6,59,.87),(7,62,.41)],
    [(0,67,.72),(.75,71,.45),(1.5,72,1.23),(3,71,.45),(3.5,67,.4),
     (4,69,.78),(5.5,67,.41),(6,64,.73),(7,62,.57)],
    [(0,59,.67),(1,64,.32),(1.5,67,.68),(2.5,69,.32),(3,71,.64),
     (4,74,.81),(5,71,.4),(5.75,69,.49),(6.5,67,.83)],
    [(0,69,.68),(.75,72,.48),(1.5,71,.74),(2.5,67,.4),(3,66,.8),
     (4,67,.61),(4.75,66,.34),(5.5,62,.35),(6,64,1.54)],
]
roots = [[28,28,24,26], [24,24,26,26], [28,31,26,24], [33,26,35,28]]
for section, notes in enumerate(phrases):
    start = 8*section
    for offset, key, length in notes:
        brass(start+offset, key, length, .158 if length>.55 else .132)
    for j, root in enumerate(roots[section]):
        at = start+2*j
        final = at==30
        length = 1.65 if final else .58
        kick(at, 1.12 if j==0 or final else .89)
        bass(at, root, length, .61)
        strings(at, [root+12,root+19,root+24],length,.244,False)
        if final:
            snare(at,.79)
            break
        for step in range(8):
            hats(at+step/4, step%4==2)
        snare(at+1.012, .83)
        if j%2==0:
            kick(at+.75,.63)
            strings(at+.75,[root+12,root+19],.21,.192,True)
            bass(at+.75,root+12,.2,.41)
        if j!=3:
            kick(at+1.5,.66)
            bass(at+1.5,root,.36,.47)
            strings(at+1.5,[root+12,root+19],.35,.23,True)
        else:
            for tick in range(3):
                t=seconds(.26)
                pitch=[157,128,85][tick]
                drum=np.sin(TAU*(pitch*t+.86*(1-np.exp(-34*t))))
                place(at+1.25+.25*tick, (.54*drum+.12*noise(t,12))*np.exp(-14*t), .24*(tick-1))

# Short room reflections and a gentle soft clip. Leave headroom for game sounds.
for delay, strength in [(.027,.085),(.043,.079),(.082,.06),(.139,.046),(.219,.035)]:
    shift=round(delay*RATE)
    bus[shift:]+=strength*bus[:-shift,::-1]
bus = .74*np.tanh(.73*bus)
bus[-14400:] *= np.cos(np.linspace(0,np.pi/2,14400))[:,None]**2
with wave.open('/tmp/cup-music2.wav','wb') as audio:
    audio.setparams((2,2,RATE,0,'NONE',''))
    audio.writeframes((bus*32767).astype('<i2').tobytes())
