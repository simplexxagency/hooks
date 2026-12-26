# 3D palette preservation

A PowerShell guard for verifying that a 3D transfer preserved multiple shades and that the destination shader still consumes the shade carrier. It checks version-1 JSON evidence rather than sampling the source or destination itself.

```powershell
powershell -NoProfile -File asset_palette_guard.ps1 -Evidence palette-evidence.example.json
```

For a real transfer, replace the example values with independently collected normalized samples. Reopen the destination and verify its binding before setting `destination_binding_verified`. Keep the correct color space and do not treat a similar-looking render as proof.

For a Codex hook, merge `hooks.example.json` into your project's hook settings and verify its command path. It assumes this package lives at `hooks/3D__palette`. SessionStart and matching prompts add check instructions; explicit evidence mode returns PASS or FAIL. The package does not edit assets.
