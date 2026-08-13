#!/usr/bin/env python3
"""
Gera o placeholder Resources/kin-kon.wav.

Dois toques de sino descendentes (G5 -> C5), sintetizados com parciais
inarmonicos e decaimento exponencial. PCM 16 bits, mono, 44100 Hz -- o formato
mais simples possivel para o AVAudioPlayer do iOS 10.3.3, sem depender de
codecs.
"""
import math
import struct
import sys

SR = 44100
BITS = 16
CHANNELS = 1

# Parciais tipicos de sino: fundamental + harmonicos levemente desafinados.
# (multiplicador de frequencia, amplitude, fator de decaimento)
PARTIALS = [
    (1.00, 1.00, 1.0),
    (2.00, 0.45, 1.6),
    (2.76, 0.22, 2.3),
    (4.07, 0.12, 3.2),
    (5.43, 0.06, 4.2),
]

# (frequencia Hz, instante de inicio s, duracao s, ganho)
TONES = [
    (783.99, 0.00, 1.05, 1.00),   # G5  -> "KIN"
    (523.25, 0.58, 1.15, 0.95),   # C5  -> "KON"
]

TOTAL = 1.85
ATTACK = 0.004  # 4 ms, evita clique no inicio


def render():
    n = int(SR * TOTAL)
    buf = [0.0] * n
    for freq, start, dur, gain in TONES:
        i0 = int(start * SR)
        i1 = min(n, i0 + int(dur * SR))
        for i in range(i0, i1):
            t = (i - i0) / SR
            env = math.exp(-3.2 * t / dur)
            if t < ATTACK:
                env *= t / ATTACK
            s = 0.0
            for mult, amp, decay in PARTIALS:
                s += amp * math.exp(-3.2 * decay * t / dur) * math.sin(2 * math.pi * freq * mult * t)
            buf[i] += gain * env * s
    return buf


def normalize(buf, peak=0.89):
    hi = max(abs(v) for v in buf) or 1.0
    k = peak / hi
    return [v * k for v in buf]


def write_wav(path, buf):
    frames = b"".join(
        struct.pack("<h", max(-32768, min(32767, int(round(v * 32767)))))
        for v in buf
    )
    byte_rate = SR * CHANNELS * BITS // 8
    block_align = CHANNELS * BITS // 8
    fmt_chunk = struct.pack("<4sIHHIIHH", b"fmt ", 16, 1, CHANNELS, SR,
                            byte_rate, block_align, BITS)
    data_chunk = struct.pack("<4sI", b"data", len(frames)) + frames
    riff_size = 4 + len(fmt_chunk) + len(data_chunk)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sI4s", b"RIFF", riff_size, b"WAVE"))
        f.write(fmt_chunk)
        f.write(data_chunk)
    return 8 + riff_size


if __name__ == "__main__":
    out = sys.argv[1]
    size = write_wav(out, normalize(render()))
    print(f"{out}: {size} bytes, {TOTAL:.2f}s, {SR} Hz, {BITS}-bit mono PCM")
