"""Original six-loop game score. Deterministic procedural synthesis.
No existing composition, recording, sample pack or external music is used.
OGG encoder container serials may vary across runs; decoded synthesis is deterministic.
Run python3 tools/compose_music.py (NumPy and ffmpeg required).
"""
from pathlib import Path
import math, subprocess, wave
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
S=32000
rng=np.random.default_rng(771943)
def freq(m): return 440*2**((m-69)/12)
def fade(t, a, r, dur):
    return np.minimum(1,t/max(a,1/S))*np.minimum(1,(dur-t)/max(r,1/S))
class Score:
    def __init__(self,bpm,bars=8):
        self.beat=60/bpm; self.n=int(round(bars*4*self.beat*S))
        self.sound=np.zeros((self.n,2),np.float64)
    def add(self, beat, duration, note, instrument, amp=0.1, pan=0.0):
        t=np.arange(max(1,int(duration*self.beat*S)))/S; dur=duration*self.beat; f=freq(note)
        p=2*np.pi*f*t
        if instrument=='bell':
            y=(np.sin(p+0.21*np.exp(-t*4)*np.sin(p*2.009))+0.22*np.sin(p*2.005)+0.11*np.sin(p*3.003))*np.exp(-t*2.0)*fade(t,.007,.13,dur)
        elif instrument=='arp':
            y=(np.sin(p)+.24*np.sin(p*2)+.09*np.sin(p*3))*np.exp(-t*5.5)*fade(t,.004,.09,dur)
        elif instrument=='pad':
            y=(np.sin(p+.22*np.sin(2*np.pi*.28*t))+0.43*np.sin(p*1.0025)+0.24*np.sin(p*.997)+0.12*np.sin(2*p))*.55*fade(t,.32,.62,dur)
        elif instrument=='bass':
            y=(np.sin(p)+0.18*np.sin(2*p)+0.09*np.sin(3*p))*np.exp(-t*.95)*fade(t,.016,.18,dur)
        else: raise ValueError(instrument)
        self.mix(beat,y,amp,pan)
    def mix(self,beat,y,amp,pan):
        idx=(np.arange(len(y))+int(round(beat*self.beat*S)))%self.n
        l=math.sqrt(.5*(1-pan)); r=math.sqrt(.5*(1+pan))
        np.add.at(self.sound[:,0],idx,y*amp*l); np.add.at(self.sound[:,1],idx,y*amp*r)
    def drum(self,b,kind,amp,p=0):
        t=np.arange(int(S*.32))/S
        if kind=='thump':
            y=np.sin(2*np.pi*(44*t+2.8*(1-np.exp(-t*45))))*np.exp(-t*15)
        elif kind=='tick':
            noise=rng.standard_normal(len(t)); y=np.diff(noise,prepend=0)*np.exp(-t*82)*.32
        else:
            noise=rng.standard_normal(len(t)); y=(np.sin(2*np.pi*176*t)*.6+noise*.26)*np.exp(-t*26)
        self.mix(b,y*fade(t,.003,.03,.32),amp,p)
    def save(self,name):
        # Periodic echoes use roll, so repeats are seamless.
        mix=self.sound.copy()
        mix[:,0]+=.18*np.roll(self.sound[:,1],int(S*self.beat*.75))
        mix[:,1]+=.18*np.roll(self.sound[:,0],int(S*self.beat*.5))
        mix+=.07*np.roll(self.sound,int(S*self.beat*1.25),axis=0)
        mix=np.tanh(mix*1.08)
        peak=max(.01,np.max(np.abs(mix))); mix=mix*min(1,.76/peak)
        f=ROOT/'assets/music'/f'{name}.wav'
        with wave.open(str(f),'wb') as w:
            w.setnchannels(2);w.setsampwidth(2);w.setframerate(S);w.writeframes((mix*32760).astype('<i2').tobytes())
        o=f.with_suffix('.ogg')
        subprocess.run(['ffmpeg','-v','error','-y','-i',str(f),'-c:a','libvorbis','-q:a','5',str(o)],check=True)
        f.unlink()
        print(name,round(len(mix)/S,2),'seconds',o.stat().st_size,'bytes')

