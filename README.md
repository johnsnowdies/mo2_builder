# MO2 Patch Builder

Automated utility for building and creating ModOrganizer2 mod patches with hash-based change detection.

## Features

- Automatic mod building from numbered mod folders
- Hash-based incremental patch creation with MD5 checksums
- Interactive changelog creation through text editor
- Automatic patch upload to server via SSH
- Minimal disk space usage (stores only hash metadata)
- Configurable settings via JSON configuration
- Command-line interface with colored output

## System Requirements

- Windows 10/11 with PowerShell 5.1+
- OpenSSH Client (for SSH upload functionality)
- .NET Framework 4.5+ (usually pre-installed)

## Installation

1. Download the script files
2. Create configuration file:
   ```powershell
   .\builder.ps1 -Init
   ```
3. Edit `config.json` for your settings

## Configuration

### config.json

```json
{
  "modOrganizer": {
    "modsPath": "C:\\Games\\ModOrganizer2\\mods",
    "buildsPath": ".\\builds",
    "patchesPath": ".\\patches"
  },
  "ssh": {
    "enabled": true,
    "server": "your-server.com",
    "port": 22,
    "username": "username",
    "keyPath": ".\\keys\\id_rsa",
    "remotePath": "/var/www/patches/"
  },
  "editor": {
    "command": "code",
    "args": ["--wait"]
  },
  "compression": {
    "level": "Optimal"
  },
  "excludeFiles": [
    "launcherconfig.toml"
  ]
}
```

### SSH Setup

1. **Install OpenSSH** (if not already installed):
   ```powershell
   # Check if available
   Get-Command ssh
   
   # Install via Windows Features
   Add-WindowsCapability -Online -Name OpenSSH.Client~~~~0.0.1.0
   ```

2. **Generate SSH key**:
   ```powershell
   ssh-keygen -t rsa -b 4096 -C "your-email@example.com"
   ```

3. **Copy public key to server**:
   ```powershell
   scp ~/.ssh/id_rsa.pub user@server:~/.ssh/authorized_keys
   ```

## Usage

### Basic Commands

```powershell
# Create configuration file
.\builder.ps1 -Init

# Run patch build
.\builder.ps1

# Show help
.\builder.ps1 -Help

# Use custom config
.\builder.ps1 -ConfigPath "C:\path\to\config.json"
```

### How It Works

1. **Mod Setup**: Ensure mod folders in MO2 have numeric prefixes:
   ```
   1. BaseGame
   2. GraphicsImprovement  
   3. GameplayTweaks
   4. MyCustomMod
   ```

2. **Build Process**:
   - Scans numbered mod folders in order
   - Builds temporary mod assembly in `builds/current/`
   - Generates MD5 hashes for all files
   - Compares hashes with previous build metadata
   - Creates incremental patch if changes detected

3. **First Run**: Creates initial build, saves hashes, no patch created

4. **Subsequent Runs**: 
   - Detects changes via hash comparison
   - Prompts for version number
   - Opens editor for changelog creation
   - Creates patch archive with only changed files
   - Uploads to server (if configured)
   - Updates hash metadata and removes temporary files

### Example Workflow

```powershell
# First run - initialize hash metadata
PS> .\builder.ps1
Found 4 mod folders:
  1. BaseGame
  2. GraphicsImprovement
  3. GameplayTweaks
  4. MyCustomMod
Build completed. Files copied: 1247
First build initialized. Hash file saved.

# After making mod changes
PS> .\builder.ps1
Comparing builds using hash checksums...
  + Added: new_texture.dds
  ~ Modified: config.ini
  - Deleted: old_sound.wav
Enter patch information:
Patch version (e.g., 0.3.0): 1.0.1
# Editor opens for changelog...
Patch created: .\patches\patch-1.0.1.zip
Patch uploaded to server
```

## Patch Structure

Generated patches contain:
```
patch-1.0.1.zip
├── Data/                    # Changed game files only
│   ├── textures/
│   ├── sounds/
│   └── scripts/
└── changelog-1.0.1.txt      # Change description
```

## Storage Optimization

The system uses minimal disk space by storing only hash metadata:

```
builds/
└── metadata/
    ├── build_hashes.json    # MD5 hashes of all files (~50KB)
    └── version.txt          # Current patch version
```

**Space savings**: 99.99% reduction compared to storing full builds

## Editor Configuration

### VS Code
```json
{
  "editor": {
    "command": "code",
    "args": ["--wait"]
  }
}
```

### Notepad++
```json
{
  "editor": {
    "command": "C:\\Program Files\\Notepad++\\notepad++.exe",
    "args": ["-multiInst", "-notabbar"]
  }
}
```

### Vim
```json
{
  "editor": {
    "command": "vim",
    "args": []
  }
}
```

## Troubleshooting

### SSH Issues

**Error: "ssh: command not found"**
```powershell
# Install OpenSSH
Add-WindowsCapability -Online -Name OpenSSH.Client~~~~0.0.1.0
```

**Server connection errors**
```powershell
# Test connection manually
ssh -i "C:\path\to\key" user@server

# Fix key permissions
icacls "C:\Users\You\.ssh\id_rsa" /inheritance:r /grant:r "%USERNAME%:(R)"
```

### Mod Issues

**No mod folders found**
- Check `modsPath` in config.json
- Ensure folders have numeric prefixes (1. 2. 3. ...)

**Build errors**
- Check folder permissions
- Ensure MO2 is not running during build

### Editor Issues

**Editor not opening**
```json
{
  "editor": {
    "command": "notepad.exe",
    "args": []
  }
}
```

## Advanced Features

### Hash-Based Change Detection
- Uses MD5 checksums to detect file changes
- Accurately identifies modified files even when size/timestamp unchanged
- Handles file additions, modifications, and deletions

### File Exclusion
Configure files to exclude from builds:
```json
{
  "excludeFiles": [
    "launcherconfig.toml",
    "*.log",
    "temp/*"
  ]
}
```

### Logging
Console output with color coding:
- Green: Successful operations
- Yellow: Warnings
- Red: Errors
- Cyan: Information

### Version Management
- Automatic version tracking in `metadata/version.txt`
- Supports semantic versioning (X.Y.Z)
- Version history maintained through patch names

## Technical Details

### Build Process
1. Temporary assembly in `builds/current/`
2. MD5 hash generation for all files
3. Hash comparison with `metadata/build_hashes.json`
4. Incremental patch creation
5. Cleanup of temporary files

### Storage Efficiency
- No full builds stored after patches created
- Only hash metadata preserved (typically 50KB vs GB)
- Maintains full change detection capability
- 99.99% space savings compared to traditional methods

## License

MIT License - free to use and modify.

## Support

For issues:
1. Check system requirements and configuration
2. Verify mod folder structure and permissions
3. Test SSH connectivity manually if using upload feature