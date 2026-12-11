"""
Cape & Crown — procedural weather sounds (no recordings needed): rain and wind loops, three thunder claps.
    python tools/audio/build_weather_sounds.py      → godot/assets/audio/*.wav  (22.05 kHz mono 16-bit)
"""
import numpy as np, wave, os
SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'assets', 'audio')
rng = np.random.default_rng(1502)

def lowpass(x, a):            # one-pole low-pass, a in (0,1): smaller = darker
    y = np.empty_like(x); acc = 0.0
    for i, v in enumerate(x): acc += a * (v - acc); y[i] = acc
    return y

def save(name, x, peak=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with wave.open(os.path.join(OUT, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype(np.int16).tobytes())
    print('wrote', name)

def seamless(x, fade):        # crossfade the tail into the head so the loop has no click
    n = int(fade * SR); head, tail = x[:n].copy(), x[-n:]
    k = np.linspace(0, 1, n); x[:n] = head * k + tail * (1 - k); return x[:-n]

os.makedirs(OUT, exist_ok=True)
# rain: hiss of countless drops plus soft individual patters
n = SR * 9
hiss = lowpass(rng.standard_normal(n), 0.55) - lowpass(rng.standard_normal(n), 0.02) * 0.3
drops = np.zeros(n)
for i in rng.integers(0, n - 400, 2600):
    l = rng.integers(60, 300); drops[i:i + l] += rng.standard_normal(l) * np.exp(-np.linspace(0, 6, l)) * rng.uniform(0.2, 1.0)
save('rain_loop.wav', seamless(hiss * 0.6 + lowpass(drops, 0.35) * 0.9, 1.0), 0.7)
# wind: band-limited noise with slow gusts and a faint howl
n = SR * 12; t = np.arange(n) / SR
base = lowpass(rng.standard_normal(n), 0.06) - lowpass(rng.standard_normal(n), 0.004)
gust = 0.55 + 0.45 * np.sin(t * 2 * np.pi / 12 * 2) * np.sin(t * 2 * np.pi / 12 * 3 + 1.0)
howl = np.sin(2 * np.pi * (240 + 40 * np.sin(t * 2 * np.pi / 6)) * t) * 0.04 * gust
save('wind_loop.wav', seamless(base * gust + howl, 1.5), 0.7)
# thunder: a sharp crack, then a long rolling rumble
for k in range(3):
    n = SR * 7; t = np.arange(n) / SR
    crack = rng.standard_normal(n) * np.exp(-t * (14 + 6 * k)) * (k != 2)
    rumble = lowpass(rng.standard_normal(n), 0.012 + 0.006 * k)
    env = np.minimum(1, t / 0.15) * np.exp(-t * (0.6 + 0.15 * k)) * (0.6 + 0.4 * np.abs(np.sin(t * (2.2 + k))))
    save('thunder_%d.wav' % k, lowpass(crack, 0.4) * 0.5 + rumble / (np.max(np.abs(rumble)) + 1e-9) * env, 0.9)