# A distinct original minor-Dorian melody in eight short, conversational phrases.
# This motif is not derived from any third-party work.
chords=[(45,52,55,60),(43,50,55,59),(41,48,52,57),(45,52,57,62),
        (48,55,59,64),(43,50,55,62),(41,48,53,60),(40,47,55,59)]
motif=[[(.5,69,1.1),(2.15,72,.55),(3.0,67,.75)],
       [(0,71,.75),(1.25,67,.8),(2.65,64,1.1)],
       [(.5,65,1.0),(2,69,.6),(3,72,.75)],
       [(0,74,1.5),(2.2,69,1.1)],
       [(.25,72,.65),(1.25,76,.9),(3,71,.7)],
       [(0,74,.65),(1,71,.65),(2.30,67,1.0)],
       [(.5,65,.9),(2.1,69,.6),(3,64,.7)],
       [(0,59,.9),(1.5,64,.9),(3.25,67,.5)]]
for name,bpm in [('title',82),('explore',98),('boss',116)]:
    score=Score(bpm)
    for k,c in enumerate(chords):
        b=k*4
        if name=='boss':
            c=(c[0]-5,c[1]-3,c[2]-3,c[3]-5)
        for j,n in enumerate(c[1:]):
            score.add(b-.12,4.33,n,'pad',.058 if name!='boss' else .075,(-.65,0,.65)[j])
        if name=='title':
            score.add(b,2.7,c[0],'bass',.11,-.12)
            score.add(b+2.75,1.2,c[0]+12,'arp',.055,.3)
        elif name=='explore':
            for j,offset in enumerate([0,1.5,2.5,3.5]): score.add(b+offset,.8,c[0]+(12 if j==3 else 0),'bass',.10)
            for j in range(8):
                score.add(b+j*.5,.54,c[1+j%3]+12,'arp',.04,(-.5,.35)[j%2])
            score.drum(b,'thump',.065);score.drum(b+2.5,'thump',.05)
            for offset in [.5,1.5,2.5,3.5]:score.drum(b+offset,'tick',.035,.4)
        else:
            for j in range(8):
                score.add(b+j*.5,.48,c[0]+(12 if j%4==3 else 0),'bass',.16)
                score.add(b+j*.5,.5,c[1+j%3]+12,'arp',.055,(-.5,.5)[j%2])
                score.drum(b+j*.5,'tick',.045,(-.35,.35)[j%2])
            for offset in [0,1.5,2.75]:score.drum(b+offset,'thump',.14)
            score.drum(b+2,'snare',.075)
        for off,n,d in motif[k]:
            if name=='boss': n-=5
            score.add(b+off,d*1.28,n,'bell',.13 if name=='title' else .10,.09)
    score.save(name)

# Distinct original district/end variations expand immersion without samples.
# Each eight/12-bar piece is independently seeded for reproducibility.
archive_chords=[
 (38,45,50,53),(41,48,53,57),(36,43,48,52),(38,45,50,57),
 (34,41,46,50),(39,46,51,55),(36,43,48,55),(33,40,45,52),
 (38,45,53,57),(41,48,55,60),(34,41,48,53),(33,40,47,52)]
abyss_chords=[
 (33,40,45,48),(32,39,44,47),(29,36,41,45),(33,40,45,50),
 (31,38,43,46),(34,41,46,49),(29,36,43,48),(32,39,47,50),
 (33,40,45,52),(31,38,43,48),(29,36,41,46),(28,35,43,47)]
dawn_chords=[
 (48,55,60,64),(45,52,57,60),(41,48,53,57),(43,50,55,59),
 (48,55,60,67),(45,52,60,64),(41,48,55,60),(43,50,57,62)]
