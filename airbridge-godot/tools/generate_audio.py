"""Qingyu score and Foley. Run with Python, NumPy and SciPy. No sample libraries."""
from pathlib import Path
import json
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, fftconvolve

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/'assets/audio'
QA = ROOT.parent/'qa/airbridge-godot'
R = 44100
rng = np.random.default_rng(195711)
pi = np.pi
def time(seconds):
    return np.arange(round(seconds*R))/R
def band(x, hi, lo=35):
    return sosfilt(butter(3,[lo,hi],btype='bandpass',fs=R,output='sos'),x)
def noise(t,hi=6000,lo=50):
    return band(rng.normal(size=len(t)),hi,lo)
def pan(x,p):
    return x[:,None]*np.sqrt([.5-.45*p,.5+.45*p])
def place(dst,src,t):
    idx = round(t*R)%len(dst)
    n = min(len(dst)-idx,len(src))
    dst[idx:idx+n] += src[:n]
    if n < len(src):
        dst[:len(src)-n] += src[n:]
def reverb(mix, length, wet):
    t=time(length)
    for c in [0,1]:
        ir=noise(t,5100)*np.exp(-6*t/length)
        ir[:800]=0
        ir=ir/np.linalg.norm(ir)*wet
        for k in range(6):
            ir[int(R*(.021+.013*k+rng.uniform(0,.007)))]+=.12/(1+k*.4)
        x=fftconvolve(mix[:,c],ir)
        mix[:,c]+=x[:len(mix)]
        mix[:len(x)-len(mix),c]+=x[len(mix):]
    return mix

def note(n,d,kind):
    f=440*2**((n-69)/12)
    t=time(d)
    x=t*f
    if kind=='piano':
        sound=np.zeros_like(t)
        for h,vol in enumerate([1,.47,.28,.19,.09,.085,.04,.025],1):
            freq=h*(1+.00009*h*h)
            sound+=vol*(np.cos(2*pi*freq*x)+.55*np.cos(2*pi*freq*x*1.0016))*np.exp(-t*(1.3+h*.59))
        sound+=noise(t,3400)*np.exp(-52*t)*.36
        attack=.004
    else:
        attack,partial,cut={'cello':(.17, [1,.81,.49,.45,.28,.34,.21,.18,.13,.16,.09,.08],2200),
         'reed':(.14,[1,.24,.48,.11,.22,.07,.10,.04],2260),
         'horn':(.22,[.9,.95,.72,.39,.22,.08,.04],1550)}[kind]
        phase=x + .00095*f*np.sin(t*2*pi*rng.uniform(4.4,5.15))*np.minimum(1,t*3)
        sound=np.zeros_like(t)
        for h,a in enumerate(partial,1):
            sound+=a*np.sin(2*pi*h*phase+rng.random()*6)
            if kind=='reed':
                sound+=a*.5*np.sin(2*pi*h*x*1.004)
        sound=band(sound+.085*noise(t,4200,400),cut)
        sound*=.84+.13*np.sin(2*pi*t/d)+.03*np.sin(11*t)
    return sound*np.minimum(1,t/attack)*np.minimum(1,(d-t)/min(.22,d*.28))*.42

