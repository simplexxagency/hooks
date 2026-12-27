$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'astra_launch_guard.ps1') -FunctionsOnly
$base=@{Project='C:\Projects\Asset';ObservedProject='C:\Projects\Asset';Expected='GPT-6.3 Astra';Observed='gpt-6.3-astra';ChatVisible=$true;SessionState='none';WindowTitles=@('Asset - Visual Studio Code');BackgroundPids=@()}
function Assert-Status($expected,$changes) {
    $args2=$base.Clone()
    foreach($k in $changes.Keys){$args2[$k]=$changes[$k]}
    $actual=Test-AstraLaunchEvidence @args2
    if($actual.status -ne $expected){throw ('Expected '+$expected+' got '+$actual.status)}
}
Assert-Status 'PASS' @{}
Assert-Status 'BLOCKED' @{Observed='GPT-6.3'}
Assert-Status 'BLOCKED' @{ChatVisible=$false}
Assert-Status 'BLOCKED' @{WindowTitles=@('Other - Visual Studio Code')}
Assert-Status 'BLOCKED' @{ObservedProject='C:\Projects\Other'}
Assert-Status 'BLOCKED' @{SessionState='running'}
Assert-Status 'BLOCKED' @{SessionState='unknown'}
Assert-Status 'BLOCKED' @{BackgroundPids=@(1234)}
Write-Output 'PASS: 8 cases (correct visible chat; wrong model, hidden chat, wrong window/project, running/unknown, duplicate CLI).'
