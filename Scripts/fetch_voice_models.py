#!/usr/bin/env python3
"""Downloads the Chatterbox Nano voice models into VoiceModels/ChatterboxNano.

The files are pinned in Scripts/voice_models.lock.json (repo, revision, and a
checksum per file), so every build bundles exactly the same models. Each Core ML
package is compiled with Xcode's `coremlcompiler`, so the app ships ready-to-load
`.mlmodelc` folders. Standard library only.

    python3 Scripts/fetch_voice_models.py          # download what is missing
    python3 Scripts/fetch_voice_models.py --force  # start over

Models: Chatterbox Nano (Resemble AI, MIT) as converted to Core ML by
iliasaz/chatterbox-nano-coreml, and the Perth watermark encoder (Resemble AI, MIT)
from iliasaz/perth-coreml.
"""

import hashlib
import json
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LOCK = ROOT / "Scripts" / "voice_models.lock.json"
OUTPUT = ROOT / "VoiceModels" / "ChatterboxNano"
DOWNLOADS = ROOT / "VoiceModels" / ".downloads"
STAMP = ".lock-digest"


def lock_digest(lock: dict) -> str:
    return hashlib.sha256(json.dumps(lock, sort_keys=True).encode()).hexdigest()


def git_blob_oid(data: bytes) -> str:
    return hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()


def verify(path: Path, entry: dict) -> bool:
    if not path.exists() or path.stat().st_size != entry["size"]:
        return False
    if entry["sha256"]:
        digest = hashlib.sha256()
        with path.open("rb") as handle:
            for block in iter(lambda: handle.read(1 << 20), b""):
                digest.update(block)
        return digest.hexdigest() == entry["sha256"]
    return git_blob_oid(path.read_bytes()) == entry["gitOid"]


def download(repo: str, revision: str, entry: dict) -> Path:
    target = DOWNLOADS / repo.replace("/", "__") / entry["path"]
    if verify(target, entry):
        return target
    target.parent.mkdir(parents=True, exist_ok=True)
    url = f"https://huggingface.co/{repo}/resolve/{revision}/{entry['path']}"
    print(f"  downloading {entry['path']} ({entry['size'] / 1e6:.1f} MB)")
    partial = target.with_suffix(target.suffix + ".partial")
    with urllib.request.urlopen(url) as response, partial.open("wb") as handle:
        shutil.copyfileobj(response, handle, length=1 << 20)
    partial.replace(target)
    if not verify(target, entry):
        target.unlink()
        sys.exit(f"checksum mismatch for {repo}/{entry['path']}")
    return target


def compile_package(package: Path) -> None:
    compiled = OUTPUT / (package.stem + ".mlmodelc")
    if compiled.exists():
        shutil.rmtree(compiled)
    subprocess.run(["xcrun", "coremlcompiler", "compile", str(package), str(OUTPUT)],
                   check=True, stdout=subprocess.DEVNULL)
    if not compiled.exists():
        sys.exit(f"coremlcompiler did not produce {compiled.name}")


def main() -> None:
    lock = json.loads(LOCK.read_text())
    stamp = OUTPUT / STAMP
    if "--force" in sys.argv:
        shutil.rmtree(DOWNLOADS, ignore_errors=True)
    elif stamp.exists() and stamp.read_text() == lock_digest(lock):
        print(f"voice models already match the lock file: {OUTPUT.relative_to(ROOT)}")
        return
    # Start clean, keeping only the README that keeps the folder in git.
    for item in OUTPUT.glob("*"):
        if item.name != "README.md":
            shutil.rmtree(item) if item.is_dir() else item.unlink()
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for repo in lock["repos"]:
        print(f"{repo['repo']} @ {repo['revision'][:10]}")
        packages = set()
        for entry in repo["files"]:
            source = download(repo["repo"], repo["revision"], entry)
            first = entry["path"].split("/")[0]
            if first.endswith(".mlpackage"):
                packages.add(first)
            else:
                shutil.copy2(source, OUTPUT / entry["path"])
        for name in sorted(packages):
            print(f"  compiling {name}")
            compile_package(DOWNLOADS / repo["repo"].replace("/", "__") / name)
    (OUTPUT / STAMP).write_text(lock_digest(lock))
    # The compiled models are all the app needs; drop the 750 MB of downloads.
    shutil.rmtree(DOWNLOADS, ignore_errors=True)
    total = sum(f.stat().st_size for f in OUTPUT.rglob("*") if f.is_file())
    print(f"voice models ready: {OUTPUT.relative_to(ROOT)} ({total / 1e6:.0f} MB)")


if __name__ == "__main__":
    main()
