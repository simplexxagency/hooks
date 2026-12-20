$ErrorActionPreference = 'Stop'
$hook = Join-Path $PSScriptRoot 'e_action_menu_guard.ps1'
function Assert-Hook([string]$event, [string]$prompt, [bool]$expected) {
  $payload = @{hook_event_name=$event;prompt=$prompt} | ConvertTo-Json -Compress
  # ASCII-escape non-ASCII test text for the Windows PowerShell native pipe.
  $escape = [System.Text.RegularExpressions.MatchEvaluator]{ param($m) '\u{0:x4}' -f [int][char]$m.Value }
  $payload = [regex]::Replace($payload, '[^\x00-\x7f]', $escape)
  $result = $payload | powershell.exe -NoProfile -NonInteractive -File $hook | ConvertFrom-Json
  if ($LASTEXITCODE -ne 0 -or [bool]$result.hookSpecificOutput -ne $expected) { throw "Unexpected result: $event / $prompt" }
  if ($expected -and ($result.hookSpecificOutput.hookEventName -ne $event -or $result.hookSpecificOutput.additionalContext -notmatch 'even when exactly one')) { throw 'Missing event or single-action requirement' }
}
Assert-Hook 'SessionStart' '' $true
Assert-Hook 'UserPromptSubmit' 'Please press E near the hatch' $true
Assert-Hook 'UserPromptSubmit' 'Wire EKeys::E in the controller' $true
Assert-Hook 'UserPromptSubmit' 'The E interaction should show the action name' $true
Assert-Hook 'UserPromptSubmit' ([regex]::Unescape('\u0414\u043e\u0434\u0430\u0439 \u043d\u0430 \u0415')) $true
Assert-Hook 'UserPromptSubmit' ([regex]::Unescape('\u0437 \u0404\u0448\u0435\u0447\u043a\u043e\u044e')) $true
Assert-Hook 'UserPromptSubmit' 'Update the email button and e-commerce copy' $false
Assert-Hook 'UserPromptSubmit' 'Resize a folder on E-drive' $false
Assert-Hook 'UserPromptSubmit' 'Change the cockpit lighting' $false
Assert-Hook 'Stop' 'Press E' $false
$bad = '{' | powershell.exe -NoProfile -NonInteractive -File $hook
if ($LASTEXITCODE -ne 0 -or $bad -ne '{}') { throw 'Malformed input must not trigger' }
Write-Output 'PASS: 11 hook cases'
