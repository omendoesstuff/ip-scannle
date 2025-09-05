<#
Simple backup and restore script for the Rust IP Scanner project.

Usage:
  # Create a timestamped backup of the project folder (skips target, backups, .git)
  .\backup.ps1

  # Create backup to a custom directory
  .\backup.ps1 -OutDir C:\temp\mybackups

  # Restore from an existing archive file (provide full path)
  .\backup.ps1 -Restore -Archive C:\path\to\backups\backup-2025-09-05_12-00-00.zip

Notes:
 - This script uses Compress-Archive which is available in Windows PowerShell 5.1 and later.
 - By default it stores archives in a 'backups' folder next to the script.
 - Excludes typical build/artifacts folders to keep archives small: 'target', 'backups', '.git'.
#>

param(
    [string]$ProjectDir = $PSScriptRoot,
    [string]$OutDir = "$PSScriptRoot\backups",
    [switch]$Restore,
    [string]$Archive = ''
)

Set-StrictMode -Version Latest

function New-DirectoryIfMissing {
    param([string]$d)
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d | Out-Null }
}

if ($Restore) {
    if ([string]::IsNullOrWhiteSpace($Archive)) {
        Write-Error "When using -Restore you must supply -Archive with the path to a backup zip file."
        exit 1
    }
    if (-not (Test-Path $Archive)) {
        Write-Error "Archive not found: $Archive"
        exit 1
    }
    Write-Host "Restoring archive $Archive into $ProjectDir ..."
    try {
        Expand-Archive -Path $Archive -DestinationPath $ProjectDir -Force
        Write-Host "Restore complete."
    } catch {
        Write-Error "Restore failed: $_"
        exit 1
    }
    return
}

# Create backup
New-DirectoryIfMissing -d $OutDir
$ts = (Get-Date).ToString("yyyy-MM-dd_HH-mm-ss")
$archiveName = "backup-$ts.zip"
$archivePath = Join-Path $OutDir $archiveName

# Build list of files to include (exclude build artifacts & backups)
$exclude = @('target','backups','.git')
Write-Host "Creating backup of $ProjectDir -> $archivePath"

# Collect paths
$items = Get-ChildItem -Path $ProjectDir -Recurse -Force | Where-Object {
    # Skip directories matching exclude list
    foreach ($e in $exclude) { if ($_.FullName -like (Join-Path $ProjectDir "$e*")) { return $false } }
    return $true
} | ForEach-Object { $_.FullName }

if ($items.Count -eq 0) {
    Write-Warning "No files found to archive."
    exit 0
}

try {
    Compress-Archive -Path $items -DestinationPath $archivePath -Force
    Write-Host "Backup saved: $archivePath"
} catch {
    Write-Error "Failed to create backup: $_"
    exit 1
}
