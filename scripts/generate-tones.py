#!/usr/bin/env python3
"""
Generate original alarm tones for Clock TOEIC (AlarmKit & AVAudioPlayer preview).

Outputs (Mono, 44.1 kHz, 16-bit Linear PCM WAV, seamless loop, -1.5 dBFS peak):
  - ClockTOEIC/Resources/Dawn.wav   (8.0s — warm marimba/tine sunrise arpeggio)
  - ClockTOEIC/Resources/Bells.wav  (6.0s — twin-bell brass alarm clock rings)
  - ClockTOEIC/Resources/Pulse.wav  (6.4s — crisp modern digital chrono-pulse)
"""

from __future__ import annotations

import array
import math
import pathlib
import random
import struct
import wave

SR = 44_100
TWO_PI = 2.0 * math.pi
PEAK_TARGET = 10.0 ** (-1.5 / 20.0)  # -1.5 dBFS (~0.8414)


def note_hz(midi: float) -> float:
    return 440.0 * (2.0 ** ((midi - 69.0) / 12.0))


def add_marimba_note(
    buf: array.array,
    onset_sec: float,
    midi: float,
    amp: float,
    dur_sec: float = 1.35,
    shimmer: bool = False,
) -> None:
    """Warm wooden marimba + electric-piano tine voice for Dawn."""
    n_total = len(buf)
    i0 = int(round(onset_sec * SR))
    if i0 >= n_total:
        return
    n_len = min(int(round(dur_sec * SR)), n_total - i0)
    f0 = note_hz(midi)

    # Partials: (freq_ratio, relative_amp, decay_tau_sec)
    partials = [
        (1.00, 1.00, 0.58),
        (2.00, 0.42, 0.38),  # 2nd harmonic aids iPhone speaker projection
        (3.00, 0.15, 0.22),
        (3.98, 0.34, 0.032),  # Wooden mallet strike mode (~4:1 marimba bar)
    ]
    if shimmer:
        partials.append((6.00, 0.075, 0.14))

    active = [(f0 * r, a, tau) for (r, a, tau) in partials if f0 * r < 14_000.0]
    attack_samples = max(1, int(0.0028 * SR))  # 2.8 ms click-free mallet attack
    tail_fade = max(1, int(0.025 * SR))

    for k in range(n_len):
        t = k / SR
        if k < attack_samples:
            env_a = 0.5 * (1.0 - math.cos(math.pi * k / attack_samples))
        else:
            env_a = 1.0
        if k > n_len - tail_fade:
            env_a *= (n_len - k) / tail_fade

        s = 0.0
        for freq, p_amp, tau in active:
            s += p_amp * math.exp(-t / tau) * math.sin(TWO_PI * freq * t)
        buf[i0 + k] += amp * env_a * s


def add_warm_pad_chord(
    buf: array.array,
    onset_sec: float,
    midis: list[float],
    amp: float,
    dur_sec: float,
) -> None:
    """Gentle sunrise harmonic bed in audible mid register (290–900 Hz)."""
    n_total = len(buf)
    i0 = int(round(onset_sec * SR))
    if i0 >= n_total:
        return
    n_len = min(int(round(dur_sec * SR)), n_total - i0)
    attack = max(1, int(0.18 * SR))
    release = max(1, int(0.38 * SR))
    freqs = [note_hz(m) for m in midis]

    for k in range(n_len):
        t = k / SR
        if k < attack:
            env = 0.5 * (1.0 - math.cos(math.pi * k / attack))
        elif k > n_len - release:
            rem = (n_len - k) / release
            env = 0.5 * (1.0 - math.cos(math.pi * rem))
        else:
            env = 1.0

        s = 0.0
        for f in freqs:
            s += math.sin(TWO_PI * f * t) + 0.35 * math.sin(TWO_PI * 2.0 * f * t)
        buf[i0 + k] += (amp / max(1, len(freqs))) * env * s


def apply_early_reflections(
    buf: array.array,
    taps: list[tuple[float, float]],
) -> array.array:
    """Short prime-spaced acoustic reflections with gentle low-pass warmth."""
    n = len(buf)
    out = array.array("d", buf)
    for delay_sec, gain in taps:
        d = int(round(delay_sec * SR))
        lp = 0.0
        for i in range(d, n):
            lp = 0.55 * buf[i - d] + 0.45 * lp
            out[i] += gain * lp
    return out


