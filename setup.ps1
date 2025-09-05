<#
PowerShell setup script for the Rust IP Scanner project (Windows PowerShell).
This script will:
 - Install Rust toolchain (rustup) if cargo is missing
 - Optionally download & run Visual Studio Build Tools (C++ build tools) to provide link.exe
 - Fetch Cargo dependencies (cargo fetch) or optionally build the project (cargo build --release)

Usage:
  .\setup.ps1                # interactive; prompts before heavy installs
  .\setup.ps1 -AutoConfirm   # run non-interactively where possible (prompts suppressed)
  .\setup.ps1 -Build         # run `cargo build --release` after fetching (slow)
  .\setup.ps1 -InstallVS     # force attempt to download & run Visual Studio Build Tools (requires admin)

Note: Installing Visual Studio Build Tools requires admin privileges and a long download (~1GB+).
#>

param(
    [switch]$AutoConfirm,
    [switch]$InstallVS,
    [switch]$Build
)

Set-StrictMode -Version Latest
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
Write-Host "Script folder: $scriptDir"

function Test-CommandExists {
    param([string]$Name)
    return $null -ne (Get-Command $Name -ErrorAction SilentlyContinue)
}

# 1) Ensure Rust (cargo) is present
if (-not (Test-CommandExists -Name 'cargo')) {
    Write-Host "cargo not found. Installing rustup (Rust toolchain)..."
    $rustupUrl = "https://static.rust-lang.org/rustup/dist/x86_64-pc-windows-msvc/rustup-init.exe"
    $tmp = [System.IO.Path]::Combine($env:TEMP, "rustup-init.exe")
    try {
        Write-Host "Downloading rustup-init.exe..."
        Invoke-WebRequest -Uri $rustupUrl -OutFile $tmp -UseBasicParsing -ErrorAction Stop
    } catch {
        Write-Error "Failed to download rustup-init.exe: $_"
        exit 1
    }

    Write-Host "Running rustup installer (this will install the stable toolchain)..."
    $proc = Start-Process -FilePath $tmp -ArgumentList "-y" -Wait -PassThru
    if ($proc.ExitCode -ne 0) {
        Write-Error "rustup installer exited with code $($proc.ExitCode). Please run $tmp manually."
        exit 1
    }
    # make cargo available in this session
    $cargoPath = Join-Path $env:USERPROFILE ".cargo\bin"
    if (Test-Path $cargoPath) { $env:PATH = "$cargoPath;$env:PATH" }
    Write-Host "Rust installed. cargo version:"
    & cargo --version
} else {
    Write-Host "cargo found: $((Get-Command cargo).Source)"
    & cargo --version
}

# 2) Check for MSVC linker (link.exe) which is required to build native windows targets
$hasLink = Test-CommandExists -Name 'link.exe'
if (-not $hasLink) {
    Write-Warning "link.exe not found in PATH. The MSVC build tools (Visual Studio Build Tools) are required to compile some crates on Windows."
    if ($InstallVS -or $AutoConfirm) {
        Write-Host "Will attempt to download and run Visual Studio Build Tools (requires admin)."
        $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        if (-not $isAdmin) {
            Write-Error "Administrator privileges are required to install Visual Studio Build Tools. Please re-run PowerShell as Administrator and re-run: .\setup.ps1 -InstallVS"
        } else {
            $vsUrl = "https://aka.ms/vs/17/release/vs_BuildTools.exe"
            $vsTmp = [System.IO.Path]::Combine($env:TEMP, "vs_BuildTools.exe")
            Write-Host "Downloading Visual Studio Build Tools (bootstrapper)... this may take a while (~1GB)."
            try {
                Invoke-WebRequest -Uri $vsUrl -OutFile $vsTmp -UseBasicParsing -ErrorAction Stop
            } catch {
                Write-Error "Failed to download Visual Studio Build Tools bootstrapper: $_"
                exit 1
            }
            # Install C++ build tools silently
            $vsArgs = "--add Microsoft.VisualStudio.Workload.VCTools --add Microsoft.VisualStudio.Component.VC.Tools.x86.x64 --quiet --wait --norestart --nocache"
            Write-Host "Starting Visual Studio Build Tools installer (silent)."
            $proc = Start-Process -FilePath $vsTmp -ArgumentList $vsArgs -Wait -PassThru
            if ($proc.ExitCode -ne 0) {
                Write-Error "Visual Studio installer exited with code $($proc.ExitCode). You may need to run it manually: $vsTmp"
            } else {
                Write-Host "Visual Studio Build Tools installed. You may need to restart your shell to get link.exe in PATH."
            }
        }
    } else {
        Write-Host "To install Visual Studio Build Tools, re-run this script with -InstallVS or install them manually (Desktop development with C++ workload)."
    }
} else {
    Write-Host "MSVC linker found: $((Get-Command link.exe).Source)"
}

# 3) Fetch Cargo dependencies (or build if requested)
Push-Location $scriptDir
try {
    if ($Build) {
        Write-Host "Running 'cargo build --release' (this will compile the project; may take long)..."
        $proc = Start-Process -FilePath "cargo" -ArgumentList "build --release" -NoNewWindow -Wait -PassThru
        if ($proc.ExitCode -ne 0) { Write-Error "cargo build failed with code $($proc.ExitCode)" }
        else { Write-Host "Build finished successfully." }
    } else {
        Write-Host "Running 'cargo fetch' to download all crate dependencies..."
        $proc = Start-Process -FilePath "cargo" -ArgumentList "fetch" -NoNewWindow -Wait -PassThru
        if ($proc.ExitCode -ne 0) { Write-Error "cargo fetch failed with code $($proc.ExitCode)" }
        else { Write-Host "Dependencies downloaded." }
    }
} finally {
    Pop-Location
}

Write-Host "Setup complete. If you installed rustup just now, restart your PowerShell session (or open a new terminal) before building or running the app."
