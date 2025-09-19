# MO2 Patch Builder
# Script for automating ModOrganizer2 patch building and creation
# Author: Eslider + GitHub Copilot (Claude Sonnet 4)
# Version: 1.0

param(
    [string]$ConfigPath = ".\config.json",
    [switch]$Help,
    [switch]$Init
)

# Global variables
$script:Config = $null
$script:ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:BuildsPath = $null

# Function to get version number for patch naming
function Get-NextVersionNumber {
    $metadataDir = Join-Path $script:BuildsPath "metadata"
    $versionFile = Join-Path $metadataDir "version.txt"
    
    if (Test-Path $versionFile) {
        $currentVersion = Get-Content $versionFile -Raw
        $versionParts = $currentVersion.Trim() -split '\.'
        $patch = [int]$versionParts[2] + 1
        return "$($versionParts[0]).$($versionParts[1]).$patch"
    }
    return "1.0.0"
}

# Function to save version number
function Save-VersionNumber {
    param([string]$Version)
    
    $metadataDir = Join-Path $script:BuildsPath "metadata"
    if (-not (Test-Path $metadataDir)) {
        New-Item -Path $metadataDir -ItemType Directory -Force | Out-Null
    }
    
    $versionFile = Join-Path $metadataDir "version.txt"
    $Version | Out-File -FilePath $versionFile -Encoding UTF8
}

# Show help function
function Show-Help {
    Write-Host @"
MO2 Patch Builder - Utility for automating ModOrganizer2 patch builds

Usage:
    .\mo2_patch_builder.ps1                    - Run patch build
    .\mo2_patch_builder.ps1 -Init             - Create configuration file
    .\mo2_patch_builder.ps1 -Help             - Show this help
    .\mo2_patch_builder.ps1 -ConfigPath path  - Specify config path

Workflow:
1. Scans mod folders with numeric prefixes (1. 2. 3. ...)
2. Builds mod in order with file replacement
3. Compares with previous build
4. If changes found, creates patch with version and changelog
5. Uploads patch to server via SSH (optional)

"@ -ForegroundColor Cyan
}

# Load configuration function
function Load-Config {
    param([string]$Path)
    
    if (-not (Test-Path $Path)) {
        Write-Error "Configuration file not found: $Path"
        Write-Host "Run script with -Init parameter to create config" -ForegroundColor Yellow
        return $null
    }
    
    try {
        $config = Get-Content $Path -Raw | ConvertFrom-Json
        Write-Host "Configuration loaded from: $Path" -ForegroundColor Green
        return $config
    }
    catch {
        Write-Error "Error reading configuration: $($_.Exception.Message)"
        return $null
    }
}

# Create configuration file function
function Initialize-Config {
    param([string]$Path)
    
    Write-Host "Creating configuration file..." -ForegroundColor Yellow
    
    $defaultConfig = @{
        modOrganizer = @{
            modsPath = "C:\Games\ModOrganizer2\mods"
            buildsPath = ".\builds"
            patchesPath = ".\patches"
        }
        ssh = @{
            enabled = $false
            server = "your-server.com"
            port = 22
            username = "username"
            keyPath = ""
            remotePath = "/var/www/patches/"
        }
        editor = @{
            command = "notepad.exe"
            args = @()
        }
        compression = @{
            level = "Optimal"
        }
        excludeFiles = @(
            "launcherconfig.toml"
        )
    } | ConvertTo-Json -Depth 3
    
    $defaultConfig | Out-File -FilePath $Path -Encoding UTF8
    Write-Host "Configuration created: $Path" -ForegroundColor Green
    Write-Host "Edit the file and run the script again" -ForegroundColor Yellow
}

# Function to find mod folders with numeric prefixes
function Get-ModFolders {
    param([string]$ModsPath)
    
    if (-not (Test-Path $ModsPath)) {
        Write-Error "Mods path not found: $ModsPath"
        return @()
    }
    
    $modFolders = Get-ChildItem -Path $ModsPath -Directory | 
        Where-Object { $_.Name -match '^\d+\.' } |
        Sort-Object { [int]($_.Name -split '\.')[0] }
    
    Write-Host "Found $($modFolders.Count) mod folders:" -ForegroundColor Cyan
    foreach ($folder in $modFolders) {
        Write-Host "  $($folder.Name)" -ForegroundColor Gray
    }
    
    return $modFolders
}

