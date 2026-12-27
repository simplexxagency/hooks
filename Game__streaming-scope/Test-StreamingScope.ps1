<# Assert scoped runtime/editor streaming from a single native Unreal log.
Default proof: closed spawn then real outdoor approach. Exit 1 for missing evidence, leakage, or compilation failure. #>
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$LogPath,
    [string[]]$Packages=@('LS_OutdoorFar','LS_OutdoorNear'),
    [string]$ClosedReady='CLOSED_READY',
    [string]$Approach='OUTDOOR_APPROACH',
    [string]$ApproachReady='OUTDOOR_READY',
    [ValidatePattern('^[A-Za-z0-9_]+$')][string]$RequestLogTag='ScopedStreaming',
    [ValidateRange(0.,600.)][double]$MinClosedSeconds=5.
)
$ErrorActionPreference='Stop'
function Fail([string]$Reason) { [Console]::Error.WriteLine("FAIL streaming scope: $Reason"); exit 1 }
if (-not (Test-Path -LiteralPath $LogPath -PathType Leaf)) { Fail 'native log file not found' }
if ((@(@($ClosedReady,$Approach,$ApproachReady) | Select-Object -Unique).Count -ne 3) -or (@($ClosedReady,$Approach,$ApproachReady) | Where-Object { $_ -notmatch '^[A-Za-z0-9_]+$' })) { Fail 'invalid or duplicate phase names' }
if ($Packages.Count -lt 1 -or ($Packages | Where-Object {$_ -notmatch '^[A-Za-z0-9_]+$'})) { Fail 'invalid package names' }
$names=($Packages | ForEach-Object {[Regex]::Escape($_)}) -join '|'
$packageRE='(?i)(?<![A-Za-z0-9])(?:UEDPIE_\d+_)?(' + $names + ')(?![A-Za-z0-9_])'
# Literal Unreal event syntax, not arbitrary mentions of a package in warnings or path dumps.
$loadRE='(?i)\[' + [Regex]::Escape($RequestLogTag) + '\]\s+REQUEST_LOAD\b|ULevelStreaming::RequestLevel\(|UWorld::AddToWorld:'
$crashRE='(?i)(?:ShaderCompileWorker crashed|LogShaders:\s+Error:\s+(?:Job \d+ .*Failed:|SCW \d+ .*Finished 0|Exception:)|\bDXCWrapper\.cpp\b)'
$phaseRE='(?i)\[StreamingScopeQA\]\s+(' + ((@($ClosedReady,$Approach,$ApproachReady) | ForEach-Object {[Regex]::Escape($_)}) -join '|') + ')(?:\s+held=(\d+(?:\.\d+)?)s)?\s*$'
$phase=0
$lineNumber=0
$found=@{}
$leaks=New-Object 'System.Collections.Generic.List[string]'
$crashes=New-Object 'System.Collections.Generic.List[string]'
foreach ($line in [IO.File]::ReadLines((Resolve-Path -LiteralPath $LogPath).Path)) {
    ++$lineNumber
    if ($line -match $crashRE -and $crashes.Count -lt 5) { $crashes.Add("line $lineNumber") }
    if ($line -match $phaseRE) {
        $step=$Matches[1]
        if ($step -eq $ClosedReady -and $phase -eq 0) {
            if ($MinClosedSeconds -gt 0.) {
                if (-not $Matches.ContainsKey(2) -or [double]::Parse($Matches[2],[Globalization.CultureInfo]::InvariantCulture) -lt $MinClosedSeconds) {
                    Fail "no verified closed-spawn dwell of at least $MinClosedSeconds seconds"
                }
            }
            $phase=1
        }
        elseif ($step -eq $Approach -and $phase -eq 1) { $phase=2 }
        elseif ($step -eq $ApproachReady -and $phase -eq 2) { $phase=3 }
        else { Fail "invalid or duplicate phase '$step' at line $lineNumber" }
        continue
    }
    if ($line -notmatch $loadRE -or $line -notmatch $packageRE) { continue }
    $name=$Matches[1]
    if ($phase -lt 2) {
        if ($leaks.Count -lt 10) { $leaks.Add("$name at line $lineNumber") }
    }
    if ($phase -eq 2) { $found[$name]=$lineNumber }
}
if ($leaks.Count) { Fail ("out-of-scope outdoor loading before approach: "+($leaks -join ', ')) }
if ($crashes.Count) { Fail ("shader compiler errors/crash observed: "+($crashes -join ', ')) }
if ($phase -ne 3) { Fail 'no complete ordered closed spawn / outdoor approach / outdoor ready proof' }
foreach ($p in $Packages) { if (-not $found.ContainsKey($p)) { Fail "no native approach load event for $p" } }
[Console]::Out.WriteLine("PASS streaming scope: closed spawn clean; outdoor approach loaded " + ($Packages -join ', '))
