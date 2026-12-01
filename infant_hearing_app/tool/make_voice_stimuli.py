"""Makes the 3-second BOA voice stimuli: assets/audio/boa_voice_{45,70,90}db.wav

The voice ("bah bah bah, bah bah bah") is the speech stimulus played when the
infant does not react to the warble tone at a level. The three files have
exactly the same level steps as the tone files (tool/generate_tones.js):

    90 dB = loudest clean level, 70 dB = 20 dB quieter, 45 dB = 45 dB quieter.

Like the tones, these are RELATIVE levels. Measure both the tone and the voice
with a sound level meter at the infant's ear distance before clinical use.

Usage (from infant_hearing_app/):
    python tool/make_voice_stimuli.py                  # Windows female voice (Zira)
    python tool/make_voice_stimuli.py --input my.wav   # a real recording instead

A real recording (e.g. a health worker saying "ba ba ba" calmly) can be any
16-bit PCM WAV; it is converted to 44.1 kHz mono, trimmed, fitted into 3 s,
evened out and level-stepped the same way.
"""
import argparse
import math
import os
import struct
import subprocess
import sys
import tempfile
import wave

RATE = 44100
DURATION_S = 3.0
LEAD_S = 0.05            # speech starts almost at once: detection is timed from onset
FADE_S = 0.01            # 10 ms fade in / out, like the tones
PEAK_90_DBFS = -1.0      # loudest file: 1 dB below full scale (no clipping)
STEPS_DB = {90: 0.0, 70: -20.0, 45: -45.0}
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")

SSML = (
    '<speak version="1.0" xmlns="http://www.w3.org/2001/10/synthesis" xml:lang="en-US">'
    '<prosody rate="{rate}%" pitch="+15%">bah bah bah<break time="{gap}ms"/>bah bah bah</prosody>'
    "</speak>"
)


