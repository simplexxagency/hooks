param(
    [ValidateSet('Context','Check')][string]$Mode='Context',
    [ValidateSet('model','qa-still','photo','video','frame-sequence','contact-sheet','turntable')][string]$Artifact='model',
    [string]$Reason='',
    [switch]$ExplicitlyRequested,
    [switch]$ViewportInsufficient,
    [int]$Count=1
)
$ErrorActionPreference='Stop'
if ($Mode -eq 'Check') {
    if ($Count -lt 1) { Write-Output 'DENY: invalid output count'; exit 2 }
    if ($Artifact -eq 'model') { Write-Output 'PASS: requested editable BLEND asset or animation'; exit 0 }
    if ($ExplicitlyRequested) { Write-Output 'PASS: owner explicitly requested this media and count'; exit 0 }
    if ($Artifact -eq 'qa-still' -and $Count -eq 1 -and $ViewportInsufficient -and -not [string]::IsNullOrWhiteSpace($Reason)) {
        Write-Output 'PASS: one targeted diagnostic still. Inspect before requesting another.'; exit 0
    }
    Write-Output 'DENY: no unrequested media; only a necessary single diagnostic QA still is allowed.'
    exit 2
}
try {
    $inputData=[Console]::In.ReadToEnd() | ConvertFrom-Json
    $event=[string]$inputData.hook_event_name
    if ($event -notin @('SessionStart','UserPromptSubmit')) { Write-Output '{}'; exit 0 }
    $policy=Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'RENDER_BUDGET.md')
    $context="BLENDER TASKS ONLY: mandatory render policy. Before media renders, use the explicit guard.\n$policy"
    $context=$context.Replace('\n',[Environment]::NewLine)
    @{hookSpecificOutput=@{hookEventName=$event;additionalContext=$context}} | ConvertTo-Json -Depth 4 -Compress
} catch {
    [Console]::Error.WriteLine("Render policy unavailable: " + $_.Exception.Message)
    exit 2
}