def score(style,seconds):
    chords=[(38,45,53,57,62),(34,41,50,53,57),(41,48,52,57,60),(36,43,52,55,60),
        (31,43,50,53,58),(38,45,53,57,62),(34,41,50,53,58),(33,45,52,55,61)]
    line=[[65,69,72,69],[70,69,65,62],[60,65,69,72],[67,64,62,60],
          [62,67,65,62],[57,62,65,69],[70,65,62,58],[61,64,69,67]]
    if style=='hope':
        chords=[chords[i] for i in [2,3,0,1,2,4,3,2]]
        line=[[65,67,69,72],[76,74,72,67],[69,65,62,69],[70,74,77,74],
              [72,69,65,60],[62,65,67,70],[72,74,76,67],[69,72,65,60]]
    out=np.zeros((R*seconds,2))
    beat=seconds/64
    def play(b,n,d,kind,gain,p):
        place(out,pan(note(n,d*beat,kind),p)*gain*rng.uniform(.90,1.02),b*beat+rng.uniform(-.014,.014))
    for i,(bass,fifth,a,b,c) in enumerate(chords):
        k=i*8
        if style=='crisis':
            for j in range(8):
                play(k+j,[26,26,27,26,31,31,33,33][i],.87,'cello',.50 if j%2==0 else .27,-.2)
            play(k,45,8.2,'reed',.13,.37)
            play(k+2,[53,52,51,50][i%4],5.9,'cello',.22,-.4)
            t=time(4)
            bell=sum(np.sin(2*pi*(220 if i%2 else 147)*h*t)*np.exp(-t*h*.84) for h in [1,2.01,2.99,4.18])
            place(out,pan(.105*bell*(1-np.exp(-25*t)),.45),k*beat)
            continue
        play(k,bass,4.28,'cello',.47,-.38)
        play(k+4,fifth,4.2,'cello',.35,-.32)
        for j,n in enumerate([a,b,c]):
            play(k+j*.04,n,7.94,'reed',.108,.36)
        for j,n in enumerate([bass,fifth,a,b,c,b,a,fifth]):
            play(k+j,n,3.7,'piano',.33 if j%4 else .47,.13)
        for j,n in enumerate(line[i]):
            play(k+[0,2,3.5,6][j],n,2.72,'piano',.55,-.04)
            if style=='hope' or i in [0,1,4,5]:
                play(k+[0,2,3.5,6][j],n-12,[2.13,1.6,2.58,1.92][j],
                     'horn' if style=='hope' else 'cello',.28,.22)
    return reverb(out,1.5,.28)

def ambience(kind):
    t=time(19)
    channels=[]
    for _ in range(2):
        wind=band(rng.normal(size=len(t)),.7,.09)
        swell=np.clip(.64+.22*wind/np.std(wind),.13,1.15)
        if kind=='river':
            x=noise(t,830,95)*swell+.073*noise(t,6200,1100)
            drops=600
        elif kind=='rain':
            x=noise(t,3300,110)*.57+noise(t,11000,4200)*.22*swell
            drops=3900
        else:
            x=(noise(t,490,52)+noise(t,1450,590)*.23)*swell
            x+=.32*noise(t,345,330)*swell**2
            drops=0
        for _ in range(drops):
            u=time(.035)
            f=rng.uniform(700,4200)
            y=(np.sin(2*pi*f*u*(1+6*u))+.45*rng.normal(size=len(u)))*np.exp(-170*u)
            place(x,y*rng.uniform(.02,.57),rng.uniform(0,19))
        # Join end to start over a full second of independent ambience.
        w=np.linspace(0,pi/2,R)
        x[:R]=x[:R]*np.sin(w)+x[-R:]*np.cos(w)
        channels.append(x[:-R])
    return np.stack(channels,axis=1)