def read_wav(path):
    with wave.open(path, "rb") as w:
        ch, sw, sr, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
        if sw != 2:
            sys.exit(f"{path}: only 16-bit PCM WAV is supported")
        raw = w.readframes(n)
    data = struct.unpack("<%dh" % (len(raw) // 2), raw)
    mono = [sum(data[i:i + ch]) / ch / 32768.0 for i in range(0, len(data), ch)]
    if sr != RATE:  # linear resampling
        ratio = sr / RATE
        out_n = int(len(mono) / ratio)
        mono = [
            mono[int(i * ratio)] + (mono[min(int(i * ratio) + 1, len(mono) - 1)] - mono[int(i * ratio)]) * (i * ratio - int(i * ratio))
            for i in range(out_n)
        ]
    return mono


def write_wav(path, samples):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", max(-32768, min(32767, round(s * 32767)))) for s in samples))


def trim(samples, threshold_db=-45.0):
    thr = 10 ** (threshold_db / 20)
    idx = [i for i, s in enumerate(samples) if abs(s) > thr]
    if not idx:
        sys.exit("no speech found in the recording")
    return samples[max(0, idx[0] - int(0.01 * RATE)): idx[-1] + int(0.03 * RATE)]


def tts(rate, gap_ms):
    """Renders the syllables with the Windows female voice (offline)."""
    out = os.path.join(tempfile.mkdtemp(), "voice.wav")
    ssml = SSML.format(rate=rate, gap=gap_ms)
    ps = (
        "Add-Type -AssemblyName System.Speech;"
        "$s = New-Object System.Speech.Synthesis.SpeechSynthesizer;"
        "$v = $s.GetInstalledVoices() | Where-Object { $_.VoiceInfo.Gender -eq 'Female' } | Select-Object -First 1;"
        "if ($v) { $s.SelectVoice($v.VoiceInfo.Name) };"
        "$f = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo("
        f"{RATE}, [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen, [System.Speech.AudioFormat.AudioChannel]::Mono);"
        f"$s.SetOutputToWaveFile('{out}', $f);"
        f"$s.SpeakSsml('{ssml}');"
        "$s.Dispose()"
    )
    subprocess.run(["powershell", "-NoProfile", "-Command", ps], check=True)
    return trim(read_wav(out))


def even_out(samples, threshold_db=-24.0, ratio=4.0, attack_ms=3, release_ms=40):
    """Compressor (threshold relative to the loudest peak): speech peaks are
    much higher than its average, so without this the loudest voice would be
    far quieter than the loudest tone."""
    peak = max(abs(x) for x in samples) or 1.0
    samples = [x / peak for x in samples]
    thr = 10 ** (threshold_db / 20)
    a = math.exp(-1 / (RATE * attack_ms / 1000))
    r = math.exp(-1 / (RATE * release_ms / 1000))
    env = 0.0
    out = []
    for s in samples:
        x = abs(s)
        env = a * env + (1 - a) * x if x > env else r * env + (1 - r) * x
        gain = 1.0
        if env > thr:
            gain = (thr * (env / thr) ** (1 / ratio)) / env
        out.append(s * gain)
    return out


def limit(samples, ceiling, hold_ms=3.0):
    """Look-ahead peak limiter: turns the sound down just around short peaks
    (the "b" bursts) so they never exceed [ceiling], leaving the rest alone."""
    from collections import deque
    n = len(samples)
    need = [min(1.0, ceiling / abs(x)) if abs(x) > 1e-12 else 1.0 for x in samples]
    h = max(1, int(RATE * hold_ms / 1000))
    gain = [1.0] * n
    dq = deque()
    for i in range(n + h):
        if i < n:
            while dq and need[dq[-1]] >= need[i]:
                dq.pop()
            dq.append(i)
        c = i - h
        if c >= 0:
            while dq[0] < c - h:
                dq.popleft()
            gain[c] = need[dq[0]]
    # Smooth the gain a little (moving average over [win] samples, counting
    # samples before the start as 1.0), but never above what each sample needs.
    out, total, win = [], float(h), h  # running sum of the last [win] gains
    for i in range(n):
        total += gain[i] - (gain[i - win] if i >= win else 1.0)
        out.append(samples[i] * min(need[i], total / win))
    return out


def louder(samples, target_db=-10.0, max_boost_db=8.0, ceiling_dbfs=PEAK_90_DBFS):
    """Raises the spoken parts towards [target_db] (a steady tone at the loudest
    level is about -3 dBFS) with the limiter keeping every peak below the ceiling."""
    ceiling = 10 ** (ceiling_dbfs / 20)
    peak = max(abs(x) for x in samples)
    base = [x * ceiling / peak for x in samples]
    best = base
    for boost in range(1, int(max_boost_db) + 1):
        cand = limit([x * 10 ** (boost / 20) for x in base], ceiling)
        best = cand
        if rms_db(cand, active_only=True) >= target_db:
            break
    return best


def fit(samples):
    n = int(DURATION_S * RATE)
    lead = [0.0] * int(LEAD_S * RATE)
    body = (lead + samples)[:n]
    body += [0.0] * (n - len(body))
    fade = int(FADE_S * RATE)
    for i in range(fade):
        body[i] *= i / fade
        body[n - 1 - i] *= i / fade
    return body


def rms_db(samples, active_only=False):
    """RMS in dBFS; with [active_only], over the spoken parts only (50 ms
    windows within 20 dB of the loudest one), comparable with a steady tone."""
    if not active_only:
        return 20 * math.log10(math.sqrt(sum(x * x for x in samples) / len(samples)) or 1e-12)
    win = int(0.05 * RATE)
    levels = [
        math.sqrt(sum(x * x for x in samples[i:i + win]) / win)
        for i in range(0, len(samples) - win, win)
    ]
    top = max(levels)
    spoken = [v for v in levels if v > top / 10]
    return 20 * math.log10(math.sqrt(sum(v * v for v in spoken) / len(spoken)) or 1e-12)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--input", help="a recording to use instead of the computer voice")
    args = ap.parse_args()

    room = DURATION_S - LEAD_S - 0.10  # keep ~0.1 s of silence at the end
    if args.input:
        speech = trim(read_wav(args.input))
        if len(speech) / RATE > room:
            sys.exit(f"recording is {len(speech) / RATE:.2f} s of speech; it must fit in {room:.2f} s")
    else:
        # The slowest, calmest version that still fits fills the 3 seconds best.
        best = None
        for rate in (-40, -30, -20, -10, 0):
            for gap in (700, 500, 350):
                cand = tts(rate, gap)
                dur = len(cand) / RATE
                if dur <= room and (best is None or dur > best[0]):
                    best = (dur, cand, rate, gap)
        if best is None:
            sys.exit("could not fit the voice into 3 s")
        dur, speech, rate, gap = best
        print(f"computer voice: rate {rate}%, pause {gap} ms, speech {dur:.2f} s")

    loudest = fit(louder(even_out(speech)))

    os.makedirs(OUT_DIR, exist_ok=True)
    for level, step in STEPS_DB.items():
        gain = 10 ** (step / 20)
        samples = [x * gain for x in loudest]
        path = os.path.join(OUT_DIR, f"boa_voice_{level}db.wav")
        write_wav(path, samples)
        pk = 20 * math.log10(max(abs(x) for x in samples))
        print(f"{os.path.basename(path)}: {len(samples) / RATE:.2f} s, peak {pk:.1f} dBFS, "
              f"speech RMS {rms_db(samples, active_only=True):.1f} dBFS")


if __name__ == "__main__":
    main()
