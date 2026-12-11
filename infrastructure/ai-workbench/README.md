# AI Development Workbench

The Academy Framework's workbench gives you a local AI-assisted
development environment: Ollama for local models, Open WebUI for a
chat interface, and VS Code (desktop or in-browser) for editing —
plus AI CLI tools like Claude Code.

You have three ways to set it up. Pick one:

| Path | Best for |
|------|----------|
| [Docker Compose](#option-a-docker-compose) | Isolated, reproducible stack |
| [`setup_workbench.ps1`](#option-b-setup-script) | Guided native Windows install |
| [Manual](#option-c-manual-setup) | Full control, no Docker |

> `docs/installer.ps1` is the baseline installer — it handles Git,
> VS Code, Python, Ollama, and pulls the default model. Run it
> first if you're starting from a clean machine, regardless of which
> workbench path you choose below.

---

## Option A: Docker Compose

```powershell
cd infrastructure/ai-workbench
docker compose up -d
```

### First run

The stack is pre-configured so you shouldn't need to change anything:

- **Model pull** — `ollama-init` pulls `OLLAMA_MODEL` (default
  `qwen2.5-coder:7b`, several GB). Watch progress live with:

  ```powershell
  docker compose logs -f ollama-init
  ```

  The container exits when the pull finishes; its logs remain
  available via `docker compose logs ollama-init`.

- **Open WebUI** — opens at <http://localhost:3000> as "Academy
  Workbench". If `WEBUI_ADMIN_EMAIL` and `WEBUI_ADMIN_PASSWORD` are
  set in `.env`, the admin account is created automatically on first
  start (and signup is disabled). Otherwise you'll see a one-time
  account-creation form. The pulled model is pre-selected in new
  chats via `DEFAULT_MODELS`.

- **code-server** — opens at <https://localhost:8443> straight into
  `/workspace/academy-framework`. Password is `CODE_SERVER_PASSWORD`
  from `.env`.

Both services mount this repository read-write at
`/workspace/academy-framework`, so changes made inside either
container land directly in your local checkout.

### Editing the repo from Open WebUI

The `repo-tools` service exposes an OpenAPI tool server (source in
`repo-tools/`) with five tools: `repo_list_directory`,
`repo_read_file`, `repo_write_file`, `repo_edit_file`, and
`repo_search_files`. Open WebUI picks it up automatically as the
**Academy Repo** tool server via `TOOL_SERVER_CONNECTIONS` — enable it
per-chat in the model's tool selector and the model can read, write,
search, and edit files in the repo.

All paths are confined to the repo root; `repo_edit_file` requires an
exact string match and refuses ambiguous replacements unless
`replace_all` is set.

> `TOOL_SERVER_CONNECTIONS` is a persisted config — it's saved on
> first start. If you already ran the stack before this feature
> existed, either add the connection once in **Admin Settings → Tool
> Servers**, or start once with `RESET_CONFIG_ON_START=True` in the
> open-webui environment.

To use a different model, set `OLLAMA_MODEL` in `.env` and re-run
`docker compose up -d` — the init container pulls the new model.
`DEFAULT_MODELS` follows `OLLAMA_MODEL` automatically.

Services:

| Service | Port | Purpose |
|---------|------|---------|
| Ollama | 11434 | Local model server |
| Open WebUI | 3000 | Chat UI (`http://localhost:3000`) |
| repo-tools | — (internal) | OpenAPI file tools for the repo |
| code-server | 8443 | VS Code in browser (`https://localhost:8443`) |

The repo is mounted at `/workspace/academy-framework` inside
code-server. Configuration lives in `.env` (copy it and fill in your
keys — see [Bring your own API keys](#bring-your-own-api-keys)).

## Option B: Setup Script

From the repo root, in PowerShell:

```powershell
.\scripts\setup_workbench.ps1
```

Interactive wizard that installs Open WebUI (desktop app) and lets you
pick an editor (VS Code desktop, or code-server inside WSL). It also
verifies Ollama and the model are present. Check status any time with:

```powershell
.\scripts\setup_workbench.ps1 -Validate
```

## Option C: Manual Setup

### 1. Prerequisites

```powershell
winget install Git.Git
winget install Python.Python.3.12
winget install Microsoft.VisualStudioCode
winget install Ollama.Ollama
```

Or install Ollama from <https://ollama.com/download>.

### 2. Start Ollama and pull a model

Launch **Ollama** from the Start menu (it runs in the system tray),
then in a terminal:

```powershell
ollama pull qwen2.5-coder:7b
```

Verify it's working:

```powershell
ollama run qwen2.5-coder:7b
```

Type a message and press Enter; `Ctrl+D` exits. You only need to pull
a model once — Ollama keeps it locally.

### 3. Install Open WebUI

Desktop app (easiest):

```powershell
winget install OpenWebUI.OpenWebUI
```

Launch it from the Start menu. It finds Ollama at
`http://localhost:11434` automatically — no configuration needed.
Open <http://localhost:8080> in your browser.

Prefer a pip install instead (more control, e.g. custom `DATA_DIR`
and port)? See the
[Open WebUI pip docs](https://github.com/open-webui/docs) — it
requires Python 3.11 or 3.12 (not 3.13):

```powershell
py -3.12 -m venv open-webui-env
.\open-webui-env\Scripts\activate
python -m pip install open-webui
$env:DATA_DIR=".\data"
open-webui serve
```

### 4. Pick an editor

- **VS Code desktop** — already installed above; open the repo folder.
- **code-server in WSL** — code-server has no native Windows build.
  Inside Ubuntu: download the standalone release from
  <https://github.com/coder/code-server/releases>, unpack it, and run
  `./bin/code-server`. The Windows repo is visible at
  `/mnt/c/repos/academy-framework`.

### 5. (Optional) AI CLI tools

```powershell
npm install -g @anthropic-ai/claude-code
```

### 6. (Optional) GPU acceleration — LM Studio

Ollama in Docker runs on CPU. For GPU inference on Windows (Intel
Arc via Vulkan, NVIDIA via CUDA):

```powershell
winget install ElementLabs.LMStudio
```

In LM Studio, download `qwen2.5-coder-7b-instruct` (Q4_K_M GGUF),
load it, and start the server from the **Developer** tab (port
1234). Then point Open WebUI at it — **Admin Settings →
Connections → + OpenAI API**:

- Docker: `http://host.docker.internal:1234/v1`
- pip/native install: `http://localhost:1234/v1`

Any string works as the API key. The compose stack already
pre-configures the Docker URL via `OPENAI_API_BASE_URLS`.

Prefer automation? `.\scripts\setup_lmstudio.ps1` does the install,
model download, server start, and autostart registration for you —
see [GPU acceleration with LM Studio](#gpu-acceleration-with-lm-studio).

---

## GPU acceleration with LM Studio

Ollama inside Docker runs on **CPU** — Intel Arc GPUs aren't supported
by Docker Desktop's GPU passthrough or Ollama's container build. For
GPU inference on Windows, run LM Studio (Vulkan backend, which
supports Intel Arc) alongside the stack:

```powershell
.\scripts\setup_lmstudio.ps1
```

The script installs LM Studio, downloads
`qwen2.5-coder-7b-instruct` (Q4_K_M GGUF), starts the local server on
port 1234, and can register a logon task so it auto-starts. Check
status anytime with `-Validate`.

Open WebUI is pre-configured to use it:
`OPENAI_API_BASE_URLS=http://host.docker.internal:1234/v1` —
`host.docker.internal` lets the container reach services on the
Windows host. The LM Studio model appears in the chat model picker
next to the Ollama models, and the **Academy Repo** tools work with
it the same way.

> `OPENAI_API_BASE_URLS`/`OPENAI_API_KEYS` are persisted on first
> WebUI start. If your stack already ran before this was added, add
> the connection once in **Admin Settings → Connections**
> (`http://host.docker.internal:1234/v1`, any API key), or start once
> with `RESET_CONFIG_ON_START=True` in the open-webui environment.

Keep the Ollama container running — Open WebUI still uses it for
embeddings/RAG even when you chat through LM Studio.

## Loading models

Ollama is the default local runtime. Models live in the
[Ollama library](https://ollama.com/library) — search it for models
tagged for your use case (coding, chat, embeddings).

```powershell
ollama pull <model>      # download
ollama run <model>       # chat in the terminal
ollama list              # see what's installed
ollama rm <model>        # delete one
```

Good starting points for a coding academy:

| Model | Size | Notes |
|-------|------|-------|
| `qwen2.5-coder:7b` | ~4.7 GB | Default. Works on 16 GB machines. |
| `qwen2.5-coder:14b` | ~9 GB | Noticeably better; wants 16–32 GB RAM. |
| `qwen2.5-coder:32b` | ~20 GB | Best local quality; needs a serious GPU. |
| `deepseek-coder-v2:16b` | ~8.9 GB | MoE — fast for its quality. |
| `llama3.1:8b` | ~4.9 GB | General-purpose, not code-specialized. |
| `devstral:24b` | ~14 GB | Mistral's coding model; strong agentic coding. |

Rule of thumb: the number after the colon is parameter count; pick the
largest that fits your RAM (leave ~4 GB for the OS). Open WebUI sees
every pulled model automatically.

You can run several — Ollama unloads idle ones to free memory.

## Bring your own API keys

Local Ollama models are free, but you can also point the tools at paid
APIs. Keys are never committed — put them in
`infrastructure/ai-workbench/.env` (Docker) or your shell environment
(native).

`.env` placeholders already exist for:

```dotenv
ANTHROPIC_API_KEY=
OPENAI_API_KEY=
GITHUB_TOKEN=
```

In Docker these are injected into the code-server container, so
Claude Code inside it picks them up.

### Per tool

- **Claude Code** — set `ANTHROPIC_API_KEY`, or run `claude` and use
  `/login` for a subscription login.

- **Open WebUI** — *Settings → Connections* lets you add any
  OpenAI-compatible endpoint (OpenAI, OpenRouter, Together, Groq,
  local llama.cpp, etc.) with its own API key. Models from those
  connections appear alongside your Ollama models in the picker.

- **Ollama** — itself is free and local; no key needed. For hosted
  Ollama Cloud models see <https://ollama.com>.

Never paste keys into files that get committed. `.env` is the intended
place for the Docker stack; for native installs prefer user-level
environment variables (`setx` or System settings).
