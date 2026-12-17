#!/usr/bin/env python3
"""Neon Rush — procedural audio generator.

Every sound in the game is synthesised here from scratch (oscillators, noise,
envelopes, filters, delay) and written to assets/audio as OGG Vorbis. Running
this script with the standard library only (plus ffmpeg on PATH) reproduces the
complete soundtrack bit-for-bit, which is why the project ships no audio assets
from third parties.

Usage:  python3 tools/generate_audio.py [output_dir]
"""

from __future__ import annotations

import array
import math
import os
import random
import shutil
import subprocess
import sys
import wave

SR = 44100
TAU = math.pi * 2.0
random.seed(20251217)

NOTES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5,
         "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


# --- Buffers --------------------------------------------------------------

def buf(n: int) -> array.array:
    return array.array("d", bytes(8 * n))


def freq(note: str, octave: int) -> float:
    midi = 12 * (octave + 1) + NOTES[note]
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def pan_gains(pan: float) -> tuple[float, float]:
    p = (pan + 1.0) * math.pi / 4.0
    return math.cos(p), math.sin(p)


# --- Filters / mix -------------------------------------------------------

def lowpass(b: array.array, cutoff: float, passes: int = 1) -> None:
    a = 1.0 - math.exp(-TAU * cutoff / SR)
    for _ in range(passes):
        prev = 0.0
        for i in range(len(b)):
            prev += a * (b[i] - prev)
            b[i] = prev


def highpass(b: array.array, cutoff: float) -> None:
    a = math.exp(-TAU * cutoff / SR)
    prev_in = 0.0
    prev_out = 0.0
    for i in range(len(b)):
        x = b[i]
        y = a * (prev_out + x - prev_in)
        prev_in = x
        prev_out = y
        b[i] = y


def delay(b: array.array, delay_s: float, feedback: float, mix: float) -> None:
    d = int(delay_s * SR)
    if d <= 0 or d >= len(b):
        return
    for i in range(d, len(b)):
        b[i] += b[i - d] * feedback * mix


def normalize(b: array.array, peak: float = 0.9) -> None:
    m = 0.0
    for v in b:
        m = max(m, abs(v))
    if m < 1e-9:
        return
    g = peak / m
    for i in range(len(b)):
        b[i] *= g


def soft_clip(b: array.array, drive: float = 1.0) -> None:
    k = max(0.001, drive)
    for i in range(len(b)):
        b[i] = math.tanh(b[i] * k) / math.tanh(k) if k > 0.01 else b[i]


# --- Voices ---------------------------------------------------------------

def add_tone(l: array.array, r: array.array, start_s: float, dur_s: float, f0: float,
             f1: float | None = None, amp: float = 0.2, tau: float = 0.25,
             attack: float = 0.004, shape: str = "sine", pan: float = 0.0,
             haas: float = 0.0, vibrato: float = 0.0) -> None:
    """Percussive/blip tone with an exponential decay envelope."""
    n = len(l)
    i0 = int(start_s * SR)
    count = min(int(dur_s * SR), n - i0)
    if count <= 0:
        return
    gl, gr = pan_gains(pan)
    hr = int(haas * SR) if haas else 0
    f1 = f0 if f1 is None else f1
    phase = 0.0
    attack_n = max(1, int(attack * SR))
    for i in range(count):
        t = i / SR
        f = f0 * ((f1 / f0) ** (t / dur_s)) if f1 != f0 else f0
        if vibrato:
            f *= 1.0 + vibrato * math.sin(TAU * 5.5 * t)
        phase += TAU * f / SR
        if shape == "saw":
            s = 2.0 * ((phase / TAU) % 1.0) - 1.0
        elif shape == "square":
            s = 1.0 if (phase % TAU) < math.pi else -1.0
        elif shape == "tri":
            x = (phase / TAU) % 1.0
            s = 4.0 * abs(x - 0.5) - 1.0
        else:
            s = math.sin(phase)
        a = 1.0 if i >= attack_n else i / attack_n
        env = a * math.exp(-t / tau)
        v = s * amp * env
        j = i0 + i
        l[j] += v * gl
        k = j + hr
        if k < n:
            r[k] += v * gr


