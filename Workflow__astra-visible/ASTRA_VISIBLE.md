# Workflow__astra-visible

## Mandatory pre-launch gate
Whenever the owner asks to use Astra:
1. Prepare the project, approved prompt and reference locally, before running any model.
2. Open the correct folder in VS Code. Open the Codex extension chat in that same window (not an integrated terminal).
3. Visually verify the active workspace, selected exact Astra model/version, visible chat, and that no duplicate session is active. Confirm the supplied prompt and attachment.
4. Run `astra_launch_guard.ps1` with only evidence actually inspected. A PASS permits submitting the user's approved prompt in the visible Codex chat; it does not itself start any model.
5. Check that the visible chat shows the submitted prompt and active turn. Report actual UI evidence; never say an extension chat is running when only a CLI process exists.
6. Do not fall back to background `codex exec`, a hidden task, another agent/model or a duplicate session. If editor control is unavailable, open the workspace and provide the prompt for the user to send in the extension. Ask for separate authorization before any background alternative. Keep existing running sessions intact unless the owner requests stopping them.

Example after actual inspection:
```powershell
.\astra_launch_guard.ps1 -ProjectPath "C:\Projects\My Asset" -ObservedProjectPath "C:\Projects\My Asset" -ExpectedModel "GPT-6.3 Astra" -ObservedModel "GPT-6.3 Astra" -VisibleChatConfirmed -ActiveSessionStatus none
```
The guard checks a matching visible VS Code window and known active project CLI processes. It also validates evidence inputs. It cannot read the extension's dropdown or the chat itself; those require observation. Do not invent evidence or treat the guard as proof of the UI selection. Return codes: 0 pass, 2 blocked. Test with `powershell -NoProfile -File .\test_astra_launch_guard.ps1`.

This is an explicit pre-launch hook for the coordinator, not a global Codex SessionStart hook. It does not modify global settings, enable automatic workspace tasks, or affect ongoing sessions. A separate native UI action is still required to submit the prompt.
## Blender media preflight
On Blender tasks, load the 3D__render-budget hook and include its policy in the handoff prompt. No unsolicited media; only targeted QA stills when truly necessary. Never treat an animation request as a video render request.
