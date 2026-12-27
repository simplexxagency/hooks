# Codex SessionStart / UserPromptSubmit: context for Unreal streaming or shader startup work.
$ErrorActionPreference = 'Stop'
function Emit($value) { [Console]::Out.WriteLine(($value | ConvertTo-Json -Depth 6 -Compress)) }
try { $data = [Console]::In.ReadToEnd() | ConvertFrom-Json } catch { Emit @{}; exit 0 }
$event = [string]$data.hook_event_name
$prompt = [string]$data.prompt
$domain = '(?i)(?:\b(?:unreal|pie|shader\w*|foliage|preload\w*|precach\w*|streaming|pso|levelstreaming)\b|\u0448\u0435\u0439\u0434\u0435\u0440|\u0440\u043e\u0441\u043b\u0438\u043d\u043d|\u0440\u0430\u0441\u0442\u0438\u0442\u0435\u043b|\u043f\u0456\u0434\u0432\u0430\u043d\u0442\u0430\u0436|\u043f\u0440\u0435\u043b\u043e\u0430\u0434|\u0441\u0442\u0440[\u0456\u0438]\u043c[\u0456\u0438]\u043d\u0433)'
$change = '(?i)(?:\b(?:start\w*|cold|compil\w*|load\w*|streaming|foliage|pso|preload\w*|shader\w*|crash\w*)\b|\u0437\u0430\u043f\u0443\u0441|\u0437\u0430\u0432\u0430\u043d\u0442\u0430\u0436|\u043a\u043e\u043c\u043f\u0456\u043b|\u0448\u0435\u0439\u0434\u0435\u0440|\u0432\u0438\u043b[\u0456\u0435]\u0442|\u0432\u044b\u043b\u0435\u0442|\u0437\u0430\u0433\u0440\u0443\u0437|\u0440\u043e\u0441\u043b\u0438\u043d|\u043f\u0456\u0434\u0432\u0430\u043d\u0442\u0430\u0436)'
if ($event -ne 'SessionStart' -and ($event -ne 'UserPromptSubmit' -or $prompt -notmatch $domain -or $prompt -notmatch $change)) { Emit @{}; exit 0 }
$rule = @'
For Unreal startup, streaming, foliage, and shader work: do not request or synchronously load out-of-scope zones from a closed or isolated spawn, either in staging or PIE. Use authored area/portal eligibility plus preload and retain distance bands; keep structural collision resident. Hidden is not the same as unloaded. Keep editor shader work, runtime PSO precaching, and package load/visibility separate when diagnosing logs; an adjacent log is not evidence that it caused a shader worker crash. No global warmup, graphics downgrade, cache purge, or canonical map save unless separately approved. Verify from a new standalone game process that the closed spawn does not request any out-of-scope outdoor package and that a real outdoor approach does request and show the expected packages. Run Game__streaming-scope/Test-StreamingScope.ps1 against the native log with actual phase evidence; no READY marker or no positive approach is not a passing run. State exactly what ran and whether startup crashes occurred.
'@
Emit @{hookSpecificOutput=@{hookEventName=$event;additionalContext=$rule}}
