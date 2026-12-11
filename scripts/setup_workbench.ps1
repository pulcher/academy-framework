<#
.SYNOPSIS
    Academy Workbench Setup (native, no Docker)

.DESCRIPTION
    Interactive wizard that finishes setting up the AI workbench on a
    native Windows machine. installer.ps1 handles Git, Python, Ollama,
    the model; this script covers what the docker-compose
    stack provided on top of that:

      - Open WebUI (desktop app, talks to Ollama on localhost:11434)
      - Editor: VS Code desktop or code-server inside WSL

    Safe to run multiple times. Use -Validate for a read-only check.

.PARAMETER Validate
    Run all prerequisite checks and print a report. Installs nothing.

.EXAMPLE
    .\setup_workbench.ps1

.EXAMPLE
    .\setup_workbench.ps1 -Validate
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
$Workspace = Join-Path $HOME "academy-workspace"
$OllamaModel = "qwen2.5-coder:7b"

New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

$LogFile = Join-Path `
    $LogDir `
    "workbench_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"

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

    return $null -ne (
        Get-Command $Name -ErrorAction SilentlyContinue
    )
}

function Confirm-Step {
    param([string]$Question = "Continue?")

    $answer = Read-Host "$Question [Y/n]"
    return ($answer -eq "" -or $answer -match "^y")
}

function Install-WingetPackage {
    param(
        [string]$Id,
        [string]$Name
    )

    Write-Host "  Installing $Name..."

    winget install `
        --id $Id `
        -e `
        --accept-package-agreements `
        --accept-source-agreements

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

function Test-OllamaInstalled {
    return (Test-Executable "ollama")
}

function Test-OllamaRunning {
    try {
        $r = Invoke-RestMethod `
            -Uri "http://localhost:11434/api/version" `
            -TimeoutSec 3
        return ($null -ne $r.version)
    }
    catch {
        return $false
    }
}

function Start-OllamaApp {
    # The Windows Ollama installer registers a tray app.
    $candidates = @(
        "$env:LOCALAPPDATA\Programs\Ollama\ollama app.exe",
        "$env:LOCALAPPDATA\Programs\Ollama\Ollama.exe"
    )

    foreach ($exe in $candidates) {
        if (Test-Path $exe) {
            Start-Process $exe | Out-Null
            return $true
        }
    }

    # Fall back to whatever Start menu entry exists.
    $app = Get-StartApps -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match "^Ollama" } |
        Select-Object -First 1

    if ($app) {
        Start-Process "shell:AppsFolder\$($app.AppID)" | Out-Null
        return $true
    }

    return $false
}

function Wait-OllamaRunning {
    param([int]$Seconds = 45)

    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        if (Test-OllamaRunning) { return $true }
        Start-Sleep -Seconds 3
    }
    return $false
}

function Test-QwenModel {
    if (-not (Test-OllamaInstalled)) { return $false }

    try {
        $models = ollama list 2>$null | Out-String
        return ($models -match "qwen")
    }
    catch {
        return $false
    }
}

function Get-OpenWebUIInstall {
    $keys = @(
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )

    return Get-ItemProperty $keys -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -match "Open\s*WebUI" } |
        Select-Object -First 1
}

function Test-OpenWebUI {
    if (Get-OpenWebUIInstall) { return $true }

    $programsHit = Get-ChildItem `
        "$env:LOCALAPPDATA\Programs" `
        -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match "webui" }

    if ($programsHit) { return $true }

    $startHit = Get-StartApps -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match "Open\s*WebUI" }

    return ($null -ne $startHit)
}

function Test-WebUIResponding {
    try {
        $r = Invoke-WebRequest `
            -Uri "http://localhost:8080" `
            -TimeoutSec 3 `
            -UseBasicParsing
        return ($r.StatusCode -eq 200)
    }
    catch {
        return $false
    }
}

function Start-OpenWebUI {
    # Prefer the Start menu entry; fall back to the uninstall registry's
    # DisplayIcon / InstallLocation.
    $app = Get-StartApps -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match "Open\s*WebUI" } |
        Select-Object -First 1

    if ($app) {
        Start-Process "shell:AppsFolder\($app.AppID)" | Out-Null
        return $true
    }

    $install = Get-OpenWebUIInstall
    if ($install) {
        $icon = $install.DisplayIcon
        if ($icon -and (Test-Path ($icon -replace ',.*$', ''))) {
            Start-Process ($icon -replace ',.*$', '') | Out-Null
            return $true
        }
        if ($install.InstallLocation) {
            $exe = Get-ChildItem $install.InstallLocation -Filter "*.exe" `
                -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($exe) {
                Start-Process $exe.FullName | Out-Null
                return $true
            }
        }
    }

    return $false
}

