"""Generate placeholder voice clips with Kokoro-82M (ADR-001 §4).

Developer tool only; nothing here ships in the app and it runs fully offline
after a one-time model download.

    dart run tool/export_phrases.dart          # writes build/phrases.json
    python tool/voice/generate.py              # makes missing / changed clips

Needs: kokoro>=0.9.4, misaki[en], pyopenjtalk-plus, fugashi, unidic-lite,
jaconv, mojimoji, soundfile, imageio-ffmpeg (see tool/voice/README.md).

Clips whose manifest entry says "source": "recorded" are never overwritten.
"""

import hashlib
import json
import math
import os
import struct
import subprocess
import sys
import tempfile
import wave

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PHRASES = os.path.join(ROOT, "build", "phrases.json")
AUDIO = os.path.join(ROOT, "assets", "audio")
MANIFEST = os.path.join(AUDIO, "manifest.json")

# Kokoro language code and voice per app language.
VOICES = {
    "en": ("a", "af_heart"),
    "pt-BR": ("p", "pf_dora"),
    "ja": ("j", "jf_alpha"),
}
SPEED = 0.85  # a little slower for small children
SAMPLE_RATE = 24000


def ffmpeg_exe():
    import imageio_ffmpeg

    return imageio_ffmpeg.get_ffmpeg_exe()


def encode(wav_path, out_path, trim=True):
    """Trim silence, normalise loudness (EBU R128), mono AAC 48 kbps .m4a."""
    filters = []
    if trim:
        cut = "silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.05"
        filters += [cut, "areverse", cut, "areverse"]
    filters += ["loudnorm=I=-16:TP=-1.5:LRA=11", "apad=pad_dur=0.2"]
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    subprocess.run(
        [ffmpeg_exe(), "-y", "-loglevel", "error", "-i", wav_path,
         "-af", ",".join(filters), "-ar", "44100", "-ac", "1",
         "-c:a", "aac", "-b:a", "48k", out_path],
        check=True,
    )


def fix_espeak_path():
    """espeak-ng ignores data paths longer than ~160 characters, which deep
    virtualenvs easily exceed; point it at a short symlink instead."""
    import espeakng_loader

    src = os.path.dirname(espeakng_loader.get_data_path())
    link = os.path.join(tempfile.gettempdir(), "liora-espeak")
    if os.path.realpath(link) != os.path.realpath(src):
        if os.path.lexists(link):
            os.remove(link)
        os.symlink(src, link)
    os.environ["ESPEAK_DATA_PATH"] = link


def text_hash(text):
    return hashlib.sha1(text.encode("utf-8")).hexdigest()


def write_wav(path, samples, rate):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples))


def make_jingle(out_path):
    """A short, soft rising arpeggio (C E G C) for the celebration."""
    rate = 44100
    notes = [523.25, 659.25, 783.99, 1046.5]
    samples = [0.0] * int(rate * 1.4)
    for i, f in enumerate(notes):
        start = int(i * 0.14 * rate)
        length = int((0.9 if i == len(notes) - 1 else 0.45) * rate)
        for t in range(length):
            if start + t >= len(samples):
                break
            env = math.exp(-4.0 * t / rate) * min(1.0, t / (0.01 * rate))
            x = 2 * math.pi * f * t / rate
            samples[start + t] += 0.22 * env * (math.sin(x) + 0.3 * math.sin(2 * x))
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "jingle.wav")
        write_wav(wav, samples, rate)
        encode(wav, out_path, trim=False)


def main():
    with open(PHRASES, encoding="utf-8") as f:
        phrases = json.load(f)
    manifest = {}
    if os.path.exists(MANIFEST):
        with open(MANIFEST, encoding="utf-8") as f:
            manifest = json.load(f)

    jingle = os.path.join(AUDIO, "sfx", "celebrate.m4a")
    if not os.path.exists(jingle):
        make_jingle(jingle)
        print("made", os.path.relpath(jingle, ROOT))

    fix_espeak_path()
    from kokoro import KPipeline
    import numpy as np
    import soundfile as sf

    pipelines = {}
    made = 0
    for p in phrases:
        lang, key, text = p["lang"], p["key"], p["text"]
        entry = manifest.setdefault(lang, {}).get(key)
        out = os.path.join(AUDIO, lang, key + ".m4a")
        if entry and entry.get("source") == "recorded":
            continue
        if entry and entry.get("hash") == text_hash(text) and os.path.exists(out):
            continue
        code, voice = VOICES[lang]
        if code not in pipelines:
            pipelines[code] = KPipeline(lang_code=code, repo_id="hexgrad/Kokoro-82M")
        chunks = [a for _, _, a in pipelines[code](text, voice=voice, speed=SPEED)]
        if not chunks:
            sys.exit(f"no audio for {lang} {key}: {text}")
        audio = np.concatenate([np.asarray(c) for c in chunks])
        with tempfile.TemporaryDirectory() as tmp:
            wav = os.path.join(tmp, key + ".wav")
            sf.write(wav, audio, SAMPLE_RATE)
            encode(wav, out)
        manifest[lang][key] = {"text": text, "hash": text_hash(text), "source": "tts",
                               "voice": "kokoro-82m/" + voice}
        made += 1
        print(f"{lang} {key}: {text}")

    with open(MANIFEST, "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1, sort_keys=True)
        f.write("\n")
    print(f"done, {made} clips made")


if __name__ == "__main__":
    main()
