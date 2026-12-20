# 3D seams

Verify intended fixed joints in an actual saved Blender asset. The read-only probe measures mesh intervals from evaluated geometry; the PowerShell guard checks that the report is passing and still belongs to the saved revision. Do not substitute bounding-box contact for this check, and keep intentional clearances at moving joints.

## Usage

1. Copy `hooks.example.json` into your project's Codex hook configuration, merge existing entries, and verify the command path. It assumes this package is installed in `hooks/3D__seams`.
2. Create a version-1 manifest naming two solid meshes per joint and at least three distinct local sections. See `joint-manifest.example.json`. Coordinates are world space, with 1 Blender unit equal to 1 m. Start and end each ray outside both closed meshes; point it through the intended contact, not an unrelated overlapping part.
3. Run these commands (adapt executable paths for your operating system):

```powershell
blender -b model.blend --python-exit-code 2 --python blender_joint_probe.py -- manifest.json evidence.json
powershell -NoProfile -File structural_seam_guard.ps1 -Evidence evidence.json
```

Hook mode adds workflow guidance when a session starts or a relevant prompt is submitted. Its Stop cue is a message heuristic, not geometrical evidence. Review both sides of each joint and exercise moving parts separately. Never commit generated evidence unless intended: it contains the source asset's absolute path.

Tested with a synthetic touching-joint fixture and a version with a deliberate gap; asset fixtures are not shipped.
