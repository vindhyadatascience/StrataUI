<#
.SYNOPSIS
    Builds StrataApp.dll and stages it with the Swift runtime DLLs it needs into
    Examples/WinUIDemo/native/<rid>/, so StrataWinUIDemo runs without Swift on PATH.
    The Windows counterpart of Examples/AndroidDemo/stage-swift-libs.sh.
.PARAMETER Configuration
    debug (default) or release.
.PARAMETER ScratchPath
    Optional SwiftPM scratch directory (a short path such as C:\strata\build avoids Windows
    path-length limits); defaults to the package's .build.
#>
param(
    [ValidateSet("debug", "release")]
    [string]$Configuration = "debug",
    [string]$ScratchPath
)

$ErrorActionPreference = "Stop"
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "../..")).Path
$arch = if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { "arm64" } else { "x64" }
$out = Join-Path $PSScriptRoot "native/win-$arch"

Write-Host "==> Building StrataApp ($Configuration)..."
$swiftArgs = @("--package-path", $repoRoot, "-c", $Configuration)
if ($ScratchPath) { $swiftArgs += @("--scratch-path", $ScratchPath) }
swift build @swiftArgs --product StrataApp
if ($LASTEXITCODE -ne 0) { throw "swift build failed with exit code $LASTEXITCODE" }
$binDir = (swift build @swiftArgs --show-bin-path).Trim()

# The Swift runtime DLLs ship next to swiftCore.dll in the installed runtime
# (e.g. %LOCALAPPDATA%\Programs\Swift\Runtimes\<version>\usr\bin).
$swiftCore = (Get-Command swiftCore.dll -ErrorAction SilentlyContinue).Source
if (-not $swiftCore) { throw "swiftCore.dll is not on PATH; install the Swift runtime for Windows." }
$runtimeDir = Split-Path $swiftCore -Parent

New-Item -ItemType Directory -Force $out | Out-Null
Get-ChildItem $out -Filter *.dll | Remove-Item
Copy-Item (Join-Path $binDir "StrataApp.dll") $out

# Copy only what StrataApp.dll transitively imports from the runtime directory.
$runtimeDlls = @{}
Get-ChildItem $runtimeDir -Filter *.dll | ForEach-Object { $runtimeDlls[$_.Name.ToLowerInvariant()] = $_.FullName }
$dumpbin = Get-ChildItem "${env:ProgramFiles(x86)}\Microsoft Visual Studio", "$env:ProgramFiles\Microsoft Visual Studio" `
    -Recurse -Filter dumpbin.exe -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -match "Hostx64\\x64" } | Select-Object -First 1
if ($dumpbin) {
    $queue = [System.Collections.Generic.Queue[string]]::new()
    $queue.Enqueue((Join-Path $out "StrataApp.dll"))
    $staged = @{}
    while ($queue.Count -gt 0) {
        $dll = $queue.Dequeue()
        foreach ($line in (& $dumpbin.FullName /nologo /dependents $dll)) {
            $name = $line.Trim().ToLowerInvariant()
            if ($runtimeDlls.ContainsKey($name) -and -not $staged.ContainsKey($name)) {
                $staged[$name] = $true
                Copy-Item $runtimeDlls[$name] $out
                $queue.Enqueue($runtimeDlls[$name])
            }
        }
    }
    Write-Host "==> Staged StrataApp.dll + $($staged.Count) Swift runtime DLLs into $out"
} else {
    Copy-Item (Join-Path $runtimeDir "*.dll") $out
    Write-Host "==> dumpbin not found; staged StrataApp.dll + the whole Swift runtime into $out"
}
