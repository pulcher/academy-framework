# Quick Start

Get from a fresh clone to a working AI workbench in ~15 minutes.

## 1. Clone

```powershell
git clone https://github.com/pulcher/academy-framework.git
cd academy-framework
```

## 2. Pick a setup path

### Path A — Automated (recommended)

Run the baseline installer first (Git, Python, Ollama, Aider, model):

```powershell
.\docs\installer.ps1
```

Then the workbench wizard (Open WebUI + editor):

```powershell
.\scripts\setup_workbench.ps1
```

### Path B — Docker

If you have Docker Desktop / WSL2:

```powershell
cd infrastructure\ai-workbench
docker compose up -d
```

Then open:

- Open WebUI: <http://localhost:3000>
- code-server: <https://localhost:8443>

### Path C — Manual

Prefer doing it by hand? Full step-by-step (winget installs,
`ollama pull`, Open WebUI, editors, API keys):

→ [infrastructure/ai-workbench/README.md](infrastructure/ai-workbench/README.md#option-c-manual-setup)

## 3. Verify

```powershell
.\scripts\setup_workbench.ps1 -Validate
```

Or check the services directly:

- Ollama: <http://localhost:11434>
- Open WebUI: <http://localhost:8080> (native) or <http://localhost:3000> (Docker)

## 4. Load a model (if you skipped it)

```powershell
ollama pull qwen2.5-coder:7b
```

Model recommendations and bring-your-own API key instructions are in
the [workbench README](infrastructure/ai-workbench/README.md).