function Test-VSCode {
    $Locations = @(
        "$env:LOCALAPPDATA\Programs\Microsoft VS Code\Code.exe",
        "$env:ProgramFiles\Microsoft VS Code\Code.exe",
        "${env:ProgramFiles(x86)}\Microsoft VS Code\Code.exe"
    )

    foreach ($Location in $Locations) {
        if (Test-Path $Location) { return $true }
    }

    return (Test-Executable "code")
}

function Test-WSL {
    $Feature = Get-CimInstance `
        -ClassName Win32_OptionalFeature `
        -Filter "Name='Microsoft-Windows-Subsystem-Linux'" `
        -ErrorAction SilentlyContinue

    if ($Feature -and $Feature.InstallState -eq 1) {
        return $true
    }

    if (-not (Test-Executable "wsl.exe")) {
        return $false
    }

    $Version = (wsl.exe --version 2>$null | Out-String) -replace "`0", ""
    return ($LASTEXITCODE -eq 0 -and $Version -match "(?m)^WSL version:")
}

function Get-WSLDistros {
    $raw = (wsl.exe -l -q 2>$null | Out-String) -replace "`0", ""
    return @(
        $raw -split "`r?`n" |
            ForEach-Object { $_.Trim() } |
            Where-Object { $_ -ne "" }
    )
}

function Get-CodeServerAssetUrl {
    $release = Invoke-RestMethod `
        -Uri "https://api.github.com/repos/coder/code-server/releases/latest" `
        -Headers @{ "User-Agent" = "academy-framework" }

    $asset = $release.assets |
        Where-Object { $_.name -match "^code-server-.*-linux-amd64\.tar\.gz$" } |
        Select-Object -First 1

    if (-not $asset) {
        throw "Could not find a linux-amd64 code-server asset in latest release."
    }

    return $asset.browser_download_url
}

# ------------------------------------------------------------
# Wizard Steps
# ------------------------------------------------------------

function Invoke-PrerequisiteCheck {

    Write-Section "Step 1 - Prerequisites (Ollama + model)"

    if (-not (Test-Executable "winget")) {
        Write-Fail "winget is required but not installed."
        return $false
    }
    Write-OK "winget available"

    if (-not (Test-OllamaInstalled)) {
        Write-Warn "Ollama is not installed."
        if (Confirm-Step "Install Ollama via winget now?") {
            Install-WingetPackage -Id "Ollama.Ollama" -Name "Ollama"
            Refresh-Environment
        }
        else {
            Write-Warn "Skipping Ollama install. Open WebUI needs Ollama running on port 11434."
            return $false
        }
    }

    if (-not (Test-OllamaRunning)) {
        Write-Warn "Ollama is installed but not running."
        if (Start-OllamaApp) {
            Write-Host "  Waiting for Ollama to come up..."
            if (-not (Wait-OllamaRunning)) {
                Write-Fail "Ollama did not start. Launch it from the Start menu and re-run this script."
                return $false
            }
        }
        else {
            Write-Fail "Could not find the Ollama app to launch. Start Ollama manually and re-run."
            return $false
        }
    }
    Write-OK "Ollama running at http://localhost:11434"

    if (-not (Test-QwenModel)) {
        Write-Warn "No qwen model found in Ollama."
        if (Confirm-Step "Pull $OllamaModel now? (large download)") {
            ollama pull $OllamaModel
        }
        else {
            Write-Warn "Skipping model pull. Pull one later with: ollama pull $OllamaModel"
        }
    }
    else {
        Write-OK "qwen model present"
    }

    return $true
}

function Invoke-OpenWebUISetup {

    Write-Section "Step 2 - Open WebUI"

    if (Test-OpenWebUI) {
        Write-OK "Open WebUI is already installed."
    }
    else {
        Write-Warn "Open WebUI is not installed."
        if (-not (Confirm-Step "Install the Open WebUI desktop app via winget?")) {
            return
        }

        Install-WingetPackage -Id "OpenWebUI.OpenWebUI" -Name "Open WebUI"
        Refresh-Environment
        Write-OK "Open WebUI installed"
    }

    if (-not (Test-WebUIResponding)) {
        if (Confirm-Step "Launch Open WebUI now?") {
            if (Start-OpenWebUI) {
                Write-Host "  Waiting for Open WebUI to respond on http://localhost:8080..."
                $deadline = (Get-Date).AddSeconds(90)
                while ((Get-Date) -lt $deadline) {
                    if (Test-WebUIResponding) { break }
                    Start-Sleep -Seconds 5
                }
            }
            else {
                Write-Warn "Could not auto-launch. Open 'Open WebUI' from the Start menu."
            }
        }
    }

    if (Test-WebUIResponding) {
        Write-OK "Open WebUI responding at http://localhost:8080"
    }
    else {
        Write-Warn "Open WebUI is not responding yet. First launch can take a minute while it sets up."
    }
}

