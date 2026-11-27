param([string]$PkgRoot)
. (Join-Path $PkgRoot 'PackageTools.ps1')
# Off-Windows only: the production check appends '\' (Windows separator).
function Test-F15Inside([string]$Path, [string]$Root) {
    $full = [IO.Path]::GetFullPath($Path)
    return $full.StartsWith(([IO.Path]::GetFullPath($Root).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar), [StringComparison]::OrdinalIgnoreCase)
}
$fail = 0
function Check($name, $cond) { if ($cond) { Write-Host "PASS $name" } else { Write-Host "FAIL $name"; $script:fail++ } }
# Block detection / removal round trip on an Export.lua with BOM, CRLF and other mods.
$block = Get-F15Block $PkgRoot
$enc = [Text.Encoding]::GetEncoding(28591)
$before = [byte[]](0xEF,0xBB,0xBF) + [Text.Encoding]::UTF8.GetBytes("-- SRS`r`nlocal a=1`r`n-- 中文注释`r`n")
$state = Get-F15BlockState $before $block
Check 'absent before install' (-not $state.Present)
$after = [byte[]]($before + $block)
$state = Get-F15BlockState $after $block
Check 'present after append' ($state.Present)
$restored = $enc.GetBytes($state.Text.Remove($state.Index,$state.Length))
Check 'byte-exact restore' ([Convert]::ToBase64String($restored) -eq [Convert]::ToBase64String($before))
$later = [byte[]]($after + [Text.Encoding]::UTF8.GetBytes("-- Tacview added later`r`n"))
$state = Get-F15BlockState $later $block
$removed = $enc.GetBytes($state.Text.Remove($state.Index,$state.Length))
Check 'later additions kept' ($enc.GetString($removed).EndsWith("-- Tacview added later`r`n") -and -not $enc.GetString($removed).Contains('F15DL'))
try { Get-F15BlockState ([byte[]]($after + $block)) $block | Out-Null; Check 'duplicate rejected' $false } catch { Check 'duplicate rejected' ($_.Exception.Message -like '*Duplicate*') }
$foreign = [Text.Encoding]::UTF8.GetBytes("-- BEGIN F15DL DATALINK`n-- edited by hand`n")
try { Get-F15BlockState $foreign $block | Out-Null; Check 'foreign loader rejected' $false } catch { Check 'foreign loader rejected' ($_.Exception.Message -like '*different F15DL loader*') }
# MiG-29S loader block must not interfere.
$mig = [Text.Encoding]::ASCII.GetBytes("`n-- BEGIN M29SA SENSOR PROTOTYPE`npcall(dofile, require(""lfs"").writedir() .. ""Mods/tech/MiG29S_SA_Prototype/sensor_export.lua"")`n-- END M29SA SENSOR PROTOTYPE`n")
Check 'coexists with MiG-29S SA block' (-not (Get-F15BlockState $mig $block).Present)
# Package manifest verification.
$m = Get-F15Package $PkgRoot
Check 'manifest verified' ($m.files.Count -gt 20)
# Read-F15Choice with scripted answers.
function Read-Host([string]$Prompt) { return $script:answers.Dequeue() }
$script:answers = New-Object Collections.Queue
foreach ($a in @('', '2', 'X:\Custom\DCS', '')) { $script:answers.Enqueue($a) }
Check 'enter picks first' ((Read-F15Choice 'p' 'e' @('A','B')) -eq 'A')
Check 'number picks entry' ((Read-F15Choice 'p' 'e' @('A','B')) -eq 'B')
Check 'path typed' ((Read-F15Choice 'p' 'e' @('A','B')) -eq 'X:\Custom\DCS')
Check 'no candidates prompt' ((Read-F15Choice 'p' 'e' @()) -eq '')
Check 'profile candidates safe off-Windows' ((@(Find-F15ProfileCandidates)).Count -ge 0)
Check 'install candidates safe off-Windows' ((@(Find-F15InstallCandidates)).Count -ge 0)
exit $fail
