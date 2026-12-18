<#
.SYNOPSIS
    Stages an unpackaged, self-contained Windows WinUI 3 distribution of a StrataUI app.
.DESCRIPTION
    Builds the Swift StrataWinUI targets using a short scratch path (avoiding Windows MAX_PATH),
    publishes the Windows App SDK WinUI 3 host with WindowsPackageType=None and
    WindowsAppSDKSelfContained=true, copies Swift runtime DLLs into the staging folder,
    and compresses the result into a portable ZIP archive.
#>
[CmdletBinding()]
param(
    [ValidateSet("Debug", "Release")]
    [string]$Configuration = "Release",

    [ValidateSet("x64", "arm64")]
    [string]$Platform = "x64",

    [string]$ScratchPath = "C:\strata\build",

    [string]$OutputDir = ".\dist\windows-x64",

    [switch]$CreateZip
)

$ErrorActionPreference = "Stop"

$swiftConfig = $Configuration.ToLowerInvariant()
Write-Host "==> Building Swift targets ($swiftConfig) using scratch path $ScratchPath..."
swift build -c $swiftConfig --scratch-path $ScratchPath
$swiftBinDir = (swift build -c $swiftConfig --scratch-path $ScratchPath --show-bin-path).Trim()

Write-Host "==> Publishing StrataWinUI.Host ($Configuration | $Platform, unpackaged self-contained)..."
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$resolvedOutput = (Resolve-Path $OutputDir).Path

dotnet publish Sources/StrataWinUI/WinUIHost/StrataWinUI.Host/StrataWinUI.Host.csproj `
    -c $Configuration `
    -p:Platform=$Platform `
    -p:WindowsPackageType=None `
    -p:WindowsAppSDKSelfContained=true `
    -o $resolvedOutput

Write-Host "==> Copying compiled Swift binaries from $swiftBinDir..."
Get-ChildItem -Path $swiftBinDir -Filter "*.dll" -ErrorAction SilentlyContinue | ForEach-Object {
    Copy-Item -Force $_.FullName -Destination $resolvedOutput
}

# Stage Swift Windows runtime DLLs if SDKROOT is configured
if ($env:SDKROOT) {
    $runtimeCandidate = Join-Path (Split-Path -Parent (Split-Path -Parent $env:SDKROOT)) "Runtimes"
    if (Test-Path $runtimeCandidate) {
        Write-Host "==> Staging Swift runtime DLLs from $runtimeCandidate..."
        Get-ChildItem -Path $runtimeCandidate -Recurse -Filter "*.dll" | ForEach-Object {
            Copy-Item -Force $_.FullName -Destination $resolvedOutput
        }
    }
}

if ($CreateZip) {
    $zipPath = "$resolvedOutput.zip"
    if (Test-Path $zipPath) {
        Remove-Item -Force $zipPath
    }
    Compress-Archive -Path "$resolvedOutput\*" -DestinationPath $zipPath
    Write-Host "==> Created self-contained ZIP: $zipPath"
} else {
    Write-Host "==> Staged unpackaged WinUI 3 bundle at: $resolvedOutput"
}