function Invoke-VSCodeSetup {

    Write-Section "Step 3 - Editor: VS Code desktop"

    if (Test-VSCode) {
        Write-OK "Visual Studio Code is already installed."
    }
    else {
        Write-Warn "Visual Studio Code is not installed."
        if (-not (Confirm-Step "Install VS Code via winget?")) {
            return
        }

        Install-WingetPackage -Id "Microsoft.VisualStudioCode" -Name "Visual Studio Code"
        Refresh-Environment
        Write-OK "VS Code installed"
    }

    if (Test-Path $Workspace) {
        if (Confirm-Step "Open the academy workspace in VS Code now? ($Workspace)") {
            try { code $Workspace } catch { Write-Warn "Could not launch 'code'. Open it manually." }
        }
    }
}

function Invoke-CodeServerWSLSetup {

    Write-Section "Step 3 - Editor: code-server in WSL"

    if (-not (Test-WSL)) {
        Write-Warn "WSL is not installed."
        if (Confirm-Step "Install WSL with Ubuntu now? (requires a Windows restart afterwards)") {
            wsl.exe --install -d Ubuntu
            Write-Fail "WSL installed. Restart Windows, then re-run this script to finish code-server setup."
        }
        else {
            Write-Warn "Skipping code-server setup."
        }
        return
    }

    $distros = @(Get-WSLDistros | Where-Object {
        $_ -notmatch "docker-desktop"
    })

    if ($distros.Count -eq 0) {
        Write-Warn "WSL is installed but no usable distro exists."
        if (Confirm-Step "Install Ubuntu now? (requires a Windows restart afterwards)") {
            wsl.exe --install -d Ubuntu
            Write-Fail "Ubuntu install queued. Restart Windows, then re-run this script."
        }
        return
    }

    if ($distros.Count -eq 1) {
        $distro = $distros[0]
    }
    else {
        Write-Host ""
        for ($i = 0; $i -lt $distros.Count; $i++) {
            Write-Host "  [$($i + 1)] $($distros[$i])"
        }
        Write-Host ""
        $pick = Read-Host "Choose a distro (1-$($distros.Count))"
        $idx = 0
        if (-not [int]::TryParse($pick, [ref]$idx) -or $idx -lt 1 -or $idx -gt $distros.Count) {
            $idx = 1
        }
        $distro = $distros[$idx - 1]
    }

    Write-OK "Using WSL distro: $distro"

    $existing = wsl.exe -d $distro -- bash -lc `
        "command -v code-server" 2>$null

    if ($existing) {
        Write-OK "code-server is already installed in WSL."
    }
    else {
        Write-Warn "code-server is not installed in WSL."
        if (-not (Confirm-Step "Download and install the official standalone release?")) {
            return
        }

        $assetUrl = Get-CodeServerAssetUrl
        Write-Host "  Downloading $assetUrl"

        wsl.exe -d $distro -- bash -lc @"
set -e
mkdir -p ~/.local/bin ~/.local/share
cd /tmp
curl -fsSL -o code-server.tar.gz '$assetUrl'
tar -xzf code-server.tar.gz -C ~/.local/share
CS_DIR=`$(ls -d ~/.local/share/code-server-*-linux-amd64 | head -1)
ln -sf "`$CS_DIR/bin/code-server" ~/.local/bin/code-server
rm -f code-server.tar.gz
echo "Installed: `$CS_DIR"
"@

        if ($LASTEXITCODE -ne 0) {
            Write-Fail "code-server install failed inside WSL."
            return
        }
        Write-OK "code-server installed in WSL"
    }

    # Password for the web UI + start script.
    $secure = Read-Host "Choose a password for code-server (blank = generate one)" -AsSecureString
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    )

    if ([string]::IsNullOrWhiteSpace($plain)) {
        $bytes = New-Object byte[] 12
        [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
        $plain = ([Convert]::ToBase64String($bytes) -replace '[+/=]', '').Substring(0, 16)
        Write-Host "  Generated password: $plain" -ForegroundColor Yellow
    }

    # Write a launcher inside WSL and store the password with 600 perms.
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($plain))
    wsl.exe -d $distro -- bash -lc @"
