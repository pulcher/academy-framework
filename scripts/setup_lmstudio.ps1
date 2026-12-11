<#
.SYNOPSIS
    LM Studio setup for GPU-accelerated inference (Intel Arc, etc.)

.DESCRIPTION
    Installs LM Studio, downloads a GGUF coding model, starts the
    local OpenAI-compatible server, and registers an optional
    autostart task. Pair with the OPENAI_API_BASE_URLS /
    OPENAI_API_KEYS entries in infrastructure/ai-workbench/.env so
    Open WebUI connects automatically.

    Safe to run multiple times.

.EXAMPLE
    .\setup_lmstudio.ps1

.EXAMPLE
    .\setup_lmstudio.ps1 -Validate
#>

[CmdletBinding()]
param(
    [switch]$Validate
)

$ErrorActionPreference = "Stop"

if ($env:OS -ne "Windows_NT") {
    Write-Host "This script must be run on Windows." -ForegroundColor Red
    exit 1
}

# ------------------------------------------------------------
# Globals
# ------------------------------------------------------------

$FrameworkRoot = Join-Path $env:LOCALAPPDATA "AcademyFramework"
$LogDir = Join-Path $FrameworkRoot "Logs"
$Port = 1234

$ModelHfRepo = "Qwen/Qwen2.5-Coder-7B-Instruct-GGUF"
$ModelFile   = "qwen2.5-coder-7b-instruct-q4_k_m.gguf"
$ModelUrl    = "https://huggingface.co/$ModelHfRepo/resolve/main/$ModelFile"
$ModelSizeMB = 4700

New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

$LogFile = Join-Path `
    $LogDir `
    "lmstudio_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"

Start-Transcript $LogFile | Out-Null

# ------------------------------------------------------------
# Utility Functions
# ------------------------------------------------------------

function Write-Section {
    param([string]$Text)

    Write-Host ""
    Write-Host "================================================="
    Write-Host $Text -ForegroundColor Cyan
    Write-Host "================================================="
}

function Write-OK {
    param([string]$Text)
    Write-Host "  [OK] $Text" -ForegroundColor Green
}

function Write-Warn {
    param([string]$Text)
    Write-Host "  [!]  $Text" -ForegroundColor Yellow
}

function Write-Fail {
    param([string]$Text)
    Write-Host "  [X]  $Text" -ForegroundColor Red
}

function Test-Executable {
    param([string]$Name)
    return $null -ne (Get-Command $Name -ErrorAction SilentlyContinue)
}

function Confirm-Step {
    param([string]$Question = "Continue?")
    $answer = Read-Host "$Question [Y/n]"
    return ($answer -eq "" -or $answer -match "^y")
}

function Install-WingetPackage {
    param([string]$Id, [string]$Name)

    Write-Host "  Installing $Name..."
    winget install --id $Id -e `
        --accept-package-agreements --accept-source-agreements

    if ($LASTEXITCODE -ne 0) {
        throw "winget install failed for $Id (exit $LASTEXITCODE)"
    }
}

function Refresh-Environment {
    $MachinePath =
        [System.Environment]::GetEnvironmentVariable("Path", "Machine")
    $UserPath =
        [System.Environment]::GetEnvironmentVariable("Path", "User")
    $env:Path = "$MachinePath;$UserPath"
}

# ------------------------------------------------------------
# Detection
# ------------------------------------------------------------

function Test-LMStudio {
    if (Get-Command lms -ErrorAction SilentlyContinue) { return $true }

    $exe = "$env:LOCALAPPDATA\Programs\LM Studio\LM Studio.exe"
    return (Test-Path $exe)
}

function Get-LmsPath {
    # Resolve the lms CLI: PATH first, then known install locations.
    $cmd = Get-Command lms -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    $candidates = @(
        "$env:USERPROFILE\.lmstudio\bin\lms.exe",
        "$env:USERPROFILE\.cache\lm-studio\bin\lms.exe",
        "$env:LOCALAPPDATA\Programs\LM Studio\resources\app\.webpack\lms\lms.exe",
        "$env:LOCALAPPDATA\LM-Studio\resources\app\.webpack\lms\lms.exe"
    )

    foreach ($path in $candidates) {
        if (Test-Path $path) { return $path }
    }

    # Last resort: search the install dir for lms.exe
    $root = "$env:LOCALAPPDATA\Programs\LM Studio"
    if (Test-Path $root) {
        $found = Get-ChildItem $root -Recurse -Filter "lms.exe" `
            -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) { return $found.FullName }
    }

    return $null
}

function Get-ModelsRoot {
    foreach ($dir in @(
        "$env:USERPROFILE\.lmstudio\models",
        "$env:USERPROFILE\.cache\lm-studio\models"
    )) {
        if (Test-Path $dir) { return $dir }
    }
    # Default for current LM Studio versions
    return "$env:USERPROFILE\.lmstudio\models"
}

function Get-ModelFile {
    $dest = Join-Path (Get-ModelsRoot) "Qwen\Qwen2.5-Coder-7B-Instruct-GGUF\$ModelFile"
    if ((Test-Path $dest) -and (Get-Item $dest).Length -gt 1GB) {
        return $dest
    }
    return $null
}

function Test-LMStudioServer {
    try {
        $r = Invoke-RestMethod `
            -Uri "http://localhost:$Port/v1/models" `
            -TimeoutSec 3
        return ($null -ne $r.data)
    }
    catch {
        return $false
    }
}

