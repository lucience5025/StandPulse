#!/usr/bin/env python3
"""Generate crisp, pleasant WAV chimes for StandPulse Watch and iOS targets."""

import math
import os
import struct
import wave

SAMPLE_RATE = 44100


def synthesize_tone_sequence(notes, total_duration_sec):
    """Synthesize a smooth sequence of harmonic chimes with exponential decay."""
    num_samples = int(SAMPLE_RATE * total_duration_sec)
    buffer = [0.0] * num_samples

    for start_sec, freq, note_dur, gain in notes:
        start_idx = int(start_sec * SAMPLE_RATE)
        note_samples = int(note_dur * SAMPLE_RATE)
        attack_samples = max(1, int(0.012 * SAMPLE_RATE))

        for i in range(note_samples):
            idx = start_idx + i
            if idx >= num_samples:
                break
            t = i / SAMPLE_RATE
            attack = min(1.0, i / attack_samples)
            decay = math.exp(-4.2 * (t / max(0.05, note_dur)))
            env = attack * decay

            # Fundamental + gentle 2nd & 3rd partials for warm bell/chime character
            val = (
                0.78 * math.sin(2.0 * math.pi * freq * t)
                + 0.16 * math.sin(2.0 * math.pi * (2.0 * freq) * t)
                + 0.06 * math.sin(2.0 * math.pi * (3.0 * freq) * t)
            )
            buffer[idx] += gain * env * val

    # Soft peak normalization to avoid clipping
    peak = max((abs(x) for x in buffer), default=1.0)
    if peak > 0.9:
        scale = 0.9 / peak
        buffer = [x * scale for x in buffer]

    return buffer


def write_wav(path, samples):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for sample in samples:
            clamped = max(-1.0, min(1.0, sample))
            frames.extend(struct.pack("<h", int(clamped * 32767)))
        wf.writeframes(bytes(frames))


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    watch_res = os.path.join(root, "StandPulseWatch", "Resources")
    ios_res = os.path.join(root, "StandPulseiOS", "Resources")

    # Warm ascending two-tone reminder chime: E5 (659.25 Hz) -> A5 (880.0 Hz)
    reminder_samples = synthesize_tone_sequence(
        [
            (0.00, 659.25, 0.45, 0.55),
            (0.18, 880.00, 0.72, 0.65),
        ],
        total_duration_sec=0.95,
    )

    # Celebratory three-tone completion chime: C5 (523.25) -> E5 (659.25) -> G5 (783.99) -> C6 (1046.5)
    complete_samples = synthesize_tone_sequence(
        [
            (0.00, 523.25, 0.40, 0.45),
            (0.15, 659.25, 0.45, 0.50),
            (0.30, 783.99, 0.55, 0.55),
            (0.45, 1046.50, 0.75, 0.50),
        ],
        total_duration_sec=1.25,
    )

    for folder in (watch_res, ios_res):
        write_wav(os.path.join(folder, "stand_reminder.wav"), reminder_samples)
        write_wav(os.path.join(folder, "stand_complete.wav"), complete_samples)

    print("Generated alert WAV chimes in Watch and iOS Resources.")


if __name__ == "__main__":
    main()