archive_phrases=[
 [(0.75,65,1.15),(2.75,62,.62)],
 [(0.25,69,.85),(1.7,67,.5),(3.0,65,.8)],
 [(1.1,64,1.2),(3.0,60,.85)],
 [(0.3,62,.8),(1.75,69,1.6)],
 [(0.5,65,1.2),(2.9,58,.7)],
 [(1.5,67,.75),(3,70,.75)],
 [(0.25,67,1.4),(2.25,64,1.15)],
 [(0.75,64,.8),(2.1,59,.6),(3.25,57,.5)],
 [(0,62,1.2),(2,65,1.1)],
 [(0.75,69,.65),(1.7,72,1.1)],
 [(0.4,70,1.0),(2.5,65,1.1)],
 [(0.5,64,.85),(2,59,.8),(3.2,57,.5)]]
abyss_phrases=[
 [(1,57,1.8)],[(0.7,59,.62),(2.6,55,.95)],
 [(1.5,53,1.2),(3.1,57,.45)],[(0.5,60,1.3)],
 [(1.1,55,1.3)],[(0.4,58,1.1),(2.85,61,.6)],
 [(0.8,60,1.3),(2.8,53,.6)],[(1,59,1.5)],
 [(0.2,64,.9),(1.75,60,1.2)],[(0.7,62,.8),(2.3,55,.9)],
 [(1.2,57,1.2)],[(0.5,55,.7),(2.0,52,1.5)]]
dawn_phrases=[
 [(0,72,.9),(1.35,76,.65),(2.5,79,1.1)],
 [(0.2,76,.75),(1.5,72,.7),(3,69,.7)],
 [(0.4,65,1.05),(2,69,.62),(3,72,.75)],
 [(0,74,.65),(1.2,71,.7),(2.7,67,.9)],
 [(0,72,.7),(1.1,79,1.15),(3,76,.62)],
 [(0.35,76,.7),(1.6,72,.75),(3,69,.65)],
 [(0.5,77,1.05),(2.3,72,1.1)],
 [(0.1,71,.7),(1.25,74,.9),(2.6,72,1.05)]]
for extra_name,bpm,table,phrases,seed in [
 ('archive',76,archive_chords,archive_phrases,98742),
 ('abyss',68,abyss_chords,abyss_phrases,98743),
 ('dawn',88,dawn_chords,dawn_phrases,98744)]:
    rng=np.random.default_rng(seed)
    extra=Score(bpm,len(table))
    for k,c in enumerate(table):
        b=k*4
        for j,n in enumerate(c[1:]):
            extra.add(b-.13,4.34,n,'pad',.065 if extra_name!='abyss' else .060,(-.65,0,.65)[j])
        extra.add(b,2.9,c[0],'bass',.11 if extra_name=='dawn' else .094,-.10)
        if extra_name=='archive':
            for j,shift in enumerate([.25,1.25,2.75]):
                extra.add(b+shift,.62,c[1+j]+12,'arp',.043,(-.45,.2,.48)[j])
            if k%2:extra.drum(b+3.5,'tick',.023,.4)
        elif extra_name=='abyss':
            extra.add(b+2.4,1.3,c[0]+12,'bass',.035,.15)
            extra.drum(b,'thump',.035)
            if k%3==1:extra.drum(b+3.25,'tick',.018,-.3)
        else:
            for j in range(8):
                extra.add(b+j*.5,.52,c[1+j%3]+12,'arp',.046,(-.4,.4)[j%2])
            extra.drum(b,'thump',.075);extra.drum(b+2,'thump',.048)
            for shift in [.5,1.5,2.5,3.5]:extra.drum(b+shift,'tick',.027,.4)
        for off,n,d in phrases[k]:
            extra.add(b+off,d*1.25,n,'bell',.13 if extra_name=='dawn' else .106,0.08)
    extra.save(extra_name)
