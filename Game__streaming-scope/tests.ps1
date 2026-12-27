$ErrorActionPreference='Stop'
$guard=Join-Path $PSScriptRoot 'guard.ps1'
$verify=Join-Path $PSScriptRoot 'Test-StreamingScope.ps1'
$engine=(Get-Process -Id $PID).Path
$root=Join-Path ([IO.Path]::GetTempPath()) ('streaming-scope-test-'+[Guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($root)|Out-Null
function Expect($ok,$name) { if (-not $ok) {throw "FAIL $name"}; [Console]::WriteLine("PASS $name") }
function Guard($event,$task) {
    $json=@{hook_event_name=$event;prompt=$task} | ConvertTo-Json -Compress
    return ($json | & $engine -NoProfile -NonInteractive -File $guard | ConvertFrom-Json)
}
function LogCheck($name,[string[]]$lines,[int]$code,$message) {
    $file=Join-Path $root ($name+'.log')
    [IO.File]::WriteAllLines($file,$lines)
    $stdout=Join-Path $root ($name+'.out')
    $stderr=Join-Path $root ($name+'.err')
    $params=@('-NoProfile','-NonInteractive','-File',('"{0}"' -f $verify),'-LogPath',('"{0}"' -f $file))
    $exec=Start-Process -FilePath $engine -ArgumentList $params -RedirectStandardOutput $stdout -RedirectStandardError $stderr -Wait -PassThru -WindowStyle Hidden
    $text=[IO.File]::ReadAllText($stdout)+[IO.File]::ReadAllText($stderr)
    Expect ($exec.ExitCode -eq $code -and $text.Contains($message)) $name
}
try {
    Expect ((Guard 'SessionStart' '').hookSpecificOutput.hookEventName -eq 'SessionStart') 'session'
    Expect ((Guard 'UserPromptSubmit' 'Fix Unreal closed spawn shader startup').hookSpecificOutput.hookEventName -eq 'UserPromptSubmit') 'stream prompt'
    Expect ($null -eq (Guard 'UserPromptSubmit' 'Change pricing panel color').hookSpecificOutput) 'unrelated prompt'
    $ready='[StreamingScopeQA] CLOSED_READY held=5.036s'
    $approach='[StreamingScopeQA] OUTDOOR_APPROACH'
    $end='[StreamingScopeQA] OUTDOOR_READY'
    $far='LogTemp: [ScopedStreaming] REQUEST_LOAD /Game/Maps/UEDPIE_0_LS_OutdoorFar'
    $near='LogStreaming: ULevelStreaming::RequestLevel(/Game/Maps/UEDPIE_0_LS_OutdoorNear)'
    LogCheck 'good' @($ready,$approach,$far,$near,$end) 0 'PASS'
    LogCheck 'early_editor_load' @($near,$ready,$approach,$far,$near,$end) 1 'out-of-scope'
    LogCheck 'early_pie_load' @($far,$ready,$approach,$far,$near,$end) 1 'out-of-scope'
    LogCheck 'premature' @($ready,$far,$approach,$near,$end) 1 'out-of-scope'
    LogCheck 'short_closed_hold' @('[StreamingScopeQA] CLOSED_READY held=4.999s',$approach,$far,$near,$end) 1 'no verified closed-spawn dwell'
    LogCheck 'missing_closed_hold' @('[StreamingScopeQA] CLOSED_READY',$approach,$far,$near,$end) 1 'no verified closed-spawn dwell'
    LogCheck 'missing_approach' @($ready) 1 'no complete ordered'
    LogCheck 'missing_detail' @($ready,$approach,$far,$end) 1 'no native approach load event'
    LogCheck 'text_mentions_not_events' @('Map listing: LS_OutdoorFar',$ready,$approach,$far,$near,$end) 0 'PASS'
    LogCheck 'phase_order' @($approach,$ready,$far,$near,$end) 1 'invalid or duplicate'
    LogCheck 'shader_failure' @($ready,$approach,$far,$near,'LogShaders: Error: Job 0 [Single] Failed: M_Example / FLumenCardPS',$end) 1 'shader compiler'
} finally { Remove-Item -LiteralPath $root -Recurse -Force }
