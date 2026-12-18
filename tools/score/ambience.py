"""Independent stereo atmospheric beds. Run after render.py."""
import sys
import numpy as np
from scipy import signal
from render import SR, master, acts

for act, name in enumerate(acts):
    if sys.argv[1:] and name not in sys.argv[1:]:
        continue
    rng = np.random.default_rng(188+act)
    n = (69+act*8)*SR
    buf = np.zeros((n,2),'f')
    for channel in range(2):
        for lo,hi,amount in [(95,390,.9),(850,2800,.17),(3600,6900,.052)]:
            wind = signal.sosfilt(signal.butter(2,[lo,hi],fs=SR,btype='bandpass',output='sos'),rng.normal(size=n))
            envelope = np.interp(np.arange(n),np.linspace(0,n,17),rng.uniform(.14,1,17))
            buf[:,channel] += wind*envelope*amount/wind.std()
    for j in range([12,9,130,96,210][act]):
        side = rng.uniform(.1,.9)
        start = rng.integers(0,n-4*SR)
        if act==0:
            t = np.arange(int(SR*rng.uniform(.22,.45)))/SR
            f = rng.uniform(1550,2600)
            sound = .24*np.sin(2*np.pi*(f*t+62*t*t+8*np.cos(14*t)))*np.sin(np.pi*t/t[-1])**4
        elif act==1:
            t = np.arange(SR*3)/SR
            sound = .28*np.sin(2*np.pi*(rng.uniform(180,290)*t+3*np.sin(t*2)))*np.sin(np.pi*t/3)**2
        elif name == "mangroves":
            t = np.arange(int(.32*SR))/SR
            f = rng.uniform(380, 1040)
            sound = .38*np.sin(2*np.pi*f*(t+1.3*t*t))*np.exp(-22*t)
        else:
            t = np.arange(int(.085*SR))/SR
            sound = rng.normal(size=len(t))*np.exp(-t*rng.uniform(80,310))*rng.uniform(.13,.89)
        buf[start:start+len(t)] += sound[:,None]*[side,1-side]
    master(name+'_air',buf,-27,room=.18)
