<# 
.SYNOPSIS
    Install script for the coding agent - creates global `agent` command on Windows

.DESCRIPTION
    Installs the agent, creates a wrapper script, sets up PATH, and configures API key
#>

param()

# Colors
$Red = "$([char]27)[31m"
$Green = "$([char]27)[32m"
$Yellow = "$([char]27)[33m"
$Blue = "$([char]27)[34m"
$NC = "$([char]27)[0m"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$AgentScript = Join-Path $ScriptDir "agent.py"

Write-Host "${Blue}╔══════════════════════════════════════════════════════════════╗${NC}"
Write-Host "${Blue}║         Coding Agent - Installation Script (Windows)         ║${NC}"
Write-Host "${Blue}╚══════════════════════════════════════════════════════════════╝${NC}"
Write-Host ""

# Check if agent.py exists
if (-not (Test-Path $AgentScript)) {
    Write-Host "${Red}Error: agent.py not found in $ScriptDir${NC}"
    exit 1
}

# Check Python
Write-Host "${Yellow}Checking Python...${NC}"
if (-not (Get-Command python -ErrorAction SilentlyContinue) -and -not (Get-Command python3 -ErrorAction SilentlyContinue)) {
    Write-Host "${Red}Error: python not found. Please install Python 3.8+ from https://python.org${NC}"
    exit 1
}

$PythonCmd = if (Get-Command python -ErrorAction SilentlyContinue) { "python" } else { "python3" }
$PythonVersion = & $PythonCmd --version
Write-Host "${Green}✓ $PythonVersion found${NC}"

# Install dependencies
Write-Host "${Yellow}Installing Python dependencies...${NC}"
try {
    & $PythonCmd -m pip install --quiet openai python-dotenv rich prompt_toolkit psutil
    Write-Host "${Green}✓ Dependencies installed${NC}"
} catch {
    Write-Host "${Red}Failed to install dependencies. Try: $PythonCmd -m pip install openai python-dotenv rich prompt_toolkit psutil${NC}"
    exit 1
}

# Create install directory
$InstallDir = Join-Path $env:LOCALAPPDATA "coding-agent"
if (-not (Test-Path $InstallDir)) {
    New-Item -ItemType Directory -Path $InstallDir | Out-Null
}

# Copy agent.py
Copy-Item $AgentScript -Destination (Join-Path $InstallDir "agent.py") -Force
Write-Host "${Green}✓ Agent script copied to $InstallDir${NC}"

# Create wrapper scripts
$WrapperBat = Join-Path $InstallDir "agent.bat"
$WrapperPs1 = Join-Path $InstallDir "agent.ps1"

# Batch wrapper - passes current directory as first argument
@"
@echo off
"$PythonCmd" "$InstallDir\agent.py" "%CD%" %*
"@ | Set-Content $WrapperBat -Encoding ASCII

# PowerShell wrapper
@"
param([string[]]`$Args)
& `$env:PYTHON_CMD "`$env:AGENT_DIR\agent.py" (Get-Location).Path `@Args
"@ | Set-Content $WrapperPs1 -Encoding UTF8

Write-Host "${Green}✓ Wrapper scripts created${NC}"

# Add install directory to user PATH
$UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
$InstallDirInPath = $UserPath -split ';' | Where-Object { $_ -eq $InstallDir }

if (-not $InstallDirInPath) {
    Write-Host "${Yellow}⚠ Adding $InstallDir to user PATH...${NC}"
    $NewPath = if ($UserPath) { "$UserPath;$InstallDir" } else { $InstallDir }
    [Environment]::SetEnvironmentVariable("Path", $NewPath, "User")
    Write-Host "${Green}✓ Added to user PATH${NC}"
    Write-Host "${Yellow}Note: Restart your terminal/PowerShell for PATH changes to take effect${NC}"
} else {
    Write-Host "${Green}✓ Already in PATH${NC}"
}

# Set persistent environment variables for the wrapper
[Environment]::SetEnvironmentVariable("PYTHON_CMD", $PythonCmd, "User")
[Environment]::SetEnvironmentVariable("AGENT_DIR", $InstallDir, "User")

# Setup .env with API key
Write-Host ""
Write-Host "${Yellow}Setting up API key...${NC}"
$EnvFile = Join-Path $InstallDir ".env"

if (Test-Path $EnvFile) {
    Write-Host "${Green}✓ .env already exists at $EnvFile${NC}"
    $Overwrite = Read-Host "Overwrite? [y/N]"
    if ($Overwrite -notmatch '^[Yy]$') {
        Write-Host "Keeping existing .env"
    } else {
        $SetupEnv = $true
    }
} else {
    $SetupEnv = $true
}

if ($SetupEnv) {
    Write-Host ""
    Write-Host "Get your API key from: https://freellmapi.example.com (or your provider)"
    $ApiKey = Read-Host -AsSecureString "Enter your FREELLMAPI_KEY"
    $ApiKeyPlain = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto([System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($ApiKey))
    
    if ($ApiKeyPlain) {
        "FREELLMAPI_KEY=$ApiKeyPlain" | Set-Content $EnvFile -Encoding UTF8
        Write-Host "${Green}✓ API key saved to $EnvFile${NC}"
    } else {
        Write-Host "${Yellow}No key entered. You can add it later by editing $EnvFile${NC}"
    }
}

# Optional: Set base URL and model
$CustomBase = Read-Host "Set custom FREELLMAPI_BASE_URL? [y/N]"
if ($CustomBase -match '^[Yy]$') {
    $BaseUrl = Read-Host "Enter base URL (default: http://127.0.0.1:31415/v1)"
    if ($BaseUrl) {
        "FREELLMAPI_BASE_URL=$BaseUrl" | Add-Content $EnvFile -Encoding UTF8
        Write-Host "${Green}✓ Base URL saved${NC}"
    }
}

$CustomModel = Read-Host "Set custom FREELLMAPI_MODEL? [y/N]"
if ($CustomModel -match '^[Yy]$') {
    $Model = Read-Host "Enter model (default: auto)"
    if ($Model) {
        "FREELLMAPI_MODEL=$Model" | Add-Content $EnvFile -Encoding UTF8
        Write-Host "${Green}✓ Model saved${NC}"
    }
}

Write-Host ""
Write-Host "${Green}╔══════════════════════════════════════════════════════════════╗${NC}"
Write-Host "${Green}║  Installation complete!                                       ║${NC}"
Write-Host "${Green}╚══════════════════════════════════════════════════════════════╝${NC}"
Write-Host ""
Write-Host "Usage:"
Write-Host "  ${Blue}agent${NC}                    # Run in current directory"
Write-Host "  ${Blue}agent --yes${NC}             # Auto-approve commands"
Write-Host "  ${Blue}agent --non-streaming${NC}   # Disable streaming"
Write-Host ""
Write-Host "Config file: $EnvFile"
Write-Host ""
Write-Host "${Yellow}Note: Restart your terminal/PowerShell for PATH changes to take effect${NC}"