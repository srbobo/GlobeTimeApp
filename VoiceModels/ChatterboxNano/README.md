# Chatterbox Nano voice models

This folder is bundled into the app as `ChatterboxNano`. The models are not in git
(about 720 MB). Fetch them before building:

    make voice-models

`Scripts/fetch_voice_models.py` downloads the files pinned in
`Scripts/voice_models.lock.json`, checks every checksum, and compiles each Core ML
package with Xcode's `coremlcompiler`.

- Chatterbox Nano by Resemble AI (MIT), converted to Core ML by
  [iliasaz/chatterbox-nano-coreml](https://huggingface.co/iliasaz/chatterbox-nano-coreml) (MIT).
- Perth watermark encoder by Resemble AI (MIT), converted by
  [iliasaz/perth-coreml](https://huggingface.co/iliasaz/perth-coreml) (MIT).

Without the models the app still builds and runs; Settings shows that the voice is missing.
