# NOTICE

This repository is an unofficial integration/enhancement layer. It does **not**
contain the tela engine, the Tela Desktop application, any model weights, LoRA
weights, or ffmpeg binaries.

## Third-party works referenced

- **Tela** — Copyright © 2026 ScrapeGraphAI Inc. (d/b/a Sfumato AI).
  Licensed under the Business Source License 1.1 with an Additional Use Grant.
  Upstream: https://github.com/sfumato-ai/tela
  This repository targets the user-supplied release v0.5.22 (CUDA 13.4 build).
  The engine binary is not redistributed here; `scripts/fix-engine.ps1` only
  checks the version and, for engines older than v0.5.20, applies a local
  code-page manifest patch to the user's own copy (the same issue was fixed
  upstream in PR #262).

- **Tela Desktop** — Copyright © mailzwj and contributors.
  Licensed under the Apache License, Version 2.0.
  Upstream: https://github.com/mailzwj/TelaDesktop
  This repository does not redistribute the Tela Desktop installer or its
  application bundle. It ships an original JS helper
  (`payload/ui/tela-enhance-0110.js`) and an installer that adds it to a
  user-supplied local Tela Desktop 0.11.x installation, plus the original
  Apache-2.0 license text at
  `THIRD_PARTY_LICENSES/TelaDesktop-Apache-2.0.txt`.

- **MiniMax H3 model family, Qwen3-VL text encoder, H3 VAE, Pika H3 Flex LoRA**
  — rights and licenses belong to their respective publishers/authors. No
  weights are included in this repository.

- **MieMieeeee/ComfyUI-Mie-Tela** — evaluated as an alternative during
  planning; not used and not redistributed.

- The H3 prompt field names and section order used in
  `payload/skills/tela-manju-bundle/references/h3-prompt-format.md` follow the
  publicly documented MiniMax H3 prompt structure. The wording and examples in
  that file were written for this project.

No endorsement by, or affiliation with, any of the above projects is claimed.