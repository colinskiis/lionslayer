"""Render the Lion Slayer arrangements. See MUSIC_PLAN.md for reproduction."""
from functools import lru_cache
from pathlib import Path
import sys
import numpy as np
import soundfile as sf
from scipy import signal
from samples import CACHE, drums, folders

OUT = Path(__file__).resolve().parents[2] / 'assets/music'
OUT.mkdir(exist_ok=True)
SR = 44100
bank = {name: {int(f.stem.split('_')[1]) - (12 if name=='harp' else 0): f
               for f in CACHE.glob(name+'_*.wav')} for name in [*folders,*drums]}
short = set(drums) | {'wood','harp','pizz','spic'}

@lru_cache(180)
def voice(inst, note):
    key = min(sorted(bank[inst]), key=lambda n: abs(note-n))
    x, sr = sf.read(bank[inst][key],frames=SR*7,always_2d=True,dtype='float32')
    x = x.mean(axis=1)
    # Leave room for bow and breath attacks, remove varying recording lead-ins.
    onset = np.argmax(np.abs(x) > abs(x).max() * .035)
    x = x[max(0,onset-750):]
    ratio = sr/SR * 2**((note-key)/12)
    x = np.interp(np.arange(0,len(x)-1,ratio),np.arange(len(x)),x).astype('f')
    level = np.sqrt(np.mean(x[:SR]**2))
    return x/max(level,abs(x).max()/12,1e-6)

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
        n = 650 if loop else (180 if edge.strides[0]>0 else SR)
        edge[:n] *= np.linspace(0,1,n)[:,None]
    with sf.SoundFile(OUT/(name+'.ogg'),'w',SR,2,format='OGG',subtype='VORBIS',compression_level=.48) as output:
        for pos in range(0,len(buf),16384):
            output.write(buf[pos:pos+16384])
    print(name,round(len(buf)/SR,2),'seconds',round(10*np.log10(np.mean(buf**2)),1),'dB RMS',flush=True)

# Each eight-bar phrase has its own bass line, melody, rhythmic grouping and cadence.
# Scale degrees are zero-based. Upper-case letters continue above the octave.
phrases = {
'A': ('05532640', '0.2.4... 6.54.... 2..34.21 0....... 2.4.7... 8.76.4.. 3..21... 0.......'),
'B': ('53064010', '4...5.7. 9...8.7. 4..20... ........ 3.4.6.54 2..10... 1.32.1.. 0.......'),
'C': ('02536340', '0..42... 2...46.. 7.98.7.. 5....... 6...4..3 2.34..5. 4..1.... 0.......'),
'D': ('30652540', '5..47... 4..20... ........ 2...04.. 6.74.2.. 0..2..3. 1....... 0.......'),
'E': ('06435340', '7..64... 3...1... 4..32.1. 0....... 5...42.. 3.2.0... 1..4.3.. 2.......'),
'F': ('04530140', '0...1.2. 4..31... 2..0.... ........ 7...6.4. 3..21... 4.1..... 0.......'),
'G': ('05304620', '4.42..0. 5..54.2. 3...5.4. 0....... 1.4.6..4 3..1.6.. 4.2.1... 0.......'),
'H': ('03654210', '7.4..70. 5...3..5 6.3..64. 2....... 4.1.4.6. 4..2.0.. 3.21..4. 0.......'),
'I': ('06105430', '7...4.2. 1.6..... 3..1.... 0....... 5..42... 4..31... 3...2.1. 0.......'),
'J': ('04506140', '0..04.2. 1..14.6. 5.42.0.. 4....... 6..63.1. 3..35.4. 1.4..61. 0.......'),
'K': ('02534640', '0.4.7..9 8.76.4.. 5..42... 3....... 1..46... 8.76.3.. 4.31.... 0.......'),
'L': ('03601540', '4.20.4.. 5..32... 6.43.1.. 0....... 1...3.5. 7.54.2.. 1.41.6.. 7.......'),
}
# tonic, tempo, sequence, lead players, orchestral intensity by phrase
cues = {
'title': (50,72,'ABCA','cello horn strings flute',[.50,.82,1,.42]),
'savanna': (53,84,'CBDAKGB','wood flute harp cello flute harp wood',[.5,.8,.34,.6,.9,.57,.4]),
'canyon': (47,76,'EFDHFE','cello flute pizz viola harp cello',[.55,.38,.82,.92,.3,.62]),
'citadel': (48,80,'IFEGHFI','horn cello viola brass strings harp horn',[.65,.42,.82,.48,1,.38,.5]),
'warden': (50,96,'GCKGAH','horn cello strings horn viola horn',[.9,.58,1,.65,.52,1]),
'jaguar': (47,112,'JHFLJHE','viola cello flute strings horn cello viola',[.86,.58,.47,1,.75,.95,.58]),
'emperor': (48,88,'IEGHLFI','brass horn strings cello horn viola brass',[.83,.54,1,.46,.95,.69,.8]),
'bloodmoon': (48,128,'LIJHLKGJ','strings horn cello brass strings viola horn strings',[1,.8,.97,.56,1,.76,.9,1]),
}
acts = ['savanna','canyon','citadel']
pan = dict(strings=-.46,viola=.25,cello=.29,horn=-.28,flute=.22,harp=-.42,wood=.38,brass=.15,spic=.22,pizz=-.2)