set -e
mkdir -p ~/.config/code-server
echo '$b64' | base64 -d > ~/.config/code-server/password
chmod 600 ~/.config/code-server/password
cat > ~/start-code-server.sh <<'EOF'
#!/bin/bash
export PASSWORD=`$(cat ~/.config/code-server/password)
exec ~/.local/bin/code-server --bind-addr 127.0.0.1:8443
EOF
chmod +x ~/start-code-server.sh
echo "Launcher written to ~/start-code-server.sh"
"@

    Write-OK "Launcher created: ~/start-code-server.sh (binds 127.0.0.1:8443)"
    Write-Host ""
    Write-Host "  Windows repo is visible inside WSL at /mnt/c/repos/academy-framework"
    Write-Host "  Start it with:  wsl -d $distro -- bash ~/start-code-server.sh"
    Write-Host "  Then open:      http://localhost:8443"

    if (Confirm-Step "Launch code-server now in a new window?") {
        if (Get-Command wt -ErrorAction SilentlyContinue) {
            Start-Process wt -ArgumentList `
                "wsl -d $distro -- bash ~/start-code-server.sh"
        }
        else {
            Start-Process wsl -ArgumentList `
                "-d", $distro, "--", "bash", "$HOME/start-code-server.sh"
        }
    }
}

function Invoke-EditorStep {

    Write-Section "Step 3 - Choose your editor"

    Write-Host "  [1] VS Code desktop"
    Write-Host "  [2] code-server in WSL (browser VS Code, like the docker stack)"
    Write-Host "  [3] Skip"
    Write-Host ""

    $choice = Read-Host "Enter 1, 2 or 3"

    switch ($choice) {
        "1" { Invoke-VSCodeSetup }
        "2" { Invoke-CodeServerWSLSetup }
        "3" { Write-Host "  Skipping editor setup." }
        default { Write-Warn "Unrecognized choice - skipping editor setup." }
    }
}

function Invoke-LMStudioStep {

    Write-Section "Step 4 - GPU inference (optional)"

    Write-Host "  Ollama in Docker runs on CPU. LM Studio can use your"
    Write-Host "  GPU (Intel Arc via Vulkan, NVIDIA via CUDA) for much"
    Write-Host "  faster inference."
    Write-Host ""

    if (-not (Confirm-Step "Set up LM Studio now?")) {
        return
    }

    $script = Join-Path $PSScriptRoot "setup_lmstudio.ps1"
    if (Test-Path $script) {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script
    }
    else {
        Write-Warn "setup_lmstudio.ps1 not found next to this script."
    }
}

function Show-Summary {

    Write-Section "Done"

    Write-Host "  Open WebUI : http://localhost:8080  (auto-connects to Ollama)"
    Write-Host "  Ollama     : http://localhost:11434  (model: $OllamaModel)"
    Write-Host "  code-server: http://localhost:8443  (if installed via WSL)"
    Write-Host "  Workspace  : $Workspace"
    Write-Host ""
    Write-Host "  Log saved to: $LogFile"
}

function Invoke-Validate {

    Write-Section "Validation"

    $distros = Get-WSLDistros

    $report = [ordered]@{
        Winget          = [bool](Get-Command winget -ErrorAction SilentlyContinue)
        OllamaInstalled = Test-OllamaInstalled
        OllamaRunning   = Test-OllamaRunning
        QwenModel       = Test-QwenModel
        OpenWebUI       = Test-OpenWebUI
        WebUIResponding = Test-WebUIResponding
        VSCode          = Test-VSCode
        WSL             = Test-WSL
        WSLDistros      = ($distros -join ", ")
    }

    $report.GetEnumerator() | ForEach-Object {
        $color = if ($_.Value) { "Green" } else { "Red" }
        Write-Host ("{0,-16} {1}" -f $_.Key, $_.Value) -ForegroundColor $color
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
    Write-Host " Academy Workbench Setup (native - no Docker)"
    Write-Host "================================================="
    Write-Host ""

    if (-not (Invoke-PrerequisiteCheck)) {
        Write-Warn "Prerequisites incomplete - continuing anyway."
    }

    Invoke-OpenWebUISetup
    Invoke-EditorStep
    Invoke-LMStudioStep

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
