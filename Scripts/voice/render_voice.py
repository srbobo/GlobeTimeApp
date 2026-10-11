#!/usr/bin/env python3
"""Render Globe Time facts as audio in a cloned voice with Chatterbox (runs locally on Apple Silicon).

This is an offline tool. It never runs inside the app; the app would only ever play the audio
files it produces. It needs its own Python environment (see Scripts/voice/README.md):

    ~/.venvs/globetime-voice/bin/python Scripts/voice/render_voice.py \
        --reference voice-work/grandpa.wav --facts country-fra:0,3 state-us-ks:1 --model standard

Examples:
    --sample 5                     five facts spread across levels (quick listening test)
    --facts country-jpn:0-4        facts 0..4 of Japan
    --places country-usa city-paris  every fact of those places
    --all                          every fact of every place (13,025 clips; resumable)

Each clip is written as <out>/<place-id>__<index>.<ext> plus a manifest.json with text and duration.
Existing clips are skipped, so an interrupted --all run can simply be restarted.
"""
from __future__ import annotations

import argparse
import glob
import json
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FACTS_DIR = os.path.join(ROOT, "GlobeTime", "Resources", "Facts")
SAMPLE_REFS = ["country-fra:0", "state-us-ks:0", "ocean-pacific:5", "city-tokyo:2", "continent-africa:4"]


def log(message: str) -> None:
    print(message, file=sys.stderr, flush=True)


def load_place(place_id: str) -> dict:
    path = os.path.join(FACTS_DIR, f"{place_id}.json")
    if not os.path.exists(path):
        raise SystemExit(f"no fact file for {place_id!r}")
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def parse_fact_spec(spec: str) -> list[tuple[str, int]]:
    """'country-fra:0,3,5-7' -> [(country-fra, 0), (country-fra, 3), (country-fra, 5), ...]."""
    place_id, _, indices = spec.partition(":")
    if not indices:
        return [(place_id, i) for i in range(len(load_place(place_id)["facts"]))]
    refs = []
    for part in indices.split(","):
        if "-" in part:
            start, end = (int(x) for x in part.split("-", 1))
            refs.extend((place_id, i) for i in range(start, end + 1))
        else:
            refs.append((place_id, int(part)))
    return refs


def collect_refs(args) -> list[tuple[str, int]]:
    if args.all:
        ids = sorted(os.path.splitext(os.path.basename(p))[0] for p in glob.glob(os.path.join(FACTS_DIR, "*.json")))
        return [ref for place_id in ids for ref in parse_fact_spec(place_id)]
    specs = list(args.facts or []) + list(args.places or [])
    if args.sample:
        specs += SAMPLE_REFS[: args.sample]
    if not specs:
        raise SystemExit("choose what to render: --sample N, --facts, --places, or --all")
    return [ref for spec in specs for ref in parse_fact_spec(spec)]


def load_model(kind: str, device: str):
    import torch  # noqa: F401  (imported here so --help works without the voice environment)

    if kind == "turbo":
        from chatterbox.tts_turbo import ChatterboxTurboTTS

        return ChatterboxTurboTTS.from_pretrained(device=device)
    from chatterbox.tts import ChatterboxTTS

    return ChatterboxTTS.from_pretrained(device=device)


def clip_seconds(path: str) -> float:
    """Duration of an existing clip via macOS afinfo (used to repair a manifest)."""
    info = subprocess.run(["afinfo", path], capture_output=True, text=True).stdout
    for line in info.splitlines():
        if "estimated duration" in line:
            return round(float(line.split(":")[1].split()[0]), 2)
    return 0.0


