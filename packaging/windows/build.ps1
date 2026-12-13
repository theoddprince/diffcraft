# Build the Windows packages in dist\ (diffcraft.exe = GUI, diffcraft-cli.exe = console):
#   DiffCraft-<version>-windows-<arch>-setup.exe   installer with uninstaller and shortcuts
#   diffcraft-<version>-windows-<arch>.zip         portable, no install needed
# The installer needs Inno Setup 6 (https://jrsoftware.org/isinfo.php, or
# `winget install JRSoftware.InnoSetup`). Without it only the zip is built, unless -RequireInstaller
# is given (CI passes it so a release never ships without the installer).
param([switch]$RequireInstaller)

Set-Location (Join-Path $PSScriptRoot '..\..')
$version = (Select-String -Path Cargo.toml -Pattern '^version = "(.+)"' | Select-Object -First 1).Matches.Groups[1].Value
$arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
cargo build --release -p diffcraft
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
# Native tools write progress to stderr; only fail hard on PowerShell errors from here on.
$ErrorActionPreference = 'Stop'
$target = if ($env:CARGO_TARGET_DIR) { $env:CARGO_TARGET_DIR } else { 'target' }
$bin = (Resolve-Path "$target\release").Path

# Portable zip.
$stage = "dist\diffcraft-$version-windows-$arch"
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item "$bin\diffcraft.exe", "$bin\diffcraft-cli.exe", README.md, LICENSE-MIT, LICENSE-APACHE $stage
Compress-Archive -Path "$stage\*" -DestinationPath "$stage.zip" -Force
Remove-Item -Recurse -Force $stage
Write-Host "Wrote $stage.zip"

# Installer.
$iscc = (Get-Command iscc.exe -ErrorAction SilentlyContinue).Source
if (-not $iscc) {
    $iscc = @(
        "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
        "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
        "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $iscc) {
    $msg = 'Inno Setup 6 (ISCC.exe) not found: skipping the installer.'
    if ($RequireInstaller) { throw $msg }
    Write-Warning $msg
    exit 0
}
& $iscc /Qp "/DAppVersion=$version" "/DSourceDir=$bin" "/DAppArch=$arch" packaging\windows\diffcraft.iss
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "Wrote dist\DiffCraft-$version-windows-$arch-setup.exe"
