#!/usr/bin/env python3
"""Synthesizes Neon Downpour's desktop sounds: rain, neon hum, glassy synth drops.
Everything is generated here, so there are no samples or licences to worry about."""
import array, math, random, subprocess, sys, wave
from pathlib import Path

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).parent)
SR, TAU = 48000, 2 * math.pi
random.seed(2077)
# A minor pentatonic keeps every sound in tune with the others.
N = dict(A2=110.0, E3=164.81, A3=220.0, C4=261.63, E4=329.63, G4=392.0, A4=440.0, C5=523.25, D5=587.33, E5=659.26, G5=783.99, A5=880.0, C6=1046.5, E6=1318.5)


def buf(sec): return [[0.0] * int(SR * sec) for _ in "LR"]


def put(b, start, sec, fn, gain=1.0, pan=0.0):
    l, r = math.cos((pan + 1) * math.pi / 4), math.sin((pan + 1) * math.pi / 4)
    o = int(start * SR)
    for i in range(min(int(sec * SR), len(b[0]) - o)):
        v = fn(i / SR) * gain
        b[0][o + i] += v * l
        b[1][o + i] += v * r


def glass(f, decay, bright=1.2):          # FM bell, like a drop hitting neon glass
    return lambda t: min(1, t / .004) * math.exp(-t / decay) * math.sin(TAU * f * t + bright * math.exp(-t / (decay * .35)) * math.sin(TAU * f * 2.0 * t))


def glide(f0, f1, sec, decay):            # soft synth note sliding between pitches
    ph = [0.0]
    def fn(t):
        k = min(1, t / sec); k = k * k * (3 - 2 * k)
        ph[0] += TAU * f0 * (f1 / f0) ** k / SR
        return min(1, t / .008) * math.exp(-t / decay) * (math.sin(ph[0]) + .22 * math.sin(2 * ph[0]) + .08 * math.sin(3 * ph[0]))
    return fn


def noise(c0, c1, sec, env):              # band of filtered noise sweeping c0 -> c1 Hz
    s = [0.0, 0.0]
    def fn(t):
        k = min(1, t / sec)
        f = 2 * math.sin(math.pi * min(c0 * (c1 / c0) ** k, 7000) / SR)
        hp = random.uniform(-1, 1) - s[0] - .9 * s[1]
        s[1] += f * hp
        s[0] += f * s[1]
        return s[1] * env(t)
    return fn


def swell(a, sec): return lambda t: math.sin(math.pi * min(1, t / sec) ** a) ** 2


def save(name, b, peak, echo=None):
    m = max(max(map(abs, c)) for c in b) or 1
    n = len(b[0]); fade = int(.02 * SR)
    pcm = array.array("h")
    for i in range(n):
        g = peak / m * min(1, (n - i) / fade)
        for c in b:
            pcm.append(int(32767 * c[i] * g))
    p = OUT / f"{name}.wav"
    raw = OUT / f".{name}.tmp.wav"
    with wave.open(str(raw), "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
    af = (f"aecho=1:0.8:{echo}," if echo else "") + "highpass=f=70,lowpass=f=9000,alimiter=limit=0.7:level=false"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(raw), "-af", af, "-c:a", "pcm_s16le", str(p)], check=True)
    raw.unlink()


def open_():
    b = buf(.42)
    put(b, 0, .4, glide(N["E4"], N["A4"], .09, .09), .8, -.15)
    put(b, .055, .36, glass(N["E5"], .09), .4, .25)
    put(b, 0, .05, noise(5000, 3000, .05, lambda t: math.exp(-t / .01)), .25)      # neon strike
    save("open", b, .42, "38|71:0.22|0.12")


def close():
    b = buf(.36)
    put(b, 0, .34, glide(N["A4"], N["C4"], .12, .08), .8, .15)
    put(b, .02, .2, noise(2200, 500, .16, lambda t: math.exp(-t / .05)), .2)
    save("close", b, .34, "38:0.18")


