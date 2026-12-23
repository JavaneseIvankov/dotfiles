# Agent instructions

## Artifact conventions

Tiga jenis artifact, tiga tempat. Jangan disatukan — konteksnya beda.

### 1. Durable (committed, human-readable)
- Plans/specs → `docs/superpowers/plans/YYYY-MM-DD-<feature>.md`
- Dari skill `writing-plans`.

### 2. Ephemeral (gitignore)
- Brainstorm session/mockup/state → `<project>/.superpowers/brainstorm/<session-id>/`
- Dari skill `brainstorming`. Jangan masuk VCS.

### 3. Subagent run artifacts
- **Native Pi task** → Fabric `subagent()` dengan default output (session dir Pi).
  Jangan override per-project; tidak worth the setup complexity.
- **External agent (agy, codex, cursor)** → biarkan pi-subagents `asyncDir`
  (`/tmp/pi-subagents-uid-<uid>/async-subagent-runs/`). Adapter baca-tulis di path itu,
  jangan dipindah.
- **Aturan utama:** satu workflow jangan campur dua jalur launcher.
  Pilih Fabric *atau* pi-subagents per workflow supaya hasil mudah ditemukan.

## Notes
- Fabric adalah kernel orchestration; pi-subagents adalah ergonomic layer di atasnya.
  Hybrid aman, tapi konsistensi per workflow tetap dijaga.