def build_dawn() -> tuple[array.array, float]:
    """
    Dawn.wav ('Bình minh') — 8.0s (4 bars @ 120 BPM).
    Uplifting D-major-add9 marimba & tine sunrise arpeggio.
    """
    loop_sec = 8.0
    total_samples = int(round(loop_sec * 2 * SR))
    buf = array.array("d", [0.0]) * total_samples

    # 120 BPM -> quarter = 0.5s, eighth = 0.25s, bar = 2.0s
    # Notes: (beat_offset_in_loop_sec, midi, velocity, shimmer)
    phrase = [
        # Bar 1: Dmaj9 ascending sunrise
        (0.00, 74, 0.78, False),  # D5
        (0.25, 78, 0.74, False),  # F#5
        (0.50, 81, 0.84, True),   # A5
        (0.75, 76, 0.70, False),  # E5
        (1.00, 78, 0.80, False),  # F#5
        (1.25, 81, 0.86, False),  # A5
        (1.50, 86, 0.96, True),   # D6
        # Bar 2: Gmaj9 warm lift
        (2.00, 71, 0.84, False),  # B4
        (2.25, 74, 0.80, False),  # D5
        (2.50, 79, 0.90, True),   # G5
        (2.75, 81, 0.82, False),  # A5
        (3.00, 83, 0.94, True),   # B5
        (3.25, 81, 0.80, False),  # A5
        (3.50, 79, 0.88, False),  # G5
        # Bar 3: Bm7 -> F#m11 bright climb
        (4.00, 74, 0.86, False),  # D5
        (4.25, 78, 0.84, False),  # F#5
        (4.50, 81, 0.92, True),   # A5
        (4.75, 83, 0.88, False),  # B5
        (5.00, 86, 0.98, True),   # D6
        (5.25, 85, 0.86, False),  # C#6
        (5.50, 81, 0.88, False),  # A5
        # Bar 4: Asus4 -> Aadd9 -> bright D6 beacon & natural breath into beat 1
        (6.00, 76, 0.88, False),  # E5
        (6.25, 81, 0.90, False),  # A5
        (6.50, 83, 0.94, True),   # B5
        (6.75, 85, 0.92, False),  # C#6
        (7.00, 86, 1.04, True),   # D6
        (7.00, 74, 0.56, False),  # D5 octave anchor
    ]

    chords = [
        (0.00, [62, 69], 0.20, 1.85),  # D4, A4
        (2.00, [67, 74], 0.20, 1.85),  # G4, D5
        (4.00, [66, 71], 0.20, 1.85),  # F#4, B4
        (6.00, [69, 76], 0.21, 1.75),  # A4, E5
    ]

    for cycle in range(2):
        base = cycle * loop_sec
        for t0, midi, vel, shim in phrase:
            add_marimba_note(buf, base + t0, midi, vel * 0.55, dur_sec=1.35, shimmer=shim)
        for t0, midis, amp, dur in chords:
            add_warm_pad_chord(buf, base + t0, midis, amp, dur)

    buf = apply_early_reflections(buf, [(0.037, 0.22), (0.067, 0.14), (0.113, 0.08)])
    return buf, loop_sec


def add_bell_strike(
    buf: array.array,
    onset_sec: float,
    f0: float,
    amp: float,
    ring_sec: float,
) -> None:
    """Modal brass dome bell strike with metallic clapper transient."""
    n_total = len(buf)
    i0 = int(round(onset_sec * SR))
    if i0 >= n_total:
        return
    n_len = min(int(round(ring_sec * SR)), n_total - i0)

    # Modal ratios characteristic of cast brass alarm bells
    modes = [
        (1.000, 1.00, 0.34),
        (2.000, 0.56, 0.24),
        (2.756, 0.44, 0.14),
        (4.060, 0.30, 0.075),
        (5.380, 0.18, 0.040),
        (6.710, 0.10, 0.022),
    ]
    active = [(f0 * r, a, tau) for (r, a, tau) in modes if f0 * r < 14_500.0]
    attack_samples = max(1, int(0.0012 * SR))  # Crisp 1.2 ms metal hammer impact
    tail_fade = max(1, int(0.018 * SR))

    for k in range(n_len):
        t = k / SR
        env_a = (k / attack_samples) if k < attack_samples else 1.0
        if k > n_len - tail_fade:
            env_a *= (n_len - k) / tail_fade

        s = 0.0
        for freq, m_amp, tau in active:
            s += m_amp * math.exp(-t / tau) * math.sin(TWO_PI * freq * t)
        buf[i0 + k] += amp * env_a * s