# Mod building function
function Build-Mod {
    param(
        [array]$ModFolders,
        [string]$OutputPath
    )
    
    Write-Host "Starting mod build..." -ForegroundColor Yellow
    
    # Create output folder
    if (Test-Path $OutputPath) {
        Remove-Item $OutputPath -Recurse -Force
    }
    New-Item -ItemType Directory -Path $OutputPath -Force | Out-Null
    
    $totalFiles = 0
    
    foreach ($modFolder in $ModFolders) {
        Write-Host "Processing: $($modFolder.Name)" -ForegroundColor Cyan
        
        $sourceFiles = Get-ChildItem -Path $modFolder.FullName -Recurse -File
        
        foreach ($file in $sourceFiles) {
            $modFolderPath = $modFolder.FullName.TrimEnd('\')
            if ($file.FullName.Length -gt $modFolderPath.Length) {
                $relativePath = $file.FullName.Substring($modFolderPath.Length + 1)
            } else {
                $relativePath = $file.Name
            }
            
            # Check if file should be excluded
            $shouldExclude = $false
            foreach ($excludePattern in $script:Config.excludeFiles) {
                if ($file.Name -like $excludePattern -or $relativePath -like "*\$excludePattern" -or $relativePath -eq $excludePattern) {
                    Write-Host "  Excluding: $relativePath" -ForegroundColor DarkGray
                    $shouldExclude = $true
                    break
                }
            }
            
            if ($shouldExclude) {
                continue
            }
            
            $targetPath = Join-Path $OutputPath $relativePath
            $targetDir = Split-Path $targetPath -Parent
            
            # Create directory if doesn't exist
            if (-not (Test-Path $targetDir)) {
                New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
            }
            
            # Copy file with replacement
            Copy-Item $file.FullName $targetPath -Force
            $totalFiles++
        }
    }
    
    Write-Host "Build completed. Files copied: $totalFiles" -ForegroundColor Green
    
    # Create hash file for this build
    Write-Host "Generating file hashes..." -ForegroundColor Yellow
    $hashesFile = Join-Path $OutputPath "build_hashes.json"
    $fileHashes = @{}
    
    Get-ChildItem $OutputPath -Recurse -File | Where-Object { $_.Name -ne "build_hashes.json" } | ForEach-Object {
        $relativePath = $_.FullName.Substring($OutputPath.Length + 1)
        $hash = Get-FileHash $_.FullName -Algorithm MD5
        $fileHashes[$relativePath] = @{
            Hash = $hash.Hash
            Size = $_.Length
            LastWrite = $_.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss")
        }
    }
    
    $fileHashes | ConvertTo-Json -Depth 3 | Out-File -FilePath $hashesFile -Encoding UTF8
    Write-Host "Hash file created: build_hashes.json ($($fileHashes.Count) files)" -ForegroundColor Green
    
    return $totalFiles
}

# Function to compare builds using hash files
function Compare-Builds {
    param(
        [string]$NewBuildPath,
        [string]$OldBuildPath  # Not used anymore, but kept for compatibility
    )
    
    Write-Host "Comparing builds using hash checksums..." -ForegroundColor Yellow
    
    $changes = @{
        Added = @()
        Modified = @()
        Deleted = @()
    }
    
    # Load hash files
    $newHashFile = Join-Path $NewBuildPath "build_hashes.json"
    
    if (-not (Test-Path $newHashFile)) {
        Write-Error "New build hash file not found: $newHashFile"
        return $null
    }
    
    # Look for previous hashes in metadata/build_hashes.json
    $metadataDir = Join-Path $script:BuildsPath "metadata"
    $oldHashFile = Join-Path $metadataDir "build_hashes.json"
    
    if (-not (Test-Path $oldHashFile)) {
        Write-Host "No previous hash file found. This is the first build." -ForegroundColor Yellow
        # All files are new
        $newHashes = Get-Content $newHashFile -Raw | ConvertFrom-Json
        $changes.Added = @($newHashes.PSObject.Properties.Name)
        Write-Host "Changes detected:" -ForegroundColor Cyan
        Write-Host "  Added: $($changes.Added.Count)" -ForegroundColor Green
        return $changes
    }
    
    Write-Host "Using previous build hashes: metadata/build_hashes.json" -ForegroundColor Cyan
    
    try {
        $newHashes = Get-Content $newHashFile -Raw | ConvertFrom-Json
        $oldHashes = Get-Content $oldHashFile -Raw | ConvertFrom-Json
        
        # Convert to hashtables for easier comparison
        $newHashTable = @{}
        $oldHashTable = @{}
        
        $newHashes.PSObject.Properties | ForEach-Object {
            $newHashTable[$_.Name] = $_.Value
        }
        
        $oldHashes.PSObject.Properties | ForEach-Object {
            $oldHashTable[$_.Name] = $_.Value
        }
        
        # Find added and modified files
        foreach ($file in $newHashTable.Keys) {
            if (-not $oldHashTable.ContainsKey($file)) {
                $changes.Added += $file
                Write-Host "  + Added: $file" -ForegroundColor Green
            }
            elseif ($newHashTable[$file].Hash -ne $oldHashTable[$file].Hash) {
                $changes.Modified += $file
                Write-Host "  ~ Modified: $file" -ForegroundColor Yellow
            }
        }
        
        # Find deleted files
        foreach ($file in $oldHashTable.Keys) {
            if (-not $newHashTable.ContainsKey($file)) {
                $changes.Deleted += $file
                Write-Host "  - Deleted: $file" -ForegroundColor Red
            }
        }
        
    } catch {
        Write-Error "Error reading hash files: $($_.Exception.Message)"
        return $null
    }
    
    $totalChanges = $changes.Added.Count + $changes.Modified.Count + $changes.Deleted.Count
    
    if ($totalChanges -eq 0) {
        Write-Host "No changes detected." -ForegroundColor Green
        return $null
    }
    
    Write-Host "`nSummary:" -ForegroundColor Cyan
    Write-Host "  Added: $($changes.Added.Count)" -ForegroundColor Green
    Write-Host "  Modified: $($changes.Modified.Count)" -ForegroundColor Yellow
    Write-Host "  Deleted: $($changes.Deleted.Count)" -ForegroundColor Red
    
    return $changes
}



# Function to get version and changelog from user
function Get-VersionAndChangelog {
    param([object]$Changes)
    
    Write-Host "Enter patch information:" -ForegroundColor Cyan
    
    # Request version
    do {
        $version = Read-Host "Patch version (e.g., 0.3.0)"
        if (-not $version -or $version -notmatch '^\d+\.\d+\.\d+$') {
            Write-Host "Invalid version format. Use X.Y.Z format" -ForegroundColor Red
        }
    } while (-not $version -or $version -notmatch '^\d+\.\d+\.\d+$')
    
    # Create temporary file for changelog
    $tempFile = Join-Path $env:TEMP "mo2_changelog_$([Guid]::NewGuid().ToString('N')[0..7] -join '').txt"
    
    # Pre-fill changelog template
    $template = @"
# Changelog for version $version

## Changes:
$(if ($Changes.Added.Count -gt 0) {
"
### Added files ($($Changes.Added.Count)):"
$Changes.Added | ForEach-Object { "- $_" }
})
$(if ($Changes.Modified.Count -gt 0) {
"
### Modified files ($($Changes.Modified.Count)):"
$Changes.Modified | ForEach-Object { "- $_" }
})
$(if ($Changes.Deleted.Count -gt 0) {
"
### Deleted files ($($Changes.Deleted.Count)):"
$Changes.Deleted | ForEach-Object { "- $_" }
})

## Description of changes:
(Describe here what changed and why)

"@
    
    $template | Out-File -FilePath $tempFile -Encoding UTF8
    
    # Open editor
    $editor = $script:Config.editor.command
    $editorArgs = $script:Config.editor.args + @($tempFile)
    
    Write-Host "Opening editor for changelog..." -ForegroundColor Yellow
    Write-Host "Save and close file to continue" -ForegroundColor Gray
    
    try {
        if ($script:Config.editor.args.Count -gt 0) {
            & $editor @($script:Config.editor.args) $tempFile | Out-Null
        } else {
            & $editor $tempFile | Out-Null
        }
    }
    catch {
        Write-Error "Error launching editor: $($_.Exception.Message)"
        return $null
    }
    
    # Read changelog
    if (Test-Path $tempFile) {
        $changelog = Get-Content $tempFile -Raw -Encoding UTF8
        Remove-Item $tempFile -Force
        
        if ([string]::IsNullOrWhiteSpace($changelog)) {
            Write-Error "Changelog cannot be empty"
            return $null
        }
        
        return @{
            Version = $version
            Changelog = $changelog
        }
    } else {
        Write-Error "Changelog file not found"
        return $null
    }
}

# Function to create patch archive
function Create-PatchArchive {
    param(
        [string]$NewBuildPath,
        [string]$OldBuildPath,
        [object]$Changes,
        [string]$Version,
        [string]$Changelog,
        [string]$OutputDir
    )
    
    Write-Host "Creating patch archive..." -ForegroundColor Yellow
    
    # Create temporary folder for patch
    $tempPatchDir = Join-Path $env:TEMP "mo2_patch_$([Guid]::NewGuid().ToString('N')[0..7] -join '')"
    New-Item -ItemType Directory -Path $tempPatchDir -Force | Out-Null
    
    try {
        # Copy modified and added files
        $filesToPatch = $Changes.Added + $Changes.Modified
        
        foreach ($file in $filesToPatch) {
            $sourcePath = Join-Path $NewBuildPath $file
            $targetPath = Join-Path $tempPatchDir $file
            $targetDir = Split-Path $targetPath -Parent
            
            if (-not (Test-Path $targetDir)) {
                New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
            }
            
            Copy-Item $sourcePath $targetPath -Force
        }
        
        # Create changelog file
        $changelogPath = Join-Path $tempPatchDir "changelog-$Version.txt"
        $Changelog | Out-File -FilePath $changelogPath -Encoding UTF8
        
        # Create archive
        $archiveName = "patch-$Version.zip"
        $archivePath = Join-Path $OutputDir $archiveName
        
        # Ensure output folder exists
        if (-not (Test-Path $OutputDir)) {
            New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
        }
        
        # Remove old archive if exists
        if (Test-Path $archivePath) {
            Remove-Item $archivePath -Force
        }
        
        # Create ZIP archive
        Compress-Archive -Path "$tempPatchDir\*" -DestinationPath $archivePath -CompressionLevel $script:Config.compression.level
        
        Write-Host "Patch created: $archivePath" -ForegroundColor Green
        Write-Host "Files in patch: $($filesToPatch.Count)" -ForegroundColor Gray
        
        return $archivePath
    }
    finally {
        # Remove temporary folder
        if (Test-Path $tempPatchDir) {
            Remove-Item $tempPatchDir -Recurse -Force
        }
    }
}

# Function to upload patch via SSH
function Upload-PatchSSH {
    param(
        [string]$FilePath,
        [object]$SSHConfig
    )
    
    if (-not $SSHConfig.enabled) {
        Write-Host "SSH upload disabled in configuration" -ForegroundColor Gray
        return $true
    }
    
    Write-Host "Uploading patch via SSH..." -ForegroundColor Yellow
    
    try {
        # Check SSH client availability
        $sshCmd = Get-Command ssh -ErrorAction SilentlyContinue
        if (-not $sshCmd) {
            Write-Error "SSH client not found. Install OpenSSH."
            return $false
        }
        
        $scpCmd = Get-Command scp -ErrorAction SilentlyContinue
        if (-not $scpCmd) {
            Write-Error "SCP client not found. Install OpenSSH."
            return $false
        }
        
        # Build SCP command
        $fileName = Split-Path $FilePath -Leaf
        $remoteFile = "$($SSHConfig.username)@$($SSHConfig.server):$($SSHConfig.remotePath)$fileName"
        
        $scpArgs = @()
        if ($SSHConfig.port -ne 22) {
            $scpArgs += "-P", $SSHConfig.port
        }
        if ($SSHConfig.keyPath -and (Test-Path $SSHConfig.keyPath)) {
            $scpArgs += "-i", $SSHConfig.keyPath
        }
        $scpArgs += $FilePath, $remoteFile
        
        Write-Host "Executing: scp $($scpArgs -join ' ')" -ForegroundColor Gray
        
        & scp @scpArgs
        
        if ($LASTEXITCODE -eq 0) {
            Write-Host "Patch successfully uploaded to server" -ForegroundColor Green
            return $true
        } else {
            Write-Error "Error uploading patch (code: $LASTEXITCODE)"
            return $false
        }
    }
    catch {
        Write-Error "SSH upload error: $($_.Exception.Message)"
        return $false
    }
}



# Main function
function Main {
    # Show help
    if ($Help) {
        Show-Help
        return
    }
    
    # Initialize config
    if ($Init) {
        Initialize-Config $ConfigPath
        return
    }
    
    # Load configuration
    $script:Config = Load-Config $ConfigPath
    if (-not $script:Config) {
        return
    }
    
    Write-Host "=== MO2 Patch Builder ===" -ForegroundColor Magenta
    Write-Host "Starting patch build process..." -ForegroundColor Cyan
    
    # Find mod folders
    $modFolders = Get-ModFolders $script:Config.modOrganizer.modsPath
    if ($modFolders.Count -eq 0) {
        Write-Error "Mod folders not found"
        return
    }
    
    # Prepare paths (use absolute paths)
    $script:BuildsPath = [System.IO.Path]::GetFullPath($script:Config.modOrganizer.buildsPath)
    $patchesPath = [System.IO.Path]::GetFullPath($script:Config.modOrganizer.patchesPath)
    
    # Use temporary current build folder
    $currentBuildPath = Join-Path $script:BuildsPath "current"
    
    # Create necessary folders
    @($script:BuildsPath, $patchesPath) | ForEach-Object {
        if (-not (Test-Path $_)) {
            New-Item -ItemType Directory -Path $_ -Force | Out-Null
        }
    }
    
    # Build mod
    $filesBuilt = Build-Mod $modFolders $currentBuildPath
    if ($filesBuilt -eq 0) {
        Write-Error "Failed to build mod (no files found)"
        return
    }
    
    # Compare with previous build (using metadata)
    $changes = Compare-Builds $currentBuildPath ""
    
    if (-not $changes) {
        # Check if this is the first build
        $metadataDir = Join-Path $script:BuildsPath "metadata"
        $mainHashFile = Join-Path $metadataDir "build_hashes.json"
        
        if (-not (Test-Path $mainHashFile)) {
            # First build - save hashes
            if (-not (Test-Path $metadataDir)) {
                New-Item -Path $metadataDir -ItemType Directory -Force | Out-Null
            }
            
            $currentHashFile = Join-Path $currentBuildPath "build_hashes.json"
            Copy-Item $currentHashFile $mainHashFile -Force
            Save-VersionNumber "1.0.0"
            
            Write-Host "First build initialized. Hash file saved." -ForegroundColor Green
        } else {
            Write-Host "No changes detected. Patch not created." -ForegroundColor Green
        }
        
        Remove-Item $currentBuildPath -Recurse -Force
        return
    }
    
    # Get version and changelog
    $versionInfo = Get-VersionAndChangelog $changes
    if (-not $versionInfo) {
        Write-Error "Failed to get version information"
        Remove-Item $currentBuildPath -Recurse -Force
        return
    }
    
    # Create patch archive
    $patchPath = Create-PatchArchive $currentBuildPath $previousBuildPath $changes $versionInfo.Version $versionInfo.Changelog $patchesPath
    if (-not $patchPath -or -not (Test-Path $patchPath)) {
        Write-Error "Failed to create patch archive"
        Remove-Item $currentBuildPath -Recurse -Force
        return
    }
    
    # SSH upload (optional)
    $uploadSuccess = Upload-PatchSSH $patchPath $script:Config.ssh
    
    # Replace main hash file with current build hashes
    $metadataDir = Join-Path $script:BuildsPath "metadata"
    if (-not (Test-Path $metadataDir)) {
        New-Item -Path $metadataDir -ItemType Directory -Force | Out-Null
    }
    
    $currentHashFile = Join-Path $currentBuildPath "build_hashes.json"
    $mainHashFile = Join-Path $metadataDir "build_hashes.json"
    
    if (Test-Path $currentHashFile) {
        Copy-Item $currentHashFile $mainHashFile -Force
        Write-Host "Updated main hash file: metadata/build_hashes.json" -ForegroundColor Green
    }
    
    # Remove current build files (temporary folder)
    Remove-Item $currentBuildPath -Recurse -Force
    Write-Host "Removed temporary build files" -ForegroundColor Gray
    
    # Save version number for tracking
    Save-VersionNumber $versionInfo.Version
    
    Write-Host "=== Process completed ===" -ForegroundColor Magenta
    Write-Host "Patch created: $patchPath" -ForegroundColor Green
    Write-Host "Version: $($versionInfo.Version)" -ForegroundColor Green
    if ($uploadSuccess) {
        Write-Host "Patch uploaded to server" -ForegroundColor Green
    }
}

# Run main function
try {
    Main
}
catch {
    Write-Error "Critical error: $($_.Exception.Message)"
    Write-Host "Stack trace:" -ForegroundColor Red
    Write-Host $_.ScriptStackTrace -ForegroundColor Gray
}