<#
Create shortcuts on the current user's Desktop for the Ultra Fast IP Scanner project.

Creates two shortcuts:
 - "Ultra Fast IP Scanner.lnk" -> points to the release binary under target\release\*.exe (if found)
 - "Ultra Fast IP Scanner (dev).lnk" -> opens PowerShell and runs `cargo run` in the project directory

Usage:
  .\create_shortcuts.ps1        # creates shortcuts, no admin required
  .\create_shortcuts.ps1 -Force # overwrite existing shortcuts

Notes:
 - Ensure you've built the release binary (`cargo build --release`) if you want the release shortcut to work.
 - The dev shortcut opens PowerShell and runs `cargo run` (keeps the window open on exit).
#>

param([switch]$Force)

Set-StrictMode -Version Latest
$projectDir = $PSScriptRoot
$desktop = [Environment]::GetFolderPath('Desktop')
$wsh = New-Object -ComObject WScript.Shell

function New-Shortcut {
    param(
        [string]$Path,
        [string]$Target,
        [string]$Arguments = '',
        [string]$WorkingDirectory = '',
        [string]$IconLocation = ''
    )
    if ((Test-Path $Path) -and -not $Force) {
        Write-Host "Shortcut already exists: $Path (use -Force to overwrite)"
        return
    }
    $sc = $wsh.CreateShortcut($Path)
    $sc.TargetPath = $Target
    if ($Arguments -ne '') { $sc.Arguments = $Arguments }
    if ($WorkingDirectory -ne '') { $sc.WorkingDirectory = $WorkingDirectory }
    if ($IconLocation -ne '') { $sc.IconLocation = $IconLocation }
    $sc.Save()
    Write-Host "Created: $Path -> $Target $Arguments"
}

# 1) Find release executable (first exe under target\release)
$releaseExe = $null
$relDir = Join-Path $projectDir 'target\release'
if (Test-Path $relDir) {
    $exe = Get-ChildItem -Path $relDir -Filter *.exe -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($exe) { $releaseExe = $exe.FullName }
}

if ($releaseExe) {
    $linkPath = Join-Path $desktop 'Ultra Fast IP Scanner.lnk'
    New-Shortcut -Path $linkPath -Target $releaseExe -WorkingDirectory (Split-Path $releaseExe -Parent) -IconLocation $releaseExe
} else {
    Write-Warning "No release executable found under target\\release. Build with: cargo build --release"
}

# 2) Create dev shortcut that opens PowerShell and runs cargo run
$devLinkPath = Join-Path $desktop 'Ultra Fast IP Scanner (dev).lnk'
# Command to run in PowerShell; keep window open after run
$psCmd = "Set-Location -LiteralPath '$projectDir'; cargo run"
# Use -NoExit so user can see output after run; escape inner quotes with backtick
$arguments = "-NoProfile -ExecutionPolicy Bypass -NoExit -Command `"$psCmd`""
New-Shortcut -Path $devLinkPath -Target (Get-Command powershell).Source -Arguments $arguments -WorkingDirectory $projectDir

Write-Host "Shortcuts creation complete."
