"""Zvuci otvaranja jele (sve sinteticki, bez tudjih snimaka) u jedan atlas.
python3 otvaranje_zvuk_atlas.py <izlazni folder>   (treba numpy, ffmpeg)
Izlaz: otvaranje_atlas.ogg (mono 44,1 kHz) + regije.txt (ime = od, do u sekundama; prepisati u KonfigFX.ZVUK.REGIJE)"""
import os, subprocess, sys, wave
import numpy as np
SR = 44100; rng = np.random.default_rng(22122026); t_ = lambda s: np.arange(int(s*SR))/SR
def sum_filt(n, f0, f1):
    F = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1/SR)
    F *= np.exp(-.5*((np.log(np.maximum(f, 1))-np.log(np.sqrt(f0*f1)))/(np.log(f1/f0)/2))**2); x = np.fft.irfft(F, n); return x/np.abs(x).max()
def rub(x, a=.003, b=.05):
    n, m = int(a*SR), int(b*SR); x = x.copy(); x[:n] *= np.linspace(0, 1, n); x[-m:] *= np.linspace(1, 0, m)**2; return x
def jeka(x, s=1.2, k=.25):
    n = int(s*SR); ir = sum_filt(n, 300, 5000)*np.exp(-np.arange(n)/SR*4.5/s); N = len(x)+n; y = np.fft.irfft(np.fft.rfft(x, N)*np.fft.rfft(ir, N), N); y /= np.abs(y).max()+1e-9
    o = np.zeros(N); o[:len(x)] = x; return o+k*y*np.abs(x).max()
def zv(f, s, delovi, udar=.0):
    t = t_(s); y = sum(a*np.sin(2*np.pi*f*r*t+p)*np.exp(-t*d) for r, a, d, p in delovi)
    k = int(.012*SR); y[:k] += udar*sum_filt(k, 2000, 9000)*np.linspace(1, 0, k)**2; return y
def dodaj(o, x, t0, g=1.0):
    i = int(t0*SR); n = min(len(x), len(o)-i); o[i:i+n] += x[:n]*g
def nota():  # muzicka kutija C5, blago razdesena
    f = 523.25; return jeka(rub(zv(f, 1.6, [(1, 1, 3.2, 0), (1.004, .35, 3.0, 1), (2.01, .22, 6, 0), (5.43, .3, 9, 0), (8.9, .12, 18, 0)], .35)), .8, .12)
def grancice(s, n, jac):
    o = np.zeros(int(s*SR))
    for _ in range(n):
        d = rng.uniform(.004, .02); m = int(d*SR); dodaj(o, sum_filt(m, 900, 6500)*np.exp(-np.arange(m)/m*4), rng.beta(1.2, 3)*(s-.05), rng.uniform(.2, 1)*jac)
    return o
def tap(i):
    s = .55; o = grancice(s, 18+6*i, .5); m = len(o); t = t_(s); o += .5*sum_filt(m, 1200, 7000)*np.exp(-t*9)*(.6+.4*sum_filt(m, 6, 30)); o += .55*np.sin(2*np.pi*(95-30*t)*t)*np.exp(-t*22); return rub(o)
def zvoncici(s=1.6, n=26):
    o = np.zeros(int(s*SR))
    for _ in range(n): f = rng.choice([2093, 2349, 2637, 3136, 3520])*rng.uniform(.985, 1.015); dodaj(o, zv(f, .5, [(1, 1, 11, 0), (2.76, .4, 17, 1), (4.1, .2, 25, 2)]), rng.beta(1.1, 2)*(s-.5), rng.uniform(.1, .5))
    return rub(o)
def puca():
    s = 1.8; o = np.zeros(int(s*SR)); t = t_(s); m = len(o)
    for q, g in ((0, 1), (.045, .8), (.1, .55)): k = int(.05*SR); dodaj(o, sum_filt(k, 500, 5000)*np.exp(-np.arange(k)/k*6), q, g)
    dodaj(o, grancice(1.0, 60, .55), .03); o += .55*sum_filt(m, 700, 6000)*np.exp(-t*4.2)*np.clip(t/.03, 0, 1); o += .8*np.sin(2*np.pi*(70-15*t)*t)*np.exp(-t*9)
    dodaj(o, zv(1046.5, 1.5, [(1, .5, 3, 0), (2.76, .25, 6, 0), (5.4, .1, 11, 0)]), .06, .5); return rub(o, .001, .3)