class Score:
    def __init__(self,seconds,beat,seed):
        self.beat = beat
        self.buf = np.zeros((round(seconds*SR),2),'f')
        self.rng = np.random.default_rng(seed)

    def play(self,inst,time,note,length,volume):
        src = voice(inst,note)
        start = round((time*self.beat+self.rng.uniform(-.012,.012))*SR)%len(self.buf)
        release = .093 if inst in short else .24
        n = min(len(src),round((length*self.beat+release)*SR),len(self.buf))
        y = src[:n]*self.rng.uniform(.89,1.09)*volume
        a = min(n//3,int(SR*(.002 if inst in short else .08)))
        b = min(n//2,int(SR*release))
        y[:a] *= np.linspace(0,1,a)
        y[-b:] *= np.linspace(1,0,b)
        angle = (.5+.5*pan.get(inst,0)+self.rng.uniform(-.07,.07))*np.pi/2
        m = min(n,len(self.buf)-start)
        for channel,gain in enumerate((np.cos(angle),np.sin(angle))):
            self.buf[start:start+m,channel] += y[:m]*gain
            if m<n:
                self.buf[:n-m,channel] += y[m:]*gain

def arrange(name):
    tonic,bpm,sequence,players,energy = cues[name]
    beat = 60/bpm
    scale = [0,2,3,5,7,9 if name=='savanna' else 8,10]
    def pitch(i):
        return tonic+12*(i//7)+scale[i%7]
    base = Score(32*len(sequence)*beat,beat,bpm)
    play = base.play
    battle = Score(len(base.buf)/SR,beat,bpm+1) if name in acts else base
    boss = name not in acts+['title']
    for part,letter in enumerate(sequence):
        bassline,melody = phrases[letter]
        lead = players.split()[part]
        power = energy[part]
        for bar,pat in enumerate(melody.split()):
            t = part*32+bar*4
            root = int(bassline[bar])
            low = root-7 if root<4 else root-14
            chord = [root,root+2,root+4]
            chord = sorted(i if i<7 else i-7 for i in chord)
            vol = (.64+power*.42)*[1,.89,.92,.80,1.02,.97,.85,.76][bar]
            # Space for solo lines in the middle of each cue.
            if bar!=7 or part%2==0:
                play('bass',t,pitch(low),3.83,.43*vol)
            if power>.45 or bar%2==0:
                play('cello',t+.05,pitch(chord[0]),3.74,.29*vol)
                play('viola',t+.11,pitch(chord[2]),3.59,.21*vol)
            if power>.73 and bar not in (3,7):
                play('strings',t+.25,pitch(chord[1]+7),3.4,.15*vol)
            if name in ('canyon','citadel','jaguar','bloodmoon') and bar in (2,5,6):
                play('trem',t+1,pitch(chord[1]),2.83,.25*vol)
            # Lead phrase. Dots extend the preceding note, empty bars breathe.
            events = [(i/2,int(s)) for i,s in enumerate(pat) if s!='.']
            for j,(on,degree) in enumerate(events):
                off = events[j+1][0] if j+1<len(events) else 4
                octave = 7 if lead in ('flute','strings','wood','harp') else 0
                if lead=='brass':
                    octave=-7
                note = pitch(degree+octave)
                duration = (off-on)*(.89 if bar not in (3,7) else .61)
                play(lead,t+on,note,duration,(.56 if lead in ('flute','strings') else .79)*vol*(1 if j==0 else .83))
                if power>.89 and j==0 and bar%2==0:
                    play('horn' if octave else 'strings',t+on+.06,pitch(degree+(0 if octave else 7)),duration,.22)
            if name in ('title','savanna','canyon') or (bar in (3,7) and not boss):
                arp = [(0,0),(.75,2),(1.5,1),(2.5,3),(3,2)] if part%2==0 else [(0,1),(1,2),(1.5,3),(3.5,2)]
                if name=='canyon':
                    arp = [(0,0),(1.5,1),(2.25,2),(3.5,1)]
                if bar not in (3,7) or power>.65:
                    for j,(on,k) in enumerate(arp):
                        play('pizz' if name=='canyon' else 'harp',t+on,pitch(chord[k%3]+7*(k//3)),1.9,.33 if j==0 else .18)
            if name in ('citadel','emperor','bloodmoon') and bar%2==0:
                play('brass',t,pitch(low+7),1.75,.4*vol)
            if bar==0:
                play('wash',t,60,5,.13*vol)
                if boss or part==2:
                    play('boom',t,60,3,.69)
            if name=='title':
                if part in (1,2):
                    play('skin',t+2.5,58,.84,.27)
                    play('boom',t,60,2,.32)
                continue
            if name=='savanna' and part in (1,4):
                play('rim',t+1.5,62,.72,.23)
            # Independent combat stem for acts. Boss rhythms are orchestrated directly.
            strike = battle.play
            pattern = {'savanna':[0,1.5,3], 'canyon':[0,.75,2.5,3.5], 'citadel':[0,2,2.5],
                       'warden':[0,1.5,2,3.5], 'jaguar':[0,.75,1.5,2.75,3.5],
                       'emperor':[0,1,2.5], 'bloodmoon':[0,.5,1.5,2,2.5,3.5]}[name]
            if bar==7:
                pattern = [0,3,3.5] if part%2 else [0]
            if bar==3 and part%2:
                pattern = [0,2.5]
            for j,on in enumerate(pattern):
                v = vol*(1 if j==0 else .6)
                strike('boom' if j==0 else ('rim' if j%2 else 'skin'), t+on,60 if j==0 else 58+(bar+j)%5,2.6 if j==0 else .7,.53*v)
                if power>.42 or j%2==0:
                    strike('spic',t+on,pitch(chord[(j+bar%2)%3]),.65,.43*v)
            if bar in (2,6) and power>.6:
                for i in range(3):
                    strike('skin',t+3.25+i*.25,56+i,.55,.13+.08*i)
            if boss and bar in (0,4) and power>.7:
                play('horn',t+.5,pitch(chord[2]),1.2,.34)
    master(name,base.buf)
    if battle!=base:
        master(name+'_combat',battle.buf,-27)

def ending(name):
    score = Score(8,.62,52)
    notes = {'victory':[50,53,57,62,65,64,62],'defeat':[57,53,52,50,45],'unlock':[62,69,74,77,81,79,81]}[name]
    for i,note in enumerate(notes):
        score.play('harp' if name=='unlock' else ('cello' if name=='defeat' else 'horn'),.05+i*.86,note,2.7 if i==len(notes)-1 else .82,.75)
        score.play('harp',.13+i*.86,note+12 if note<66 else note,2,.32)
    for i,note in enumerate([38,50,57,65]):
        score.play(['bass','cello','viola','strings'][i],.04+i*.14,note,7,.28)
    score.play('wash',.15,60,6,.19)
    master(name,score.buf,-24,False)

if __name__=='__main__':
    for key in sys.argv[1:] or list(cues)+['victory','defeat','unlock']:
        (arrange if key in cues else ending)(key)