def workspace():
    b = buf(.34)
    put(b, 0, .32, noise(500, 2600, .3, swell(.7, .3)), 1.0, -.35)
    put(b, .03, .3, noise(700, 1800, .28, swell(.8, .28)), .7, .35)
    put(b, .05, .25, glide(N["A2"] * 1.5, N["A3"], .12, .07), .35)
    save("workspace", b, .28)


def notify():
    b = buf(1.1)
    put(b, 0, 1, glass(N["E5"], .26), .7, -.25)
    put(b, .11, .95, glass(N["A5"], .32), .75, .25)
    put(b, .22, .85, glass(N["C6"], .24, .7), .28, 0)
    save("notify", b, .5, "90|170:0.28|0.16")


def menu():
    b = buf(.2)
    put(b, 0, .19, glass(N["A4"], .045, .8), .8, -.1)
    put(b, .03, .16, glass(N["E5"], .04, .5), .4, .15)
    save("menu", b, .26)


def fullscreen():
    b = buf(.6)
    for n, p, d in (("A3", -.4, 0), ("E4", .4, .03), ("A4", 0, .06)):
        put(b, d, .5, glide(N[n] * .944, N[n], .14, .17), .5, p)
    put(b, 0, .4, noise(400, 2400, .35, swell(.8, .35)), .3)
    save("fullscreen", b, .36, "60:0.2")


def startup():
    b = buf(3.6)
    env = lambda t: min(1, t / .7) * (1 if t < 1.7 else math.exp(-(t - 1.7) / .55))
    for n, p in (("A2", 0), ("E3", -.5), ("A3", .5), ("C4", -.3), ("G4", .3)):
        for det in (-.8, .8):
            f = N[n] + det * N[n] / 330
            put(b, 0, 3.55, lambda t, f=f: env(t) * (math.sin(TAU * f * t) + .3 * math.sin(TAU * 2 * f * t) * (.6 + .4 * math.sin(TAU * .7 * t))), .16, p)
    for p in (-.7, .7):
        put(b, 0, 3.5, noise(2600, 2200, 3.5, env), .16, p)                         # rain bed
    for _ in range(38):
        t0 = random.uniform(.05, 2.6)
        put(b, t0, .09, glass(random.uniform(1500, 3800), .012, .4), random.uniform(.02, .07), random.uniform(-.9, .9))
    for t0, n, p in ((.75, "A4", -.4), (.95, "C5", .1), (1.15, "E5", .4), (1.45, "A5", 0)):
        put(b, t0, 1.6, glass(N[n], .4), .3, p)
    save("startup", b, .5, "120|230:0.25|0.15")


def select():
    b = buf(.09)
    put(b, 0, .085, glass(N["E6"], .014, .35), .8)
    put(b, 0, .03, noise(4500, 3000, .03, lambda t: math.exp(-t / .004)), .25)
    save("select", b, .15)


def confirm():
    b = buf(.24)
    put(b, 0, .1, glass(N["E5"], .03, .6), .7, -.1)
    put(b, .045, .19, glass(N["A5"], .055, .8), .8, .1)
    save("confirm", b, .28, "45:0.15")


def launch():
    b = buf(.72)
    put(b, 0, .6, glide(N["A3"] * .75, N["A4"], .26, .2), .7)
    put(b, 0, .4, noise(350, 4200, .3, swell(1.4, .34)), .55, -.2)
    for t0, n, pan in ((.16, "A4", -.3), (.21, "E5", .3), (.26, "A5", 0)):
        put(b, t0, .45, glass(N[n], .1), .4, pan)
    save("launch", b, .4, "55|105:0.22|0.12")


def focus():
    b = buf(.16)
    put(b, 0, .15, glide(N["E4"], N["G4"], .04, .035), .8, -.1)
    put(b, .012, .1, glass(N["G5"], .025, .4), .3, .2)
    save("focus", b, .16)


for f in (focus, open_, close, workspace, notify, menu, fullscreen, startup, select, confirm, launch):
    f()
