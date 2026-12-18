"""Render the Lion Slayer arrangements. See MUSIC_PLAN.md for reproduction."""
from functools import lru_cache
from pathlib import Path
import sys
import numpy as np
import soundfile as sf
from scipy import signal

OUT = Path(__file__).resolve().parents[2] / 'assets/music'
OUT.mkdir(exist_ok=True)
SR = 44100


def master(name, buf, level=-23, loop=True, room=.29):
    # Stereo hall, convolve across the bar line so tails persist into the first bar.
    rng = np.random.default_rng(101)
    for ch in range(2):
        dry = buf[:,ch]
        t = np.arange(SR*2,dtype='f')/SR
        ir = rng.normal(size=len(t)).astype('f')*np.exp(-3.8*t)
        ir[:1200] = 0
        ir = signal.sosfilt(signal.butter(2,4100,fs=SR,output='sos'),ir).astype('f')
        ir *= room/np.linalg.norm(ir)
        wet = signal.oaconvolve(dry,ir)
        dry += wet[:len(dry)]
        if loop:
            dry[:len(ir)-1] += wet[len(dry):]
        dry[:] = signal.sosfilt(signal.butter(2,[35,12800],btype='bandpass',fs=SR,output='sos'),dry)
    buf *= 10**(level/20)/max(1e-8,np.sqrt(np.mean(buf**2)))
    buf[:] = .85*np.tanh(buf/.85)
    for edge in [buf,buf[::-1]]:
        n = 60 if loop else (180 if edge.strides[0]>0 else SR)
        edge[:n] *= np.linspace(0,1,n)[:,None]
    with sf.SoundFile(OUT/(name+'.ogg'),'w',SR,2,format='OGG',subtype='VORBIS',compression_level=.48) as output:
        for pos in range(0,len(buf),16384):
            output.write(buf[pos:pos+16384])
    print(name,round(len(buf)/SR,2),'seconds',round(10*np.log10(np.mean(buf**2)),1),'dB RMS',flush=True)


acts = ('savanna', 'canyon', 'citadel', 'mangroves', 'ash')
# BPM, low tonic, eight-bar semitone changes, kick positions in sixteenths,
# and the hook's chord-tone indices (root, second, third, fifth, sixth, octave).
cues = {
    'title': (116, 28, [0,0,5,10,0,5,10,7], [0,3,6,10], '03235032'),
    'savanna': (110, 31, [0,5,0,7,5,0,7,5], [0,6,9,11], '23435310'),
    'canyon': (114, 30, [0,10,5,0,0,5,10,5], [0,3,7,8,14], '50321032'),
    'mangroves': (112, 29, [0,7,5,10,5,7,0,0], [0,3,6,9,14], '42351032'),
    'ash': (132, 28, [0,0,3,5,0,10,7,5], [0,2,4,7,10,12], '00313250'),
    'queen': (122, 32, [0,5,7,10,7,5,10,0], [0,3,5,8,11,14], '54320315'),
    'marshal': (138, 30, [0,3,0,7,5,3,10,7], [0,2,4,6,8,11,13], '03530321'),
    'citadel': (120, 29, [0,0,10,5,0,7,5,7], [0,2,6,8,11], '00325312'),
    'warden': (124, 28, [0,5,10,5,0,0,5,7], [0,3,6,8,10], '03553210'),
    'jaguar': (128, 32, [0,10,0,5,10,5,7,7], [0,3,7,10,14], '32305302'),
    'emperor': (126, 29, [0,0,5,5,10,5,0,7], [0,4,6,8,12], '05325320'),
    'bloodmoon': (136, 28, [0,10,5,7,0,5,10,7], [0,2,6,8,10,14], '53230325'),
}


def band(x, lo, hi):
    return signal.sosfilt(signal.butter(3, [lo, hi], 'bandpass', fs=SR, output='sos'), x)


@lru_cache(256)
def sound(kind, note):
    t = np.arange(SR * 2) / SR
    rng = np.random.default_rng(note + 45)
    noise = rng.standard_normal(len(t))
    phase = 2*np.pi*440*2**((note-69)/12)*t
    if kind == 'kick':
        x = np.sin(2*np.pi*(52*t - 2.1*np.exp(-66*t))) * np.exp(-9*t)
        x = np.tanh(1.8*x + .45*noise*np.exp(-320*t))
    elif kind == 'snare':
        body = np.sin(2*np.pi*(182*t - .6*np.exp(-85*t))) * np.exp(-20*t)
        clap = band(noise, 950, 10500)
        x = body + clap*(np.exp(-14*t) + .7*np.exp(-180*abs(t-.019)))
    elif kind in ('hat','open','crash'):
        rate = {'hat': 54, 'open': 11, 'crash': 3.6}[kind]
        x = band(noise, 3800 if kind=='crash' else 6800, 15000)*np.exp(-rate*t)
    elif kind == 'bass':
        x = np.tanh(1.25*np.sin(phase) + .46*np.sin(2*phase) + .24*np.sin(3*phase))
        x *= np.exp(-1.6*t)
    elif kind == 'bell':
        x = (np.sin(phase) + .48*np.sin(2.76*phase)*np.exp(-14*t))*np.exp(-5*t)
    elif kind == 'drive':
        x = band(np.tanh(2*np.sin(phase)+np.sin(phase*1.006)), 120, 2450)*np.exp(-4*t)
    elif kind == 'keys':
        x = np.sin(phase + 1.6*np.exp(-9*t)*np.sin(2.003*phase))
        x = (x + .38*np.sin(phase*1.004))*np.exp(-3*t)
    else:
        # Two takes, with slightly different tuning, pick position and strum timing.
        side = 1 if kind=='right' else -1
        x = np.zeros_like(t)
        for string, ratio in enumerate([1, 1.5, 2]):
            age = np.maximum(0, t-string*(.005+side*.001))
            p = phase[-1]/t[-1]*age*ratio*(1+side*.002+.006*np.exp(-28*age))
            for h in range(1, 15):
                pick = np.sin(h*(.52+.09*side))/h
                x += pick*np.sin(h*p)*np.exp(-(1.9+.46*h)*age)
        x += .16*noise*np.exp(-76*t)
        x = band(np.tanh(3.7*x), 105, 3800)
    return (x / np.max(abs(x))).astype('f')