def add_pad(l: array.array, r: array.array, start_s: float, dur_s: float,
            frequencies: list[float], amp: float = 0.12, detune: float = 0.006,
            attack: float = 0.9, release: float = 1.4) -> None:
    """Slow, wide pad: detuned saw pair per voice with a gentle swell."""
    n = len(l)
    i0 = int(start_s * SR)
    count = min(int(dur_s * SR), n - i0)
    if count <= 0:
        return
    atk = max(1, int(attack * SR))
    rel = max(1, int(release * SR))

    freqs: list[float] = []
    signs: list[float] = []
    for f in frequencies:
        freqs.append(f)
        signs.append(1.0)
        freqs.append(f * (1.0 + detune))
        signs.append(-1.0)
    phases = [0.0] * len(freqs)
    incs = [TAU * f / SR for f in freqs]
    voice_count = len(freqs)

    for i in range(count):
        if i < atk:
            env = (i / atk) ** 1.4
        elif i > count - rel:
            env = max(0.0, (count - i) / rel) ** 1.2
        else:
            env = 1.0
        total = 0.0
        for vi in range(voice_count):
            ph = phases[vi] + incs[vi]
            if ph >= TAU:
                ph -= TAU
            phases[vi] = ph
            total += (2.0 * (ph / TAU) - 1.0) * signs[vi]
        v = total / voice_count * amp * env
        l[i0 + i] += v
        r[i0 + i] += v


def add_noise(l: array.array, r: array.array, start_s: float, dur_s: float, amp: float,
              tau: float, pan: float = 0.0, colour: float = 0.5) -> None:
    """Decaying noise burst (colour 0 = dark, 1 = bright)."""
    n = len(l)
    i0 = int(start_s * SR)
    count = min(int(dur_s * SR), n - i0)
    if count <= 0:
        return
    gl, gr = pan_gains(pan)
    prev = 0.0
    a = 1.0 - math.exp(-TAU * (600.0 + colour * 7000.0) / SR)
    for i in range(count):
        white = random.uniform(-1.0, 1.0)
        prev += a * (white - prev)
        v = prev * amp * math.exp(-(i / SR) / tau)
        l[i0 + i] += v * gl
        r[i0 + i] += v * gr


def add_kick(l: array.array, r: array.array, start_s: float, amp: float = 0.9) -> None:
    add_tone(l, r, start_s, 0.35, 130.0, 44.0, amp, tau=0.11, attack=0.001, shape="sine")
    add_noise(l, r, start_s, 0.02, amp * 0.25, tau=0.006, colour=0.8)


def add_snare(l: array.array, r: array.array, start_s: float, amp: float = 0.45) -> None:
    add_noise(l, r, start_s, 0.22, amp, tau=0.075, colour=0.85)
    add_tone(l, r, start_s, 0.12, 190.0, 150.0, amp * 0.5, tau=0.05, shape="tri")


def add_hat(l: array.array, r: array.array, start_s: float, amp: float = 0.16,
            open_hat: bool = False, pan: float = 0.0) -> None:
    dur = 0.22 if open_hat else 0.05
    tau = 0.09 if open_hat else 0.018
    add_noise(l, r, start_s, dur, amp, tau=tau, pan=pan, colour=1.0)


# --- Music ----------------------------------------------------------------

PROGRESSIONS = [
    ("A", "min"), ("F", "maj"), ("C", "maj"), ("G", "maj"),
]

QUALITY = {"maj": [0, 4, 7], "min": [0, 3, 7]}


def chord_notes(root: str, quality: str, octave: int) -> list[float]:
    base = NOTES[root]
    return [freq_from_midi(12 * (octave + 1) + base + off) for off in QUALITY[quality]]


