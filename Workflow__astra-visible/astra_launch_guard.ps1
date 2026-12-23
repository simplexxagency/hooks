param(
    [string]$ProjectPath,
    [string]$ObservedProjectPath,
    [string]$ExpectedModel,
    [string]$ObservedModel,
    [switch]$VisibleChatConfirmed,
    [ValidateSet('none','running','unknown')][string]$ActiveSessionStatus='unknown',
    [switch]$FunctionsOnly
)
$ErrorActionPreference='Stop'
function Test-AstraLaunchEvidence {
    param([string]$Project,[string]$ObservedProject,[string]$Expected,[string]$Observed,
          [bool]$ChatVisible,[string]$SessionState,[string[]]$WindowTitles,[int[]]$BackgroundPids)
    $problems=@()
    if(-not $Project -or -not $ObservedProject -or $Project.TrimEnd('\') -ine $ObservedProject.TrimEnd('\')) {
        $problems+='Workspace selection not verified or mismatched.'
    }
    $e=($Expected -replace '[^a-zA-Z0-9]','').ToLowerInvariant()
    $o=($Observed -replace '[^a-zA-Z0-9]','').ToLowerInvariant()
    if($e -notmatch 'astra' -or $e -ne $o) { $problems+='Exact Astra model selection not verified.' }
    if(-not $ChatVisible) { $problems+='Visible Codex extension chat not verified.' }
    if($SessionState -ne 'none') { $problems+='Existing session state is running or unknown; do not duplicate.' }
    if($BackgroundPids.Count -gt 0) { $problems+='A matching background Codex CLI is active; do not duplicate.' }
    $leaf=Split-Path -Leaf $Project
    if(-not $leaf -or -not ($WindowTitles|Where-Object {$_ -and $_.IndexOf($leaf,[StringComparison]::OrdinalIgnoreCase) -ge 0})) {
        $problems+='Matching VS Code project window not detected.'
    }
    [pscustomobject]@{status=if($problems.Count){'BLOCKED'}else{'PASS'};problems=$problems}
}
if($FunctionsOnly){return}
try {
    if(-not $ProjectPath -or -not $ObservedProjectPath -or -not $ExpectedModel -or -not $ObservedModel){throw 'Missing inspected UI evidence.'}
    $root=(Resolve-Path -LiteralPath $ProjectPath).Path
    $observed=(Resolve-Path -LiteralPath $ObservedProjectPath).Path
    $windows=@(Get-Process -Name 'Code','Code - Insiders' -ErrorAction SilentlyContinue|Where-Object MainWindowTitle|ForEach-Object MainWindowTitle)
    $background=@(Get-CimInstance Win32_Process -Filter "Name='codex.exe' OR Name='node.exe'"|Where-Object {
        $_.CommandLine -and $_.CommandLine -match '(?i)\bcodex(?:\.exe|\.js|\.ps1)?\b' -and $_.CommandLine -match '(?i)\bexec\b' -and $_.CommandLine.IndexOf($root,[StringComparison]::OrdinalIgnoreCase) -ge 0
    }|ForEach-Object {[int]$_.ProcessId})
    $r=Test-AstraLaunchEvidence -Project $root -ObservedProject $observed -Expected $ExpectedModel -Observed $ObservedModel -ChatVisible $VisibleChatConfirmed.IsPresent -SessionState $ActiveSessionStatus -WindowTitles $windows -BackgroundPids $background
    $r|ConvertTo-Json -Depth 4 -Compress
    if($r.status -ne 'PASS'){exit 2}
    exit 0
}catch{
    @{status='BLOCKED';problems=@('Launch evidence could not be verified. Do not submit or start a background session.')}|ConvertTo-Json -Compress
    exit 2
}
