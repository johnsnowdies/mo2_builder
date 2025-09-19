# Simple test version of MO2 Patch Builder for automated testing
param(
    [string]$Version = "0.1.1"
)

# Load configuration
$config = Get-Content ".\config.json" -Raw | ConvertFrom-Json
Write-Host "=== MO2 Patch Builder Test ===" -ForegroundColor Magenta

# Find mod folders
$modFolders = Get-ChildItem -Path $config.modOrganizer.modsPath -Directory | 
    Where-Object { $_.Name -match '^\d+\.' } |
    Sort-Object { [int]($_.Name -split '\.')[0] }

Write-Host "Found $($modFolders.Count) mod folders" -ForegroundColor Cyan

# Prepare paths (use absolute paths)
$buildsPath = [System.IO.Path]::GetFullPath($config.modOrganizer.buildsPath)
$patchesPath = [System.IO.Path]::GetFullPath($config.modOrganizer.patchesPath)
$currentBuildPath = Join-Path $buildsPath "current"
$previousBuildPath = Join-Path $buildsPath "previous"

# Create directories
@($buildsPath, $patchesPath) | ForEach-Object {
    if (-not (Test-Path $_)) {
        New-Item -ItemType Directory -Path $_ -Force | Out-Null
    }
}

# Build mod
Write-Host "Building mod..." -ForegroundColor Yellow
if (Test-Path $currentBuildPath) {
    Remove-Item $currentBuildPath -Recurse -Force
}
New-Item -ItemType Directory -Path $currentBuildPath -Force | Out-Null

$totalFiles = 0
foreach ($modFolder in $modFolders) {
    Write-Host "Processing: $($modFolder.Name)" -ForegroundColor Gray
    
    $sourceFiles = Get-ChildItem -Path $modFolder.FullName -Recurse -File
    
    foreach ($file in $sourceFiles) {
        $modFolderPath = $modFolder.FullName.TrimEnd('\')
        $relativePath = $file.FullName.Substring($modFolderPath.Length + 1)
        $targetPath = Join-Path $currentBuildPath $relativePath
        $targetDir = Split-Path $targetPath -Parent
        
        if (-not (Test-Path $targetDir)) {
            New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
        }
        
        Copy-Item $file.FullName $targetPath -Force
        $totalFiles++
    }
}

Write-Host "Build completed. Files copied: $totalFiles" -ForegroundColor Green

# Check if this is first build
if (-not (Test-Path $previousBuildPath)) {
    Write-Host "First build - saving as initial" -ForegroundColor Yellow
    Move-Item $currentBuildPath $previousBuildPath
    Write-Host "Initial build saved" -ForegroundColor Green
    return
}

# Compare builds
Write-Host "Comparing builds..." -ForegroundColor Yellow
$changes = @{
    Added = @()
    Modified = @()
}

# Get file lists
$newFiles = @{}
$oldFiles = @{}

$currentBuildPathTrimmed = $currentBuildPath.TrimEnd('\')
Get-ChildItem $currentBuildPath -Recurse -File | ForEach-Object {
    $relativePath = $_.FullName.Substring($currentBuildPathTrimmed.Length + 1)
    $newFiles[$relativePath] = Get-FileHash $_.FullName
}

$previousBuildPathTrimmed = $previousBuildPath.TrimEnd('\')
Get-ChildItem $previousBuildPath -Recurse -File | ForEach-Object {
    $relativePath = $_.FullName.Substring($previousBuildPathTrimmed.Length + 1)
    $oldFiles[$relativePath] = Get-FileHash $_.FullName
}

# Find changes
foreach ($file in $newFiles.Keys) {
    if (-not $oldFiles.ContainsKey($file)) {
        $changes.Added += $file
        Write-Host "  Added: $file" -ForegroundColor Green
    }
    elseif ($newFiles[$file].Hash -ne $oldFiles[$file].Hash) {
        $changes.Modified += $file
        Write-Host "  Modified: $file" -ForegroundColor Yellow
    }
}

$totalChanges = $changes.Added.Count + $changes.Modified.Count

if ($totalChanges -eq 0) {
    Write-Host "No changes detected" -ForegroundColor Green
    Remove-Item $currentBuildPath -Recurse -Force
    return
}

Write-Host "Creating patch v$Version..." -ForegroundColor Yellow

# Create patch directory
$tempPatchDir = Join-Path $env:TEMP "mo2_patch_test"
if (Test-Path $tempPatchDir) {
    Remove-Item $tempPatchDir -Recurse -Force
}
New-Item -ItemType Directory -Path $tempPatchDir -Force | Out-Null

# Copy changed files
$filesToPatch = $changes.Added + $changes.Modified
foreach ($file in $filesToPatch) {
    $sourcePath = Join-Path $currentBuildPath $file
    $targetPath = Join-Path $tempPatchDir $file
    $targetDir = Split-Path $targetPath -Parent
    
    if (-not (Test-Path $targetDir)) {
        New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
    }
    
    Copy-Item $sourcePath $targetPath -Force
    Write-Host "  Copied: $file" -ForegroundColor Gray
}

# Create changelog
$changelog = @"
# Changelog for version $Version

## Changes:
- Modified: $($changes.Modified.Count) files
- Added: $($changes.Added.Count) files

## Files changed:
$($filesToPatch | ForEach-Object { "- $_" } | Out-String)

Generated automatically for testing.
"@

$changelogPath = Join-Path $tempPatchDir "changelog-$Version.txt"
$changelog | Out-File -FilePath $changelogPath -Encoding UTF8

# Create ZIP archive
$archiveName = "patch-$Version.zip"
$archivePath = Join-Path $patchesPath $archiveName

if (Test-Path $archivePath) {
    Remove-Item $archivePath -Force
}

Compress-Archive -Path "$tempPatchDir\*" -DestinationPath $archivePath -CompressionLevel Optimal

Write-Host "Patch created: $archivePath" -ForegroundColor Green
Write-Host "Files in patch: $($filesToPatch.Count)" -ForegroundColor Gray

# Replace old build
Remove-Item $previousBuildPath -Recurse -Force
Move-Item $currentBuildPath $previousBuildPath

# Cleanup
Remove-Item $tempPatchDir -Recurse -Force

Write-Host "=== Test completed successfully ===" -ForegroundColor Magenta