def freq_from_midi(midi: int) -> float:
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def build_music_run() -> tuple[array.array, array.array]:
    """Energetic 120 BPM synthwave loop (32 bars)."""
    bpm = 120.0
    bars = 32
    beat = 60.0 / bpm
    bar = beat * 4.0
    step = beat / 4.0
    total = bars * bar
    tail = 2.0
    n = int((total + tail) * SR)
    l = buf(n)
    r = buf(n)

    for b in range(bars):
        t0 = b * bar
        chord_index = (b // 2) % len(PROGRESSIONS)
        root, quality = PROGRESSIONS[chord_index]
        tones = chord_notes(root, quality, 3)
        root_midi = 12 * (3 + 1) + NOTES[root]

        # Pad: one two-bar swell per chord.
        if b % 2 == 0:
            add_pad(l, r, t0, bar * 2.15, tones, amp=0.08, attack=1.5, release=1.9)

        # Bass: driving eighths with an octave lift on the last eighth.
        for e in range(8):
            t = t0 + e * beat * 0.5
            octave_shift = 12 if e == 7 else 0
            add_tone(l, r, t, beat * 0.46, freq_from_midi(root_midi - 24 + octave_shift),
                     amp=0.3, tau=0.14, attack=0.002, shape="saw")
            add_tone(l, r, t, beat * 0.46, freq_from_midi(root_midi - 36 + octave_shift),
                     amp=0.16, tau=0.12, attack=0.002, shape="sine")

        # Arpeggio: sixteenths climbing the chord, panned wide.
        arp = [tones[0], tones[1], tones[2], tones[1] * 2.0,
               tones[2], tones[1] * 2.0, tones[0] * 2.0, tones[1] * 2.0]
        for s in range(16):
            t = t0 + s * step
            f = arp[s % len(arp)] * (2.0 if (s // 8) % 2 == 1 else 1.0)
            pan = -0.55 if (s % 2 == 0) else 0.55
            add_tone(l, r, t, step * 1.6, f, amp=0.11, tau=0.07, attack=0.002,
                     shape="square", pan=pan, haas=0.006 if s % 2 else 0.0)

        # Drums
        for s in (0, 4, 8, 12):
            add_kick(l, r, t0 + s * step, 0.85 if s in (0, 8) else 0.7)
        for s in (4, 12):
            add_snare(l, r, t0 + s * step, 0.4)
        for s in range(0, 16, 2):
            if s % 4 == 2:
                add_hat(l, r, t0 + s * step, 0.14, open_hat=True, pan=0.25)
            else:
                add_hat(l, r, t0 + s * step, 0.1, pan=-0.25)

        # Lead motif on the second and fourth cycle for a build-up.
        if 8 <= b < 16 or 24 <= b:
            motif = [0, 3, 5, 3, 7, 5, 3, 0]
            for i, degree in enumerate(motif):
                t = t0 + i * beat * 0.5
                midi = root_midi + 12 + degree
                add_tone(l, r, t, beat * 0.5, freq_from_midi(midi), amp=0.14, tau=0.16,
                         attack=0.008, shape="tri", pan=0.0, vibrato=0.012)

    # Space + glue
    delay(l, 0.28, 0.35, 0.35)
    delay(r, 0.31, 0.35, 0.35)
    lowpass(l, 12000.0)
    lowpass(r, 12000.0)
    _wrap_tail(l, int(total * SR), int(tail * SR))
    _wrap_tail(r, int(total * SR), int(tail * SR))
    normalize(l, 0.82)
    normalize(r, 0.82)
    return l, r


def build_music_menu() -> tuple[array.array, array.array]:
    """Calmer 100 BPM loop for the title screen (16 bars)."""
    bpm = 100.0
    bars = 16
    beat = 60.0 / bpm
    bar = beat * 4.0
    step = beat / 4.0
    total = bars * bar
    tail = 2.5
    n = int((total + tail) * SR)
    l = buf(n)
    r = buf(n)

    for b in range(bars):
        t0 = b * bar
        root, quality = PROGRESSIONS[((b // 2) + 3) % len(PROGRESSIONS)]
        tones = chord_notes(root, quality, 3)
        root_midi = 12 * (3 + 1) + NOTES[root]

        if b % 2 == 0:
            add_pad(l, r, t0, bar * 2.2, tones, amp=0.115, attack=1.8, release=2.0)
            add_pad(l, r, t0, bar * 2.1, [f * 2.0 for f in tones], amp=0.04, attack=2.2, release=2.0)

        # Sparse bass pulse
        for e in (0, 6):
            add_tone(l, r, t0 + e * beat * 0.5, beat * 0.9,
                     freq_from_midi(root_midi - 24), amp=0.2, tau=0.4, attack=0.01, shape="sine")

        # Gentle eighths arpeggio
        for s in range(0, 16, 2):
            f = tones[(s // 2) % 3] * 2.0
            pan = 0.4 if (s // 2) % 2 else -0.4
            add_tone(l, r, t0 + s * step, step * 1.2, f, amp=0.075, tau=0.12,
                     attack=0.004, shape="tri", pan=pan, haas=0.008)

        add_kick(l, r, t0, 0.5)
        add_hat(l, r, t0 + beat * 2.0, 0.07, open_hat=True, pan=0.3)

    delay(l, 0.36, 0.4, 0.4)
    delay(r, 0.4, 0.4, 0.4)
    lowpass(l, 9000.0)
    lowpass(r, 9000.0)
    _wrap_tail(l, int(total * SR), int(tail * SR))
    _wrap_tail(r, int(total * SR), int(tail * SR))
    normalize(l, 0.7)
    normalize(r, 0.7)
    return l, r


def _wrap_tail(b: array.array, keep: int, tail: int) -> None:
    """Fold the reverb tail back over the start so the loop seams are silent."""
    for i in range(tail):
        if i < keep:
            b[i] += b[keep + i]
    del b[keep:]


# --- Sound effects --------------------------------------------------------

def sfx_coin() -> tuple[array.array, array.array]:
    n = int(0.34 * SR)
    l, r = buf(n), buf(n)
    add_tone(l, r, 0.0, 0.3, 1180.0, 1180.0, 0.5, tau=0.09, shape="sine")
    add_tone(l, r, 0.0, 0.28, 1770.0, 1770.0, 0.3, tau=0.07, shape="sine")
    add_tone(l, r, 0.0, 0.16, 2360.0, 2900.0, 0.18, tau=0.05, shape="tri")
    lowpass(l, 14000.0)
    lowpass(r, 14000.0)
    normalize(l, 0.75)
    normalize(r, 0.75)
    return l, r


def sfx_jump() -> tuple[array.array, array.array]:
    n = int(0.3 * SR)
    l, r = buf(n), buf(n)
    add_tone(l, r, 0.0, 0.26, 330.0, 780.0, 0.45, tau=0.12, attack=0.006, shape="tri")
    add_tone(l, r, 0.0, 0.18, 660.0, 1560.0, 0.12, tau=0.07, shape="sine")
    add_noise(l, r, 0.0, 0.06, 0.06, tau=0.02, colour=0.6)
    normalize(l, 0.7)
    normalize(r, 0.7)
    return l, r


def sfx_land() -> tuple[array.array, array.array]:
    n = int(0.26 * SR)
    l, r = buf(n), buf(n)
    add_tone(l, r, 0.0, 0.22, 150.0, 70.0, 0.5, tau=0.06, shape="sine")
    add_noise(l, r, 0.0, 0.1, 0.22, tau=0.03, colour=0.35)
    lowpass(l, 3000.0)
    lowpass(r, 3000.0)
    normalize(l, 0.6)
    normalize(r, 0.6)
    return l, r


def sfx_slide() -> tuple[array.array, array.array]:
    n = int(0.55 * SR)
    l, r = buf(n), buf(n)
    add_noise(l, r, 0.0, 0.5, 0.4, tau=0.28, colour=0.75)
    add_tone(l, r, 0.0, 0.4, 420.0, 180.0, 0.12, tau=0.2, shape="saw")
    highpass(l, 400.0)
    highpass(r, 400.0)
    lowpass(l, 6000.0)
    lowpass(r, 6000.0)
    normalize(l, 0.62)
    normalize(r, 0.62)
    return l, r


def sfx_crash() -> tuple[array.array, array.array]:
    n = int(1.0 * SR)
    l, r = buf(n), buf(n)
    add_noise(l, r, 0.0, 0.9, 0.55, tau=0.3, colour=0.8)
    add_tone(l, r, 0.0, 0.6, 220.0, 55.0, 0.45, tau=0.22, shape="saw")
    add_tone(l, r, 0.0, 0.4, 110.0, 40.0, 0.4, tau=0.18, shape="square")
    soft_clip(l, 1.8)
    soft_clip(r, 1.8)
    lowpass(l, 8000.0)
    lowpass(r, 8000.0)
    normalize(l, 0.92)
    normalize(r, 0.92)
    return l, r


def sfx_magnet() -> tuple[array.array, array.array]:
    n = int(0.9 * SR)
    l, r = buf(n), buf(n)
    for i, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        add_tone(l, r, i * 0.07, 0.5, f, f * 1.01, 0.32, tau=0.2, attack=0.004,
                 shape="tri", pan=-0.4 + i * 0.26)
    add_tone(l, r, 0.25, 0.5, 392.0, 523.25, 0.12, tau=0.25, shape="sine")
    delay(l, 0.14, 0.3, 0.3)
    delay(r, 0.17, 0.3, 0.3)
    normalize(l, 0.72)
    normalize(r, 0.72)
    return l, r


def sfx_boost() -> tuple[array.array, array.array]:
    n = int(1.0 * SR)
    l, r = buf(n), buf(n)
    add_tone(l, r, 0.0, 0.75, 180.0, 1400.0, 0.4, tau=0.4, attack=0.02, shape="saw")
    add_noise(l, r, 0.0, 0.7, 0.2, tau=0.4, colour=1.0)
    for i, f in enumerate([880.0, 1108.7, 1318.5]):
        add_tone(l, r, 0.18 + i * 0.09, 0.45, f, f, 0.2, tau=0.18, shape="sine",
                 pan=-0.5 + i * 0.5)
    highpass(l, 180.0)
    highpass(r, 180.0)
    normalize(l, 0.72)
    normalize(r, 0.72)
    return l, r


def sfx_click() -> tuple[array.array, array.array]:
    n = int(0.12 * SR)
    l, r = buf(n), buf(n)
    add_tone(l, r, 0.0, 0.09, 920.0, 620.0, 0.4, tau=0.028, shape="square")
    add_noise(l, r, 0.0, 0.05, 0.14, tau=0.012, colour=0.9)
    lowpass(l, 9000.0)
    lowpass(r, 9000.0)
    normalize(l, 0.5)
    normalize(r, 0.5)
    return l, r


def sfx_hover() -> tuple[array.array, array.array]:
    n = int(0.09 * SR)
    l, r = buf(n), buf(n)
    add_tone(l, r, 0.0, 0.06, 1420.0, 1500.0, 0.22, tau=0.018, shape="sine")
    normalize(l, 0.3)
    normalize(r, 0.3)
    return l, r


def sfx_record() -> tuple[array.array, array.array]:
    n = int(1.6 * SR)
    l, r = buf(n), buf(n)
    melody = [(523.25, 0.0), (659.25, 0.14), (783.99, 0.28), (1046.5, 0.44)]
    for f, t in melody:
        add_tone(l, r, t, 0.7, f, f, 0.32, tau=0.3, attack=0.006, shape="tri")
        add_tone(l, r, t, 0.7, f * 2.0, f * 2.0, 0.12, tau=0.2, shape="sine")
    for f in [523.25, 659.25, 783.99]:
        add_tone(l, r, 0.6, 0.9, f, f, 0.18, tau=0.5, attack=0.05, shape="saw")
        add_tone(l, r, 0.6, 0.9, f * 1.005, f * 1.005, 0.18, tau=0.5, attack=0.05, shape="saw")
    delay(l, 0.2, 0.32, 0.3)
    delay(r, 0.23, 0.32, 0.3)
    normalize(l, 0.8)
    normalize(r, 0.8)
    return l, r


SFX_BUILDERS = {
    "sfx_coin": sfx_coin,
    "sfx_jump": sfx_jump,
    "sfx_land": sfx_land,
    "sfx_slide": sfx_slide,
    "sfx_crash": sfx_crash,
    "sfx_magnet": sfx_magnet,
    "sfx_boost": sfx_boost,
    "sfx_click": sfx_click,
    "sfx_hover": sfx_hover,
    "sfx_record": sfx_record,
}


# --- Encoding -------------------------------------------------------------

def write_wav(path: str, l: array.array, r: array.array, gain: float = 1.0) -> None:
    n = len(l)
    data = array.array("h", bytes(4 * n))
    for i in range(n):
        a = max(-1.0, min(1.0, l[i] * gain))
        b = max(-1.0, min(1.0, r[i] * gain))
        data[2 * i] = int(a * 32767)
        data[2 * i + 1] = int(b * 32767)
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def encode(wav_path: str, ogg_path: str, quality: float) -> bool:
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg is None:
        return False
    cmd = [ffmpeg, "-y", "-loglevel", "error", "-i", wav_path,
           "-c:a", "libvorbis", "-q:a", str(quality), ogg_path]
    try:
        subprocess.run(cmd, check=True)
    except subprocess.CalledProcessError:
        return False
    return os.path.exists(ogg_path)


def main() -> int:
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
    os.makedirs(out_dir, exist_ok=True)
    tmp = os.path.join(out_dir, "_tmp.wav")

    jobs = [(name, fn, 6.0) for name, fn in SFX_BUILDERS.items()]
    jobs.append(("music_run", build_music_run, 5.0))
    jobs.append(("music_menu", build_music_menu, 4.0))

    for name, builder, quality in jobs:
        print(f"  synthesising {name} ...", flush=True)
        l, r = builder()
        write_wav(tmp, l, r, gain=0.95)
        target = os.path.join(out_dir, name + ".ogg")
        if encode(tmp, target, quality):
            size = os.path.getsize(target)
            print(f"    -> {name}.ogg  ({size / 1024.0:.1f} KiB, {len(l) / SR:.2f}s)")
        else:
            fallback = os.path.join(out_dir, name + ".wav")
            shutil.move(tmp, fallback)
            print(f"    -> ffmpeg unavailable/failed, kept {name}.wav")
    if os.path.exists(tmp):
        os.remove(tmp)
    print("done")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
