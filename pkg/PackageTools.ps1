$ErrorActionPreference = 'Stop'
function Get-F15FullPath([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { throw 'A directory is required.' }
    $result = [IO.Path]::GetFullPath($Path.Trim().Trim('"')).TrimEnd([char[]]'\/')
    if ($result.Length -lt 6) { throw 'Refusing a drive root or ambiguous directory.' }
    return $result
}
function Test-F15Inside([string]$Path, [string]$Root) {
    $full = [IO.Path]::GetFullPath($Path)
    return $full.StartsWith(([IO.Path]::GetFullPath($Root).TrimEnd('\') + '\'), [StringComparison]::OrdinalIgnoreCase)
}
function Assert-F15Closed {
    if (Get-Process -Name DCS -ErrorAction SilentlyContinue) { throw 'Close DCS before installing or uninstalling.' }
}
# Saved Games\DCS* folders that look like an active profile (contain Config).
function Find-F15ProfileCandidates {
    $found = New-Object Collections.ArrayList
    $roots = New-Object Collections.ArrayList
    try {
        $shell = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop).'{4C5C32FF-BB9D-43b0-B5B4-2D72E54EAAA4}'
        if ($shell) { [void]$roots.Add([Environment]::ExpandEnvironmentVariables($shell)) }
    } catch {}
    if ($env:USERPROFILE) { [void]$roots.Add((Join-Path $env:USERPROFILE 'Saved Games')) }
    foreach ($root in @($roots | Select-Object -Unique)) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        foreach ($dir in @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue)) {
            if ($dir.Name -match '^DCS(?:\..+)?$' -and (Test-Path -LiteralPath (Join-Path $dir.FullName 'Config'))) { [void]$found.Add($dir.FullName) }
        }
    }
    return @($found | Select-Object -Unique)
}
# DCS game folders from the standalone registry keys and Steam libraries.
function Find-F15InstallCandidates {
    $found = New-Object Collections.ArrayList
    foreach ($key in @('HKCU:\Software\Eagle Dynamics\DCS World','HKCU:\Software\Eagle Dynamics\DCS World OpenBeta')) {
        try {
            $p = (Get-ItemProperty -LiteralPath $key -Name Path -ErrorAction Stop).Path
            if ($p) { [void]$found.Add($p.TrimEnd('\')) }
        } catch {}
    }
    try {
        $steam = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam' -Name SteamPath -ErrorAction Stop).SteamPath
        if ($steam) {
            $libraries = New-Object Collections.ArrayList
            [void]$libraries.Add($steam.Replace('/','\'))
            $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
            if (Test-Path -LiteralPath $vdf) {
                foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"')) { [void]$libraries.Add($m.Groups[1].Value.Replace('\\','\')) }
            }
            foreach ($lib in $libraries) { [void]$found.Add((Join-Path $lib 'steamapps\common\DCSWorld')) }
        }
    } catch {}
    return @($found | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'Scripts\Input\Data.lua') } | Select-Object -Unique)
}
# Prompt with detected candidates: Enter = first candidate, a number picks one.
function Read-F15Choice([string]$Prompt, [string]$Example, $Candidates) {
    $list = @($Candidates)
    if ($list.Count -gt 0) {
        Write-Host 'Detected:'
        for ($i = 0; $i -lt $list.Count; $i++) { Write-Host ('  [' + ($i + 1) + '] ' + $list[$i]) }
        $answer = Read-Host ($Prompt + ' (Enter = [1], a number, or a full path)')
        if ([string]::IsNullOrWhiteSpace($answer)) { return $list[0] }
        if ($answer.Trim() -match '^\d+$') {
            $n = [int]$answer.Trim()
            if ($n -ge 1 -and $n -le $list.Count) { return $list[$n - 1] }
        }
        return $answer
    }
    Write-Host ('Example: ' + $Example)
    return (Read-Host $Prompt)
}
function Get-F15Profile([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) {
        $Path = Read-F15Choice 'Enter the DCS Saved Games profile directory' 'C:\Users\YourName\Saved Games\DCS or DCS.openbeta' (Find-F15ProfileCandidates)
    }
    $full = Get-F15FullPath $Path
    if ((Split-Path $full -Leaf) -notmatch '^DCS(?:\..+)?$') { throw 'Choose the DCS profile folder (DCS, DCS.openbeta, or DCS.custom), not Saved Games itself.' }
    if (Test-Path -LiteralPath (Join-Path $full 'bin\DCS.exe')) { throw 'This is the game installation folder. Choose Saved Games\DCS instead.' }
    return $full
}
function Get-F15Hash([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() }
function Write-F15Json([string]$Path, $Value) {
    [IO.File]::WriteAllText($Path, ($Value | ConvertTo-Json -Depth 30), (New-Object Text.UTF8Encoding($false)))
}
function Get-F15Package([string]$Root) {
    $manifest = Get-Content -LiteralPath (Join-Path $Root 'package-manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($entry in $manifest.files) {
        $path = Join-Path $Root $entry.path
        if (-not (Test-F15Inside $path $Root) -or -not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing or invalid package file: $($entry.path)" }
        if ((Get-F15Hash $path) -ne $entry.sha256) { throw "Package integrity check failed: $($entry.path)" }
    }
    return $manifest
}
function Get-F15Block([string]$Root) { return [IO.File]::ReadAllBytes((Join-Path $Root 'Export-loader.txt')) }
function Get-F15BlockState([byte[]]$Bytes, [byte[]]$Block) {
    # Latin-1 maps every byte to one character: inspecting/removing ASCII markers
    # must not recode another mod's UTF-8/ANSI text or its BOM/newlines.
    $encoding = [Text.Encoding]::GetEncoding(28591)
    $text = $encoding.GetString($Bytes)
    $needle = $encoding.GetString($Block)
    $index = $text.IndexOf($needle, [StringComparison]::Ordinal)
    if ($index -ge 0) {
        if ($text.IndexOf($needle, $index + $needle.Length, [StringComparison]::Ordinal) -ge 0) { throw 'Duplicate F15DL Export blocks found; inspect Export.lua.' }
        return [pscustomobject]@{Present=$true;Index=$index;Length=$needle.Length;Text=$text}
    }
    if ($text.Contains('BEGIN F15DL DATALINK') -or $text.Contains('Mods/tech/F15C_DL/f15dl_export.lua')) {
        throw 'A different F15DL loader is already present. Inspect it rather than creating a duplicate.'
    }
    return [pscustomobject]@{Present=$false;Index=-1;Length=$needle.Length;Text=$text}
}
function Restore-F15Files($Records) {
    for ($i=$Records.Count-1; $i -ge 0; $i--) {
        $entry=$Records[$i]
        if ($entry.wasPresent) { Copy-Item -LiteralPath $entry.backup -Destination $entry.path -Force }
        elseif (Test-Path -LiteralPath $entry.path) { Remove-Item -LiteralPath $entry.path -Force }
    }
}
