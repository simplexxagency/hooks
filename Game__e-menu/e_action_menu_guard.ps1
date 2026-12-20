# Codex SessionStart / UserPromptSubmit hook for contextual game interactions.
$ErrorActionPreference = 'Stop'
function Emit($value) { [Console]::Out.WriteLine(($value | ConvertTo-Json -Depth 6 -Compress)) }
try { $data = [Console]::In.ReadToEnd() | ConvertFrom-Json } catch { Emit @{}; exit 0 }
$event = [string]$data.hook_event_name
$prompt = [string]$data.prompt
# E and Cyrillic lookalikes only count with key/interaction wording, markup, or binding syntax.
$key = '[e\u0435\u0454]'
$verb = '(?:press(?:ing)?|tap(?:ping)?|bind(?:ing)?|rebind|key|interact(?:ion)?|input|use|on|hotkey|\u043d\u0430\u0442\u0438\u0441\p{L}*|\u043d\u0430\u0436\p{L}*|\u043a\u043b\u0430\u0432\u0456\u0448\p{L}*|\u043a\u043b\u0430\u0432\u0438\u0448\p{L}*|\u043a\u043d\u043e\u043f\u043a\p{L}*|\u0431\u0443\u043a\u0432\p{L}*|\u043d\u0430)'
$eTask = '(?i)(?:\bEKeys::E\b|\bKey\s*=\s*E\b|\bVK_E\b|(?<![\p{L}\p{N}_])' + $key + '\u0448(?:\u0435\u0447|\u043a)\p{L}*|(?:' + $verb + '\s{1,3}(?:the\s+)?[\x22\x27\x60\[]?' + $key + '(?![\p{L}\p{N}_-]))|(?<![\p{L}\p{N}_])' + $key + '\s+(?:key|binding|interaction|prompt)\b)'
if ($event -ne 'SessionStart' -and ($event -ne 'UserPromptSubmit' -or $prompt -notmatch $eTask)) { Emit @{}; exit 0 }
$rule = @'
For game work touching the E interaction key (including follow-ups): E opens one contextual menu before any action, even when exactly one action is available. Use explicit verb + target/state labels (Open ramp, Close hatch 2, Sit in pilot seat, Stand up). Only explicit selection executes the named action; cancel or an empty list does nothing. List only reachable, available targets; recheck availability on selection, and restore game input on close. Reuse the shared menu. Migrate legacy interactions incrementally when the task touches them; do not rewrite unrelated systems. Exercise physical E in game with zero, one and multiple candidates, cancel, and a target becoming unavailable. Do not report a test you did not run. Respect the project's existing approvals.
'@
Emit @{hookSpecificOutput=@{hookEventName=$event;additionalContext=$rule}}
