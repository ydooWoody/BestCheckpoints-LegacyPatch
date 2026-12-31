$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$out = Join-Path $PSScriptRoot "BestCheckpoints-LegacyPatch.op"
if (Select-String -Path "$PSScriptRoot/plugin/Settings.as" -Pattern '^\[Setting(?! category=)') {throw "Malformed setting"}
$files = "info.toml","Main.as","Laps.as","Race.as","Session.as","CarScope.as","CarSessions.as","Settings.as","STMCPTimes.as","LICENSE"
$temp = "$out.$([guid]::NewGuid()).tmp"
$zip = [IO.Compression.ZipFile]::Open($temp,[IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($name in $files) {
        $file = if ($name -eq "LICENSE") { "$PSScriptRoot/LICENSE" } else { "$PSScriptRoot/plugin/$name" }
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$file,$name) | Out-Null
    }
} finally { $zip.Dispose() }
Move-Item -LiteralPath $temp -Destination $out -Force
Get-FileHash $out
