<#
.SYNOPSIS
    Generates curated Swift 6 WinRT projections for StrataWinUI using swift-winrt.
.DESCRIPTION
    Reads Tools/winui-projections/namespaces.json and runs swift-winrt against the
    Windows SDK and Windows App SDK .winmd metadata files, emitting a compact
    StrataWinUIProjections Swift package without projecting unused Windows APIs.
    Pass -DryRun in CI to validate the manifest schema, locate Windows App SDK .winmd
    metadata files, and verify the exact swift-winrt argument vector without needing
    swift-winrt.exe installed on the runner.
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$WindowsAppSDKPath,

    [string]$SwiftWinRTExe = "swift-winrt.exe",
    [string]$OutputDir = "./Generated/StrataWinUIProjections",
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

$manifestPath = Join-Path $PSScriptRoot "namespaces.json"
$manifest = Get-Content -Raw $manifestPath | ConvertFrom-Json

if (-not $manifest.include -or $manifest.include.Count -eq 0) {
    throw "Manifest '$manifestPath' has an empty 'include' list."
}

$seen = @{}
foreach ($typeName in $manifest.include) {
    if ([string]::IsNullOrWhiteSpace($typeName) -or $typeName -notmatch '^[A-Za-z0-9_]+(\.[A-Za-z0-9_]+)+$') {
        throw "Invalid WinRT type name in manifest: '$typeName'"
    }
    if ($seen.ContainsKey($typeName)) {
        throw "Duplicate WinRT type name in manifest: '$typeName'"
    }
    $seen[$typeName] = $true
}

# Windows App SDK 1.6 and earlier ship every .winmd inside the Microsoft.WindowsAppSDK package.
# From 1.8 it is a meta-package: the metadata lives in component packages it pins in its
# nuspec (Microsoft.WindowsAppSDK.WinUI, .Foundation, ...), restored next to it in the NuGet
# cache. Follow those pins so -WindowsAppSDKPath can stay the meta-package folder.
$metadataRoots = @($WindowsAppSDKPath)
$winmdFiles = @(Get-ChildItem -Path $WindowsAppSDKPath -Recurse -Filter "*.winmd" | Select-Object -ExpandProperty FullName)
if ($winmdFiles.Count -eq 0) {
    $nuspec = Get-ChildItem -Path $WindowsAppSDKPath -Filter "*.nuspec" | Select-Object -First 1
    if (-not $nuspec) {
        throw "No .winmd files or .nuspec found under '$WindowsAppSDKPath'. Pass the unpacked Microsoft.WindowsAppSDK NuGet folder."
    }
    $packagesRoot = Split-Path (Split-Path (Resolve-Path $WindowsAppSDKPath).Path -Parent) -Parent
    $spec = [xml](Get-Content -Raw $nuspec.FullName)
    $metadataRoots = @()
    foreach ($dep in @($spec.GetElementsByTagName("dependency"))) {
        $depVersion = $dep.version.Trim('[', ']', '(', ')').Split(',')[0].Trim()
        $depPath = Join-Path $packagesRoot (Join-Path $dep.id.ToLowerInvariant() $depVersion)
        if (-not (Test-Path $depPath)) {
            throw "Microsoft.WindowsAppSDK depends on $($dep.id) $depVersion, but it is not restored at '$depPath'."
        }
        $metadataRoots += $depPath
        # Public metadata only: runtimes*/ holds per-architecture internal .winmd files.
        $winmdFiles += @(Get-ChildItem -Path $depPath -Recurse -Filter "*.winmd" |
            Where-Object { $_.FullName.Substring($depPath.Length) -notmatch '[\\/]runtimes' } |
            Select-Object -ExpandProperty FullName)
    }
}
$winmdFiles = @($winmdFiles | Sort-Object -Unique)
if ($winmdFiles.Count -eq 0) {
    throw "No .winmd files found under '$($metadataRoots -join "', '")'. Pass the unpacked Microsoft.WindowsAppSDK NuGet folder."
}

$hasXamlMetadata = ($winmdFiles | Where-Object { $_ -match 'Microsoft\.UI\.Xaml\.winmd$' }).Count -gt 0
if (-not $hasXamlMetadata) {
    throw "Expected Microsoft.UI.Xaml.winmd under '$($metadataRoots -join "', '")', found: $($winmdFiles -join ', ')"
}

$argsList = @()
foreach ($winmd in $winmdFiles) {
    $argsList += @("-input", $winmd)
}
$argsList += @("-input", "sdk+")
foreach ($typeName in $manifest.include) {
    $argsList += @("-include", $typeName)
}
$argsList += @("-output", $OutputDir)

if ($DryRun) {
    Write-Host "DRY RUN PASS: Validated $($manifest.include.Count) unique WinUI 3 / WinRT types across $($winmdFiles.Count) .winmd metadata files (including Microsoft.UI.Xaml.winmd)."
    Write-Host "Command preview: $SwiftWinRTExe -input <$($winmdFiles.Count) winmds> -input sdk+ -include <$($manifest.include.Count) types> -output $OutputDir"
    exit 0
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null

Write-Host "Running $SwiftWinRTExe for $($manifest.include.Count) curated WinUI 3 types..."
& $SwiftWinRTExe @argsList
if ($LASTEXITCODE -ne 0) {
    throw "swift-winrt exited with code $LASTEXITCODE"
}

Write-Host "Generated curated WinUI 3 Swift projections in $OutputDir"