def encode(wav_path: str, out_path: str, fmt: str) -> None:
    """WAV -> AAC (.m4a) with macOS's built-in afconvert, small enough to ship thousands of clips."""
    if fmt == "wav":
        os.replace(wav_path, out_path)
        return
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "48000", wav_path, out_path], check=True)
    os.remove(wav_path)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--reference", required=True, help="10-30 s WAV/M4A of the voice to clone")
    parser.add_argument("--out", default=os.path.join(ROOT, "voice-work", "renders"))
    parser.add_argument("--model", choices=["standard", "turbo"], default="standard")
    parser.add_argument("--device", default="mps", help="mps (Apple GPU) or cpu")
    parser.add_argument("--format", choices=["m4a", "wav"], default="m4a")
    parser.add_argument("--exaggeration", type=float, default=0.5, help="standard model only: 0.25 calm .. 1.0 lively")
    parser.add_argument("--cfg", type=float, default=0.5, help="standard model only: lower = slower, more deliberate")
    parser.add_argument("--temperature", type=float, default=0.8)
    parser.add_argument("--seed", type=int, default=7, help="fixed seed so re-renders sound the same")
    parser.add_argument("--sample", type=int, help="render N built-in sample facts")
    parser.add_argument("--facts", nargs="*", help="place-id:indexes, e.g. country-fra:0,3 city-paris:4-6")
    parser.add_argument("--places", nargs="*", help="render every fact of these places")
    parser.add_argument("--all", action="store_true", help="render every fact of every place")
    args = parser.parse_args()

    if not os.path.exists(args.reference):
        raise SystemExit(f"reference recording not found: {args.reference}")
    refs = collect_refs(args)
    os.makedirs(args.out, exist_ok=True)
    manifest_path = os.path.join(args.out, "manifest.json")
    manifest = json.load(open(manifest_path, encoding="utf-8")) if os.path.exists(manifest_path) else {}

    for place_id, index in refs:
        name = f"{place_id}__{index}.{args.format}"
        if f"{place_id}#{index}" not in manifest and os.path.exists(os.path.join(args.out, name)):
            text = load_place(place_id)["facts"][index]["text"]
            manifest[f"{place_id}#{index}"] = {"file": name, "text": text, "seconds": clip_seconds(os.path.join(args.out, name))}
    todo = [(p, i) for p, i in refs if not os.path.exists(os.path.join(args.out, f"{p}__{i}.{args.format}"))]
    log(f"{len(refs)} clip(s) requested, {len(refs) - len(todo)} already rendered, {len(todo)} to go")
    if not todo:
        return

    import torch
    import torchaudio

    started = time.time()
    model = load_model(args.model, args.device)
    model.prepare_conditionals(args.reference, exaggeration=args.exaggeration if args.model == "standard" else 0.0)
    log(f"loaded {args.model} model on {args.device} in {time.time() - started:.1f}s")

    places: dict[str, dict] = {}
    audio_seconds = 0.0
    compute_seconds = 0.0
    for number, (place_id, index) in enumerate(todo, start=1):
        place = places.setdefault(place_id, load_place(place_id))
        text = place["facts"][index]["text"]
        torch.manual_seed(args.seed + index)
        tick = time.time()
        if args.model == "turbo":
            wav = model.generate(text, temperature=args.temperature)
        else:
            wav = model.generate(text, exaggeration=args.exaggeration, cfg_weight=args.cfg, temperature=args.temperature)
        elapsed = time.time() - tick
        seconds = wav.shape[-1] / model.sr
        audio_seconds += seconds
        compute_seconds += elapsed

        tmp = os.path.join(args.out, f".{place_id}__{index}.tmp.wav")
        torchaudio.save(tmp, wav, model.sr)
        final = os.path.join(args.out, f"{place_id}__{index}.{args.format}")
        encode(tmp, final, args.format)
        manifest[f"{place_id}#{index}"] = {"file": os.path.basename(final), "text": text, "seconds": round(seconds, 2)}
        # Save after every clip so a stopped overnight run never loses finished work.
        with open(manifest_path + ".tmp", "w", encoding="utf-8") as handle:
            json.dump(manifest, handle, ensure_ascii=False, indent=1)
        os.replace(manifest_path + ".tmp", manifest_path)
        speed = compute_seconds / audio_seconds if audio_seconds else 0
        remaining = (len(todo) - number) * (compute_seconds / number)
        log(f"[{number}/{len(todo)}] {place_id}#{index}: {seconds:.1f}s audio in {elapsed:.1f}s "
            f"(avg {speed:.2f}s compute per audio second, ~{remaining / 3600:.1f} h left)")

    log(f"done: {audio_seconds:.0f}s of audio in {compute_seconds:.0f}s of compute -> {args.out}")


if __name__ == "__main__":
    main()
