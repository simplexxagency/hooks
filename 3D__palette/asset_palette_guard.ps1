param([string]$Evidence, [double]$Tolerance = 0.001)
$ErrorActionPreference = 'Stop'
function Send-Json($value) { [Console]::Out.WriteLine(($value | ConvertTo-Json -Depth 9 -Compress)) }
if ($Evidence) {
  try {
    if ($Tolerance -le 0 -or $Tolerance -ge 0.1) { throw 'Tolerance must be between 0 and 0.1.' }
    $q = Get-Content -LiteralPath $Evidence -Encoding UTF8 -Raw | ConvertFrom-Json
    if ($q.schema -ne 1 -or @($q.groups).Count -lt 1 -or $null -eq $q.groups) { throw 'No version-1 palette evidence groups.' }
    $issues = @()
    $seen = @{}
    foreach ($g in @($q.groups)) {
      $id = [string]$g.id
      if ([string]::IsNullOrWhiteSpace($id) -or $seen.ContainsKey($id)) { throw 'Missing or duplicate group ID.' }
      $seen[$id] = $true
      if ($null -eq $g.source_values -or $null -eq $g.destination_values) { throw "Missing palette samples in $id." }
      $src = @($g.source_values | ForEach-Object { [double]$_ } | Sort-Object)
      $dst = @($g.destination_values | ForEach-Object { [double]$_ } | Sort-Object)
      if (($src + $dst | Where-Object { [double]::IsNaN($_) -or [double]::IsInfinity($_) -or $_ -lt 0 -or $_ -gt 1 })) { throw "Invalid normalized sample in $id." }
      if ($src.Count -lt 2 -or ($src[-1]-$src[0]) -le $Tolerance) { $issues += "$id : source lacks meaningful variation evidence." }
      if ($dst.Count -lt 2 -or ($dst[-1]-$dst[0]) -le $Tolerance) { $issues += "$id : destination collapsed to one shade." }
      if ($src.Count -ne $dst.Count) { $issues += "$id : number of shade samples changed." }
      else {
        for ($i=0; $i -lt $src.Count; $i++) {
          if ([Math]::Abs($src[$i]-$dst[$i]) -gt $Tolerance) { $issues += "$id : shade samples changed."; break }
        }
      }
      if ($g.destination_binding_verified -isnot [bool] -or -not $g.destination_binding_verified) { $issues += "$id : destination shader does not prove it consumes the original shade carrier." }
    }
    if ($issues.Count) { Send-Json @{status='FAIL';issues=$issues}; exit 1 }
    Send-Json @{status='PASS';groups=$seen.Count;tolerance=$Tolerance}; exit 0
  } catch { Send-Json @{status='FAIL';issues=@($_.Exception.Message)}; exit 1 }
}
try { $data = [Console]::In.ReadToEnd() | ConvertFrom-Json } catch { Send-Json @{}; exit 0 }
$event = [string]$data.hook_event_name
$details = 'Before an asset transfer: inventory original materials and shade carriers (UV channels, vertex colors, instance data, texture lookup and color space) at leaf/part level. After transfer: reopen the destination, check material-to-carrier wiring, then compare source and destination shade samples; use asset_palette_guard.ps1 -Evidence <proof.json>. Compare multiple samples within each asset group. A baked image or a preview that happens to look similar is not proof of matching inputs. Preserve the palette and color balance unless the user asks otherwise. Do not report a verified transfer if comparison fails. Follow the project instructions and any required approval before overwriting an asset.'
$rule = '(?i)(export|import|transfer|blender|palette|glb|gltf|usd\b|fbx|\u043f\u0435\u0440\u0435\u043d|\u0435\u043a\u0441\u043f\u043e\u0440\u0442|\u044d\u043a\u0441\u043f\u043e\u0440\u0442|\u0456\u043c\u043f\u043e\u0440\u0442|\u0438\u043c\u043f\u043e\u0440\u0442|\u043f\u0430\u043b\u0456\u0442\u0440|\u043f\u0430\u043b\u0438\u0442\u0440|\u0432\u0456\u0434\u0442\u0456\u043d|\u043e\u0442\u0442\u0435\u043d)'
if ($event -eq 'SessionStart' -or ($event -eq 'UserPromptSubmit' -and [string]$data.prompt -match $rule)) {
  Send-Json @{hookSpecificOutput=@{hookEventName=$event;additionalContext="Asset transfer palette QA: $details"}}
} else { Send-Json @{} }
