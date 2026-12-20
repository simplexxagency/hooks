param([string]$Evidence)
$ErrorActionPreference = 'Stop'
function Send-Json($value) { [Console]::Out.WriteLine(($value | ConvertTo-Json -Depth 9 -Compress)) }
if ($Evidence) {
  try {
    $q=Get-Content -LiteralPath $Evidence -Encoding UTF8 -Raw | ConvertFrom-Json
    if ($q.schema -ne 1 -or $q.status -ne 'PASS' -or @($q.joints).Count -lt 1 -or -not $q.asset) { throw 'Missing or failed version-1 seam evidence; run blender_joint_probe.py first.' }
    $source=Get-Item -LiteralPath ([string]$q.asset)
    if (!$q.asset_mtime_ns -or $source.PSIsContainer -or $source.Extension -ne '.blend') { throw 'The evidence does not name a saved Blender revision.' }
    $recorded=[Math]::Floor(([decimal]$q.asset_mtime_ns)/1000000)
    $actual=([DateTimeOffset]$source.LastWriteTimeUtc).ToUnixTimeMilliseconds()
    if ($recorded -ne $actual) { throw 'The Blender model was saved again after the seam check; rerun probes.' }
    foreach ($j in @($q.joints)) {
      if ($j.status -ne 'PASS' -or -not $j.id -or @($j.probes).Count -lt 3) { throw "Failed or insufficient cross-section checks: $($j.id)." }
      if (@($j.probes | Where-Object { $_.status -ne 'PASS' }).Count) { throw "Open seam or missing material: $($j.id)." }
    }
    Send-Json @{status='PASS'; joints=@($q.joints).Count; asset=$q.asset}; exit 0
  } catch { Send-Json @{status='FAIL'; reason=$_.Exception.Message}; exit 1 }
}
try { $data=[Console]::In.ReadToEnd() | ConvertFrom-Json } catch { Send-Json @{}; exit 0 }
$event=[string]$data.hook_event_name
$seam='(?i)(seams?|frame|beams?|joints?|chassis|corner|cab\b|cabins?|blender|\.blend\b|\u0441\u0442[\u0438\u044b]\u043a|\u0431\u0430\u043b\u043a|\u0440\u0430\u043c[\u0430\u0438\u0456\u0443]|\u043a\u0430\u0440\u043a\u0430\u0441|\u043a\u0430\u0431[\u0456\u0438]\u043d|\u043a\u0443\u0442[\u0438\u0456\u0430]|\u0449\u0456\u043b|\u0437\u0430\u0437\u043e\u0440)'
$edit='(?i)(added|saved|fixed|built|modeled|updated|completed|finished|\u0437\u0431\u0435\u0440\u0456\u0433|\u0432\u0438\u043f\u0440\u0430\u0432|\u043f\u0456\u0434\u043f\u0440\u0430\u0432|\u0437\u0440\u043e\u0431\u0438\u0432|\u0434\u043e\u0434\u0430\u0432|\u043f\u0435\u0440\u0435\u0440\u043e\u0431\u0438\u0432|\u0433\u043e\u0442\u043e\u0432\u043e|\u0441\u043e\u0445\u0440\u0430\u043d|\u0438\u0441\u043f\u0440\u0430\u0432|\u0441\u0434\u0435\u043b\u0430\u043b)'
$not_edit='(?i)(no changes were made|not edited|not saved|preview only|reference only|\u0444\u0430\u0439\u043b \u043d\u0435 \u0437\u043c\u0456\u043d\u044e\u0432\u0430\u0432|\u0444\u0430\u0439\u043b \u043d\u0435 \u0447\u0456\u043f\u0430\u0432|\u043b\u0438\u0448\u0435 \u043f\u0440\u0435\u0432|\u043d\u0435 \u0432\u0434\u0430\u043b\u043e\u0441\u044f|\u043d\u0435 \u043f\u0435\u0440\u0435\u0432\u0456\u0440\u0438\u0432|\u043d\u0435 \u043f\u0435\u0440\u0435\u0432\u0456\u0440\u0435\u043d)'
$check='(?i)(seam.qa:\s*pass|(?:\u043f\u0435\u0440\u0435\u0432\u0456\u0440|inspect|verified|tested).{0,90}(?:\u0441\u0442\u0438\u043a|\u0449\u0456\u043b|\u043f\u0440\u043e\u0441\u0432\u0456\u0442|\u0437\u0430\u0437\u043e\u0440|seam|joint|clearance))'
$details='Before finishing structural 3D work, inventory all intended fixed joins touched by this edit, including hidden corners. Use the panel, tube ends, or beam faces themselves to meet cleanly, edge-to-edge; do not hide a bad structural joint with a filler/shim, cosmetic gasket, heavier bevel or lighting. Preserve intentional clearances at moving doors, hinges, lids and wheels. Check evaluated geometry on each fixed joint with three or more local cross-section probes; bounding-box overlap is not evidence. Inspect close views from outside and inside/opposite side for daylight, protrusion and visible steps; exercise moving pieces after structural work. Run blender_joint_probe.py on the actual saved scene as described in the package README. Do not claim checked seams if unverified: give the missing check. Honor the scope of the change and preserve existing manual edits.'
if ($event -eq 'SessionStart' -or ($event -eq 'UserPromptSubmit' -and [string]$data.prompt -match $seam)) {
  Send-Json @{hookSpecificOutput=@{hookEventName=$event;additionalContext="Structural seam QA: $details"}}
} elseif ($event -eq 'Stop' -and -not $data.stop_hook_active) {
  $last=[string]$data.last_assistant_message
  if ($last -match $seam -and $last -match $edit -and $last -notmatch $not_edit -and $last -notmatch $check) {
    Send-Json @{decision='block';reason="Before reporting model edits as finished, decide whether this edit touches structural joins. If it does, run and inspect the seam QA now: $details. If this edit has no structural effect, say that and finish; don't edit unrelated geometry."}
  } else { Send-Json @{} }
} else { Send-Json @{} }