class Track:
    def __init__(self, bars, bpm):
        self.step = SR*15/bpm
        self.buf = np.zeros((round(bars*16*self.step), 2), 'f')

    def add(self, kind, on, gain, note=0, length=16, pan=0):
        start = round(on*self.step) % len(self.buf)
        x = sound(kind, note)[:round(length*self.step)].copy()
        x[-900:] *= np.linspace(1, 0, 900)
        stereo = x[:, None]*np.array([1-pan, 1+pan], 'f')*gain
        n = min(len(x), len(self.buf)-start)
        self.buf[start:start+n] += stereo[:n]
        self.buf[:len(x)-n] += stereo[n:]

    def chord(self, on, root, length, gain):
        self.add('left', on, gain, root+12, length, -.68)
        self.add('right', on+.07, gain, root+12, length, .68)


def arrange(name):
    bpm, tonic, roots, kicks, hook = cues[name]
    act = name in acts
    water = name in ('mangroves', 'queen')
    fire = name in ('ash', 'marshal')
    lead = 'bell' if water else 'drive' if fire else 'keys'
    bars = 72 if act else 56
    base = Track(bars, bpm)
    rock = Track(bars, bpm) if act else base
    for bar in range(bars):
        part, i = divmod(bar, 8)
        t = bar*16
        bridge = part in (2, 5)
        root = tonic + (roots[(i+2)%8] if bridge else roots[i])
        low = root-12 if root >= 38 else root
        fill = i == 7
        sparse = bridge and i < 4
        hits = [0, 6, 10] if sparse else kicks[:]
        if i%2 and 14 not in hits:
            hits.append(14)
        if fill:
            hits = [0, 3, 8]
        for j, k in enumerate(hits):
            on = t+k+.11*(k%2)
            base.add('kick', on, .94 if k%4==0 else .77)
            gap = (hits+[16])[j+1]-k
            bass = low + (12 if k==14 else 7 if j==2 and i%2 else 0)
            base.add('bass', on+.05, .46, bass, min(gap-.2, 4.6))
        for k in (4,12):
            base.add('snare', t+k+.075, .84)
        if i%2:
            base.add('snare', t+7.13, .19)
        for k in range(0,16,2):
            base.add('open' if k==14 and i%2 else 'hat', t+k, .17 if k%4 else .1, k, pan=.23)
        if fill:
            for j, k in enumerate([10,11,13,14,15]):
                rock.add('snare', t+k, .24+.085*j, pan=.12*j-.25)
        if i==0:
            rock.add('crash', t, .37, pan=-.25)
        riff = [(0,6),(6,2),(10,5)] if i%2==0 else [(0,3),(3,4),(8,2),(11,4)]
        if water:
            riff = [(2,2),(5,1.5),(9,3),(14,1.5)]
        elif fire:
            riff = [(0,1.8),(2,1.6),(4,3),(8,1.6),(10,1.6),(12,3)]
            base.chord(t, low, 3, .14)
        if bridge:
            riff = [(0,10),(12,3)]
        if name=='bloodmoon' or (part==4 and not fill):
            riff = [(k,1.6 if k%4 else 2) for k in range(0,16,2)]
        for k, duration in riff:
            rock.chord(t+k, low, duration, .23 if sparse else .34)
        # Offbeat electric piano stabs alternate with the higher response.
        chord = [0,2,4,7,9,12]
        for k in ([2,10] if bridge else [6, 14]):
            for interval in (0,4,7):
                base.add('keys', t+k, .12, low+24+interval, 2, -.28)
        if part in (1,5) and i%2==0:
            continue
        rhythm = ([0,3,6,10], [2,6,8,11], [0,2,6,12])[part%3]
        if water:
            rhythm = [1,4,7,11] if i%2 else [0,3,9,14]
        elif fire:
            rhythm = [0,2,4,10] if i%2 else [0,6,8,12]
        for j,k in enumerate(rhythm):
            degree = int(hook[j+4*(i%2)])
            pitch = low+36+chord[degree]
            if fill and j>=2:
                break
            base.add(lead, t+k+.1*(k%2), .24, pitch, 4 if j==3 else 2, .12)
            base.add(lead, t+k+3, .055, pitch, 3, -.5)
    master(name, base.buf, room=.12)
    if act:
        master(name+'_combat', rock.buf, -27, room=.16)


def ending(name):
    track = Track(4, 120)
    notes = {'victory':[0,4,7,12,16,19], 'unlock':[7,12,14,16,19,24],
             'defeat':[12,7,4,2,0,-12]}[name]
    for k, note in zip([0,3,6,8,12,16], notes):
        track.add('keys', k, .38, 64+note, 12 if k==16 else 3)
        track.add('snare' if k in (6,12) else 'kick', k, .55)
    for k, root in [(0,28),(8,35),(16,28),(32,28)]:
        track.chord(k, root, 14, .21)
        track.add('bass', k, .4, root, 12)
    track.add('crash', 16, .36)
    master(name, track.buf, -24, False)


if __name__ == '__main__':
    for key in sys.argv[1:] or list(cues)+['victory','defeat','unlock']:
        (arrange if key in cues else ending)(key)
