<#
.SYNOPSIS
    Academy Framework Installer

.DESCRIPTION
    Installs and maintains a local AI development workstation.

.PARAMETER Repair
    Repairs missing components.

.PARAMETER Validate
    Validates installation.

.PARAMETER Doctor
    Quick health check.

.PARAMETER Diagnostics
    Generates support bundle.

.EXAMPLE
    .\install.ps1

.EXAMPLE
    .\install.ps1 -Repair

.EXAMPLE
    .\install.ps1 -Validate

.EXAMPLE
    .\install.ps1 -Doctor

.EXAMPLE
    .\install.ps1 -Diagnostics
#>

[CmdletBinding()]
param(
    [switch]$Repair,
    [switch]$Validate,
    [switch]$Doctor,
    [switch]$Diagnostics
)

$ErrorActionPreference = "Stop"

# ------------------------------------------------------------
# Globals
# ------------------------------------------------------------

$FrameworkRoot = Join-Path $env:LOCALAPPDATA "AcademyFramework"
$LogDir = Join-Path $FrameworkRoot "Logs"
$DiagnosticDir = Join-Path $FrameworkRoot "Diagnostics"
$Workspace = Join-Path $HOME "academy-workspace"

New-Item -ItemType Directory -Force -Path $FrameworkRoot | Out-Null
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
New-Item -ItemType Directory -Force -Path $DiagnosticDir | Out-Null

$LogFile = Join-Path `
    $LogDir `
    "install_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"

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

function Test-Executable {
    param([string]$Name)

    return $null -ne (
        Get-Command $Name -ErrorAction SilentlyContinue
    )
}

function Test-WindowsOS {
    return $env:OS -eq "Windows_NT"
}

function Refresh-Environment {

    $MachinePath =
        [System.Environment]::GetEnvironmentVariable(
            "Path",
            "Machine"
        )

    $UserPath =
        [System.Environment]::GetEnvironmentVariable(
            "Path",
            "User"
        )

    $env:Path = "$MachinePath;$UserPath"
}

function Install-WingetPackage {

    param(
        [string]$Id,
        [string]$Name
    )

    Write-Host "Installing $Name..."

    winget install `
        --id $Id `
        -e `
        --accept-package-agreements `
        --accept-source-agreements

    Refresh-Environment
}

function Ensure-Folder {

    param([string]$Path)

    New-Item `
        -ItemType Directory `
        -Force `
        -Path $Path | Out-Null
}

function Test-Internet {

    try {

        $r = Test-NetConnection `
            github.com `
            -Port 443 `
            -WarningAction SilentlyContinue

        return $r.TcpTestSucceeded
    }
    catch {

        return $false
    }
}

# ------------------------------------------------------------
# Validation Functions
# ------------------------------------------------------------

function Test-Git {
    return (Test-Executable "git")
}

function Test-Python {
    return (Test-Executable "python")
}

function Test-Pip {
    return (Test-Executable "pip")
}

function Test-Ollama {
    return (Test-Executable "ollama")
}

function Test-Aider {
    return (Test-Executable "aider")
}

function Test-WSL {

    $Feature = Get-CimInstance `
        -ClassName Win32_OptionalFeature `
        -Filter "Name='Microsoft-Windows-Subsystem-Linux'"

    if ($Feature.InstallState -eq 1) {
        return $true
    }

    if (-not (Test-Executable "wsl.exe")) {
        return $false
    }

    $Version = (wsl.exe --version 2>$null | Out-String) -replace "`0", ""

    return $LASTEXITCODE -eq 0 -and $Version -match "(?m)^WSL version:"
}

function Test-VSCode {

    $Locations = @(
        "$env:LOCALAPPDATA\Programs\Microsoft VS Code\Code.exe",
        "$env:ProgramFiles\Microsoft VS Code\Code.exe",
        "${env:ProgramFiles(x86)}\Microsoft VS Code\Code.exe"
    )

    foreach ($Location in $Locations) {

        if (Test-Path $Location) {
            return $true
        }
    }

    return $false
}

function Test-QwenModel {

    if (-not (Test-Ollama)) {
        return $false
    }

    try {

        $Models = ollama list 2>$null | Out-String

        return $Models -match "qwen"
    }
    catch {

        return $false
    }
}

# ------------------------------------------------------------
# Installation Functions
# ------------------------------------------------------------

function Install-Git {

    if (-not (Test-Git)) {

        Install-WingetPackage `
            -Id "Git.Git" `
            -Name "Git"
    }
}

function Install-VSCode {

    if (-not (Test-VSCode)) {

        Install-WingetPackage `
            -Id "Microsoft.VisualStudioCode" `
            -Name "Visual Studio Code"
    }
}

function Install-Python {

    if (-not (Test-Python)) {

        Install-WingetPackage `
            -Id "Python.Python.3.12" `
            -Name "Python"
    }
}

function Install-Ollama {

    if (-not (Test-Ollama)) {

        Install-WingetPackage `
            -Id "Ollama.Ollama" `
            -Name "Ollama"
    }
}

function Install-Aider {

    if (-not (Test-Pip)) {

        throw "pip not installed"
    }

    if (-not (Test-Aider)) {

        python -m pip install `
            --upgrade `
            aider-chat

        Refresh-Environment
    }
}

