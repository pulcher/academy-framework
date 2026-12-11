# Setup Guide

Everything you need to set up the Academy Framework, from a clean
Windows machine to a running AI workbench.

## The scripts

| Script | Location | What it does |
|--------|----------|--------------|
| `installer.ps1` | `docs/installer.ps1` | Baseline workstation: Git, VS Code, Python 3.12, Ollama, qwen model, `~/academy-workspace`. Flags: `-Repair`, `-Validate`, `-Doctor`, `-Diagnostics`. |
| `bootstrap_academy_framework.ps1` | `scripts/` | Idempotent repo scaffolder — creates the docs/templates/scripts skeleton. Only needed if files are missing. |
| `setup_workbench.ps1` | `scripts/` | Interactive wizard for the workbench layer installer.ps1 doesn't cover: Open WebUI desktop + editor (VS Code or code-server in WSL), optional LM Studio GPU setup. `-Validate` for a read-only health check. |
| `setup_lmstudio.ps1` | `scripts/` | Optional GPU inference: installs LM Studio, downloads a GGUF coding model, starts the OpenAI-compatible server on :1234, registers autostart. `-Validate` for status. |

> Note: `installer.ps1` lives under `docs/` for historical reasons —
> it's still the baseline installer, not documentation.

## Recommended order

1. **`docs\installer.ps1`** — installs the toolchain (winget-based).
   Requires winget; WSL installs will ask for a restart.
2. **`scripts\setup_workbench.ps1`** — adds Open WebUI and your
   editor choice on top.
3. **`docker compose up -d`** in `infrastructure/ai-workbench/` —
   *alternative* to steps 1–2 if you prefer the containerized stack.

## Manual setup

Prefer full control? Every step (package installs, model pulls,
Open WebUI pip/desktop, code-server in WSL, API keys) is documented
in the [workbench README](infrastructure/ai-workbench/README.md).

## After setup

- Open WebUI auto-connects to Ollama — no config needed.
- Pull additional models with `ollama pull <model>`; see the model
  table in the workbench README.
- Bring your own API keys: `.env` for Docker, environment variables
  for native installs.