# ------------------------------------------------------------
# Steps
# ------------------------------------------------------------

function Install-LMStudio {
    if (Test-LMStudio) {
        Write-OK "LM Studio is installed."
        return
    }

    Write-Warn "LM Studio is not installed."
    if (-not (Confirm-Step "Install via winget?")) { return $false }

    Install-WingetPackage -Id "ElementLabs.LMStudio" -Name "LM Studio"
    Refresh-Environment
    Write-OK "LM Studio installed"
    return $true
}

function Ensure-Model {
    $existing = Get-ModelFile
    if ($existing) {
        Write-OK "Model already downloaded: $existing"
        return $true
    }

    Write-Warn "Model not found. Downloading $ModelFile (~$ModelSizeMB MB)..."
    if (-not (Confirm-Step "Download from HuggingFace now?")) { return $false }

    $modelsRoot = Get-ModelsRoot
    $destDir = Split-Path (Join-Path $modelsRoot "Qwen\Qwen2.5-Coder-7B-Instruct-GGUF\$ModelFile") -Parent
    New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    $dest = Join-Path $destDir $ModelFile

    & curl.exe -fL --retry 3 -C - -o $dest $ModelUrl
    if ($LASTEXITCODE -ne 0) {
        Write-Fail "Download failed (curl exit $LASTEXITCODE)."
        return $false
    }

    Write-OK "Model downloaded: $dest"
    return $true
}

function Start-LMStudioServer {
    if (Test-LMStudioServer) {
        Write-OK "LM Studio server already responding on port $Port."
        return $true
    }

    $lms = Get-LmsPath
    if (-not $lms) {
        Write-Warn "Could not find the 'lms' CLI."
        Write-Host "  Open LM Studio once, then start the server from the"
        Write-Host "  Developer tab (port $Port). Re-run this script after."
        return $false
    }

    Write-Host "  Starting server via: $lms"
    & $lms server start --port $Port

    $deadline = (Get-Date).AddSeconds(30)
    while ((Get-Date) -lt $deadline) {
        if (Test-LMStudioServer) {
            Write-OK "LM Studio server is up at http://localhost:$Port/v1"
            return $true
        }
        Start-Sleep -Seconds 2
    }

    Write-Warn "Server did not respond yet - it may still be starting."
    Write-Host "  Check http://localhost:$Port/v1/models in a minute."
    return $false
}

function Register-Autostart {
    $lms = Get-LmsPath
    if (-not $lms) {
        Write-Warn "Skipping autostart - 'lms' CLI not found."
        return
    }

    $taskName = "LMStudioServer"
    $existing = Get-ScheduledTask -TaskName $taskName `
        -ErrorAction SilentlyContinue

    if ($existing) {
        Write-OK "Autostart task '$taskName' already exists."
        return
    }

    if (-not (Confirm-Step "Register a logon task to auto-start the LM Studio server?")) {
        return
    }

    $action = New-ScheduledTaskAction `
        -Execute $lms `
        -Argument "server start --port $Port"

    $trigger = New-ScheduledTaskTrigger -AtLogOn

    Register-ScheduledTask `
        -TaskName $taskName `
        -Action $action `
        -Trigger $trigger `
        -Description "Starts the LM Studio local model server at logon" `
        | Out-Null

    Write-OK "Autostart task '$taskName' registered."
}

function Show-Summary {
    Write-Section "Done"

    Write-Host "  LM Studio server : http://localhost:$Port/v1"
    Write-Host "  Open WebUI sees it via host.docker.internal:$Port"
    Write-Host ""
    Write-Host "  If the stack is already running, restart open-webui:"
    Write-Host "    cd infrastructure\ai-workbench"
    Write-Host "    docker compose up -d open-webui"
    Write-Host ""
    Write-Host "  Log saved to: $LogFile"
}

function Invoke-Validate {
    Write-Section "Validation"

    $report = [ordered]@{
        LMStudioInstalled = Test-LMStudio
        LmsCliFound       = ($null -ne (Get-LmsPath))
        ModelDownloaded   = ($null -ne (Get-ModelFile))
        ServerResponding  = Test-LMStudioServer
    }

    $report.GetEnumerator() | ForEach-Object {
        $color = if ($_.Value) { "Green" } else { "Red" }
        Write-Host ("{0,-20} {1}" -f $_.Key, $_.Value) -ForegroundColor $color
    }

    Write-Host ""
}

# ------------------------------------------------------------
# Main
# ------------------------------------------------------------

try {

    if ($Validate) {
        Invoke-Validate
        exit 0
    }

    Write-Host ""
    Write-Host "================================================="
    Write-Host " LM Studio Setup (GPU inference)"
    Write-Host "================================================="
    Write-Host ""

    if (-not (Install-LMStudio)) {
        Write-Warn "LM Studio install skipped or failed - stopping here."
        exit 0
    }

    if (-not (Ensure-Model)) {
        Write-Warn "Model download skipped - you can re-run later."
    }

    Start-LMStudioServer | Out-Null
    Register-Autostart

    Show-Summary
}
catch {
    Write-Host ""
    Write-Host "SETUP FAILED" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host ""
    Write-Host "Log: $LogFile"
    exit 1
}
finally {
    Stop-Transcript | Out-Null
}
