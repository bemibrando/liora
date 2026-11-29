# Placeholder voice clips

Developer tool only; nothing here ships in the app. Free and offline after a one-time model download (Kokoro-82M, Apache-2.0).

```sh
# once: a Python 3.12 environment (uv shown; plain venv + pip works too)
uv venv --python 3.12 .voice
uv pip install --python .voice/bin/python --index-url https://download.pytorch.org/whl/cpu torch
uv pip install --python .voice/bin/python "kokoro>=0.9.4" "misaki[en]" pyopenjtalk-plus \
    fugashi unidic-lite jaconv mojimoji soundfile imageio-ffmpeg

# every time phrases change
dart run tool/export_phrases.dart        # build/phrases.json, fails on missing words
.voice/bin/python tool/voice/generate.py # only missing or changed clips
flutter test test/phrases                # every phrase has text + clip in all 3 languages
```

- Clips go to `assets/audio/<lang>/<audioKey>.m4a`: mono AAC 48 kbps, silence trimmed, loudness normalized.
- `assets/audio/manifest.json` records each clip's text, a hash of the text, the voice used, and `source`. A clip is made again when its text changes. Set `"source": "recorded"` for real recordings: the tool never overwrites them.
- Voices: en `af_heart`, pt-BR `pf_dora`, ja `jf_alpha`. Do not install the full `unidic` package; `unidic-lite` is enough.
