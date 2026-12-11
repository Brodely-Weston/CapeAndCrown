"""
Cape & Crown — procedural sea sounds: a seamless open-sea bed and five separate waves (wash, crest and fizz).
    python tools/audio/build_sea_sounds.py      → godot/assets/audio/sea_loop.wav, wave_0..4.wav (22.05 kHz mono 16-bit)
The bed loops without a seam: every slow swell in it repeats a whole number of times in the loop's length, and
the tail is crossfaded into the head. The waves are played over it at random (scripts/sea_audio.gd).
"""
import numpy as np, wave, os
SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'assets', 'audio')
rng = np.random.default_rng(1504)

def lowpass(x, a):
    y = np.empty_like(x); acc = 0.0
    for i, v in enumerate(x): acc += a * (v - acc); y[i] = acc
    return y

def lowpass_var(x, a):            # one-pole low-pass with a time-varying coefficient (a per sample)
    y = np.empty_like(x); acc = 0.0
    for i, v in enumerate(x): acc += a[i] * (v - acc); y[i] = acc
    return y

def save(name, x, peak=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with wave.open(os.path.join(OUT, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype(np.int16).tobytes())
    print('wrote', name)

os.makedirs(OUT, exist_ok=True)
# --- the bed: 24 s of distant surf, swells at 24/3, 24/4 and 24/5 s so they repeat exactly in the loop
L = 24.0; n = int(SR * L); fade = int(SR * 2.0)
t = np.arange(n + fade) / SR
deep = lowpass(rng.standard_normal(n + fade), 0.02) - lowpass(rng.standard_normal(n + fade), 0.002)
mid = lowpass(rng.standard_normal(n + fade), 0.09) - lowpass(rng.standard_normal(n + fade), 0.01)
swell = 0.55 + 0.2 * np.sin(2 * np.pi * t / (L / 3)) + 0.15 * np.sin(2 * np.pi * t / (L / 4) + 1.3) + 0.1 * np.sin(2 * np.pi * t / (L / 5) + 2.1)
bed = deep / (np.max(np.abs(deep)) + 1e-9) * 0.9 + mid / (np.max(np.abs(mid)) + 1e-9) * 0.45 * swell
head, tail = bed[:fade].copy(), bed[n:n + fade]
k = np.linspace(0, 1, fade)
bed = bed[:n]; bed[:fade] = head * k + tail * (1 - k)
save('sea_loop.wav', bed, 0.7)
# --- single waves: the swell rises (darker), breaks (a bright hiss), then fizzes and drains away
for w in range(5):
    dur = 4.0 + 0.7 * w + rng.uniform(-0.3, 0.3); n = int(SR * dur); t = np.arange(n) / SR
    rise, crest = 0.9 + 0.25 * w, 1.4 + 0.3 * w
    env = np.where(t < rise, (t / rise) ** 2, np.exp(-(t - rise) * (1.1 - 0.08 * w)))
    bright = np.clip((t - rise * 0.6) / (crest - rise * 0.6), 0, 1) * np.exp(-np.clip(t - crest, 0, None) * 1.6)
    a = 0.02 + 0.33 * bright                                # the filter opens as the wave breaks
    body = lowpass_var(rng.standard_normal(n), a) - lowpass(rng.standard_normal(n), 0.004)
    fizz = (lowpass(rng.standard_normal(n), 0.6) - lowpass(rng.standard_normal(n), 0.15)) * np.clip(t - crest * 0.9, 0, None) * np.exp(-np.clip(t - crest, 0, None) * 0.9)
    bubbles = np.zeros(n)
    for i in rng.integers(int(SR * crest), n - 200, 120):
        l = rng.integers(40, 160); bubbles[i:i + l] += np.sin(np.arange(l) * rng.uniform(0.15, 0.4)) * np.exp(-np.linspace(0, 5, l)) * rng.uniform(0.1, 0.4)
    x = body / (np.max(np.abs(body)) + 1e-9) * env + fizz / (np.max(np.abs(fizz)) + 1e-9) * 0.35 + bubbles * 0.25
    x *= np.minimum(1, t / 0.05) * np.minimum(1, (dur - t) / 0.3)   # no clicks at either end
    save('wave_%d.wav' % w, x, 0.75)
