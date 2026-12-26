$ErrorActionPreference='Stop'
$guard=Join-Path $PSScriptRoot 'render_budget_guard.ps1'
$cases=@(
    @{Args=@('-Artifact','model');Code=0},
    @{Args=@('-Artifact','qa-still','-Reason','Check closed eyelid seam','-ViewportInsufficient');Code=0},
    @{Args=@('-Artifact','qa-still','-Reason','Check seam');Code=2},
    @{Args=@('-Artifact','qa-still','-ViewportInsufficient');Code=2},
    @{Args=@('-Artifact','qa-still','-Reason','Check seam','-ViewportInsufficient','-Count','2');Code=2},
    @{Args=@('-Artifact','photo');Code=2},
    @{Args=@('-Artifact','video','-Reason','Verify loop','-ViewportInsufficient');Code=2},
    @{Args=@('-Artifact','frame-sequence');Code=2},
    @{Args=@('-Artifact','turntable');Code=2},
    @{Args=@('-Artifact','contact-sheet');Code=2},
    @{Args=@('-Artifact','video','-ExplicitlyRequested');Code=0},
    @{Args=@('-Artifact','photo','-ExplicitlyRequested','-Count','4');Code=0},
    @{Args=@('-Artifact','photo','-ExplicitlyRequested','-Count','0');Code=2}
)
foreach($c in $cases) {
    $a=$c.Args
    & powershell.exe -NoProfile -NonInteractive -File $guard -Mode Check @a | Out-Null
    if($LASTEXITCODE -ne $c.Code){throw "Wrong code for $a"}
    Write-Output "PASS: $a"
}
foreach($event in @('SessionStart','UserPromptSubmit')){
    $r=(@{hook_event_name=$event}|ConvertTo-Json -Compress) | & powershell.exe -NoProfile -NonInteractive -File $guard
    $j=$r|ConvertFrom-Json
    if($LASTEXITCODE -ne 0 -or $j.hookSpecificOutput.hookEventName -ne $event -or $j.hookSpecificOutput.additionalContext -notmatch 'No video or frame-sequence rendering for QA'){throw "Invalid context for $event"}
    Write-Output "PASS: native $event"
}
Write-Output "15 tests passed"
