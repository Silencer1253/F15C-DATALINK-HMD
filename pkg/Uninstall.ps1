param([string]$SavedGamesDcs)
. (Join-Path $PSScriptRoot 'PackageTools.ps1')
Assert-F15Closed
$dcsProfile = Get-F15Profile $SavedGamesDcs
$stateRoot = Join-Path $dcsProfile '.F15DL-Package'
$receiptPath = Join-Path $stateRoot 'install.json'
if (-not (Test-Path -LiteralPath $receiptPath)) { throw 'No installer receipt found. Use the manual removal instructions for a manual installation.' }
$receipt = Get-Content -LiteralPath $receiptPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($receipt.profile -ne $dcsProfile) { throw 'The receipt belongs to a different profile.' }
$records = @($receipt.files)
# Do not overwrite changes made after installation; preflight before restoring.
foreach ($entry in $records) {
    if (-not (Test-F15Inside $entry.path $dcsProfile) -or -not (Test-F15Inside $entry.backup $stateRoot)) { throw 'Invalid receipt path.' }
    if (-not (Test-Path -LiteralPath $entry.path) -or (Get-F15Hash $entry.path) -ne $entry.installedHash) { throw "File changed since installation: $($entry.path). No files removed; inspect and back it up first." }
    if ($entry.wasPresent -and -not (Test-Path -LiteralPath $entry.backup)) { throw 'An original-file backup is missing.' }
}
$exportPath = Join-Path $dcsProfile 'Scripts\Export.lua'
$removeExportBlock = $false
[byte[]]$exportAfter = @()
if ($receipt.exportAdded -and (Test-Path -LiteralPath $exportPath)) {
    $bytes = [IO.File]::ReadAllBytes($exportPath)
    [byte[]]$block = Get-F15Block $PSScriptRoot
    $state = Get-F15BlockState $bytes $block
    if ($state.Present) {
        $exportAfter = [Text.Encoding]::GetEncoding(28591).GetBytes($state.Text.Remove($state.Index,$state.Length))
        $removeExportBlock = $true
    }
}
Restore-F15Files $records
if ($removeExportBlock) {
    if (-not $receipt.exportWasPresent -and $exportAfter.Length -eq 0) { Remove-Item -LiteralPath $exportPath -Force }
    else { [IO.File]::WriteAllBytes($exportPath,$exportAfter) }
}
# Remove now-empty plugin folders only (a user geometry_user.lua is kept).
$modRoot = Join-Path $dcsProfile 'Mods\tech\F15C_DL'
if (Test-Path -LiteralPath $modRoot) {
    foreach ($dir in @(Get-ChildItem -LiteralPath $modRoot -Directory -Recurse | Sort-Object { $_.FullName.Length } -Descending)) {
        if (-not (Get-ChildItem -LiteralPath $dir.FullName -Force)) { Remove-Item -LiteralPath $dir.FullName -Force }
    }
    if (-not (Get-ChildItem -LiteralPath $modRoot -Force)) { Remove-Item -LiteralPath $modRoot -Force }
}
Rename-Item -LiteralPath $receiptPath -NewName ('uninstalled_' + (Get-Date -Format 'yyyyMMdd_HHmmss_fff') + '.json')
Write-Host 'Restored the files present before this installer ran. Later Export.lua additions were preserved.'
Write-Host 'Quaggles is a shared dependency and was retained. Personal hardware bindings and logs were not removed.'
Write-Host 'Your alignment file Config\F15C_DL_calibration.lua (and .txt from 0.9.0-0.9.2) was kept; delete it by hand if no longer needed.'