def hor(akord, s=3.4):
    t = t_(s); o = np.zeros(len(t))
    for f in akord:
        for k in range(4):
            dt = rng.uniform(-.006, .006); vib = 1+.004*np.sin(2*np.pi*rng.uniform(4.6, 5.8)*t+rng.uniform(0, 6)); ph = 2*np.pi*np.cumsum(f*(1+dt)*vib)/SR
            for h in range(1, 14): fh = f*h; form = np.exp(-((fh-700)/260)**2)+.55*np.exp(-((fh-1150)/280)**2)+.18*np.exp(-((fh-2700)/500)**2)+.03; o += form/h**.4*np.sin(h*ph+rng.uniform(0, 6))
    return o/np.abs(o).max()*np.clip(t/.55, 0, 1)**1.4*np.clip((s-t)/1.6, 0, 1)
def fanfara(akordi):
    o = np.zeros(int(4.6*SR))
    for i, (a, q, s) in enumerate(akordi): dodaj(o, hor(a, s), q, .55)
    for i, f in enumerate((523.25, 659.25, 783.99, 1046.5)): dodaj(o, zv(f, 1.8, [(1, .8, 2.6, 0), (2.01, .25, 5, 0), (5.43, .2, 9, 0)], .2), .05+.13*i, .4)
    return rub(jeka(o, 1.2, .2), .01, .5)
def duboko(): return rub(jeka(zv(65.4, 5.0, [(1, .7, .6, 0), (2, 1, .8, .3), (2.4, .6, 1.1, 1), (3.01, .4, 1.5, 2), (4.02, .4, 2.1, 0), (5.4, .2, 3.4, 1), (6.8, .13, 5, 2)], .15)*np.clip(t_(5.0)/.05, 0, 1), 1.5, .2), .02, .9)
def sapat():
    s = 1.7; t = t_(s); o = np.zeros(len(t))
    for i in range(7): k = int(rng.uniform(.13, .24)*SR); c = rng.uniform(700, 2600); x = sum_filt(k, c*.75, c*1.35)+.35*sum_filt(k, 4500, 8000); dodaj(o, x*np.hanning(k), .05+i*.215, rng.uniform(.5, 1))
    return rub(jeka(o, .9, .35), .02, .3)
def zamah(): s = .55; t = t_(s); x = sum_filt(len(t), 500, 3500); return rub(x*np.sin(np.pi*t/s)**2.5, .01, .1)
def dubok_udar(): t = t_(1.3); return rub(1.0*np.sin(2*np.pi*(52-8*t)*t)*np.exp(-t*4)+.25*sum_filt(len(t), 60, 260)*np.exp(-t*5), .01, .3)
Z = [("Nota", nota(), .8), ("Tap1", tap(0), .7), ("Tap2", tap(1), .75), ("Tap3", tap(2), .85), ("Zvoncici", zvoncici(), .5), ("Pucanje", puca(), .9),
     ("Zamah", zamah(), .45), ("Fanfara", fanfara([((261.6, 329.6, 392), 0, 2.2), ((261.6, 349.2, 440, 523.3), 1.0, 3.4)]), .8),
     ("FanfaraMitska", fanfara([((220, 261.6, 329.6), 0, 2.2), ((174.6, 261.6, 349.2, 440), 1.0, 2.2), ((220, 277.2, 329.6, 440, 554.4), 1.9, 2.7)]), .85),
     ("DubokoZvono", duboko(), .85), ("Sapat", sapat(), .3), ("DubokUdar", dubok_udar(), .8)]
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True); sve = []; reg = []; p = .05; sve.append(np.zeros(int(p*SR)))
for ime, x, g in Z: x = x/np.abs(x).max()*g; reg.append((ime, p, p+len(x)/SR)); sve += [x, np.zeros(int(.12*SR))]; p += (len(x)+int(.12*SR))/SR
y = (np.concatenate(sve)*32000).astype(np.int16); w = os.path.join(OUT, "a.wav")
with wave.open(w, "wb") as f: f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes(y.tobytes())
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-q:a", "5", os.path.join(OUT, "otvaranje_atlas.ogg")], check=True); os.remove(w)
open(os.path.join(OUT, "regije.txt"), "w").write("\n".join(f"{i} = {{ {a:.3f}, {b:.3f} }}," for i, a, b in reg)+"\n"); print(open(os.path.join(OUT, "regije.txt")).read(), len(y)/SR)
