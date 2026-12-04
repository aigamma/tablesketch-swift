param([string]$OutputDirectory = (Join-Path $PSScriptRoot '..\dist'))

$ErrorActionPreference = 'Stop'
$repository = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$destination = [IO.Directory]::CreateDirectory($OutputDirectory).FullName
$tempRoot = (Get-Item -LiteralPath ([IO.Path]::GetTempPath())).FullName.TrimEnd('\')
$scratch = Join-Path $tempRoot ('TableSketch-' + [guid]::NewGuid().ToString('N'))
$appDir = Join-Path $scratch 'app'
$coreDir = [IO.Directory]::CreateDirectory((Join-Path $appDir 'core')).FullName

Push-Location -LiteralPath $repository
try {
    $swiftVersion = (swift --version | Select-Object -First 1)
    if ($swiftVersion -notmatch '\bSwift version (\d+\.\d+(?:\.\d+)?)\b') {
        throw "Cannot identify the installed Swift release: $swiftVersion"
    }
    $swiftTag = "swift-$($Matches[1])-RELEASE"
    swift build --configuration release --product TableSketchCore
    if ($LASTEXITCODE -ne 0) { throw 'The Swift release build failed.' }
    $bin = (swift build --configuration release --show-bin-path | Select-Object -Last 1).Trim()
    Copy-Item -LiteralPath (Join-Path $bin 'TableSketchCore.exe') -Destination $coreDir

    $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    $sources = @(Get-ChildItem -Path 'windows\*.cs' -File | ForEach-Object { $_.FullName })
    if (!$sources.Count) { throw 'No Windows interface source files were found.' }
    & $csc /nologo /optimize+ /platform:x64 /target:winexe "/out:$appDir\TableSketch.exe" /reference:System.Core.dll /reference:System.Drawing.dll /reference:System.Windows.Forms.dll /reference:System.Web.Extensions.dll @sources
    if ($LASTEXITCODE -ne 0) { throw 'The Windows interface build failed.' }

    $vswhere = Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Microsoft Visual Studio\Installer\vswhere.exe'
    $vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (!$vs) { throw 'Visual Studio C++ tools for x64 are required to inspect runtime dependencies.' }
    $msvc = (Get-Content -LiteralPath (Join-Path $vs 'VC\Auxiliary\Build\Microsoft.VCToolsVersion.default.txt') -Raw).Trim()
    $dumpbin = Join-Path $vs "VC\Tools\MSVC\$msvc\bin\Hostx64\x64\dumpbin.exe"
    $vcRuntimeDirs = @(Get-ChildItem -Path (Join-Path $vs 'VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT') -Directory |
        Sort-Object { [version]$_.Parent.Parent.Name } -Descending | ForEach-Object { $_.FullName })
    $swiftRuntimeDirs = @($env:Path -split ';' | Where-Object { $_ -match '\\Runtimes\\' -and (Test-Path -LiteralPath $_) })
    $swiftBin = Split-Path -Parent (Get-Command swift.exe).Source
    $dependencyDirs = @($bin) + $swiftRuntimeDirs + $vcRuntimeDirs + @($swiftBin)
    $queue = New-Object 'Collections.Generic.Queue[string]'
    $queue.Enqueue((Join-Path $coreDir 'TableSketchCore.exe'))
    $seen = @{}

    # Follow regular and delay-loaded PE imports. Keep system DLLs with Windows.
    while ($queue.Count) {
        $imports = & $dumpbin /nologo /dependents $queue.Dequeue()
        if ($LASTEXITCODE -ne 0) { throw 'Could not read the Windows import table.' }
        foreach ($line in $imports) {
            if ($line -notmatch '^\s*([\w.+-]+\.dll)\s*$') { continue }
            $name = $Matches[1]
            if ($seen.ContainsKey($name) -or $name -match '^(api|ext)-ms-') { continue }
            $seen[$name] = $true
            $source = $null
            foreach ($folder in $dependencyDirs) {
                $candidate = Join-Path $folder $name
                if (Test-Path -LiteralPath $candidate -PathType Leaf) {
                    $source = $candidate
                    break
                }
            }
            if (!$source) {
                if ($name -notmatch '^(msvcp|vcruntime|concrt|vccorlib)\d' -and
                    (Test-Path -LiteralPath (Join-Path ([Environment]::SystemDirectory) $name))) { continue }
                throw "Missing redistributable dependency: $name"
            }
            $copy = Join-Path $coreDir $name
            Copy-Item -LiteralPath $source -Destination $copy
            $queue.Enqueue($copy)
        }
    }

    $licenses = [IO.Directory]::CreateDirectory((Join-Path $appDir 'licenses')).FullName
    $notices = [ordered]@{
        'Swift.txt'             = "swiftlang/swift/$swiftTag/LICENSE.txt"
        'Foundation.txt'        = "swiftlang/swift-foundation/$swiftTag/LICENSE.md"
        'Foundation-NOTICE.txt' = "swiftlang/swift-foundation/$swiftTag/NOTICE.txt"
        'CorelibsFoundation.txt'= "swiftlang/swift-corelibs-foundation/$swiftTag/LICENSE"
        'Libdispatch.txt'       = "swiftlang/swift-corelibs-libdispatch/$swiftTag/LICENSE"
        'FoundationICU.txt'     = "swiftlang/swift-foundation-icu/$swiftTag/LICENSE.md"
        'ICU.txt'               = 'unicode-org/icu/release-74-1/LICENSE'
        'CompilerRuntime.txt'   = "swiftlang/llvm-project/$swiftTag/compiler-rt/LICENSE.TXT"
    }
    foreach ($notice in $notices.GetEnumerator()) {
        Invoke-WebRequest -UseBasicParsing -Uri ("https://raw.githubusercontent.com/" + $notice.Value) -OutFile (Join-Path $licenses $notice.Key)
    }
    @(
        'Microsoft Visual C++ runtime libraries'
        'Copyright Microsoft Corporation. All rights reserved.'
        'Redistribution terms: https://learn.microsoft.com/visualstudio/releases/2022/redistribution'
        'License terms: https://visualstudio.microsoft.com/license-terms/'
    ) | Set-Content -LiteralPath (Join-Path $licenses 'VisualCpp.txt') -Encoding ASCII

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = Join-Path $scratch 'TableSketch-Windows-x64.zip'
    [IO.Compression.ZipFile]::CreateFromDirectory($appDir, $zip)
    Copy-Item -LiteralPath $zip -Destination (Join-Path $destination 'TableSketch-Windows-x64.zip') -Force
    Write-Output "Created TableSketch-Windows-x64.zip with $(@(Get-ChildItem -Path "$coreDir\*.dll").Count) runtime DLLs."
} finally {
    Pop-Location
    $resolved = (Resolve-Path -LiteralPath $scratch).Path
    if ((Split-Path -Parent $resolved) -eq $tempRoot -and (Split-Path -Leaf $resolved) -match '^TableSketch-[0-9a-f]{32}$') {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
