# Builds the portable Windows ZIP for beta testers.
#
#   ./tools/export.ps1 [-Version 0.1.0-beta1] [-Godot "C:\path\Godot_v4.8-stable_win64.exe"]
#
# Godot: -Godot, else the environment variable GODOT, else "godot" on the PATH.
# Version: -Version, else application/config/version from project.godot.
# Output: build/<GameName>-<Version>/ and build/<GameName>-<Version>-windows-x64.zip (+ .sha256).
# Keep this file ASCII only (Windows PowerShell 5.1 reads scripts without BOM as ANSI).

param(
    [string]$Version = "",
    [string]$Godot = ""
)

$ErrorActionPreference = "Stop"

# File names of the output. Change here when the game gets its final name.
# (The save-game folder is fixed separately in project.godot: custom_user_dir_name.)
$GameName = "CastlesAndThings"
$Preset = "Windows Desktop"

$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

function Fail([string]$Message) {
    Write-Host "ERROR: $Message" -ForegroundColor Red
    exit 1
}

function Write-Utf8([string]$Path, [string]$Text) {
    [System.IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding($false)))
}

# --- Godot ---------------------------------------------------------------------------------
if ($Godot -eq "") { $Godot = $env:GODOT }
if (-not $Godot) {
    $cmd = Get-Command godot -ErrorAction SilentlyContinue
    if ($null -eq $cmd) { Fail "Godot not found. Pass -Godot <path> or set the environment variable GODOT." }
    $Godot = $cmd.Source
}
$GodotVersion = (& $Godot --version | Select-Object -Last 1).Trim()   # e.g. 4.7.2.stable.official.ed1daf0bf
$Parts = $GodotVersion.Split(".")
# The template folder is the numbers plus the status: 4.7.2.stable, but 4.8.stable (no patch number).
$Status = [Array]::FindIndex($Parts, [Predicate[string]]{ param($p) $p -notmatch '^\d+$' })
if ($Status -lt 2) { Fail "Unexpected Godot version: $GodotVersion" }
$TemplateVersion = ($Parts[0..$Status] -join ".")                        # 4.7.2.stable, 4.8.stable
Write-Host "Godot $GodotVersion"

$TemplateDir = Join-Path $env:APPDATA "Godot\export_templates\$TemplateVersion"
if (-not (Test-Path (Join-Path $TemplateDir "windows_release_x86_64.exe"))) {
    Fail ("Export templates $TemplateVersion are missing ($TemplateDir).`n" +
          "       Install them in the editor: Editor -> Manage Export Templates -> Download and Install.")
}

# --- Version -------------------------------------------------------------------------------
$Project = Get-Content -Raw -Encoding UTF8 "project.godot"
$ProjectVersion = ""
if ($Project -match '(?m)^config/version="([^"]*)"') { $ProjectVersion = $Matches[1] }
if ($Version -eq "") { $Version = $ProjectVersion }
if ($Version -eq "") { Fail "No version: set application/config/version in project.godot or pass -Version." }
if ($Version -ne $ProjectVersion) {
    Write-Host "WARNING: -Version $Version differs from project.godot ($ProjectVersion), which the game shows." -ForegroundColor Yellow
}

# The exe's file version must be numeric: 0.1.0-beta1 -> 0.1.0.1
if ($Version -notmatch '^(\d+)\.(\d+)\.(\d+)(?:-\D*(\d+))?') { Fail "Version $Version is not like 1.2.3 or 1.2.3-beta4." }
$Build = if ($Matches[4]) { $Matches[4] } else { "0" }
$FileVersion = "$($Matches[1]).$($Matches[2]).$($Matches[3]).$Build"
$Presets = Get-Content -Raw -Encoding UTF8 "export_presets.cfg"
if ($Presets -notmatch "application/file_version=`"$([regex]::Escape($FileVersion))`"" -or
    $Presets -notmatch "application/product_version=`"$([regex]::Escape($FileVersion))`"") {
    Fail "export_presets.cfg: set application/file_version and product_version to `"$FileVersion`"."
}

# --- Export --------------------------------------------------------------------------------
$OutName = "$GameName-$Version"
$OutDir = Join-Path $Root "build\$OutName"
$Zip = Join-Path $Root "build\$OutName-windows-x64.zip"
if (Test-Path $OutDir) { Remove-Item -Recurse -Force $OutDir }
if (Test-Path $Zip) { Remove-Item -Force $Zip }
New-Item -ItemType Directory -Force $OutDir | Out-Null
# Godot must never import or pack anything from build/ (see also exclude_filter in the preset).
Write-Utf8 (Join-Path $Root "build\.gdignore") ""

$Exe = Join-Path $OutDir "$GameName.exe"
Write-Host "Exporting $Exe ..."
# Only errors and warnings of the (long) export log are shown. (Stderr redirected under "Stop"
# would abort in Windows PowerShell 5.1, hence "Continue" for this call.)
$ErrorActionPreference = "Continue"
& $Godot --headless --path $Root --export-release $Preset $Exe 2>&1 | ForEach-Object { "$_" } |
    Where-Object { $_ -match "ERROR|WARNING" } | ForEach-Object { Write-Host $_ }
$ExportExit = $LASTEXITCODE
$ErrorActionPreference = "Stop"
if ($ExportExit -ne 0 -or -not (Test-Path $Exe)) { Fail "Export failed (exit code $ExportExit)." }

# --- Files next to the exe -------------------------------------------------------------------
Copy-Item "LICENSE" (Join-Path $OutDir "LICENSE.txt")
Copy-Item "assets\LICENSE-ASSETS.md" (Join-Path $OutDir "LICENSE-ASSETS.md")

& $Godot --headless --path $Root -s tools/export_licenses.gd -- (Join-Path $OutDir "THIRD-PARTY.txt")
if ($LASTEXITCODE -ne 0) { Fail "THIRD-PARTY.txt could not be written." }

$Readme = Get-Content -Raw -Encoding UTF8 "tools\export\README-PLAYER.txt"
$Readme = $Readme.Replace("{GAME}", "Castles and Things").Replace("{VERSION}", $Version).Replace("{EXE}", "$GameName.exe")
Write-Utf8 (Join-Path $OutDir "README-PLAYER.txt") ($Readme -replace "`r?`n", "`r`n")

# --- ZIP and checksum ------------------------------------------------------------------------
Compress-Archive -Path $OutDir -DestinationPath $Zip      # one folder inside the ZIP
$Hash = (Get-FileHash -Algorithm SHA256 $Zip).Hash.ToLower()
Write-Utf8 "$Zip.sha256" "$Hash  $(Split-Path -Leaf $Zip)`n"

$ExeMb = "{0:N1}" -f ((Get-Item $Exe).Length / 1MB)
$ZipMb = "{0:N1}" -f ((Get-Item $Zip).Length / 1MB)
Write-Host ""
Write-Host "Done."
Write-Host "  exe:    $Exe ($ExeMb MB)"
Write-Host "  zip:    $Zip ($ZipMb MB)"
Write-Host "  sha256: $Hash"
