# 3D__render-budget
A Blender workflow hook that saves render time and agent usage without sacrificing model quality.

## Install
Copy `render_budget_guard.ps1` and `RENDER_BUDGET.md` together into your project or user-level Codex hooks directory. Add a command hook with the full path to the script to both SessionStart and UserPromptSubmit in your hooks.json; merge with existing hooks instead of replacing them. Example entry for either event:
```json
{"hooks":[{"type":"command","command":"powershell.exe -NoProfile -NonInteractive -File \"C:/path/to/render_budget_guard.ps1\"","timeout":10}]}
```
Review/trust it in Codex if prompted. Also include the render policy in the project's AGENTS.md and prompts.

## Preflight
```powershell
.\render_budget_guard.ps1 -Mode Check -Artifact model
.\render_budget_guard.ps1 -Mode Check -Artifact qa-still -Reason "Check eyelid seam" -ViewportInsufficient
.\render_budget_guard.ps1 -Mode Check -Artifact video
```
The last command returns 2 (denied). Explicitly approved media passes only with `-ExplicitlyRequested`, which the coordinator must set truthfully. QA stills require a concrete reason, inadequate viewport checks, and one still per preflight. Repeat after inspection only when materially necessary. This hook does not automatically launch Blender or inspect every arbitrary shell command.

Run `powershell -NoProfile -File .\test_render_budget_guard.ps1` to test the guard.
