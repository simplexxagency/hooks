# Game__e-menu

A Codex hook for game projects that use **E** to interact. It reminds the coding agent to show an explicit interaction menu before executing an action, even when only one action is available. It does not implement a game UI or claim to enforce runtime behavior.

- Use explicit labels, such as **Open ramp**, **Close hatch 2**, and **Sit in pilot seat**.
- Show reachable, available targets only. Selection executes the named action; cancel never does. Recheck the target on selection and restore input on close.
- Apply this to legacy interactions when you next edit them, not via a blanket rewrite.

## Install and test (Windows)

Copy `e_action_menu_guard.ps1` into your project's `.codex/hooks/`. Add this command (adjust the path for your checkout) as a command hook under both `SessionStart` and `UserPromptSubmit` in `.codex/hooks.json`, preserving existing entries:

```json
{"type":"command","command":"powershell.exe -NoProfile -NonInteractive -File \".codex/hooks/e_action_menu_guard.ps1\"","timeout":10}
```

Session start keeps the rule available for follow-ups; prompt matching recognizes common English and Ukrainian/Russian key references without treating ordinary words like “email” as bindings. Review and trust the project hook in Codex before enabling it.

Run `powershell.exe -NoProfile -File .\test_e_action_menu_guard.ps1` from this folder to exercise the hook. For each actual game integration, separately test E with zero, one and multiple actions, cancellation, and a target that becomes unavailable.
