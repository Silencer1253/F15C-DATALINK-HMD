param([string]$SavedGamesDcs, [string]$DcsInstall)
. (Join-Path $PSScriptRoot 'PackageTools.ps1')
Assert-F15Closed
$package = Get-F15Package $PSScriptRoot
$dcsProfile = Get-F15Profile $SavedGamesDcs
if ([string]::IsNullOrWhiteSpace($DcsInstall)) {
    $DcsInstall = Read-F15Choice 'Enter the DCS game installation directory (for the Quaggles input dependency)' 'D:\SteamLibrary\steamapps\common\DCSWorld' (Find-F15InstallCandidates)
}
$game = Get-F15FullPath $DcsInstall
if (-not (Test-Path -LiteralPath (Join-Path $game 'Scripts\Input\Data.lua'))) { throw 'The DCS installation directory must contain Scripts\Input\Data.lua.' }
if (-not ((Test-Path -LiteralPath (Join-Path $game 'bin\DCS.exe')) -or (Test-Path -LiteralPath (Join-Path $game 'bin-mt\DCS.exe')))) { throw 'No DCS.exe found under bin or bin-mt.' }
$stateRoot = Join-Path $dcsProfile '.F15DL-Package'
$receiptPath = Join-Path $stateRoot 'install.json'
$exportPath = Join-Path $dcsProfile 'Scripts\Export.lua'
[byte[]]$block = Get-F15Block $PSScriptRoot
if (Test-Path -LiteralPath $receiptPath) {
    $old = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($old.version -ne $package.version) { throw 'Another packaged version is installed. Uninstall it first to preserve its backup.' }
    foreach ($entry in $old.files) {
        if (-not (Test-F15Inside $entry.path $dcsProfile) -or -not (Test-Path -LiteralPath $entry.path) -or (Get-F15Hash $entry.path) -ne $entry.installedHash) { throw 'The existing installation has changed. Inspect it before reinstalling.' }
    }
    if (-not (Test-Path -LiteralPath $exportPath) -or -not (Get-F15BlockState ([IO.File]::ReadAllBytes($exportPath)) $block).Present) { throw 'The existing Export loader has changed. Inspect it before reinstalling.' }
    Write-Host 'This package version is already installed. No files changed.'
    return
}
# Input tables shipped by earlier F15DL releases (0.9.0; 0.9.1/0.9.2;
# 0.9.3/0.9.4; 0.9.5/0.9.6; 0.9.7-1.1.0). One of these at a target path, e.g.
# copied there by hand, is replaced, and the uninstaller removes it again
# instead of restoring it.
$knownOldTables = @('95b302d0220e84ab0c0d19ffa6884138201dc78a5a6e4ce0f5dea83a5948b1b6','15dce01d3ef0c48914a399391d103d67ec74c6e0584b13ea651f90d9de7e90a1','22268b88bb6f050de0b8b01bb7f548e4026279f4c508bd20ac70c92d22613609','90a6c194bc19b3bfe2e94c1ea3672688807188b73e0d60f7fa79d6c9a06494ed','f73955f10279b6d9b9f9fbbdeda5d6c4fb79949dea337826b056f8caeda1e36e')
# Preflight every input conflict before making any changes.
$payload = @($package.files | Where-Object { $_.path.StartsWith('SavedGames/') })
foreach ($entry in $payload) {
    $relative = $entry.path.Substring('SavedGames/'.Length)
    $target = Join-Path $dcsProfile $relative
    if (-not (Test-F15Inside $target $dcsProfile)) { throw 'Invalid payload destination.' }
    if ($relative.StartsWith('InputCommands/') -and (Test-Path -LiteralPath $target)) {
        $existing = Get-F15Hash $target
        if ($existing -ne $entry.sha256 -and $knownOldTables -notcontains $existing) {
            throw "Custom input commands already exist: $target . No files changed. Merge the twenty-eight F15DL commands using the manual instructions."
        }
    }
}
$exportWasPresent = Test-Path -LiteralPath $exportPath
[byte[]]$exportBefore = @()
if ($exportWasPresent) { $exportBefore = [IO.File]::ReadAllBytes($exportPath) }
if ($exportBefore -contains 0) { throw 'Export.lua contains NUL bytes (possibly UTF-16). Convert a copy to a DCS-compatible encoding before installing.' }
$blockState = Get-F15BlockState $exportBefore $block
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$backup = Join-Path $stateRoot ('backups\' + $stamp)
New-Item -ItemType Directory -Path $backup -Force | Out-Null
$records = New-Object Collections.ArrayList
$exportTouched = $false
$injector = Join-Path $game 'Scripts\Hooks\QuagglesInputCommandInjector.lua'
$injectorCreated = $false
try {
    foreach ($entry in $payload) {
        $relative = $entry.path.Substring('SavedGames/'.Length)
        $target = Join-Path $dcsProfile $relative
        $exists = Test-Path -LiteralPath $target
        $beforePath = Join-Path $backup ('file_' + $records.Count + '.bin')
        if ($exists) { Copy-Item -LiteralPath $target -Destination $beforePath }
        # An older F15DL input table counts as ours: backed up, but not restored on uninstall.
        $restore = [bool]$exists
        if ($exists -and $relative.StartsWith('InputCommands/') -and ($knownOldTables -contains (Get-F15Hash $beforePath))) { $restore = $false }
        New-Item -ItemType Directory -Path (Split-Path $target -Parent) -Force | Out-Null
        $record = [pscustomobject]@{path=$target;wasPresent=$restore;existed=[bool]$exists;backup=$beforePath;installedHash=$entry.sha256}
        [void]$records.Add($record)
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $entry.path) -Destination $target -Force
    }
    if (-not (Test-Path -LiteralPath $injector)) {
        New-Item -ItemType Directory -Path (Split-Path $injector -Parent) -Force | Out-Null
        $injectorCreated = $true
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'DCSWorld\Scripts\Hooks\QuagglesInputCommandInjector.lua') -Destination $injector
    }
    if (-not $blockState.Present) {
        if ($exportWasPresent) { [IO.File]::WriteAllBytes((Join-Path $backup 'Export.lua.before'),$exportBefore) }
        New-Item -ItemType Directory -Path (Split-Path $exportPath -Parent) -Force | Out-Null
        $exportTouched = $true
        [IO.File]::WriteAllBytes($exportPath, [byte[]]($exportBefore + $block))
    }
    $receipt = [pscustomobject]@{version=$package.version;profile=$dcsProfile;files=@($records.ToArray());exportAdded=(-not $blockState.Present);exportWasPresent=[bool]$exportWasPresent;backup=$backup;sharedInjector=$injector;sharedInjectorInstalled=$injectorCreated}
    Write-F15Json $receiptPath $receipt
} catch {
    if (Test-Path -LiteralPath $receiptPath) { Remove-Item -LiteralPath $receiptPath -Force }
    # Roll back to exactly what was there, including older F15DL input tables.
    Restore-F15Files @($records | ForEach-Object { [pscustomobject]@{path=$_.path;wasPresent=$_.existed;backup=$_.backup} })
    if ($exportTouched) {
        if ($exportWasPresent) { [IO.File]::WriteAllBytes($exportPath,$exportBefore) }
        elseif (Test-Path -LiteralPath $exportPath) { Remove-Item -LiteralPath $exportPath -Force }
    }
    if ($injectorCreated -and (Test-Path -LiteralPath $injector)) { Remove-Item -LiteralPath $injector -Force }
    throw
}
Write-Host ('Installed F-15C DL ' + $package.version)
Write-Host ('Profile: ' + $dcsProfile)
Write-Host ('Backups: ' + $backup)
Write-Host 'Start DCS, choose the F-15C, and bind the "F-15C DL MPCD SIT", "F-15C DL HMD" and "F-15C DL IEWS" commands (the display buttons can also be clicked).'
Write-Host 'First flight: check that the SIT page covers the PACS glass; alignment is rarely needed (see the guide, section 4).'
Write-Host 'If the original F-15J IEWS mod is installed, disable it: this mod brings its own IEWS display (see the guide, section 5).'
Write-Host 'Existing Quaggles versions are preserved. No autoexec.cfg or extra API permissions are installed.'
