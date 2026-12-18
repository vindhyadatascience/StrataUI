<#
.SYNOPSIS
    Generates curated Swift 6 WinRT projections for StrataWinUI using swift-winrt.
.DESCRIPTION
    Reads Tools/winui-projections/namespaces.json and runs swift-winrt against the
    Windows SDK and Windows App SDK .winmd metadata files, emitting a compact
    StrataWinUIProjections Swift package without projecting unused Windows APIs.
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$WindowsAppSDKPath,

    [string]$SwiftWinRTExe = "swift-winrt.exe",
    [string]$OutputDir = "./Generated/StrataWinUIProjections"
)

$ErrorActionPreference = "Stop"

$manifestPath = Join-Path $PSScriptRoot "namespaces.json"
$manifest = Get-Content -Raw $manifestPath | ConvertFrom-Json

$winmdFiles = Get-ChildItem -Path $WindowsAppSDKPath -Recurse -Filter "*.winmd" | Select-Object -ExpandProperty FullName
if (-not $winmdFiles -or $winmdFiles.Count -eq 0) {
    throw "No .winmd files found under '$WindowsAppSDKPath'. Pass the unpacked Microsoft.WindowsAppSDK NuGet folder."
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null

$argsList = @()
foreach ($winmd in $winmdFiles) {
    $argsList += @("-input", $winmd)
}
$argsList += @("-input", "sdk+")
foreach ($typeName in $manifest.include) {
    $argsList += @("-include", $typeName)
}
$argsList += @("-output", $OutputDir)

Write-Host "Running $SwiftWinRTExe for $($manifest.include.Count) curated WinUI 3 types..."
& $SwiftWinRTExe @argsList
if ($LASTEXITCODE -ne 0) {
    throw "swift-winrt exited with code $LASTEXITCODE"
}

Write-Host "Generated curated WinUI 3 Swift projections in $OutputDir"