def build_bells() -> tuple[array.array, float]:
    """
    Bells.wav ('Tiếng chuông') — 6.0s (3 twin-bell double-burst cycles x 2.0s).
    Authentic dual-dome brass bedside alarm clock (A5 + D6 twin bells).
    """
    loop_sec = 6.0
    total_samples = int(round(loop_sec * 2 * SR))
    buf = array.array("d", [0.0]) * total_samples

    bell_low = note_hz(81)   # A5 (880.00 Hz)
    bell_high = note_hz(86)  # D6 (1174.66 Hz)
    bell_top = note_hz(90)   # F#6 (1479.98 Hz) accent on 3rd cycle
    step = 0.032             # ~15.6 Hz alternating mechanical hammer

    for cycle in range(2):
        base = cycle * loop_sec
        for bar in range(3):
            bar_t = base + bar * 2.0
            bar_gain = 0.92 + 0.05 * bar  # Slight escalation across the 3 rings

            # Burst 1: 0.00s .. 0.51s (16 alternating hammer strikes)
            for idx in range(16):
                f = bell_low if (idx % 2 == 0) else bell_high
                vel = 0.34 * bar_gain * (1.12 if idx in (0, 15) else 0.92)
                ring = 0.38 if idx == 15 else 0.16
                add_bell_strike(buf, bar_t + idx * step, f, vel, ring_sec=ring)

            # Burst 2: 0.72s .. 1.26s (18 alternating hammer strikes + open ring)
            for idx in range(18):
                f = bell_high if (idx % 2 == 0) else bell_low
                is_last = idx == 17
                vel = 0.36 * bar_gain * (1.22 if is_last else 0.95)
                ring = 0.68 if is_last else 0.16
                add_bell_strike(buf, bar_t + 0.72 + idx * step, f, vel, ring_sec=ring)

            # Final open resonance chord at end of Burst 2
            end_t = bar_t + 0.72 + 17 * step
            add_bell_strike(buf, end_t, bell_low, 0.32 * bar_gain, ring_sec=0.70)
            if bar == 2:
                add_bell_strike(buf, end_t, bell_top, 0.24 * bar_gain, ring_sec=0.66)

    buf = apply_early_reflections(buf, [(0.023, 0.16), (0.051, 0.10)])
    return buf, loop_sec


def add_digital_pulse(
    buf: array.array,
    onset_sec: float,
    midi: float,
    amp: float,
    gate_sec: float = 0.092,
    release_sec: float = 0.045,
) -> None:
    """Punchy band-limited modern bedside chrono-alarm pulse."""
    n_total = len(buf)
    i0 = int(round(onset_sec * SR))
    if i0 >= n_total:
        return
    dur_sec = gate_sec + release_sec
    n_len = min(int(round(dur_sec * SR)), n_total - i0)
    f0 = note_hz(midi)

    attack_samples = max(1, int(0.0035 * SR))  # 3.5 ms crisp click-free onset
    gate_samples = int(round(gate_sec * SR))

    for k in range(n_len):
        t = k / SR
        if k < attack_samples:
            env = 0.5 * (1.0 - math.cos(math.pi * k / attack_samples))
        elif k <= gate_samples:
            env = 1.0 - 0.12 * ((k - attack_samples) / max(1, gate_samples - attack_samples))
        else:
            rel_t = (k - gate_samples) / SR
            env = 0.88 * math.exp(-rel_t / 0.011)

        # Transient brightness burst in the first 16 ms makes every pulse unmistakable
        bite = math.exp(-t / 0.016)
        s = (
            0.34 * math.sin(TWO_PI * (0.5 * f0) * t)
            + 1.00 * math.sin(TWO_PI * f0 * t)
            + (0.44 + 0.18 * bite) * math.sin(TWO_PI * (2.0 * f0) * t)
            + (0.28 + 0.22 * bite) * math.sin(TWO_PI * (3.0 * f0) * t)
        )
        if 4.0 * f0 < 14_000.0:
            s += (0.11 + 0.14 * bite) * math.sin(TWO_PI * (4.0 * f0) * t)
        if 5.0 * f0 < 14_000.0:
            s += (0.07 + 0.10 * bite) * math.sin(TWO_PI * (5.0 * f0) * t)

        buf[i0 + k] += amp * env * s