function Ensure-WSL {

    if (-not (Test-WindowsOS) -or (Test-WSL)) {
        return
    }

    Write-Host "Installing Windows Subsystem for Linux..."

    wsl.exe --install --no-distribution

    if ($LASTEXITCODE -ne 0) {
        throw "WSL installation failed with exit code $LASTEXITCODE."
    }

    throw "WSL was installed. Restart Windows, then run the installer again."
}

function Install-Model {

    if (-not (Test-QwenModel)) {

        Write-Host "Downloading qwen2.5-coder:7b..."

        ollama pull qwen2.5-coder:7b
    }
}

function Create-Workspace {

    Ensure-Folder $Workspace

    @(
        "docs",
        "examples",
        "exercises",
        "lessons",
        "projects"
    ) | ForEach-Object {

        Ensure-Folder (
            Join-Path $Workspace $_
        )
    }

    $Readme = Join-Path $Workspace "README.md"

    if (-not (Test-Path $Readme)) {

@"
# Academy Workspace

Your local AI workstation is ready.

Try:

aider --model ollama/qwen2.5-coder:7b
"@ | Set-Content $Readme
    }
}

# ------------------------------------------------------------
# Health Check
# ------------------------------------------------------------

function Get-HealthReport {

    [PSCustomObject]@{
        Git      = Test-Git
        Python   = Test-Python
        Pip      = Test-Pip
        VSCode   = Test-VSCode
        Ollama   = Test-Ollama
        Aider    = Test-Aider
        Model    = Test-QwenModel
        Internet = Test-Internet
    }
}

function Show-HealthReport {

    $r = Get-HealthReport

    Write-Host ""
    Write-Host "Health Report"
    Write-Host ""

    $r.PSObject.Properties |
        ForEach-Object {

            $Color =
                if ($_.Value) {
                    "Green"
                }
                else {
                    "Red"
                }

            Write-Host `
                ("{0,-10} {1}" -f $_.Name,$_.Value) `
                -ForegroundColor $Color
        }
}

# ------------------------------------------------------------
# Diagnostics
# ------------------------------------------------------------

function Invoke-Diagnostics {

    Write-Section "Diagnostics"

    $Now = Get-Date -Format "yyyyMMdd_HHmmss"

    $JsonFile = Join-Path `
        $DiagnosticDir `
        "diagnostics.json"

    $SupportZip = Join-Path `
        $DiagnosticDir `
        "support_$Now.zip"

    $ComputerInfo = Get-ComputerInfo

    $Data = [ordered]@{

        Timestamp = Get-Date

        System = @{
            OS = $ComputerInfo.WindowsProductName
            Build = $ComputerInfo.OsBuildNumber

            MemoryGB =
                [math]::Round(
                    ($ComputerInfo.CsTotalPhysicalMemory / 1GB),
                    2
                )
        }

        Health = Get-HealthReport

        Workspace = $Workspace

        Path = $env:PATH
    }

    $Data |
        ConvertTo-Json -Depth 10 |
        Set-Content $JsonFile

    if (Test-Path $SupportZip) {
        Remove-Item $SupportZip -Force
    }

    Compress-Archive `
        -Path $JsonFile `
        -DestinationPath $SupportZip `
        -Force

    Write-Host ""
    Write-Host "Diagnostics saved:"
    Write-Host $JsonFile

    Write-Host ""
    Write-Host "Support bundle:"
    Write-Host $SupportZip
}

# ------------------------------------------------------------
# Doctor
# ------------------------------------------------------------

function Invoke-Doctor {

    Write-Section "Doctor"

    Show-HealthReport

    Write-Host ""

    if (-not (Test-Git)) {
        Write-Host "[!] Git missing"
    }

    if (-not (Test-Python)) {
        Write-Host "[!] Python missing"
    }

    if (-not (Test-Ollama)) {
        Write-Host "[!] Ollama missing"
    }

    if (-not (Test-Aider)) {
        Write-Host "[!] Aider missing"
    }

    if (-not (Test-QwenModel)) {
        Write-Host "[!] qwen model missing"
    }
}

# ------------------------------------------------------------
# Main
# ------------------------------------------------------------

try {

    if (-not (Test-Executable "winget")) {

        throw "winget is required but not installed."
    }

    if ($Validate) {

        Write-Section "Validation"

        Show-HealthReport

        exit 0
    }

    if ($Doctor) {

        Invoke-Doctor
        exit 0
    }

    if ($Diagnostics) {

        Invoke-Diagnostics
        exit 0
    }

    Write-Section "Academy Framework Setup"

    Ensure-WSL

    Install-Git
    Install-VSCode
    Install-Python

    Refresh-Environment

    Install-Ollama
    Install-Aider
    Install-Model

    Create-Workspace

    Write-Section "Complete"

    Show-HealthReport

    Write-
    Write-Host "Workspace:"
    Write-Host $Workspace

    try {
        code $Workspace
    }
    catch {
    }
}
catch {

    Write-Host ""
    Write-Host "INSTALL FAILED" `
        -ForegroundColor Red

    Write-Host $_.Exception.Message `
        -ForegroundColor Red

    Write-Host ""
    Write-Host "Log:"
    Write-Host $LogFile

    exit 1
}
finally {

    Stop-Transcript | Out-Null
}