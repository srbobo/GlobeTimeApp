# Family voice tooling (offline)

These scripts turn Globe Time's facts into audio clips in a family member's voice using
[Chatterbox](https://github.com/resemble-ai/chatterbox) (MIT license) on this Mac's GPU.
They are build-time tools only: nothing here ships inside the app or adds an app dependency.

## One-time setup

```bash
uv venv --python 3.11 ~/.venvs/globetime-voice
VIRTUAL_ENV=~/.venvs/globetime-voice uv pip install chatterbox-tts "setuptools<81"
```

`setuptools<81` is required because Chatterbox's watermark library still imports `pkg_resources`.
The first render downloads the model weights from Hugging Face (about 3 GB for the standard
model, less for Turbo) into `~/.cache/huggingface`.

## Recording

See [RECORDING_GUIDE.md](RECORDING_GUIDE.md). Save the take as `voice-work/<name>.m4a`
(`voice-work/` is git-ignored, so recordings and renders never reach GitHub).

## Rendering

```bash
export PYTORCH_ENABLE_MPS_FALLBACK=1
~/.venvs/globetime-voice/bin/python Scripts/voice/render_voice.py \
    --reference voice-work/grandpa.m4a --model turbo --sample 5 --out voice-work/grandpa-samples
```

- `--sample 5` renders five facts across levels for a listening test.
- `--facts country-fra:0,3 city-paris:4-6` or `--places country-usa` pick specific facts.
- `--all` renders every fact. It skips clips that already exist, so it can be stopped and restarted.
- `--model standard` is the original Chatterbox: slower, with `--exaggeration` (0.25 calm to
  1.0 lively) and `--cfg` (lower is slower and more deliberate) to tune delivery.
- `--model turbo` is the faster, smaller model; it ignores exaggeration and cfg.

Output is AAC `.m4a` (about 4 to 7 KB per second of speech) plus `manifest.json` with each
clip's text and duration.