def build_pulse() -> tuple[array.array, float]:
    """
    Pulse.wav ('Nhịp đập') — 6.4s (4 groups x 1.6s @ 150 BPM).
    Crisp 4-pulse digital chrono bursts + syncopated heartbeat pulse & octave lock.
    """
    loop_sec = 6.4
    total_samples = int(round(loop_sec * 2 * SR))
    buf = array.array("d", [0.0]) * total_samples

    groups = [
        # Group 1 (0.00s): A5 A5 A5 C6
        (0.00, [(0.00, 81, 0.72), (0.15, 81, 0.72), (0.30, 81, 0.74), (0.45, 84, 0.84)]),
        # Group 2 (1.60s): A5 A5 C6 D6
        (1.60, [(0.00, 81, 0.74), (0.15, 81, 0.76), (0.30, 84, 0.82), (0.45, 86, 0.90)]),
        # Group 3 (3.20s): A5 C6 D6 E6
        (3.20, [(0.00, 81, 0.78), (0.15, 84, 0.82), (0.30, 86, 0.88), (0.45, 88, 0.95)]),
        # Group 4 (4.80s): C6 D6 E6 + double wake beacon A6
        (4.80, [(0.00, 84, 0.84), (0.15, 86, 0.88), (0.30, 88, 0.94)]),
    ]

    for cycle in range(2):
        base = cycle * loop_sec
        for g_idx, (g_start, pulses) in enumerate(groups):
            for dt, midi, vel in pulses:
                add_digital_pulse(buf, base + g_start + dt, midi, vel * 0.55)

            if g_idx < 3:
                # Subtle two-beat 'heartbeat' pulse ('lub-dub') in the mid-bar gap
                hb_t = base + g_start + 0.96
                add_digital_pulse(buf, hb_t, 76, 0.20, gate_sec=0.065, release_sec=0.040)
                add_digital_pulse(buf, hb_t + 0.15, 81, 0.27, gate_sec=0.075, release_sec=0.045)
            else:
                # Group 4 climax: two crisp octave-locked wake beacons at +0.52s and +0.76s
                for accent_dt, gain in ((0.52, 0.60), (0.76, 0.66)):
                    t_acc = base + g_start + accent_dt
                    add_digital_pulse(buf, t_acc, 93, gain * 0.72, gate_sec=0.135, release_sec=0.075)
                    add_digital_pulse(buf, t_acc, 81, gain * 0.52, gate_sec=0.135, release_sec=0.075)

    buf = apply_early_reflections(buf, [(0.075, 0.15), (0.150, 0.07)])
    return buf, loop_sec


def master_and_write_wav(
    two_cycle_buf: array.array,
    loop_sec: float,
    out_path: pathlib.Path,
    drive: float = 1.25,
) -> dict[str, float | int]:
    """
    Extract cycle 2 (seamless periodic wrap), remove DC offset, apply 6 ms micro-declick,
    soft-knee saturate, normalize to -1.5 dBFS, and write 44.1 kHz 16-bit mono PCM WAV.
    """
    n = int(round(loop_sec * SR))
    loop = array.array("d", two_cycle_buf[n : 2 * n])

    # Remove DC offset
    mean = sum(loop) / n
    for i in range(n):
        loop[i] -= mean

    # Soft-knee mastering saturation for strong RMS loudness without harshness
    peak_raw = max(abs(x) for x in loop) or 1.0
    norm_scale = 1.0 / peak_raw
    denom = math.tanh(drive)
    for i in range(n):
        loop[i] = math.tanh(loop[i] * norm_scale * drive) / denom

    # 6 ms half-cosine micro-declick at loop seam (guarantees sample[0] == sample[-1] == 0)
    fade = max(1, int(round(0.006 * SR)))
    for k in range(fade):
        w = 0.5 * (1.0 - math.cos(math.pi * k / fade))
        loop[k] *= w
        loop[n - 1 - k] *= w

    # Strict peak normalization to -1.5 dBFS
    peak_post = max(abs(x) for x in loop) or 1.0
    gain = PEAK_TARGET / peak_post
    rng = random.Random(20261223)

    pcm = array.array("h", [0]) * n
    max_abs_int = 0
    sum_sq = 0.0
    clipped = 0

    for i in range(n):
        val = loop[i] * gain
        sum_sq += val * val
        # Deterministic TPDF dither (±0.5 LSB)
        dither = (rng.random() - rng.random()) * 0.5
        q = int(round(val * 32767.0 + dither))
        if q >= 32767 or q <= -32768:
            clipped += 1
            q = max(-32767, min(32767, q))
        if abs(q) > max_abs_int:
            max_abs_int = abs(q)
        pcm[i] = q

    out_path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(out_path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        # Ensure little-endian 16-bit PCM bytes
        raw_bytes = struct.pack(f"<{n}h", *pcm)
        wf.writeframes(raw_bytes)

    rms = math.sqrt(sum_sq / n)
    peak_db = 20.0 * math.log10(max_abs_int / 32767.0)
    rms_db = 20.0 * math.log10(max(rms, 1e-12))
    return {
        "samples": n,
        "seconds": round(n / SR, 3),
        "bytes": out_path.stat().st_size,
        "max_pcm": max_abs_int,
        "peak_dbfs": round(peak_db, 2),
        "rms_dbfs": round(rms_db, 2),
        "clipped": clipped,
        "first_sample": pcm[0],
        "last_sample": pcm[-1],
    }


def main() -> None:
    root = pathlib.Path(__file__).resolve().parent.parent
    res_dir = root / "ClockTOEIC" / "Resources"

    specs = [
        ("Dawn.wav", build_dawn, 1.22),
        ("Bells.wav", build_bells, 1.35),
        ("Pulse.wav", build_pulse, 1.30),
    ]

    for filename, builder, drive in specs:
        buf, loop_sec = builder()
        stats = master_and_write_wav(buf, loop_sec, res_dir / filename, drive=drive)
        print(f"{filename}: {stats}")


if __name__ == "__main__":
    main()
