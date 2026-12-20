"""Original six-bar sports cue, recorded to a stereo WAV without playback."""
import wave
import numpy as np

rate = 48000
beat = 60 / 144
mix = np.zeros((int(rate * 10.5), 2))
rng = np.random.default_rng(206)
tau = 2 * np.pi


def time(seconds):
    return np.arange(int(rate * seconds)) / rate


def add(at, x, pan=0):
    i = round(at * beat * rate)
    n = min(len(x), len(mix) - i)
    if n <= 0:
        return
    x = x[:n] * np.minimum(1, np.arange(n)[::-1] / 320)
    mix[i:i+n] += x[:, None] * np.sqrt([1-pan, 1+pan])


def drum(at, weight=1, pitch=1):
    t = time(.58)
    x = np.sin(tau * pitch * (57*t + 2.1*(1-np.exp(-46*t))))
    x += .44*np.sin(tau * pitch * (94*t + 1.3*(1-np.exp(-33*t))))*np.exp(-7*t)
    x += rng.normal(size=len(t)) * .19 * np.exp(-96*t)
    add(at, x * weight * np.exp(-9*t))


def clap(at, weight):
    for k, pan in enumerate([-.5, .35, 0]):
        t = time(.29)
        x = rng.normal(size=len(t))
        body = np.convolve(x, np.ones(9)/4, "same")
        add(at + .018*k, (.52*body + .19*x)*weight*np.exp(-26*t), pan)
    add(at, .34*weight*np.sin(tau*198*t)*np.exp(-27*t))


def string(at, midi, amp, length, pan=0, bass=False):
    t = time(length * beat + .36)
    freq = 440 * 2**((midi-69)/12)
    x = 0
    for h in range(1, 10 if not bass else 5):
        ratio = h * np.sqrt(1 + .00018*h*h)
        envelope = np.exp(-t*(.85 if bass else 2.4)*h**.63)
        x += np.sin(tau*freq*ratio*t) * np.sin(.89*h) * envelope / h**.8
    x *= (1-np.exp(-310*t))*np.exp(-np.maximum(0,t-length*beat)*17)
    add(at, x*amp, pan)


# D minor pentatonic motif. Leave a gap before the final downbeat.
bars = [(38, [62,65,69], [74,0,77,81,84,81,77,0]),
        (34, [58,62,65], [74,0,77,0,79,77,74,0]),
        (41, [60,65,69], [72,74,77,81,84,0,81,77]),
        (36, [60,64,67], [79,0,77,74,72,0,0,0]),
        (34, [58,62,65], [74,77,79,81,84,81,86,0]),
        (38, [62,65,69], [81,77,74,0,0,0,0,0])]
for k, (root, chord, notes) in enumerate(bars):
    base = 4*k
    for i, note in enumerate(notes):
        if note:
            at = base + i/2
            string(at, note, .31 if i%2 else .41, .79, .21)
            string(at+.013, note-12, .26, .88, -.24)
    for offset in ([0, 1] if k==5 else [0, 1.5, 2, 3.5]):
        drum(base+offset, 1 if offset==0 else .72)
        string(base+offset, root + (12 if offset==3.5 else 0), .6, .87, bass=True)
    for offset in ([0, 1] if k==5 else [0, 1.5, 2.75]):
        for j, note in enumerate(chord):
            string(base+offset+.025*j, note, .24, 1.38, (j-1)*.61)
    for offset in ([1] if k==5 else [1,3]):
        clap(base+offset, .68)
    for i in range(4 if k==5 else 16):
        t = time(.13)
        noise = np.diff(rng.normal(size=len(t)+1))
        add(base+i/4, noise*np.exp(-62*t)*(.064 if i%4==2 else .025), (-1)**i*.45)
    if k in (1,3,4):
        for j in range(3):
            drum(base+3.25+.25*j, .43+.11*j, 2.8-.52*j)

drum(23, 1.14)
string(23, 38, .95, 1.9, bass=True)
for j, note in enumerate([50, 57, 62, 65, 69, 74, 86]):
    string(23+j*.009, note, .4, 1.95, j*.22-.66)
for delay, gain in [(.031,.095),(.057,.072),(.113,.086),(.179,.069),(.291,.043)]:
    n = round(delay*rate)
    mix[n:] += gain * mix[:-n, ::-1]
mix *= np.minimum(1,np.arange(len(mix))[::-1,None]/(rate*.34))
mix = .79*np.tanh(mix*.74)
with wave.open("/tmp/cup-music.wav", "wb") as out:
    out.setparams((2,2,rate,0,"NONE",""))
    out.writeframes((mix*32767).astype("<i2").tobytes())