def foley(label,sec):
    t=time(sec)
    x=np.zeros_like(t)
    def hit(at,f,d,g,metal=0):
        k=round(at*R)
        u=t[:len(t)-k]
        y=noise(u,6300)*np.exp(-130*u)*.85
        for h,v in [(1,1),(1.53,.48),(2.37,.24),(4.12,.18)]:
            y+=v*np.sin(2*pi*f*h*u)*np.exp(-u*(3+h)/d)
        x[k:]+=g*y*(1-np.exp(-1000*u))
    if label.startswith('ui'):
        hit(.014,640 if label=='ui_click' else 840,.072,.4)
        if label=='ui_click': hit(.043,415,.05,.29)
    elif label=='law_stamp':
        hit(.097,97,.37,1.7)
        hit(.12,233,.17,.63)
        hit(.31,460,.12,.21)
        x+=noise(t,820)*np.exp(-((t-.09)/.037)**2)
    elif label=='build_start':
        for i,f in enumerate([182,203,152]): hit(.05+i*.23,f,.34,1)
    elif label in ('build_done','dinner_bell','spotlight_open'):
        for i,f in enumerate({'build_done':[523,659,784],'dinner_bell':[391,392],'spotlight_open':[440,659]}[label]):
            hit(.04+i*(.62 if label=='dinner_bell' else .13),f,sec*.75,.63)
        if label=='spotlight_open': x+=noise(t,6100)*.19*np.exp(-((t-.18)/.1)**2)
    elif label=='shutter_close':
        for i in range(26): hit(.06+.038*i-.00043*i*i,320+rng.uniform(-90,80),.16,.28+.015*i)
        x+=noise(t,2600)*np.exp(-((t-.45)/.3)**2)*.8
        hit(.79,74,.77,2.7)
        hit(.86,204,.52,.84)
    elif label=='airdrop_plane':
        p=56*t-2.5*t**2
        x=(sum(np.sin(2*pi*p*h)/h**.7 for h in range(1,10))+2.2*noise(t,970))*(.82+.18*np.cos(2*pi*18*t))
        x*=np.sin(pi*t/sec)**2
        return np.stack([x*(1-t/sec),x*t/sec],axis=1)
    elif label=='train_horn':
        for f in [196,246.94,293.66]:
            x+=sum(np.sin(2*pi*(f*t+.19*np.sin(7*t)-.39*np.sin(1.8*t))*h)/h**1.43 for h in range(1,9))
        x=(x+noise(t,3200)*.81)*np.minimum(t*5,1)*np.minimum((sec-t)*1.25,1)
    return reverb(np.stack([x,.87*x+.13*np.roll(x,21)],axis=1),min(.68,sec*.8),.18)

def measure():
    metrics={}
    for path in sorted(OUT.glob('*.wav')):
        sr,raw=wavfile.read(path)
        x=raw.astype(float)/32768
        peak=np.max(np.abs(x))
        rms=np.sqrt(np.mean(x*x))
        loop=not path.name.startswith('sfx')
        jump=np.abs(x[0]-x[-1])
        m=dict(sample_rate=sr,channels=x.shape[1],bits=raw.itemsize*8,seconds=len(x)/sr,
               rms_dbfs=round(20*np.log10(rms),3),peak_dbfs=round(20*np.log10(peak),3),
               loop=loop,seam_delta_lr=jump.tolist(),rms=float(rms),
               seam_vs_p99_step=float(np.max(jump)/max(1e-8,np.percentile(np.abs(np.diff(x,axis=0)),99))))
        assert (sr,x.shape[1],raw.dtype)==(R,2,np.int16) and .0003<rms and m['peak_dbfs']<-1
        assert not loop or m['seam_vs_p99_step']<1.5
        metrics[path.name]=m
        print(path.stem,m['seconds'],m['peak_dbfs'],m['rms_dbfs'])
    assert len(metrics)==16
    (QA/'m2_audio_metrics.json').write_text(json.dumps(metrics,indent=2),encoding='utf8')

def write(name,x):
    x-=x.mean(axis=0)
    if name.startswith('sfx'):
        x*=np.minimum(1,np.linspace(0,len(x)/220,len(x)))[:,None]
        x[-220:]*=np.linspace(1,0,220)[:,None]
    x=np.tanh(.91*x/np.max(np.abs(x)))
    wavfile.write(OUT/(name+'.wav'),R,np.rint(x*(25800/np.max(np.abs(x)))).astype('<i2'))

if __name__=='__main__':
    import sys
    if '--check' not in sys.argv:
        OUT.mkdir(exist_ok=True,parents=True)
        for stem,style,sec in [('day_valley','day',48),('crisis_storm','crisis',40),('hope_breakthrough','hope',36)]:
            write('music_'+stem,score(style,sec))
        for stem,style in [('valley_river','river'),('cold_rain','rain'),('blizzard_wind','snow')]:
            write('amb_'+stem,ambience(style))
        for stem,sec in zip('ui_click ui_hover law_stamp build_start build_done airdrop_plane dinner_bell shutter_close spotlight_open train_horn'.split(),
                            [.16,.12,.6,1.1,1.5,5,2.7,1.8,1.05,3.3]):
            write('sfx_'+stem,foley(stem,sec))
    measure()
