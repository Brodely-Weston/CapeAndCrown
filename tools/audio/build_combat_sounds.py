"""
Cape & Crown — procedural gunnery sounds: three cannon shots and a ball splashing into the sea.
    python tools/audio/build_combat_sounds.py      → godot/assets/audio/cannon_*.wav, splash.wav (22.05 kHz mono 16-bit)
"""
import numpy as np, wave, os
SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'godot', 'assets', 'audio')
rng = np.random.default_rng(1503)

def lowpass(x, a):
    y = np.empty_like(x); acc = 0.0
    for i, v in enumerate(x): acc += a * (v - acc); y[i] = acc
    return y

def save(name, x, peak=0.85):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with wave.open(os.path.join(OUT, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype(np.int16).tobytes())
    print('wrote', name)

os.makedirs(OUT, exist_ok=True)
# cannon: a hard blast (bright noise, very short), a deep thump, and a rolling boom dying away
for k in range(3):
    n = int(SR * 2.4); t = np.arange(n) / SR
    blast = lowpass(rng.standard_normal(n), 0.5) * np.exp(-t * (45 + 10 * k))
    thump = np.sin(2 * np.pi * (52 + 8 * k) * t * (1 - 0.25 * t)) * np.exp(-t * 7.0)
    boom = lowpass(rng.standard_normal(n), 0.03 + 0.01 * k)
    boom = boom / (np.max(np.abs(boom)) + 1e-9) * np.minimum(1, t / 0.01) * np.exp(-t * (2.2 + 0.4 * k))
    save('cannon_%d.wav' % k, blast * 0.9 + thump * 0.8 + boom * 0.9, 0.9)
# splash: a hiss of spray on a short low gulp
n = int(SR * 1.2); t = np.arange(n) / SR
hiss = (lowpass(rng.standard_normal(n), 0.35) - lowpass(rng.standard_normal(n), 0.05)) * np.exp(-t * 4.5) * np.minimum(1, t / 0.02)
gulp = np.sin(2 * np.pi * 95 * t * (1 - 0.3 * t)) * np.exp(-t * 14)
save('splash.wav', hiss + gulp * 0.6, 0.6)
