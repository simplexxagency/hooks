# Game__streaming-scope

A Codex context hook and native Unreal log validator for isolating a closed spawn from unrelated zones.

## Use

Copy `guard.ps1` into the desired hook directory and register it as a command hook for `SessionStart` and `UserPromptSubmit` (see the example JSON). It injects guidance, does not run the editor, and does not change project assets.

Run a clean standalone game-mode instance. Your own verifier should emit phase markers only after checking the relevant assertions. The neutral default example expects:

1. `[StreamingScopeQA] CLOSED_READY held=5.000s`
2. `[StreamingScopeQA] OUTDOOR_APPROACH`
3. Native requests for both example packages `LS_OutdoorFar` and `LS_OutdoorNear`.
4. `[StreamingScopeQA] OUTDOOR_READY`

Run the validator against the native log:

```powershell
.\Test-StreamingScope.ps1 -LogPath .\Game.log
```

Customize for a different project, including the request event tag (defaults to `ScopedStreaming`):

```powershell
.\Test-StreamingScope.ps1 -LogPath .\Game.log -Packages 'LS_ExteriorA','LS_ExteriorB' -ClosedReady 'ISOLATED_READY' -Approach 'EXTERIOR_APPROACH' -ApproachReady 'EXTERIOR_READY' -RequestLogTag 'ScopedStreaming'
```

The validator rejects out-of-scope package requests before approach, missing or duplicate phases, insufficient closed dwell, missing positive load evidence, and recognized shader compilation failures. Event grammar accepts the configurable tag followed by REQUEST_LOAD, ULevelStreaming::RequestLevel, or UWorld::AddToWorld (not arbitrary package-name text).

It validates log evidence, not graphical visibility or physical collision by itself. Your actual runtime verifier must establish the assertions behind phase markers. Permission to change or publish project assets is independent of this check.

## Tests

```powershell
powershell -NoProfile -File .\tests.ps1
```

The tests use synthetic positive and negative logs; they are not evidence of an actual game run.
