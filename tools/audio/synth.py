"""Tiny numpy synthesizer for Dungeonbound's original sound effects and music.

Everything is generated from oscillators (square / triangle / sine / noise),
envelopes, pitch sweeps, one-pole filters and a feedback echo, so the audio is
reproducible and matches the retro pixel-art style.
"""
import wave

import numpy as np

RATE = 22050


def t_axis(dur):
    return np.arange(int(dur * RATE)) / RATE


def freq_of(midi):
    return 440.0 * 2 ** ((midi - 69) / 12.0)


def _phase(freq, n):
    """Phase (in cycles) for a constant or per-sample frequency array."""
    f = np.broadcast_to(np.asarray(freq, dtype=np.float64), (n,))
    return np.cumsum(f) / RATE


def square(freq, dur, duty=0.5):
    n = int(dur * RATE)
    ph = _phase(freq, n) % 1.0
    # remove the DC component of narrow pulses (mean of the raw wave = 2*duty - 1)
    return np.where(ph < duty, 1.0, -1.0) - (2.0 * duty - 1.0)


def triangle(freq, dur):
    n = int(dur * RATE)
    ph = _phase(freq, n) % 1.0
    return 4.0 * np.abs(ph - 0.5) - 1.0


def sine(freq, dur):
    n = int(dur * RATE)
    return np.sin(2 * np.pi * _phase(freq, n))


def noise(dur, seed=0):
    return np.random.RandomState(seed).uniform(-1, 1, int(dur * RATE))


def sweep(f0, f1, dur, curve=1.0):
    """Per-sample frequency moving from f0 to f1 (exponential feel with curve>1)."""
    x = np.linspace(0, 1, int(dur * RATE)) ** curve
    return f0 * (f1 / f0) ** x


def env(n_or_sig, attack=0.005, decay=0.0, sustain=1.0, release=0.05):
    """ADSR envelope over a signal length (release ends exactly at the end)."""
    n = n_or_sig if isinstance(n_or_sig, int) else len(n_or_sig)
    a, d, r = int(attack * RATE), int(decay * RATE), int(release * RATE)
    e = np.full(n, sustain, dtype=np.float64)
    if a:
        e[:min(a, n)] = np.linspace(0, 1, a)[:min(a, n)]
    if d and a < n:
        seg = np.linspace(1, sustain, d)[:max(0, n - a)]
        e[a:a + len(seg)] = seg
    if r:
        r = min(r, n)
        e[n - r:] *= np.linspace(1, 0, r)
    return e


def exp_decay(n_or_sig, tau):
    n = n_or_sig if isinstance(n_or_sig, int) else len(n_or_sig)
    return np.exp(-np.arange(n) / (tau * RATE))


def lowpass(sig, cutoff):
    """One-pole low-pass; cutoff may be a constant or per-sample array (Hz)."""
    c = np.broadcast_to(np.asarray(cutoff, dtype=np.float64), sig.shape)
    alpha = 1.0 - np.exp(-2 * np.pi * c / RATE)
    out = np.empty_like(sig)
    acc = 0.0
    for i in range(len(sig)):
        acc += alpha[i] * (sig[i] - acc)
        out[i] = acc
    return out


def highpass(sig, cutoff):
    return sig - lowpass(sig, cutoff)


def vibrato(freq, dur, rate=5.5, depth=0.012):
    t = t_axis(dur)
    return freq * (1.0 + depth * np.sin(2 * np.pi * rate * t))


def mix(*parts):
    """Sum signals of different lengths (each may be (signal, offset_seconds))."""
    items = [(p, 0.0) if not isinstance(p, tuple) else p for p in parts]
    n = max(int(off * RATE) + len(s) for s, off in items)
    out = np.zeros(n)
    for s, off in items:
        i = int(off * RATE)
        out[i:i + len(s)] += s
    return out


def echo(sig, delay=0.18, feedback=0.35, wet=0.3, tail=1.0, loop=False):
    """Feedback-style echo built from geometric taps of the dry signal.
    With loop=True the taps wrap around so a music loop stays seamless."""
    d = int(delay * RATE)
    out = np.asarray(sig, dtype=np.float64)
    if not loop:
        out = np.concatenate([out, np.zeros(int(tail * RATE))])
    wet_buf = np.zeros_like(out)
    gain, k = 1.0, 1
    while gain > 0.01:
        shift = d * k
        if loop:
            wet_buf += np.roll(out, shift) * gain
        else:
            if shift >= len(out):
                break
            wet_buf[shift:] += out[:len(out) - shift] * gain
        gain *= feedback
        k += 1
    return out + wet * wet_buf


def bitcrush(sig, levels=24):
    return np.round(sig * levels) / levels


def normalize(sig, peak=0.85):
    m = np.max(np.abs(sig))
    return sig if m == 0 else sig * (peak / m)


def write_wav(path, sig, peak=0.85, fade=True):
    """fade: 2 ms fade-in / 5 ms fade-out against clicks (disable for seamless loops)."""
    sig = np.asarray(sig, dtype=np.float64)
    sig = sig - np.mean(sig)
    if fade:
        a, r = int(0.002 * RATE), int(0.005 * RATE)
        sig[:a] *= np.linspace(0, 1, a)
        sig[-r:] *= np.linspace(1, 0, r)
    sig = normalize(sig, peak)
    data = (np.clip(sig, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    return len(data) / RATE
