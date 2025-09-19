# System Requirements Check for MO2 Patch Builder
# This script checks for all necessary components

Write-Host "=== MO2 Patch Builder System Requirements Check ===" -ForegroundColor Cyan

$requirements = @{
    "PowerShell Version" = $true
    "OpenSSH Client" = $false  
    "ZIP Support" = $false
    "Write Permissions" = $false
}

# Check PowerShell version
Write-Host "`nChecking PowerShell..." -ForegroundColor Yellow
$psVersion = $PSVersionTable.PSVersion
if ($psVersion.Major -ge 5) {
    Write-Host "✅ PowerShell $psVersion - OK" -ForegroundColor Green
    $requirements["PowerShell Version"] = $true
} else {
    Write-Host "❌ PowerShell $psVersion - version 5.0+ required" -ForegroundColor Red
    $requirements["PowerShell Version"] = $false
}

# Check OpenSSH
Write-Host "`nChecking OpenSSH..." -ForegroundColor Yellow
try {
    $sshCmd = Get-Command ssh -ErrorAction SilentlyContinue
    $scpCmd = Get-Command scp -ErrorAction SilentlyContinue
    
    if ($sshCmd -and $scpCmd) {
        Write-Host "✅ OpenSSH Client installed" -ForegroundColor Green
        $requirements["OpenSSH Client"] = $true
        
        # Show version
        $sshVersion = & ssh -V 2>&1
        Write-Host "   Version: $sshVersion" -ForegroundColor Gray
    } else {
        Write-Host "❌ OpenSSH Client not found" -ForegroundColor Red
        Write-Host "   Install: Add-WindowsCapability -Online -Name OpenSSH.Client~~~~0.0.1.0" -ForegroundColor Gray
        $requirements["OpenSSH Client"] = $false
    }
} catch {
    Write-Host "❌ Error checking OpenSSH: $($_.Exception.Message)" -ForegroundColor Red
    $requirements["OpenSSH Client"] = $false
}

# Check ZIP support
Write-Host "`nChecking archive support..." -ForegroundColor Yellow
try {
    $zipCmd = Get-Command Compress-Archive -ErrorAction SilentlyContinue
    if ($zipCmd) {
        Write-Host "✅ Compress-Archive available" -ForegroundColor Green
        $requirements["ZIP Support"] = $true
    } else {
        Write-Host "❌ Compress-Archive not found" -ForegroundColor Red
        $requirements["ZIP Support"] = $false
    }
} catch {
    Write-Host "❌ Error checking ZIP: $($_.Exception.Message)" -ForegroundColor Red
    $requirements["ZIP Support"] = $false
}

# Check write permissions
Write-Host "`nChecking access permissions..." -ForegroundColor Yellow
try {
    $testFile = Join-Path $PWD "test_write_permission.tmp"
    "test" | Out-File -FilePath $testFile -ErrorAction Stop
    Remove-Item $testFile -Force -ErrorAction SilentlyContinue
    
    Write-Host "✅ Write permissions in current folder - OK" -ForegroundColor Green
    $requirements["Write Permissions"] = $true
} catch {
    Write-Host "❌ No write permissions in current folder" -ForegroundColor Red
    Write-Host "   Error: $($_.Exception.Message)" -ForegroundColor Gray
    $requirements["Write Permissions"] = $false
}

# Additional checks
Write-Host "`nAdditional checks..." -ForegroundColor Yellow

# Check .NET Framework
try {
    $netVersion = [System.Environment]::Version
    Write-Host "✅ .NET Runtime: $netVersion" -ForegroundColor Green
} catch {
    Write-Host "❌ Issues with .NET Runtime" -ForegroundColor Red
}

# Check available editors
Write-Host "`nChecking available editors..." -ForegroundColor Yellow

$editors = @{
    "notepad.exe" = "Notepad"
    "code" = "VS Code"
    "notepad++" = "Notepad++"
    "vim" = "Vim"
}

foreach ($editor in $editors.Keys) {
    try {
        $cmd = Get-Command $editor -ErrorAction SilentlyContinue
        if ($cmd) {
            Write-Host "  ✅ $($editors[$editor]) found: $($cmd.Source)" -ForegroundColor Green
        } else {
            Write-Host "  ⚠️ $($editors[$editor]) not found" -ForegroundColor Gray
        }
    } catch {
        Write-Host "  ⚠️ $($editors[$editor]) not available" -ForegroundColor Gray
    }
}

# Final report
Write-Host "`n=== FINAL REPORT ===" -ForegroundColor Cyan

$allPassed = $true
foreach ($req in $requirements.Keys) {
    if ($requirements[$req]) {
        Write-Host "✅ $req" -ForegroundColor Green
    } else {
        Write-Host "❌ $req" -ForegroundColor Red
        $allPassed = $false
    }
}

Write-Host ""
if ($allPassed) {
    Write-Host "🎉 All requirements met! Script ready to use." -ForegroundColor Green
    Write-Host ""
    Write-Host "Next steps:" -ForegroundColor Cyan
    Write-Host "1. Create configuration: .\mo2_patch_builder.ps1 -Init" -ForegroundColor Gray
    Write-Host "2. Edit config.json for your settings" -ForegroundColor Gray  
    Write-Host "3. Run build: .\mo2_patch_builder.ps1" -ForegroundColor Gray
} else {
    Write-Host "⚠️ Not all requirements met. Fix issues above." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Installation recommendations:" -ForegroundColor Cyan
    if (-not $requirements["OpenSSH Client"]) {
        Write-Host "• OpenSSH: Add-WindowsCapability -Online -Name OpenSSH.Client~~~~0.0.1.0" -ForegroundColor Gray
    }
    Write-Host "• Run PowerShell as Administrator if you have permission issues" -ForegroundColor Gray
}

Write-Host ""
Read-Host "Press Enter to continue"