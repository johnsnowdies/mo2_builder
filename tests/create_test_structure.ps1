# Test script to create ModOrganizer2 structure for demonstration
# Creates sample mod structure for testing MO2 Patch Builder

param(
    [string]$TestPath = ".\test_mods",
    [switch]$Clean
)

if ($Clean -and (Test-Path $TestPath)) {
    Write-Host "Cleaning test structure..." -ForegroundColor Yellow
    Remove-Item $TestPath -Recurse -Force
    Write-Host "Test structure removed" -ForegroundColor Green
    return
}

Write-Host "Creating test ModOrganizer2 structure..." -ForegroundColor Cyan

# Create basic structure
$modFolders = @(
    "1. BaseGameFixes",
    "2. TextureUpgrade", 
    "3. GameplayTweaks",
    "4. CustomContent"
)

foreach ($folder in $modFolders) {
    $folderPath = Join-Path $TestPath $folder
    New-Item -ItemType Directory -Path $folderPath -Force | Out-Null
    
    Write-Host "Created folder: $folder" -ForegroundColor Gray
    
    # Create file structure based on mod type
    switch -Wildcard ($folder) {
        "*BaseGameFixes*" {
            # Simulate game fixes
            $files = @(
                "Data\Scripts\game_fix.psc",
                "Data\meshes\actors\character\basefix.nif",
                "Data\textures\interface\hud_fix.dds"
            )
        }
        "*TextureUpgrade*" {
            # Simulate texture improvements
            $files = @(
                "Data\textures\landscape\grass01.dds",
                "Data\textures\landscape\rock01.dds", 
                "Data\textures\architecture\building01.dds",
                "Data\textures\clutter\book01.dds"
            )
        }
        "*GameplayTweaks*" {
            # Simulate gameplay changes
            $files = @(
                "Data\Scripts\gameplay_tweak.psc",
                "Data\interface\gameplay_menu.swf",
                "Data\SKSE\Plugins\gameplay.ini"
            )
        }
        "*CustomContent*" {
            # Simulate custom content
            $files = @(
                "Data\meshes\weapons\custom_sword.nif",
                "Data\textures\weapons\custom_sword.dds",
                "Data\sound\fx\custom_sound.wav",
                "Data\Scripts\custom_quest.psc"
            )
        }
    }
    
    foreach ($file in $files) {
        $filePath = Join-Path $folderPath $file
        $fileDir = Split-Path $filePath -Parent
        
        if (-not (Test-Path $fileDir)) {
            New-Item -ItemType Directory -Path $fileDir -Force | Out-Null
        }
        
        # Create file with some content
        $content = @"
; Generated test file for MO2 Patch Builder
; File: $file
; Folder: $folder
; Created: $(Get-Date)
; 
; This is a test file to demonstrate the patch building process.
; Mod Priority: $($folder.Split('.')[0])

Version = 1.0.0
Content = "Test content for mod file simulation"
LastModified = $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")

; Some sample data to make the file realistic
[Settings]
EnableFeature = true
Quality = High
Performance = Balanced

[Data]
$(for ($i = 1; $i -le 10; $i++) { "TestData$i = Value$i" })
"@
        
        $content | Out-File -FilePath $filePath -Encoding UTF8
    }
}

Write-Host ""
Write-Host "✅ Test structure created in: $TestPath" -ForegroundColor Green
Write-Host ""
Write-Host "Mod structure:" -ForegroundColor Cyan
Get-ChildItem $TestPath -Directory | ForEach-Object {
    Write-Host "  $($_.Name)" -ForegroundColor Gray
    $fileCount = (Get-ChildItem $_.FullName -Recurse -File).Count
    Write-Host "    Files: $fileCount" -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "To test the script, update config.json:" -ForegroundColor Yellow
Write-Host "  `"modsPath`": `"$(Resolve-Path $TestPath)`"" -ForegroundColor Gray

Write-Host ""
Write-Host "Testing commands:" -ForegroundColor Cyan
Write-Host "1. Update config.json with test mods path" -ForegroundColor Gray
Write-Host "2. Run: .\mo2_patch_builder.ps1" -ForegroundColor Gray
Write-Host "3. Modify any file in mods" -ForegroundColor Gray
Write-Host "4. Run script again to create patch" -ForegroundColor Gray
Write-Host ""
Write-Host "Cleanup: .\create_test_structure.ps1 -Clean" -ForegroundColor Gray